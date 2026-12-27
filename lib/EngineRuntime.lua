local V = ...

-- Weather FX 8.0.8 staged runtime.
--
-- Performance rules:
--   * WeatherState, presentation, lightning and audio stay frame-rate live.
--   * Slow physical/environmental fields remain multi-rate.
--   * One world-position query and one reusable surface snapshot per frame.
--   * Internal passes prefer zero-allocation peek/sampleInto APIs.
--   * Advisory SDK-only systems are computed on demand, never on gameplay frames.
--   * Profiling is sampled by RenderGraph instead of timing every pass.
--   * Explicit quality tiers are authoritative; targeted degradation is AUTO-only.
local Opening=V.require("ClearSky688")
local Runtime={configured=false,frame=0}
local RenderGraph=V.require("RenderGraph")
local HostAdapter=V.require("HostAdapter")
local Governor=V.require("PerformanceGovernor")
local FrameSnapshot=V.require("FrameSnapshot")
local _warmOk,ResourceWarmup=pcall(V.require,"ResourceWarmup");if not _warmOk then ResourceWarmup=nil end
-- Game3 requires a bootstrap update before any completed voxel frame can
-- exist. Resolve generation at call time, like HostRuntime itself: the active
-- cartridge can change while this reusable runtime remains loaded.
local function game3()
  local ok,h=pcall(V.require,"HostRuntime")
  return ok and h and h.isGen3 and h.isGen3() or false
end
local graph=RenderGraph.new("weather_fx_runtime",{"budget","world","climate","celestial","environment","presentation","effects","audio","telemetry"})
local modules={}
local EMPTY_OPTS={}
local frameCtx={scene={},surface={},worldX=0,worldZ=0,camera={}}
-- Cache only successful Weather FX module resolves. These are mod-local tables,
-- not generation-specific engine modules; failed resolves intentionally retry.
local reqCache={}
local function req(name)
  local m=reqCache[name]; if m then return m end
  local ok,v=pcall(V.require,name); if ok and v then reqCache[name]=v; return v end
end
local function qualityInterval(base)
  local Q=req("Quality")
  local m=(Q and Q.simulationIntervalMultiplier and Q.simulationIntervalMultiplier()) or 1
  m=tonumber(m) or 1;if m<1 then m=1 elseif m>3 then m=3 end
  return base*m
end
local function interval(base) return function() return Governor.interval(qualityInterval(base)) end end
local function routedInterval(base,family)
  return function()
    local qb=qualityInterval(base)
    if not Governor.auto() then return qb end
    local R=req("WorkloadRouter"); local s=(R and R.scale and R.scale(family)) or 1
    if s<.45 then s=.45 elseif s>1 then s=1 end
    return Governor.interval(qb)/s
  end
end
-- Core atmospheric clocks: cadence is a CPU budget, not a lifetime multiplier.
-- Bounded substeps prevent the existing .20/.25s guards from silently clipping
-- accelerated time. Do not substep presentation, particle, audio or host input.
local physicalClock={time=.20,seasons=.20,weather_state=.20,weather_sim=true,
  world_climate=true,mesoscale_field=true,microclimate=true,weather_lifecycle=true,
  cloud_architecture=.20,cloud_field=true,volumetric_weather=true,distant_weather=true,
  celestial2=true,wind=.20,ambient_population559=.20,wind_flow=true}
local function register(stage,id,priority,fn,ownership,critical,period,profileEvery,enabled)
  local clock=physicalClock[id]
  return graph:register(stage,id,fn,{priority=priority,owner="weather_fx",ownership=ownership,critical=critical==true,interval=period,profileEvery=profileEvery or 8,enabled=enabled,simulationClock=clock~=nil,substep=type(clock)=="number" and clock or nil})
end

-- Presentation-aware work ownership. This is deliberately feature based rather
-- than a blunt 2D/3D master switch: 2D precipitation may coexist with Weather
-- FX 3D cloud banks/celestials/water, and those individually enabled consumers
-- must keep their exact runtime data. Conversely strict 3D should not pay for
-- flat-only particle/NPC overlay work. The flags live on the reused frame ctx so
-- evaluating them creates no per-frame garbage.
local function activeVoxelHost()
  local A=modules.VoxelAtmos
  if A and A.active then local ok,v=pcall(A.active); if ok then return v and true or false end end
  return false
end
-- Reused protected optional-setting accessor: a temporarily unavailable
-- Game3 feature/backend must not interrupt the entire weather update.
-- Keep this closure outside the per-frame path to avoid Lua allocation churn.
local function safeOptional3dSetting(S, method)
  if not S or type(S[method])~="function" then return false end
  local ok,v=pcall(S[method]);return ok and v==true
