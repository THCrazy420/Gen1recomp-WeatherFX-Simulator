local V = ...

-- Flat-world far-field weather observer.
--
-- With no mountains blocking the horizon, finite StormCells are valuable long
-- before they reach the player. This module converts the already-simulated
-- cells into a tiny bounded set of far-field descriptors for the 3D renderer.
-- It does not create weather, particles, or another spatial grid.
local D={}
local pool={}            -- active sorted descriptor references
local poolByKey={}       -- stable descriptor object per physical front source
local poolSerial=0
local count=0
local MAX=6
local _StormCells=nil
local _Types=nil
local _FrontVisuals=nil
local _WeatherSimulation=nil
local _CelestialEngine=nil
local thunderQueue={}
local lastStrikeByCell=setmetatable({},{__mode="k"})
local remoteSerial=0
local motionTime=0
local observerX,observerZ=nil,nil
local RAIN_HEARING_RANGE=2400
local rainAudioState={present=false,gain=0,weather=nil,cellId=nil,edge=1e9,distance=1e9,inside=false,hearingRange=RAIN_HEARING_RANGE}
local projectionScratch={}
local localInfluenceScratch={}
local passage551,passage552,dragonSample,thunderSample=nil,nil,{},{}

local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end return v end
local function smooth(t) t=clamp(t,0,1); return t*t*(3-2*t) end
local function modules()
  if not _StormCells then local ok,m=pcall(V.require,"StormCells");if ok and m then _StormCells=m end end
  if not _Types then local ok,m=pcall(V.require,"Types");if ok and m then _Types=m end end
  return _StormCells,_Types
end
local function shaftStageFor(stage,u)
  -- Continuous precipitation maturity. The old stage constants jumped at
  -- formation -> growth and mature -> weakening boundaries, which could make a
  -- front's rain curtain and its audio envelope visibly/audibly step. Keep the
  -- named stage only for diagnostics; the actual strength is a C1-like smooth
  -- function of normalized life.
  u=clamp(u,0,1)
  if u<.12 then return .06*smooth(u/.12) end
  if u<.30 then return .06+.94*smooth((u-.12)/.18) end
  if u<.72 then return 1 end
  if u<.90 then return 1-.28*smooth((u-.72)/.18) end
  return .72*(1-smooth((u-.90)/.10))
end
local function rainAcousticGain(edge,localPrecip,lifeAud)
  -- A distant rain shaft may be audible before it reaches the player, but it
  -- must never sound like full overhead rain merely because the broad StormCell
  -- ellipse has touched the observer. Keep the approach bed restrained and let
  -- the exact physical precipitation footprint raise it naturally to full gain.
  local approach=smooth(1-clamp((tonumber(edge) or RAIN_HEARING_RANGE)/RAIN_HEARING_RANGE,0,1))
  local distant=.24*approach
  local localWet=smooth(clamp(((tonumber(localPrecip) or 0)-.01)/.62,0,1))
  return clamp(math.max(distant,localWet)*(tonumber(lifeAud) or 0),0,1)
end

local function kindFor(T,id)
  local d=T and T.get and T.get(id) or nil;local ch=d and d.ch or {}
  local rain=tonumber(ch.rain) or 0;local snow=tonumber(ch.snow) or 0;local hail=tonumber(ch.hail) or 0
  local strike=tonumber(ch.strike) or 0;local fog=tonumber(ch.fog) or 0;local dim=tonumber(ch.dim) or 0
  local gust=tonumber(ch.gust) or 0;local veil=tonumber(ch.veil) or 0
  -- Only hydrometeors form these visible far-field curtains. Sand/ash are
  -- handled by their own local visibility fields; painting them as blue rain
  -- shafts on a flat horizon would be visually wrong. Heavy wind-driven snow
  -- is its own BLIZZARD morphology rather than a recoloured rain shaft.
  local precip=math.max(rain,snow,hail)
  local snowDominant=(snow>rain and snow>=hail)
  local kind=snowDominant and ((gust>.72 or veil>.20 or snow>4.4) and "blizzard" or "snow")
    or ((rain>0 or hail>0) and "rain" or ((fog>0) and "fog" or "none"))
  return kind,clamp(precip,0,1),clamp(strike/22,0,1),clamp(dim,0,1),clamp(fog,0,1),clamp(gust,0,1),clamp(veil,0,1),math.max(0,rain)