end
local function refreshPresentationNeeds(c)
  local S=modules.Settings or req("Settings")
  local host=activeVoxelHost()
  -- Weather FX 8.5.6 V79: the player-facing WEATHER STYLE is also a hard
  -- runtime-cost boundary.  Lower tiers must not merely hide higher-tier UI;
  -- their update passes are not scheduled at all.
  local style="front3d"
  if S and S.weatherStyle then
    local ok,v=pcall(S.weatherStyle)
    if ok and (v=="2d" or v=="3d" or v=="front3d") then style=v end
  end
  c.weatherStyle=style
  c.weather2d=style=="2d"
  c.plain3d=style=="3d"
  c.front3d=style=="front3d"
  local force2d=false
  if S and S.force2dPresent then local ok,v=pcall(S.force2dPresent);force2d=ok and v==true end
  local allow3d=true
  if S and S.allow3dPresent then local ok,v=pcall(S.allow3dPresent);if ok then allow3d=v~=false end end
  local weather3d=host and ((not force2d) and allow3d)
  local clouds3d=false
  -- 2D is the super-lite presentation. The 3D CLOUDS control is not exposed in
  -- the 2D style tree, so a stale saved ON value must never wake volumetric cloud
  -- simulation/rendering behind 2D weather. Celestial and enhanced water remain
  -- independently selectable through their own explicit shared controls.
  if host and (not force2d) and allow3d and S and S.cloudsOn then local ok,v=pcall(S.cloudsOn);clouds3d=ok and v~=false end
  local celestial3d=false
  if host and S and S.use3dCelestial then local ok,v=pcall(S.use3dCelestial);celestial3d=ok and v==true end
  local water3d=false
  if host and S and S.weatherFxWaterEnabled then local ok,v=pcall(S.weatherFxWaterEnabled);water3d=ok and v==true end
  -- 2D WEATHER may explicitly opt into world-space lightning without opting into
  -- the rest of the 3D atmosphere. Treat that as a narrow bridge/lighting
  -- consumer so DramalessAtmos.updateLightning() keeps advancing even when the
  -- player also selected 2D celestial + ORIGINAL host water. Do NOT fold this
  -- into atmos3d: clouds, volumetric weather, precipitation, fog and surface
  -- simulation must remain asleep in the super-lite presentation.
  local lightning3d=weather3d
  if host and (not weather3d) and S and S.wants3dLightningWith2dWeather then
    local ok,v=pcall(S.wants3dLightningWith2dWeather);lightning3d=ok and v==true
  end
  c.host3d,c.weather3d,c.clouds3d,c.celestial3d,c.water3d,c.lightning3d=host,weather3d,clouds3d,celestial3d,water3d,lightning3d
  c.atmos3d=weather3d or clouds3d
  c.any3d=weather3d or clouds3d or celestial3d or water3d or lightning3d
  -- Keep all expensive world/precipitation passes evidence-gated. ONLY the
  -- lightweight bridge bootstrap may execute before Game3's first witnessed
  -- voxel frame, otherwise activeVoxelHost()->voxel_weather creates a cycle:
  -- the bridge cannot install/render until it runs, but cannot run until a
  -- voxel frame is witnessed. 2D-only choices and Gen1/2 remain unchanged.
  -- Game3 may have no voxel host yet. Unlike the post-witness branches above,
  -- these optional getters used to be called unprotected; a transient missing
  -- settings backend could abort the entire frame and prevent 2D weather.
  -- Do not repeatedly query a getter that may be stateful or throw. Only the
  -- lightweight bridge bootstrap is eligible here, never full 3D simulation.
  c.gen3VoxelBootstrap=not host and game3() and
      (((not force2d) and allow3d)
       or safeOptional3dSetting(S,"cloudsOn")
       or safeOptional3dSetting(S,"use3dCelestial")
       or safeOptional3dSetting(S,"weatherFxWaterEnabled")
       or safeOptional3dSetting(S,"wants3dLightningWith2dWeather")) and true or false
  return c
end
Runtime._refreshPresentationNeeds=refreshPresentationNeeds

-- Fronts owns several persistent/transient descriptor modules that are purposely
-- absent from the 2D/plain-3D scheduler.  When the player leaves Fronts, clear
-- ONLY the already-used Front presentation/sampling state once.  Do not run
-- this on a lower-tier cold boot: 2D/plain 3D must not load high-end modules
-- merely to reset them.  Regional/front forecast authority is left intact so a
-- later Fronts re-entry can rebuild naturally from its canonical owner.
local lastWeatherStyle=nil
local function releaseFrontTransientState()
  local names={"DistantWeather","MesoscaleField","CloudArchitecture"}
  for i=1,#names do
    local name=names[i]
    local m=reqCache[name]
    -- A completed Fronts frame necessarily resolved these through Runtime, but
    -- keep this conditional defensive: never V.require a missing Front module
    -- while a lower tier is active.
    if name=="CloudArchitecture" and m and m.suspendAmbient then m.suspendAmbient()
    elseif m and type(m.reset)=="function" then pcall(m.reset) end
  end
end
local registryRevision,registryStyle
-- A different slot may have identical preferences and reused numeric IDs.
-- Do not carry partial scheduler time, compiled source pairs or flags across it.
function Runtime.onWorldChanged()
  Opening.arm()
  registryRevision,registryStyle,lastWeatherStyle=nil,nil,nil
  Runtime._coveredRevision676=nil
  Runtime._coveredDone676,Runtime._coveredFrame676=nil,nil
  for _,name in ipairs({"WorldClimate","Microclimate","MesoscaleField"}) do
    local m=reqCache[name] or (V.peek and V.peek(name))
    if m and m.reset then m.reset() end
  end
  for _,bucket in pairs(graph.stages) do
    for _,pass in ipairs(bucket) do
      if pass.simulationClock then pass.simPending,pass.accumulator=0,0 end
    end
  end
  -- Release frame-only membership without loading the renderer or
  -- invalidating graphics when moving between slots on the same device.
  local bridge693=V.peek and V.peek('DramalessAtmos')
  local cin693=bridge693 and bridge693._cin
  if cin693 and cin693._dropRegions693 then cin693._dropRegions693() end
  local G=V.peek and V.peek('CloudVolumeGenerator414')
  if G and G.releaseAll then
    G.releaseAll()
    -- Reopen preparation only for a world restore. Keep the render serial
    -- monotonic so previous-frame lighting and placement caches stay invalid.
    G._coveredStart685=G.frame or 0
  end
  local light=V.peek and V.peek('WeatherLightingState')
  if light and light.release666 then light.release666() end