end

function D.update(dt,x,z)
  dt=clamp(tonumber(dt) or 0,0,.25)
  motionTime=motionTime+dt
  x,z=tonumber(x) or 0,tonumber(z) or 0
  observerX,observerZ=x,z -- S422 read-only canonical world observer (no new owner)
  local S,T=modules();local cells=S and S.cells and S.cells() or nil
  if not _FrontVisuals then local ok,m=pcall(V.require,"FrontVisuals");if ok and m then _FrontVisuals=m end end
  if not _WeatherSimulation then local ok,m=pcall(V.require,"WeatherSimulation");if ok and m then _WeatherSimulation=m end end
  if not _CelestialEngine then local ok,m=pcall(V.require,"CelestialEngine");if ok and m then _CelestialEngine=m end end
  local visual=_FrontVisuals
  local env=(_WeatherSimulation and _WeatherSimulation.peek) and _WeatherSimulation.peek() or nil
  local cel=nil;if _CelestialEngine and _CelestialEngine.state then local ok,v=pcall(_CelestialEngine.state);if ok then cel=v end end
  count=0;poolSerial=poolSerial+1
  -- Reuse one state record so Audio can sample physical front distance every
  -- frame without allocating. `present` stays true even at zero gain while a
  -- rain-bearing front remains in acoustic range; this prevents the local eased
  -- channel from reasserting a full-volume bed after the player has exited it.
  local ra=rainAudioState
  ra.section,ra.passageLiquid,ra.passageIce=nil,nil,nil
  ra.present,ra.gain,ra.weather,ra.cellId=false,0,nil,nil
  ra.sourceKey,ra.sourceRegion,ra.worldOwned=nil,nil,false
  ra.edge,ra.distance,ra.inside,ra.hearingRange=1e9,1e9,false,RAIN_HEARING_RANGE
  if type(cells)~="table" then return end
  local nearestRainEdge=1e9
  for i=1,#cells do
    local c=cells[i]
    -- A persisted serial describes history. Observe each live cell (including
    -- those beyond the horizon) before accepting subsequent rising edges.
    -- Object identity avoids both stale IDs on load and an unbounded ID map.
    local seen=lastStrikeByCell[c]
    lastStrikeByCell[c]=tonumber(c.strikeSerial) or 0
    local projected=S and S.renderDescriptorInto and S.renderDescriptorInto(c,x,z,projectionScratch) or nil
    if not projected then error("StormCells renderDescriptorInto unavailable",0) end
    local amp,u,lifeRadius,stage=projected.amp,projected.lifeU,projected.lifeRadius,projected.stage
    local localPhysical=(S and S.influenceInto) and S.influenceInto(c,x,z,localInfluenceScratch) or nil
    local localPrecip=clamp(tonumber(localPhysical and localPhysical.precip) or 0,0,1)
    local localCloud=clamp(tonumber(localPhysical and localPhysical.cloud) or 0,0,1)
    local vx,vz=projected.vx,projected.vz
    local rx,rz=projected.rx,projected.rz
    local dist,radius=projected.distance,projected.radius
    local edge,inside=projected.edge,projected.insideDepth
    if amp>.001 and edge<(tonumber(D._S267ExtendedPresentationRange) or 4500) then
      local kind,precip,lightning,dim,fog,gust,veil,rainAmount=kindFor(T,c.weather)
      local range=tonumber(D._S267ExtendedPresentationRange) or 4500
      local rangeFade=1-smooth((edge-(range-900))/900)
      local cloudFade=(1-clamp((edge-170)/3430,0,1)*.34)*rangeFade
      -- Continuous cloud lifecycle. No stage boundary is allowed to jump the
      -- bank opacity: formation ramps from zero, growth completes the deck, and
      -- weakening/dissipation peel it away continuously.
      local build=clamp(tonumber(projected.cloudBuild) or smooth(clamp(u/.28,0,1)),0,1)
      local part=projected.cloudPart or 1-smooth(clamp((u-.72)/.28,0,1))
      local cloud=clamp(build*part*cloudFade,0,1)
      local penetration=(radius>1) and clamp(inside/(radius*.62),0,1) or 0
      local nearFade=1-.48*smooth(penetration)
      local shaftHandoff=(edge>0) and 1 or (1-smooth(clamp(inside/math.max(1,radius*.62),0,1)))
      -- Prefer the ONE FrontVisuals lifecycle timeline when available. This
      -- keeps precursor cloud -> precip arrival -> mature electrical core ->
      -- clearing synchronized instead of each subsystem owning its own clock.
      local frontGrowth,frontArrival,frontMature,frontClearing
      if visual and visual.phases then frontGrowth,frontArrival,frontMature,frontClearing=visual.phases(u) end
      local shaftStage
      if frontGrowth then
        shaftStage=clamp(math.max(frontArrival*.88,frontMature,frontGrowth*.64),0,1)*(1-.18*(frontClearing or 0))
      else shaftStage=shaftStageFor(stage,u) end
      -- V10R328Q: same world-owned condensation/precipitation maturity
      -- applied to visible distant hydrometeor curtains and their sound.
      -- Do not allow the distant presentation to outrun the local physical
      -- StormCell rain/snow/hail footprint at birth. Cloud precursor is not
      -- gated; no new front, grid, sample pass or camera-dependent clock.
      local precipReady=(S and S.precipMaturity and S.precipMaturity(c)) or 1

      -- Physical rain acoustics follow the SAME exact local StormCell footprint
      -- as visible precipitation. A remote rain wall may be heard faintly on the
      -- flat horizon, but full rain volume now arrives with the physical core
      -- instead of jumping to 100% at the broad ellipse boundary.
      local measuredRainGain,section
      if rainAmount>.02 then
        local lifeAud=smooth(clamp((shaftStage-.04)/.46,0,1))*precipReady
        local gain=rainAcousticGain(edge,localPrecip,lifeAud)
        local rainingHere=localPrecip>.02
        local model,listenerSample
        if c.worldOwned and c.weather=="DRAGONSTORM" then
          passage551=passage551 or V.require("StormPassage551")
          model,listenerSample=passage551,dragonSample
        elseif c.worldOwned and c.weather=="STORM" then
          passage552=passage552 or V.require("StormPassage552")
          model,listenerSample=passage552,thunderSample
        end
        if model and model.enabledFor(c) then
          section=model.sampleInto(c,x,z,listenerSample,localPhysical)
          gain=model.rainGain(c,x,z,localPhysical,section,RAIN_HEARING_RANGE,lifeAud)
          rainingHere=section.rainFlux>.02
        end
        measuredRainGain=gain
        local better=(gain>ra.gain+.000001) or (math.abs(gain-ra.gain)<=.000001 and edge<nearestRainEdge)
        if better or not ra.present then
          ra.present,ra.gain,ra.weather,ra.cellId=true,gain,c.weather,c.id
          ra.sourceKey,ra.sourceRegion,ra.worldOwned=projected.sourceKey,projected.sourceRegion,projected.worldOwned==true
          ra.edge,ra.distance,ra.inside=edge,dist,rainingHere
          ra.section=section and section.section
          ra.passageLiquid=section and section.rainFlux
          ra.passageIce=section and section.snowFlux
          nearestRainEdge=edge
        end
      end

      if (precip>.02 or fog>.04 or lightning>.02) then
        local key=tostring(projected.sourceKey or ("cell:"..tostring(c.id)))
        local q=poolByKey[key]
        if not q then q={};poolByKey[key]=q end
        q._liveSerial=poolSerial
        count=count+1;pool[count]=q
        q.id,q.weather=c.id,c.weather;q.x,q.z=projected.x,projected.z
        q.sourceKey,q.sourceRegion,q.worldOwned=projected.sourceKey,projected.sourceRegion,projected.worldOwned==true
        q.rx,q.rz=rx,rz;q.distance,q.edge=dist,edge
        q.insideDepth,q.radius=inside,radius
        q.sizeClass=projected.sizeClass;q.cloudID,q.cloudSeed=c.id,projected.seed
        -- Exact world source's shield footprint, no camera-derived expansion.
        q.systemRegime=projected.systemRegime
        q.cloudFootprintCross=projected.cloudFootprintCross
        q.cloudFootprintAlong=projected.cloudFootprintAlong
        q.cloudReachMax=projected.cloudReachMax
        q._s608Visual=projected._s608Visual
        q.lifecycle=projected.lifecycle
        -- The rendered bank is the PHYSICAL LEADING EDGE of the entity, not
        -- the point on its ellipse nearest the current player. Player/camera
        -- movement therefore cannot drag the cloud wall around the storm.
        q.bankX,q.bankZ=projected.bankX,projected.bankZ
        q.vx,q.vz=vx,vz
        q.amp,q.lifeU=amp,u;q.kind=kind;q.stage=stage;q.gust=gust;q.veil=veil
        q.handoff=nearFade;q.cloud=cloud
        q.updraft,q.downdraft=projected.updraft,projected.downdraft
        q.rainFootprint,q.hailFootprint=projected.rainFootprint,projected.hailFootprint
        q.electricalFootprint,q.clearSlot,q.outflowFootprint=projected.electricalFootprint,projected.clearSlot,projected.outflowFootprint
        q.updraftX,q.updraftZ=projected.updraftX,projected.updraftZ
        q.downdraftX,q.downdraftZ=projected.downdraftX,projected.downdraftZ
        q.rainX,q.rainZ=projected.rainX,projected.rainZ
        q.hailX,q.hailZ=projected.hailX,projected.hailZ
        q.electricalX,q.electricalZ=projected.electricalX,projected.electricalZ
        q.clearSlotX,q.clearSlotZ=projected.clearSlotX,projected.clearSlotZ
        q.precipX,q.precipZ=projected.precipX or projected.rainX,projected.precipZ or projected.rainZ
        q.precipEdgeX,q.precipEdgeZ=projected.precipEdgeX,projected.precipEdgeZ
        q.localPrecip,q.localCloud=localPrecip,localCloud
        local distanceFade=(1-clamp((edge-190)/3410,0,1)*.46)*rangeFade
        local rainGeo=clamp(.48+.72*(tonumber(projected.rainFootprint) or .7)-.22*(tonumber(projected.clearSlot) or 0),.34,1.12)
        local elecGeo=clamp(.58+.52*(tonumber(projected.electricalFootprint) or .7),.45,1.10)
        -- Front sequence uses the same FrontVisuals passage envelopes as cloud
        -- rims/morphology. Electrical organization is deliberately mature-core
        -- weighted, so a named STORM cannot flash at full strength on birth.
        local electricalStage
        if frontMature then electricalStage=clamp(frontMature*(.82+.18*(frontArrival or 0))*(1-.20*(frontClearing or 0)),0,1)
        else electricalStage=smooth(clamp((u-.16)/.18,0,1))*(1-smooth(clamp((u-.88)/.12,0,1))) end
        q.sequenceCloud=cloud;q.sequencePrecip=shaftStage*precipReady;q.sequenceLightning=electricalStage
        q.precip=precip*amp*distanceFade*rainGeo*precipReady;q.lightning=lightning*amp*distanceFade*elecGeo*electricalStage
        q.charge=clamp(tonumber(c.charge) or q.lightning,0,1)
        q.flash=clamp(tonumber(c.flash) or 0,0,1)
        q.strikeSerial=tonumber(c.strikeSerial) or 0
        q.strikeX,q.strikeZ=tonumber(c.strikeX),tonumber(c.strikeZ)
        q.darkness=clamp((.20+dim*.65+q.precip*.28+cloud*.18)*amp*nearFade,0,1)
        q.shaft=(kind=="fog" and clamp(fog*amp*distanceFade*.42*shaftStage,0,1) or clamp(q.precip*shaftStage,0,1))*shaftHandoff
        if kind=="rain" or kind=="snow" or kind=="blizzard" then q.shaft=math.min(q.shaft,cloud) end
        q.audioGain=measuredRainGain or 0
        if visual and visual.apply then visual.apply(q,c,env,cel) end

        if dt>0 and seen and q.strikeSerial>seen and q.lightning>.02 then
          remoteSerial=remoteSerial+1
          local dx,dz=(q.strikeX or c.x)-x,(q.strikeZ or c.z)-z
          thunderQueue[#thunderQueue+1]={serial=9000000+remoteSerial,cellId=c.id,wxId=c.weather,
            frontRemote=true,dx=dx,dz=dz,distance=math.sqrt(dx*dx+dz*dz),visualAt=nil,strikeRate=(q.lightning*22)}
          if #thunderQueue>12 then table.remove(thunderQueue,1) end
        end
      end
    end
  end
  -- Stable insertion sort of REFERENCES only. Never swap descriptor contents:
  -- renderer continuity caches may retain the object for one physical source.
  for i=2,count do
    local q=pool[i];local j=i
    while j>1 and (q.edge or 1e9)<(pool[j-1].edge or 1e9) do pool[j]=pool[j-1];j=j-1 end
    pool[j]=q
  end
  if count>MAX then count=MAX end
  for i=count+1,#pool do pool[i]=nil end
  -- Remove descriptors only when their physical cell no longer exists. A cell
  -- temporarily outside the far presentation radius keeps its object identity.
  local live={}
  for i=1,#cells do local c=cells[i];live[tostring(c.sourceKey or ("cell:"..tostring(c.id)))]=true end
  for key in pairs(poolByKey) do if not live[key] then poolByKey[key]=nil end end