end
local function syncFrontWorld(c,S,revision)
  local registry=S and S.experimentalRegistry
  if not (registry and registry.syncSimulation) then return end
  if c.weatherStyle~=registryStyle or registryRevision~=revision then
    -- Simulation must see the requested world trials BEFORE the Director
    -- and S559 initialize, including frames with no voxel draw.
    if c.front3d then
      registry.syncSimulation(S,V.require)
      local a=req("CloudArchitecture")
      if modules.State and modules.State._deferredAirMass then
        a.restoreAmbient569();modules.State._deferredAirMass=nil
      else a.resumeAmbient() end
    elseif registryStyle=="front3d" or not registryStyle then
      if V.peek and registry.syncLoaded then registry.syncLoaded(S,V.peek) end
    end
    registryStyle,registryRevision=c.weatherStyle,revision
  end
end
Runtime._syncFrontWorld=syncFrontWorld
local function applyTierTransition(c)
  local style=c and c.weatherStyle or nil
  if lastWeatherStyle=="front3d" and style~="front3d" then
    releaseFrontTransientState()
  end
  lastWeatherStyle=style
end
Runtime._applyTierTransition=applyTierTransition
local function refreshPosition(c)
  local x,z=0,0
  if HostAdapter and HostAdapter.worldPosition then x,z=HostAdapter.worldPosition() end
  x,z=tonumber(x) or 0,tonumber(z) or 0
  -- Convert the host's current-map local frame into one canonical connected-
  -- world frame. This is what allows a storm footprint to straddle two maps.
  local S=req("WeatherWorldSpace")
  if S and S.toWorld then x,z=S.toWorld(x,z,c.scene and c.scene.mapId) end
  c.worldX,c.worldZ=x,z
end
local function refreshSurface(c)
  local S=req("EnvironmentSurface")
  if S and S.sampleInto then S.sampleInto(c.worldX,c.worldZ,c.surface)
  elseif S and S.sample then
    local q=S.sample(c.worldX,c.worldZ); if q then for k in pairs(c.surface) do c.surface[k]=nil end; for k,v in pairs(q) do c.surface[k]=v end end
  end
  return c.surface
end

-- Several passes ask for the same WorldClimate cell. Cache the exact returned
-- cell reference for this frame; invalidate only when WorldClimate itself runs.
local function refreshCamera(c)
  if HostAdapter and HostAdapter.cameraInto then return HostAdapter.cameraInto(c.camera) end
  if HostAdapter and HostAdapter.camera then
    local q=HostAdapter.camera();if q then c.camera.eye,c.camera.focus,c.camera.far,c.camera.vp=q.eye,q.focus,q.far,q.vp;return c.camera end
  end
  return nil
end

local function regionalClimate672(c)
  local P=c.front3d and req("AmbientPopulation559")
  return P and P._S665RegionalForecastTrial and P._S657WorldSeedTrial or false
end
local function worldClimateAt(c)
  if c._worldClimateFrame==c.frame and c._worldClimateX==c.worldX and c._worldClimateZ==c.worldZ then return c.worldClimate end
  local WC=req("WorldClimate"); local q=nil
  if WC and (not WC.ready or WC.ready()) then
    if regionalClimate672(c) and WC.observer672 then
      c._climate672=c._climate672 or {}
      q=WC.observer672(c.worldX,c.worldZ,c._climate672)
    elseif WC.peek then q=WC.peek() elseif WC.sampleAt then q=WC.sampleAt(c.worldX,c.worldZ) end
  end
  c.worldClimate=q;c._worldClimateFrame=c.frame;c._worldClimateX=c.worldX;c._worldClimateZ=c.worldZ
  if c.snapshot then FrameSnapshot.publishClimate(q) end
  return q
end

-- Wait until the host has actually shown the world, then offer at most
-- one request per slot to the existing bounded asynchronous worker.
local function prepareCovered676(c,P)
  if not Opening.takeWarmSlot() then return end
  local current=V.peek and V.peek("CloudVolumeGenerator414")
  if current and (current.frame or 0)>(current._coveredStart685 or 0) then Runtime._coveredDone676=true;return end
  local bridge=V.peek and V.peek("DramalessAtmos")
  local cin=bridge and bridge._cin
  if not (cin and cin._syncSources676 and bridge._hostLib) then return end
  local S=modules.Settings or req("Settings")
  if not (S and S.get and S.get("expS669")=="on" and S.get("clouds")=="on") then return end
  local revision=S.optionRevision and S.optionRevision()
  if not revision or revision~=Runtime._coveredRevision676 or not cin._s414VolumeGenerator then
    cin._syncSources676()
    if not cin._S415AmbientGeneratedVdbTrial then return end
    cin._syncGenerator676()
    Runtime._coveredRevision676=revision
  end
  if not cin._S415AmbientGeneratedVdbTrial then return end
  cin._s414VolumeGenerator.prepareCovered676(P,c.worldX,c.worldZ)
end

function Runtime.configure(m)
  if Runtime.configured then return true end
  modules=m or {}

  register("budget","performance_governor",1,function(c)
    Governor.update(c.dt)
    local P=req("ParticleBatcher"); if P and P.beginFrame then P.beginFrame() end
    local O=req("RendererOwnership"); if O and O.beginFrame then O.beginFrame() end
    -- WeatherLOD has no live production consumer; it refreshes lazily if an SDK
    -- or future renderer actually requests LOD state.
  end,"frame_budget",false,nil,16)
  register("budget","quality_auto",2,function(c)
    -- Whole-tier AUTO is runtime authority, not a legacy 2D drawing concern.
    -- Explicit 3D / 3D+Fronts can legitimately keep the flat weather ladder at
    -- level 0, so ticking Quality from Draw.update left capable voxel systems
    -- pinned at the desktop default HIGH forever. Run after the measured frame
    -- governor on every weather tick, independent of presentation ownership.
    local Q=req("Quality"); if Q and Q.update then Q.update(c.dt) end
  end,"quality_auto",false,nil,16)
  register("budget","predictive_budget",5,function(c)
    -- PredictiveBudget is consumed only by AUTO. Fixed player quality tiers are
    -- literal and intentionally ignore it, so do no forecast math in MANUAL.
    if not Governor.auto() then return end
    local P=req("PredictiveBudget"); local M=req("Microclimate"); local VW=req("VolumetricWeather")
    if P and P.update then P.update(c.dt,M and M.peek and M.peek() or nil,VW and VW.peek and VW.peek() or (VW and VW.sample and VW.sample() or nil)) end
  end,"predictive_budget",false,interval(.20),8,function(c) return c.atmos3d end)

  register("world","host_adapter",5,function(c)
    local H=HostAdapter; if H and H.refresh and (c.frame==1 or c.frame%60==0) then H.refresh() end
  end,"host_capabilities",false,nil,16)
  -- Seasons consume TOD.gameDaySerial(), so the clock must be current before
  -- season/weather weighting is evaluated on this frame (especially after load).
  register("world","time",10,function(c) if modules.TOD and modules.TOD.update then modules.TOD.update(c.simDt or c.dt) end; FrameSnapshot.publishTime(modules.TOD) end,"time_clock",false,nil,16)
  register("world","seasons",20,function(c) if modules.Seasons and modules.Seasons.update then modules.Seasons.update(c.simDt or c.dt,c.scene and c.scene.mapId) end; FrameSnapshot.publishSeason(modules.Seasons) end,"season_clock",false,nil,16)
  register("world","building_light",30,function(c) local BL=req("BuildingLight"); if BL and BL.update then BL.update(c.simDt or c.dt) end end,"building_light",false,interval(.05),8)

  register("climate","weather_state",10,function(c)
    if modules.State and modules.State.update then modules.State.update(c.simDt or c.dt,c.level,c.scene and c.scene.mapId,c.scene and c.scene.indoors,c.worldX,c.worldZ) end
    local T=req("Types");FrameSnapshot.publishWeather(modules.State,T and T.channels or nil)
  end,"weather_state",true,nil,16)
  register("climate","weather_sim",20,function(c)
    local W=req("WeatherSimulation")
    if W and W.update then
      -- S202 PRIVATE: pass an OBSERVER climate sample down from the same
      -- world-owned front field as the Director. This is an optional third
      -- argument, so OFF/2D/plain 3D keep their original simulation path.
      -- Critically, this must never turn forecast precipitation into local
      -- rain; StormCells alone owns the observer precipitation footprint.
      local sourceClimate=nil
      if c.front3d then
        local A=req("WorldAtmosphere")
        if A and A.enabled and A.enabled() then
          local D=req("WeatherDirector")
          local q=D and D.peek and D.peek() or nil
          if q and q.active and q.region and A.climateFor then
            sourceClimate=A.climateFor(q.region)
          end
        end
      end
      W.update(c.simDt or c.dt,modules.State,sourceClimate)
    end
  end,"weather_sim",false,routedInterval(.10,"simulation"),8)
  register("climate","world_climate",25,function(c)
    local WC=req("WorldClimate"); local W=req("WeatherSimulation")
    if WC and WC.update then WC.update(c.simDt or c.dt,W and W.peek and W.peek() or (W and W.sample and W.sample() or nil),c.worldX,c.worldZ,regionalClimate672(c)); c._worldClimateFrame=-1 end
  end,"world_climate",false,routedInterval(.75,"simulation"),8)
  register("climate","mesoscale_field",27,function(c)
    local MF=req("MesoscaleField"); local W=req("WeatherSimulation")
    if MF and MF.update then MF.update(c.simDt or c.dt,W and W.peek and W.peek() or nil,worldClimateAt(c),c.worldX,c.worldZ,
      regionalClimate672(c) and modules.State and modules.State.pinnedBy=="front_physical") end
  end,"mesoscale_weather",false,routedInterval(.28,"simulation"),8,function(c) return c.front3d end)
  register("climate","microclimate",30,function(c)
    local M=req("Microclimate"); local MF=c.front3d and req("MesoscaleField") or nil; local W=req("WeatherSimulation")
    local base=MF and MF.peek and MF.peek() or (worldClimateAt(c) or (W and W.peek and W.peek() or nil))
    if M and M.update then M.update(c.simDt or c.dt,base,c.worldX,c.worldZ,c.scene,regionalClimate672(c)) end
    FrameSnapshot.publishMicroclimate(M and M.peek and M.peek() or nil)
  end,"microclimate",false,routedInterval(.16,"simulation"),8)
  register("climate","weather_lifecycle",34,function(c)
    local L=req("WeatherLifecycle"); if L and L.update then L.update(c.simDt or c.dt) end
  end,"weather_lifecycle",false,routedInterval(.08,"simulation"),8)
  register("climate","cloud_architecture",36,function(c)
    local A=req("CloudArchitecture"); if A and A.update then A.update(c.simDt or c.dt) end
  end,"cloud_architecture",false,routedInterval(.12,"clouds"),8,function(c) return c.front3d end)
  register("climate","cloud_field",40,function(c)
    local C=req("CloudField"); local M=req("Microclimate")
    if C and C.update then C.update(c.simDt or c.dt,M and M.peek and M.peek() or nil,c.worldX,c.worldZ) end
  end,"cloud_field",false,routedInterval(.20,"clouds"),8,function(c) return c.atmos3d end)
  register("climate","volumetric_weather",50,function(c)
    local VW=req("VolumetricWeather"); local M=req("Microclimate"); local CF=req("CloudField")
    if VW and VW.update then VW.update(c.simDt or c.dt,c.worldX,c.worldZ,M and M.peek and M.peek() or nil,CF and CF.peek and CF.peek() or nil,worldClimateAt(c)) end
  end,"volumetric_weather",false,routedInterval(.18,"clouds"),8,function(c) return c.atmos3d end)
  -- DistantWeather is a tiny bounded descriptor pass (<=6 cells / 4 visible
  -- fronts), not a heavy cloud simulation. It must refresh every frame so a
  -- moving front does not advance in ~180 ms stair-steps while the renderer is
  -- running at full frame rate. Expensive cloud/particle work remains routed.
  register("climate","distant_weather",55,function(c)
    local D=req("DistantWeather");if D and D.update then D.update(c.simDt or c.dt,c.worldX,c.worldZ) end
  end,"distant_weather",false,nil,8,function(c) return c.front3d end)

  register("celestial","celestial2",10,function(c) local C=req("CelestialRenderer2"); if C and C.update then C.update(c.simDt or c.dt,modules.State) end; FrameSnapshot.publishCelestial(C and C.state and C.state() or nil,C and C.serial and C.serial() or 0) end,"celestial",false,nil,16)

  register("environment","wind",10,function(c) local W=req("WindEngine"); if W and W.update then W.update(c.simDt or c.dt,modules.State) end; FrameSnapshot.publishWind(W and W.peek and W.peek() or nil) end,"wind",false,nil,16)
  -- Cloud population is a continuous simulation owner, not a render-quality pass.
  -- A reduced cloud generation cadence must never slow its physical clock.
  register("environment","ambient_population559",12,function(c)
    local P=req("AmbientPopulation559");local A=req("CloudArchitecture");local W=req("WindEngine")
    if P and A and A.peek then
      -- This scheduled pass normally follows architecture, but the first
      -- physical frame can precede its low-frequency update. Publish the
      -- initial air mass before creating the pre-existing world population.
      local arch=A.peek()
      if (type(arch.ambientCoverage)~="number" or not arch.ambientFamily or not arch.frontCloudArchitecture) and A.update then
        A.update(0);arch=A.peek()
      end
      local cells=req("StormCells")
      P.update(c.simDt or c.dt,c.worldX,c.worldZ,arch,W and W.peek and W.peek(),A,cells and (cells.cloudMorphologyAt or cells.cloudInfluenceAt))
      if Opening.active() and not Runtime._coveredDone676 and c.clouds3d and c.scene and c.scene.outdoor
          and not c.animationPaused and Runtime._coveredFrame676~=c.frame then
        -- A movie-speed update can execute multiple physical substeps.
        Runtime._coveredFrame676=c.frame
        local ok,err=pcall(prepareCovered676,c,P)
        if not ok then
          Runtime._coveredDone676=true
          print("[Weather FX] Startup preparation unavailable. Using normal cloud generation.",tostring(err))
        end
      end
    end
  end,"ambient_cloud_population",false,nil,16,function(c) return c.front3d end)
  register("environment","wind_flow",15,function(c)
    local F=req("WindFlow"); if F and F.update then F.update(c.simDt or c.dt,c.worldX,c.worldZ,c.scene,modules.State) end
  end,"wind_flow",false,routedInterval(.12,"simulation"),8)
  register("environment","connected_water",17,function(c)
    local CW=req("ConnectedWater"); if CW and CW.update then CW.update(c.simDt or c.dt,modules.State,modules.Seasons,c.snapshot) end
    FrameSnapshot.publishWater(CW and CW.playerBody or nil,CW and CW.topologyRevision and CW.topologyRevision() or 0)
  end,"connected_water",false,nil,16,function(c) return c.water3d end)
  register("environment","atmosphere",20,function(c)
    local A=req("AtmosphereModel"); local M=req("Microclimate"); local C=req("CelestialRenderer2"); local CF=req("CloudField")
    if A and A.update then A.update(c.simDt or c.dt,c.snapshot and c.snapshot.microclimate or (M and M.peek and M.peek() or nil),c.snapshot and c.snapshot.celestial or (C and C.state and C.state() or nil),CF and CF.peek and CF.peek() or nil) end
  end,"atmosphere",false,routedInterval(.08,"clouds"),8,function(c) return c.atmos3d end)
  -- Rainbow physics is presentation-agnostic. 2D and 3D renderers consume the
  -- same wet-memory / solar-geometry state, so never gate its simulation on
  -- weather3d; Rainbow.update already enforces outdoor and weather eligibility.
  register("environment","rainbow",22,function(c)
    local R=req("Rainbow"); if R and R.update then R.update(c.simDt or c.dt,modules.State,c.scene) end
  end,"rainbow",false,routedInterval(.10,"environment"),8)
  register("environment","surface",30,function(c)
    local S=req("EnvironmentSurface"); local M=req("Microclimate")
    if S and S.update then S.update(c.simDt or c.dt,c.worldX,c.worldZ,c.snapshot and c.snapshot.microclimate or (M and M.peek and M.peek() or nil)); refreshSurface(c); FrameSnapshot.publishSurface(c.surface,true) end
  end,"surface_state",false,routedInterval(.25,"surface"),8)
  register("environment","weather_world_interaction",32,function(c)
    local I=req("WeatherWorldInteraction")
    if I and I.update then I.update(c.simDt or c.dt,modules.State,c.surface,c.scene,c.worldX,c.worldZ) end
  end,"weather_world_interaction",false,nil,16,function(c) return c.weather3d end)
  register("environment","hydrology",34,function(c)
    local Hy=req("Hydrology"); local M=req("Microclimate")
    if Hy and Hy.update then Hy.update(c.simDt or c.dt,c.worldX,c.worldZ,c.snapshot and c.snapshot.microclimate or (M and M.peek and M.peek() or nil)) end
  end,"hydrology",false,routedInterval(.28,"surface"),8,function(c) return c.weather3d end)
  register("environment","accumulation_geometry",36,function(c)
    local AG=req("AccumulationGeometry"); local Hy=req("Hydrology")
    local h=Hy and Hy.peekAt and Hy.peekAt(c.worldX,c.worldZ) or (Hy and Hy.sampleAt and Hy.sampleAt(c.worldX,c.worldZ) or nil)
    if AG and AG.update then AG.update(c.simDt or c.dt,c.surface,h) end
  end,"accumulation_geometry",false,routedInterval(.20,"surface"),8,function(c) return c.weather3d end)
  register("environment","dynamic_lighting",38,function(c)
    local DL=req("DynamicLighting"); local M=req("Microclimate"); local CR=req("CelestialRenderer2"); local CF=req("CloudField")
    if DL and DL.update then
      DL.update(c.simDt or c.dt,c.snapshot and c.snapshot.microclimate or (M and M.peek and M.peek() or nil),c.surface,c.snapshot and c.snapshot.celestial or (CR and CR.state and CR.state() or nil),CF and CF.peek and CF.peek() or nil)
      -- Feed the real shared lightning envelope into world lighting/probes. The
      -- old DynamicLighting lightning channel existed but had no producer, so a
      -- bolt could flash the screen/clouds without illuminating nearby voxel
      -- faces. This is cheap: one scalar per frame, no extra lights or particles.
      if DL.observeLightning and modules.Lightning and modules.Lightning.flash then
        local mode=modules.Settings and modules.Settings.get and modules.Settings.get("lightning") or "full"
        local scale=modules.Settings and modules.Settings.lightningFlashScale and modules.Settings.lightningFlashScale() or 1
        DL.observeLightning((tonumber(modules.Lightning.flash(mode)) or 0)*scale)
      end
      if DL.decay then DL.decay(c.animDt or c.dt) end
    end
  end,"dynamic_lighting",false,routedInterval(.08,"lighting"),8,function(c) return c.any3d end)
  register("environment","unified_lighting",39,function(c)
    local U=req("UnifiedLighting"); local D=req("DynamicLighting"); local A=req("AtmosphereModel"); local VW=req("VolumetricWeather")
    if U and U.update then U.update(c.simDt or c.dt,D and D.peek and D.peek() or (D and D.sample and D.sample() or nil),A and A.peek and A.peek() or (A and A.grade and A.grade() or nil),VW and VW.peek and VW.peek() or nil,c.surface) end
  end,"unified_lighting",false,routedInterval(.08,"lighting"),8,function(c) return c.any3d end)
  register("environment","severe_weather",42,function(c)
    local SW=req("SevereWeather"); local M=req("Microclimate"); local CF=req("CloudField"); local WF=req("WindFlow")
    if SW and SW.update then SW.update(c.simDt or c.dt,M and M.peek and M.peek() or nil,worldClimateAt(c),CF and CF.peek and CF.peek() or nil,WF and WF.sampleAt and WF.sampleAt(c.worldX,c.worldZ) or nil) end
  end,"severe_weather",false,routedInterval(.20,"environment"),8,function(c) return c.weather3d end)
  register("environment","ecosystem",44,function(c)
    local Eco=req("EcosystemEngine"); local M=req("Microclimate")
    if Eco and Eco.update then Eco.update(c.simDt or c.dt,c.snapshot and c.snapshot.microclimate or (M and M.peek and M.peek() or nil),nil,c.surface) end
  end,"ecosystem",false,routedInterval(.25,"simulation"),8,function(c) local Eco=req("EcosystemEngine");return Eco and Eco.active and Eco.active() or false end)
  register("environment","environment_events",46,function(c)
    local E=req("EnvironmentalEvents"); local M=req("Microclimate")
    if E and E.update then E.update(c.simDt or c.dt,M and M.peek and M.peek() or nil,c.surface,c.scene) end
  end,"environment_events",false,routedInterval(.20,"environment"),8)

  register("environment","living_world",47,function(c)
    local L=req("LivingWorld"); local M=req("Microclimate")
    if L and L.update then L.update(c.simDt or c.dt,M and M.peek and M.peek() or nil,c.surface,c.scene) end
  end,"living_world",false,routedInterval(.10,"environment"),8)
  register("environment","post_storm_atmosphere",47.5,function(c)
    local P=req("PostStormAtmosphere"); if P and P.update then P.update(c.simDt or c.dt,c.surface) end
  end,"post_storm",false,routedInterval(.12,"environment"),8)
  -- V65 shared atmosphere/light composition. Existing weather/celestial/cloud/
  -- surface owners remain authoritative; this cheap analytical pass publishes
  -- one coherent lighting state for every renderer instead of allowing each
  -- consumer to invent its own weather colour/exposure rules.
  register("environment","weather_lighting_state",49,function(c)
    local L=req("WeatherLightingState")
    if L and L.update then
      local M=req("Microclimate"); local A=req("AtmosphereModel"); local CE=req("CelestialRenderer2")
      local CF=req("CloudField"); local VW=req("VolumetricWeather"); local U=req("UnifiedLighting"); local P=req("PostStormAtmosphere")
      L.update(c.simDt or c.dt,c.worldX,c.worldZ,
        c.snapshot and c.snapshot.microclimate or (M and M.peek and M.peek() or nil),
        A and A.peek and A.peek() or nil,
        c.snapshot and c.snapshot.celestial or (CE and CE.state and CE.state() or nil),
        CF and CF.peek and CF.peek() or nil,c.surface,
        VW and VW.peek and VW.peek() or nil,
        U and U.peek and U.peek() or (U and U.sample and U.sample() or nil),
        P and P.peek and P.peek() or nil)
    end
  end,"weather_lighting_state",false,routedInterval(.10,"lighting"),8)
  register("environment","world_event_director",48,function(c)
    local D=req("WorldEventDirector"); local M=req("Microclimate")
    if D and D.update then D.update(c.simDt or c.dt,M and M.peek and M.peek() or nil,c.surface,c.scene) end
  end,"world_event_director",false,nil,8)

  register("presentation","volumetric_renderer",3,function(c)
    local R=req("VolumetricRenderer"); local VW=req("VolumetricWeather"); local A=req("AtmosphereModel")
    if R and R.update then R.update(c.dt,VW and VW.peek and VW.peek() or nil,A and A.peek and A.peek() or nil) end
  end,"volumetric_renderer",false,routedInterval(.08,"clouds"),8,function(c) return c.atmos3d end)
  register("presentation","surface_visual_state",4,function(c)
    -- c.surface was sampled at frame start and refreshed immediately if the
    -- EnvironmentSurface pass ran; a third identical sample here was redundant.
    local SV=req("SurfaceVisualState"); local AG=req("AccumulationGeometry"); local Hy=req("Hydrology")
    if SV and SV.update then SV.update(c.surface,AG and AG.peek and AG.peek() or nil,Hy and Hy.peekAt and Hy.peekAt(c.worldX,c.worldZ) or nil) end
  end,"surface_visual_state",false,routedInterval(.12,"surface"),8,function(c) return c.weather3d end)
  register("presentation","draw_update",10,function(c) if modules.Draw and modules.Draw.update then modules.Draw.update(c.animDt,c.level) end end,"draw_update",false,nil,16)
  register("presentation","voxel_weather",20,function(c)
    if modules.VoxelAtmos then if modules.VoxelAtmos.syncFromWeatherFx then modules.VoxelAtmos.syncFromWeatherFx(modules.State,modules.Settings) end; if modules.VoxelAtmos.update then modules.VoxelAtmos.update(c.animDt) end end
  end,"voxel_weather",false,nil,16,function(c)
    return c.any3d or c.gen3VoxelBootstrap
  end)

  register("effects","follower",10,function(c) if modules.Follower and modules.Follower.update then modules.Follower.update(c.dt) end end,"follower",false,nil,16)
  register("effects","tornado",20,function(c) if not c.benchmarkActive and modules.Tornado and modules.Tornado.update then modules.Tornado.update(c.animDt) end end,"tornado",false,nil,16)

  register("audio","acoustic_model",5,function(c)
    local A=req("AcousticModel"); local M=req("Microclimate")
    if A and A.update then A.update(c.simDt or c.dt,c.snapshot and c.snapshot.microclimate or (M and M.peek and M.peek() or nil),c.surface,c.scene) end
  end,"environment_audio",false,routedInterval(.10,"audio"),16)
  register("audio","audio",10,function(c) if modules.Audio and modules.Audio.update then modules.Audio.update(c.dt) end end,"weather_audio",false,nil,16)

  register("telemetry","weather_history",4,function(c)
    local H=req("WeatherHistory"); if H and H.update then H.update(c.simDt or c.dt) end
    -- Warning state can only change when history refreshes. Push it once here
    -- instead of making WeatherAlerts poll WeatherHistory every rendered frame.
    local A=req("WeatherAlerts"); if A and A.syncHistory then A.syncHistory() end
  end,"weather_history",false,routedInterval(.50,"simulation"),8)
  register("telemetry","weather_alerts",5,function(c)
    local A=req("WeatherAlerts"); if A and A.update then A.update(c.simDt or c.dt) end
  end,"weather_alerts",false,nil,16,function(c) local A=req("WeatherAlerts");return A and A.active and A.active() or false end)
  register("telemetry","weather_replay",6,function(c)
    local R=req("WeatherReplay"); if R and R.update then R.update(c.dt) end
  end,"weather_replay",false,nil,16,function(c) local R=req("WeatherReplay");return R and R.active and R.active() or false end)
  register("telemetry","system_profiler",10,function(c) if not Governor.auto() then return end; local P=req("SystemProfiler"); if P and P.update then P.update(c.dt,graph) end end,"system_profiler",false,interval(.50),1)
  register("telemetry","workload_router",20,function(c)
    -- Targeted routing is another AUTO-only controller. Manual QUALITY has no
    -- routed trims, so avoid profiler-family bookkeeping entirely in that mode.
    if not Governor.auto() then return end
    local R=req("WorkloadRouter"); if R and R.update then R.update(c.dt) end
  end,"targeted_auto_budget",false,interval(.50),1)

  Runtime.configured=true
  return true