end

function D.items() return pool,count end
function D.observerWorld() return observerX,observerZ end
function D.sample()
  local out={}
  for i=1,count do local a=pool[i];local q={};for k,v in pairs(a) do q[k]=v end;out[i]=q end
  return out
end
function D.rainAudio() return rainAudioState end
function D.motionTime() return motionTime end
function D.takeThunderEvents()
  if #thunderQueue==0 then return nil end
  local out=thunderQueue;thunderQueue={}
  return out
end
function D.reset()
  observerX,observerZ=nil,nil
  pool,poolByKey,poolSerial,count={},{},0,0
  thunderQueue,lastStrikeByCell,remoteSerial,motionTime={},setmetatable({},{__mode="k"}),0,0
  local ra=rainAudioState
  ra.section,ra.passageLiquid,ra.passageIce=nil,nil,nil
  ra.sourceKey,ra.sourceRegion,ra.worldOwned=nil,nil,false
  ra.present,ra.gain,ra.weather,ra.cellId=false,0,nil,nil
  ra.edge,ra.distance,ra.inside=1e9,1e9,false
end
function D.stats() return {count=count,max=MAX,memory="bounded",flatWorld=true,remoteThunder=#thunderQueue,motionTime=motionTime,rainAudioGain=rainAudioState.gain,rainAudioInside=rainAudioState.inside} end
return D