end

function Runtime.update(dt,level,scene,opts)
  Runtime.frame=Runtime.frame+1; opts=opts or EMPTY_OPTS
  -- Research 426/432 release telemetry: mark the first real runtime frame so
  -- resource constructors can distinguish boot/menu prewarm from gameplay-time
  -- creation without allocating per-frame diagnostic tables.
  if ResourceWarmup and ResourceWarmup.frame then ResourceWarmup.frame(Runtime.frame,true) end
  local c=frameCtx
  local realDt=math.max(0,tonumber(dt) or 0)
  c.animationPaused=opts.animationPaused and true or false
  -- PAUSE MENU WEATHER = FROZEN is a true Weather FX presentation hold.
  -- Keep the real delta for diagnostics, but feed zero through every Weather FX
  -- update stage so live climate/channel changes cannot silently add/remove
  -- particles while their positions are supposedly frozen.  The host game and
  -- its clock/input continue normally; only this mod's weather evolution is
  -- held until the pause stack closes.
  c.realDt=realDt
  c.dt=c.animationPaused and 0 or realDt
  c.animDt=c.dt
  c.level=level; c.scene=scene or c.scene; c.benchmarkActive=opts.benchmarkActive; c.frame=Runtime.frame; c.afterClimate=opts.afterClimate; c._worldClimateFrame=-1
  refreshPresentationNeeds(c)
  applyTierTransition(c)
  refreshPosition(c)
  refreshSurface(c)
  local Settings=modules.Settings or req("Settings")
  -- V104 cinematic movie mode is time-compression, not a second weather authority.
  -- World/climate/environment owners receive simDt while presentation particles,
  -- camera motion, audio envelopes and profiling keep real/animation time. This
  -- lets fronts/clouds/daylight visibly evolve faster without turning falling
  -- rain/snow into fast-forward streaks or changing player controls.
  local movieScale=1
  if Settings and Settings.cinematicMovieSpeed then
    local ok,v=pcall(Settings.cinematicMovieSpeed); if ok then movieScale=math.max(1,math.min(8,tonumber(v) or 1)) end
  end
  c.movieScale=movieScale
  c.simDt=(c.front3d and math.min(c.dt,.20) or c.dt)*movieScale
  local settingsRevision=Settings and Settings.optionRevision and Settings.optionRevision() or 0
  Opening.update(c,settingsRevision)
  syncFrontWorld(c,Settings,settingsRevision)
  c.snapshot=FrameSnapshot.begin(c.frame,c.dt,c.realDt,c.scene,c.worldX,c.worldZ,c.surface,settingsRevision,refreshCamera(c))
  FrameSnapshot.publishSurface(c.surface,false)
  for i=1,#graph.order do
    local stage=graph.order[i]; local ok,err=graph:executeStage(stage,c)
    if not ok then return false,err,stage end
    -- Fixed tiers never consume profiler output, so after the governor pass
    -- disable timer sampling for every remaining pass (and the next frame).
    if stage=="budget" and graph.setProfilingEnabled then graph:setProfilingEnabled(Governor.auto()) end
    if stage=="climate" and type(c.afterClimate)=="function" then local cbOk,cbErr=pcall(c.afterClimate,c); if not cbOk then return false,cbErr,"afterClimate" end end
  end
  return true
end

function Runtime.stats()
  local s=graph:stats(); s.frame=Runtime.frame
  if HostAdapter and HostAdapter.capabilities then s.host=HostAdapter.capabilities() end
  local S=req("EnvironmentSurface"); if S and S.stats then s.surface=S.stats() end
  local W=req("WeatherSimulation"); if W and W.sample then s.weather=W.sample() end
  local M=req("Microclimate"); if M and M.sample then s.microclimate=M.sample() end
  local C=req("CloudField"); if C and C.stats then s.cloudField=C.stats() end
  local P=req("ParticleBatcher"); if P and P.stats then s.particles=P.stats() end
  local E=req("EnvironmentalEvents"); if E and E.stats then s.events=E.stats() end
  local WC=req("WorldClimate"); if WC and WC.stats then s.worldClimate=WC.stats() end
  local VW=req("VolumetricWeather"); if VW and VW.stats then s.volumetric=VW.stats() end
  -- V91: engine-health telemetry is observational. It must not instantiate a
  -- Front-only descriptor while the current runtime tier is 2D/plain-3D.
  if frameCtx.front3d then
    local DW=req("DistantWeather"); if DW and DW.stats then s.distantWeather=DW.stats() end
  end
  local WF=req("WindFlow"); if WF and WF.stats then s.windFlow=WF.stats() end
  local Hy=req("Hydrology"); if Hy and Hy.stats then s.hydrology=Hy.stats() end
  local DL=req("DynamicLighting"); if DL and DL.sample then s.lighting=DL.sample() end
  local SW=req("SevereWeather"); if SW and SW.sample then s.severe=SW.sample() end
  local Eco=req("EcosystemEngine"); if Eco and Eco.sample then s.ecosystem=Eco.sample() end
  local LW=req("LivingWorld"); if LW and LW.sample then s.livingWorld=LW.sample() end
  local ST=req("SurfaceTrails"); if ST and ST.stats then s.surfaceTrails=ST.stats() end
  local PB=req("PredictiveBudget"); if PB and PB.sample then s.predictive=PB.sample() end
  local WR=req("WorkloadRouter"); if WR and WR.sample then s.workloadRouter=WR.sample() end
  local Prof=req("SystemProfiler"); if Prof and Prof.sample then s.profiler=Prof.sample() end
  local WS=req("WorldStreamer"); if WS and WS.sample then s.streamer=WS.sample() end
  local GW=req("GPUWeatherEngine"); if GW and GW.sample then s.gpuWeather=GW.sample() end
  local VR=req("VolumetricRenderer"); if VR and VR.sample then s.volumeRenderer=VR.sample() end
  local UL=req("UnifiedLighting"); if UL and UL.sample then s.unifiedLighting=UL.sample() end
  local WLS=req("WeatherLightingState"); if WLS and WLS.sample then s.weatherLighting=WLS.sample() end
  local LP=req("LightProbeGrid"); if LP and LP.stats then s.lightProbeGrid=LP.stats() end
  local SV=req("SurfaceVisuals"); if SV and SV.sample then s.surfaceVisuals=SV.sample() end
  if ResourceWarmup and ResourceWarmup.snapshot then s.resourceWarmup=ResourceWarmup.snapshot() end
  s.performance=Governor.sample()
  return s
end

function Runtime.graph() return graph end
function Runtime.snapshot() return FrameSnapshot.get() end
return Runtime
