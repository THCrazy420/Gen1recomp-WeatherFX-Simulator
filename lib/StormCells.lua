local V = ...
local mod=V.mod
local Types=V.require("Types")
local Recipe=V.require("StormRecipeCatalog")
local Regional420=V.require("RegionalStormSystems420")
local WorldAtmosphere=V.require("WorldAtmosphere")
local C={}
C._S420RegionalStormTrial=false -- PRIVATE: OFF by default, never modifies existing releases
C._S660WorldStormTrial=false
C._S667RainbandTrial=false
local tracks660
local function tracks()
  if not tracks660 then tracks660=V.require("RegionalStormTracks660") end
  return tracks660
end
local cells={}
local nextId=1
local elapsed=0
local lastEpoch=0
local lastSpawn=0
-- S29: mod save callbacks can fire before the FIRST Fronts runtime frame.
-- Never overwrite a persisted orphan/cloud with an empty, unrestored world.
local worldRestoreAttempted=false
local cloudEvolutionRestorePending=false
-- S30: an already-active module can outlive the currently selected save slot.
-- Admitted saved-state snapshots are scoped to the exact loaded playthrough,
-- not to a process-global boolean that a previous title-screen world set.
local admittedStormSnapshot=nil
local admittedCloudSnapshot=nil
local current={strength=1,precip=1,cloud=1,core=0,edge=0,weather=nil,stage="none",distance=1e9,cellId=nil}
local scratch={}
local pointScratch={}
local MAX_CELLS=6
local AMBIENT_MIN_SPAWN=26
local FRONT_MIN_SPAWN=38
-- Retain the original formation interval for independent cells and old saves.
-- A tracked water system owns a size-dependent development time at birth.
local CLOUD_FORM_MIN=48
local CLOUD_FORM_MAX=60
local TRACKED_FORM_MAX=270
local CLOUD_PRECURSOR_LEAD=56
local enabled=true
local suspended,trackingThisWorld
-- S25: the real GPU cloud catalogue belongs to DramalessAtmos's PRIVATE
-- voxel namespace, not Weather FX root V.require. The S23 root lookup failed
-- silently and never advanced the same records used by the shader. This helper
-- ONLY resolves an already-installed 3D host namespace; no plain 2D/3D cloud
-- renderer is woken to create a second simulation.
local function frontCloudWorldContext()
  local ok,D=pcall(V.require,'DramalessAtmos')
  local ns=ok and D and D._ns
  if not (ns and type(ns.require)=='function') then return nil,nil end
  local okCat,cat=pcall(ns.require,'FrontVolumeCatalog')
  if not (okCat and cat) then return nil,nil end
  local okClock,clock=pcall(ns.require,'ForestAtmos')
  return cat,(okClock and clock and tonumber(clock.time)) or nil
end

local function clamp(v,a,b) if v<a then return a elseif v>b then return b end return v end
local function smooth(t) t=clamp(t,0,1);return t*t*(3-2*t) end
local function rand()
  if love and love.math and love.math.random then return love.math.random() end
  return math.random()
end
-- Stable source hashing for world-owned Fronts. This deliberately avoids Lua
-- bitops so it stays compatible with every supported host runtime.
local function hashUnit(key,salt)
  local h=104729 + (tonumber(salt) or 0)*8191
  local str=tostring(key or "")
  for i=1,#str do h=(h*131+str:byte(i)+17)%2147483629 end
  if WorldAtmosphere.enabled() or C._S660WorldStormTrial then
    -- S202 trial only: avalanche the low-entropy decimal sourceKey suffix.
    -- `front:REGION:1` and `front:REGION:2` otherwise yield nearly identical
    -- hashes, biasing storm size and anatomy across early weather serials.
    -- Products remain < 2^53 so plain Lua 5.1/5.4 doubles agree exactly.
    h=(h*48271+(tonumber(salt) or 0)*2539+17)%2147483629
    h=(h*69621+34567)%2147483629
    return h/2147483629
  end
  return (h%1000003)/1000003
end
local function sourceMeta(source)
  if type(source)=="table" then
    return tostring(source.sourceKey or source.regionId or source.sourceRegion or "front"),
      source.sourceRegion or source.regionId,source.worldOwned~=false,"region-front"
  end
  return nil,nil,false,tostring(source or "ambient")
end
local function sectorFrame(x,z)
  -- The observer selects only which coarse streamed WORLD SECTOR should contain
  -- candidate systems. Exact player/camera coordinates never define a birth
  -- point or interception target. A source that exists in this sector therefore
  -- keeps the same entry lane even if the player walks around inside it.
  local size=4096
  local cx=math.floor((tonumber(x) or 0)/size)*size+size*.5
  local cz=math.floor((tonumber(z) or 0)/size)*size+size*.5
  return cx,cz,size
end
local function cloudSeedValues(id,phase)
  local a=tonumber(id) or 1;local b=math.floor(((tonumber(phase) or 0)%6.28318530718)*100000+.5)
  return math.floor(math.abs(a*1103515245+b*2654435761)%2147483646)+1
end
local function cloudSeed(c)
  if tonumber(c and c.cloudSeed) then return tonumber(c.cloudSeed) end
  local v=cloudSeedValues(c and c.id,c and c.phase);if c then c.cloudSeed=v end;return v
end
local function visualLifecycle(u)
  u=clamp(tonumber(u) or 0,0,1)
  if u<.04 then return "initial" elseif u<.12 then return "forming" elseif u<.22 then return "growing"
  elseif u<.34 then return "organizing" elseif u<.72 then return "mature" elseif u<.82 then return "weakening"
  elseif u<.90 then return "breaking" elseif u<.96 then return "remnant" end
  return "dissipating"
end
local _Settings
-- A region-size choice is consulted only at birth. Older saves retain the
-- original storm dimensions and a live cell finishes the life it was given.
local function useRegionalSize(weather)
  if not Regional420.organizedWeather(weather) then return false end
  if not _Settings then
    local ok,settings=pcall(V.require,"Settings")
    if ok then _Settings=settings end
  end
  return _Settings and _Settings.frontStyleEnabled and _Settings.frontStyleEnabled()
    and _Settings.get("frontRegionalStormSize")=="on"
end
local function directorLightningAllowed()
  if not _Settings then
    local ok,m=pcall(V.require,"Settings")
    if ok and m then _Settings=m end
  end
  if _Settings and _Settings.directorOwns then
    local ok,v=pcall(_Settings.directorOwns,"lightning")
    if ok and v==false then return false end
  end
  return true
end
local function lightningFrequencyScale()
  if not _Settings then
    local ok,m=pcall(V.require,"Settings")
    if ok and m then _Settings=m end
  end
  if _Settings and _Settings.lightningFrequencyScale then
    local ok,v=pcall(_Settings.lightningFrequencyScale)
    if ok and tonumber(v) then return tonumber(v) end
  end
  return 1
end
local function spatial(id)
  local d=Types.get(id); local ch=d and d.ch or {}
  return (tonumber(ch.rain) or 0)>0 or (tonumber(ch.snow) or 0)>0 or (tonumber(ch.hail) or 0)>0
    or (tonumber(ch.sand) or 0)>0 or (tonumber(ch.ash) or 0)>0 or (tonumber(ch.debris) or 0)>0
    or (tonumber(ch.strike) or 0)>0 or ((tonumber(ch.gust) or 0)>.55 and not d.sunny)
end
local function refreshLife(c)
  local age,life=tonumber(c.age) or 0,math.max(1,tonumber(c.life) or 1)
  if c._lifeAge==age and c._lifeLife==life then return c._lifeAmp,c._lifeRadius,c._lifeStage,c._lifeU end
  local u=clamp(age/life,0,1)
  local amp,stage,radius
  if u<.12 then local q=smooth(u/.12);amp=.08+.42*q;radius=.35+.30*q;stage="formation"
  elseif u<.30 then local q=smooth((u-.12)/.18);amp=.50+.50*q;radius=.65+.35*q;stage="growth"
  elseif u<.72 then amp=1;radius=1;stage="mature"
  elseif u<.90 then local q=smooth((u-.72)/.18);amp=1-.42*q;radius=1-.12*q;stage="weakening"
  else local q=smooth((u-.90)/.10);amp=.58*(1-q);radius=.88-.28*q;stage="dissipation" end
  c._lifeAge,c._lifeLife,c._lifeAmp,c._lifeRadius,c._lifeStage,c._lifeU=age,life,amp,radius,stage,u
  return amp,radius,stage,u
end
local function lifeProfile(c) return refreshLife(c) end
local function waterBearing(ch)
  return ch and ((ch.rain or 0)>0 or (ch.snow or 0)>0 or (ch.hail or 0)>0) or false
end
local function trackedWater(c)
  if not c._s660Track then return false end
  if c._s689Water==nil then c._s689Water=waterBearing((Types.get(c.weather) or {}).ch) end
  return c._s689Water
end
local function cloudBuildFor(c)
  local seconds=tonumber(c and c.cloudFormationSeconds) or ((CLOUD_FORM_MIN+CLOUD_FORM_MAX)*.5)
  seconds=clamp(seconds,CLOUD_FORM_MIN,c and c._s660Track and TRACKED_FORM_MAX or CLOUD_FORM_MAX)
  return smooth(clamp((tonumber(c and c.age) or 0)/math.max(1,seconds),0,1))
end
-- The old independent smoothstep reduced a deck to 29% at 90% of its
-- lifetime while its rain amplitude was still 58%. Let the parent deck
-- outlast that rain smoothly, reaching zero at the same finite expiry.
local function cloudPartFor(c,amp,u)
  if u<=.72 then return 1 end
  if trackedWater(c) then return amp+.25*amp*(1-amp) end
  return 1-smooth((u-.72)/.28)
end
local function cloudReachFor(c,forward,back)
  forward,back=clamp(forward or 0,0,1),clamp(back or 0,0,1)
  local base=1.55+.24*forward+.08*back
  -- Guarantee a readable cloud-only precursor ahead of the hydrometeor edge.
  -- This is world geometry: it depends on cell speed/radius, never the player.
  local actualSpeed=math.max(0,tonumber(c and c.speed) or 1)
  local speed=math.max(.5,actualSpeed)
  local rx=math.max(1,tonumber(c and c.rx) or 1)
  -- Downstream rain can clear while trailing stratiform cloud still spans
  -- the wake. Limit the extension to 75 seconds of advection or 40% of
  -- the radius. This has almost no effect on broad settled canopies.
  if back>0 and trackedWater(c) then base=base+back*math.min(.40,75*actualSpeed/rx) end
  local lead=(speed*CLOUD_PRECURSOR_LEAD)/rx
  return math.max(base,1.04+clamp(lead,.08,.74)+.10*forward)
end
-- V10R328Q: Single deterministic hydrometeor maturity envelope owned by
-- the persistent StormCell. Both physical local precipitation and remote
-- Fronts curtains/audio sample this exact function. Rain-free updrafts,
-- StormCell identity and cloud morphology remain unchanged.
local function precipMaturityFor(c)
  -- Protect non-water Fronts (sand/ash/debris/psychic). These have their
  -- own particle lifecycles and MUST NOT be held behind cloud condensation.
  -- Read the existing channel catalog rather than maintaining a weather-ID
  -- whitelist; freezing rain, hail, sleet and future snow all qualify.
  local def=Types.get(c and c.weather)
  local ch=def and def.ch or nil
  if not ch or ((tonumber(ch.rain) or 0)<=0 and
                (tonumber(ch.snow) or 0)<=0 and
                (tonumber(ch.hail) or 0)<=0) then return 1 end
  return smooth(clamp((cloudBuildFor(c)-.50)/.50,0,1))
end
function C.cloudBuild(c) return cloudBuildFor(c) end
function C.precipMaturity(c) return precipMaturityFor(c) end
function C.cloudPrecursorLeadSeconds() return CLOUD_PRECURSOR_LEAD end
local function footprintMetric(c,x,z)
  local dx,dz=(tonumber(x) or 0)-(tonumber(c.x) or 0),(tonumber(z) or 0)-(tonumber(c.z) or 0)
  local vx,vz=tonumber(c.vx) or 1,tonumber(c.vz) or 0
  local vl=math.sqrt(vx*vx+vz*vz);if vl>.001 then vx,vz=vx/vl,vz/vl else vx,vz=1,0 end
  local along=dx*vx+dz*vz;local cross=-dx*vz+dz*vx
  local rx=math.max(1,tonumber(c.rx) or 1);local rz=math.max(1,tonumber(c.rz) or 1)
  return math.sqrt((along/rx)^2+(cross/rz)^2),math.sqrt(dx*dx+dz*dz)
end
local function dims(sourceKey)
  -- A storm FRONT is normally much wider across its travel direction than it
  -- is deep along it. World-owned regional spells derive this distribution from
  -- their persistent source key so re-streaming cannot reroll their scale.
  local function u(salt) return sourceKey and hashUnit(sourceKey,salt) or rand() end
  local r=u(1)
  if r<.18 then
    return 280+u(2)*240,420+u(3)*340,"cell",1.12,.86
  elseif r<.55 then
    return 500+u(2)*360,820+u(3)*620,"regional",1.00,1.00
  elseif r<.84 then
    return 760+u(2)*520,1450+u(3)*1050,"broad",.84,1.24
  else
    return 1050+u(2)*760,2500+u(3)*1900,"synoptic",.68,1.52
  end
end
local function wind()
  local ok,W=pcall(V.require,"WindEngine")
  if ok and W then
    local s=W.peek and W.peek() or (W.state and W.state())
    if type(s)=="table" then
      -- FrontVolumeCatalog.worldTick also uses this wind. Keep the surface
      -- gust out of distant cloud evolution even when aloft winds are calm.
      local x,z=tonumber(s.aloftX or s.x) or 0,tonumber(s.aloftZ or s.z) or 0
      local l=math.sqrt(x*x+z*z)
      if l>.001 then return x/l,z/l,tonumber(s.aloftStrength or s.strength) or .3 end
      if s.aloftX and (s.x~=x or s.z~=z) then
        if l>1e-6 then return x/l,z/l,.3 end
        return math.cos(s.angle),math.sin(s.angle),.3
      end
    end
    if W.direction then local x,z=W.direction();local l=math.sqrt((x or 0)^2+(z or 0)^2);if l>.001 then return x/l,z/l,.3 end end
  end
  return .82,.28,.3
end
local function electricStrength(weather)
  local d=Types.get(weather);local ch=d and d.ch or {}
  return clamp((tonumber(ch.strike) or 0)/22,0,1)
end
local function frontTypeFor(weather,sourceTemperature)
  local okF,F=pcall(V.require,"FrontVisuals")
  local temp=tonumber(sourceTemperature)
  -- Existing non-S202 behavior is retained when no region-owned input exists.
  if temp==nil then
    temp=10
    local okS,S=pcall(V.require,"WeatherSimulation")
    if okS and S and S.peek then local q=S.peek();temp=tonumber(q and q.temperature) or temp end
  end
  if okF and F and F.classify then return F.classify(weather,temp) end
  return temp<=5 and "cold" or "warm"
end
local function spawn(weather,x,z,lifetimeScale,source)
  if not spatial(weather) or #cells>=MAX_CELLS then return nil end
  local sourceKey,sourceRegion,worldOwned,sourceName=sourceMeta(source)
  local tracked=C._S660WorldStormTrial and worldOwned and sourceKey~=nil
  -- Do NOT borrow observer WeatherSimulation temperature for a distant front.
  -- Only a source-region world air field (or explicit supplied source values)
  -- qualifies as genuine atmospheric recipe input.
  local climate=WorldAtmosphere.climateFor(sourceRegion)
  local sourceTemperature=(climate and climate.temperature) or
    (type(source)=='table' and tonumber(source.temperature) or nil)
  local sourceShear=(climate and climate.shear) or
    (type(source)=='table' and tonumber(source.shear) or nil)
  local rx,rz,sizeClass,speedMul,lifeMul=dims(sourceKey)
  local wx,wz,ws
  if tracked then wx,wz,ws=tracks().wind(climate) else wx,wz,ws=wind() end
  local traits=(Types.get(weather) or {}).ch or {}
  -- Source-key regional system: replace legacy tiny/fast-cell defaults ONLY
  -- for newly born, qualifying front-owned precipitating weather when enabled.
  local regionalSize=worldOwned and sourceKey and useRegionalSize(weather)
  local regionalProfile=((regionalSize or C._S420RegionalStormTrial==true) and worldOwned and sourceKey)
    and Regional420.profile(sourceKey,0,traits) or nil
  if regionalProfile and not regionalProfile.legacy then
    rx,rz,sizeClass=regionalProfile.rx,regionalProfile.rz,regionalProfile.sizeClass
  end
  local function u(salt) return sourceKey and hashUnit(sourceKey,salt) or rand() end
  -- World-owned Fronts enter from a deterministic coarse-sector EDGE LANE.
  -- The trajectory follows prevailing wind/shear with bounded natural variation;
  -- it is never rotated toward the player or toward the sector centre. Cross-track
  -- lane offset is deliberately wide enough that a front may hit, skirt, or miss
  -- the player's route entirely.
  local edgeGap=320+u(10)*680
  local angle=(u(12)-.5)*.82 -- about +/-23.5 degrees of mesoscale variation
  local ca,sa=math.cos(angle),math.sin(angle)
  local bx,bz=wx*ca-wz*sa,wx*sa+wz*ca
  -- Front translation used to run at roughly 5.5-18.5 units/s. Large systems
  -- now move slower than compact cells and all classes remain deliberately
  -- interceptable by normal player traversal.
  local speedBase=.90+ws*2.20+u(13)*.80
  local speed=clamp(speedBase*(speedMul or 1),.75,4.10)
  local scale=tonumber(lifetimeScale) or 1
  local randomLife=(280+u(14)*420)*scale*(lifeMul or 1)
  if regionalProfile and not regionalProfile.legacy then
    speed=regionalProfile.speed
    randomLife=regionalProfile.life*scale
  end
  local edgeTravel=edgeGap/math.max(.5,speed)
  -- Guarantee the leading edge arrives during growth/maturity rather than
  -- during the weakening tail.
  local life=math.max(90,randomLife,edgeTravel/.56)
  local maxLife=life+math.max(360,720*scale*(lifeMul or 1))
  if regionalProfile and not regionalProfile.legacy then
    -- Settlement is NOT travelling to an interception lane. Keeping legacy
    -- edgeGap/speed in the life formula would give almost-stationary shields
    -- absurdly long lifetimes just because their speed is small.
    life=math.max(900,regionalProfile.life*scale)
    maxLife=life+math.max(600,900*scale)
  end
  local formation
  local targetX,targetZ=x,z
  local sx,sz
  if tracked then
    -- Choose a finite route in source space. Duration settings scale lifetime
    -- only. Translation remains in world units per simulated second.
    if not regionalProfile or regionalProfile.legacy then
      life=math.max(120,randomLife,1.6*rx/speed*scale)
      -- A compact shower needs time to condense and cross its own column
      -- before dissipating. Preserve faster duration choices and the actual
      -- translation speed. Already-live tracks never revisit these formulas.
      if waterBearing(traits) then
        life=math.max(life,math.min(720,270+1.2*rx/speed)*scale)
      end
      maxLife=life
    end
    if waterBearing(traits) then
      -- The two radii are in world units. Keep the original per-source
      -- variation, and finish building by maturity even on short spells.
      formation=CLOUD_FORM_MIN+u(17)*(CLOUD_FORM_MAX-CLOUD_FORM_MIN)
      local development=(75+.040*rx+.006*rz)*formation/54
      formation=math.max(formation,math.min(TRACKED_FORM_MAX,.28*life,development))
    end
    sx,sz,targetX,targetZ=tracks().lane(x,z,bx,bz,speed,life,rx,rz,
      regionalProfile and regionalProfile.settled,u(15))
  elseif worldOwned and sourceKey then
    local cx,cz,sectorSize=sectorFrame(x,z)
    local half=sectorSize*.5
    -- Perpendicular lane may sit outside the observer corridor. Very broad fronts
    -- can still graze more often by physical size, but even they are not guaranteed
    -- to cover the player's exact coordinate.
    local cross=(u(15)-.5)*2*(rz*1.12+sectorSize*.34)
    local approach=half*1.38+rx+edgeGap
    targetX,targetZ=cx-bz*cross,cz+bx*cross
    sx,sz=targetX-bx*approach,targetZ-bz*approach
    if regionalProfile and not regionalProfile.legacy then
      sx,sz,targetX,targetZ=Regional420.position(regionalProfile,cx,cz,sectorSize,bx,bz,sourceKey)
    end
  else
    local approach=rx*(1.04+u(11)*.18)+edgeGap
    local cross=(u(15)-.5)*math.min(rz*.55,760)
    targetX,targetZ=x,z
    sx,sz=targetX-bx*approach-bz*cross,targetZ-bz*approach+bx*cross
  end
  -- From birth onward the cell is an independent world entity with a locked
  -- wind-aligned trajectory. Player movement and camera rotation never retarget it.
  local hvx,hvz=bx,bz
  local phase=u(16)*6.28318
  local c={id=nextId,weather=weather,x=sx,z=sz,
    rx=rx,rz=rz,age=0,life=life,maxLife=maxLife,vx=hvx,vz=hvz,speed=speed,
    cloudFormationSeconds=formation or CLOUD_FORM_MIN+u(17)*(CLOUD_FORM_MAX-CLOUD_FORM_MIN),
    speedMul=speedMul or 1,sizeClass=sizeClass or "regional",phase=phase,
    cloudSeed=tracked and (1+math.floor(u(19)*2147483646)) or cloudSeedValues(nextId,phase),
    targetX=targetX,targetZ=targetZ,reachedTarget=false,trajectoryLocked=true,source=sourceName,
    _s420Regime=regionalProfile,_s547RegionalSize=regionalSize or nil,
    sourceKey=sourceKey,sourceRegion=sourceRegion,worldOwned=worldOwned,
    _s660Track=tracked or nil,
    frontType=frontTypeFor(weather,sourceTemperature or (tracked and 10 or nil)),
    sourceTemperature=sourceTemperature,sourceShear=sourceShear,
    charge=0,flash=0,strikeSerial=0,strikeX=nil,strikeZ=nil,nextStrike=4+u(18)*16}
  -- S169: choose one data-only storm composition at BIRTH, never at draw-time.
  -- Optional explicit recipe is provided by the existing Fronts source metadata.
  local ch=(Types.get(weather) or {}).ch or {}
  c.recipeId=Recipe.choose(weather,c.cloudSeed,{
    explicitRecipe=type(source)=='table' and source.recipeId or nil,
    rain=ch.rain,snow=ch.snow,hail=ch.hail,strike=ch.strike,
    sand=ch.sand,ash=ch.ash,sizeClass=c.sizeClass,
    shear=sourceShear,temperature=sourceTemperature,regionalSize=regionalSize,
  })
  refreshLife(c)
  if tracked then tracks().remember(c) end
  nextId=nextId+1;cells[#cells+1]=c;lastSpawn=elapsed;return c
end
-- S667 affects only existing regional-scale natural thunder systems. Leave
-- legacy trajectories, detached showers, primal and Dragon recipes alone.
function C.rainbands667(c)
  return C._S667RainbandTrial==true and C._S660WorldStormTrial==true
    and c._s660Track==true and c.worldOwned==true and c._s547RegionalSize==true
    and (c.weather=="STORM" or c.weather=="THUNDERSNOW")
    and c._s420Regime~=nil and not c._s420Regime.legacy
end

-- Reuse a single function instead of allocating a closure per grid point.
local function blob(nx,nz,cx,cz,rx,rz)
  local dx,dz=(nx-cx)/math.max(.01,rx),(nz-cz)/math.max(.01,rz)
  local d=math.sqrt(dx*dx+dz*dz);return 1-smooth(clamp((d-.08)/.92,0,1))
end

-- Coarse severe-storm anatomy sampled in storm-local normalized space. This is
-- deliberately analytic and allocation-free: cloud body, precipitation, hail,
-- lightning, clear slot and gust/outflow all share the SAME persistent cell.
function C.structureInto(c,nx,nz,amp,out)
  out=out or {};nx,nz=tonumber(nx) or 0,tonumber(nz) or 0;amp=clamp(amp or 0,0,1)
  -- V10R267 QA / NOAA-NWS leading-line / trailing-stratiform anatomy:
  -- broad/synoptic cold-front systems place their strongest persistent updraft
  -- on the leading convective side, between the gust/precip edge and the
  -- trailing rain core. Compact/non-frontal storms retain the legacy anatomy.
  local organizedCold=(tostring(c.frontType or "")=="cold")
    and (tostring(c.sizeClass or "")=="synoptic" or tostring(c.sizeClass or "")=="broad")
  local upAlong=organizedCold and .42 or -.08
  local up=blob(nx,nz,upAlong,-.10,.34,.30)*amp
  local down=blob(nx,nz,.12,.08,.48,.44)*amp
  local clear=blob(nx,nz,.34,-.38,.28,.25)*amp
  local rain=blob(nx,nz,.10,.08,.62,.58)*amp*(1-.42*up)*(1-.62*clear)
  if (c._s547RegionalSize or C._S420RegionalStormTrial==true) and c._s420Regime then
    up,rain=Regional420.regionalStructure(c,nx,nz,amp,up,rain,blob,C.rainbands667(c))
  end
  local hail=blob(nx,nz,-.02,.10,.25,.23)*amp*clamp(.45+.55*up,0,1)
  local electrical=clamp(math.max(up*.88,rain*.62,hail*.92),0,1)
  local radial=math.sqrt(nx*nx+nz*nz)
  local outflow=smooth(clamp((radial-.38)/.42,0,1))*(1-smooth(clamp((radial-.82)/.24,0,1)))*amp
  out.updraft,out.downdraft=clamp(up,0,1),clamp(down,0,1)
  out.rainFootprint,out.hailFootprint=clamp(rain,0,1),clamp(hail,0,1)
  out.electricalFootprint,out.clearSlot=electrical,clamp(clear,0,1)
  out.outflowFootprint=clamp(outflow,0,1)
  return out
end

-- A wet-field caller supplies the cell's fixed maturity once per grid.
-- All general queries still need cloud, trail and other descriptor fields.
local function influence(c,x,z,out,wetMaturity,passage723)
  local amp,rs,stage,u=lifeProfile(c)
  local dx,dz=(x-c.x),(z-c.z)
  -- Rotate the footprint with travel direction. A few cheap analytic waves
  -- perturb the ellipse so a cell never reads as a perfect moving circle,
  -- while remaining deterministic and allocation-free at every sample.
  local along=dx*c.vx+dz*c.vz;local cross=-dx*c.vz+dz*c.vx
  local nx=along/(c.rx*rs);local nz=cross/(c.rz*rs)
  local phase=tonumber(c.phase) or ((tonumber(c.id) or 1)*1.731)
  local warp=1 + .075*math.sin(nx*3.1+phase) + .055*math.sin(nz*4.3-phase*.7)
                 + .035*math.sin((nx+nz)*6.2+phase*.3)
  local d=math.sqrt(nx*nx+nz*nz)/clamp(warp,.84,1.16)
  -- Pronounced but smooth edge: full-strength core, obvious fringe, then dry.
  -- The exponent tightens the precipitation wall without creating a hard seam.
  local edge=1-smooth((d-.36)/.64)
  if wetMaturity and edge==0 then
    out.precip=0
    return out
  end
  out=out or {}
  C.structureInto(c,nx,nz,amp,out)
  local precip=amp*clamp(edge^1.55,0,1)
  -- The coarse anatomy modulates the existing precipitation footprint rather
  -- than creating a second rain map: updraft/clear-slot regions are lighter,
  -- while the main rain/downdraft core stays strongest.
  precip=precip*clamp(.58+.58*(out.rainFootprint or 0)-.30*(out.clearSlot or 0),.34,1.12)
  -- V10R328P TEST: advecting 3-D Fronts condense FIRST. Rain/snow/hail
  -- cannot become visible at the storm core during the time in which its
  -- world-owned cloud volume is still growing from a thin precursor. Preserve
  -- the exact existing meteorological footprint, updraft/rain-free anatomy,
  -- identity and lifetime. This smooth birth gate is derived exclusively from
  -- the persistent StormCell cloudFormationSeconds/age (no camera/player path).
  -- Mature and persisted storms are bit-for-bit unaffected after formation.
  local ready=wetMaturity or precipMaturityFor(c)
  -- S145A: the rain/downdraft enhancement may legitimately raise the *raw*
  -- storm source above 1, but precipitation and weather intensities are
  -- normalized API channels.  Clamp AFTER maturity/footprint modulation so
  -- late storm cores cannot over-drive surface wetness, precipitation or sound.
  -- Cloud morphology, front trajectories and world-owned cell identity stay
  -- unchanged.  This is not a visual/cloud-shape experiment.
  precip=clamp(precip*ready,0,1)
  if wetMaturity then
    -- Rain and mixed-phase shaft columns need the physical ellipse, but
    -- never the cloud/anvil precursor or observer-facing metadata.
    if passage723 then out.rx,out.rz,out.distance=c.rx*rs,c.rz*rs,d end
    out.precip=precip
    return out
  end
  -- Cloud/anvil precursor extends farther than precipitation, especially in
  -- the downwind/forward direction. The player can therefore see the storm
  -- gathering one or more connected maps before the rain core arrives.
  local forward=clamp(nx,0,1)
  local back=clamp(-nx,0,1)
  local cloudReach=cloudReachFor(c,forward,back)
  local cloudEdge=1-smooth((d/cloudReach-.38)/.62)
  -- Cloud ownership grows on a dedicated real-time formation clock instead of
  -- total storm lifetime. A long-lived synoptic system must not remain almost
  -- invisible until immediately before rain reaches the observer.
  local cloudBuild=cloudBuildFor(c)
  local cloudPart=cloudPartFor(c,amp,u)
  local cloud=clamp(cloudBuild*cloudPart*cloudEdge,0,1)
  out=out or {};out.strength=precip;out.precip=precip;out.cloud=cloud;out.core=clamp(1-d/.40,0,1)*amp
  out.edge=clamp((edge-precip)*2.2,0,1);out.weather=c.weather;out.stage=stage;out.distance=d;out.cellId=c.id
  out.sourceKey,out.sourceRegion,out.worldOwned=c.sourceKey,c.sourceRegion,c.worldOwned==true
  out.x,out.z,out.rx,out.rz=c.x,c.z,c.rx*rs,c.rz*rs
  return out
end


-- Internal wet field only. The caller must use the matching maturity and
-- must ignore other scratch values whenever precipitation is zero.
function C.wetFieldInto702(c,x,z,out,maturity,passage723)
  return influence(c,x,z,out,maturity,passage723)
end

-- Public read-only point sampler for render/audio systems that need the exact
-- same finite StormCell footprint as WeatherState. Callers supply storage so
-- this remains allocation-free. This is NOT a second weather simulation.
function C.influenceInto(c,x,z,out)
  if type(c)~="table" then return nil end
  return influence(c,tonumber(x) or 0,tonumber(z) or 0,out or {})
end

-- Cheap scalar helper for cloud presentation. This intentionally reproduces
-- only the cloud part of influence(): the 3D cloud lattice may query hundreds
-- of WORLD cells per frame, so it must not run severe-storm anatomy or the
-- precipitation calculation for every cloud probe. The math stays identical to
-- influence() for cloud ownership, but costs only the bounded ellipse/warp test.
local function cloudOnlyInfluence(c,x,z)
  local amp,rs,_,u=lifeProfile(c)
  local dx,dz=(x-c.x),(z-c.z)
  local along=dx*c.vx+dz*c.vz;local cross=-dx*c.vz+dz*c.vx
  local nx=along/(c.rx*rs);local nz=cross/(c.rz*rs)
  local phase=tonumber(c.phase) or ((tonumber(c.id) or 1)*1.731)
  local warp=1 + .075*math.sin(nx*3.1+phase) + .055*math.sin(nz*4.3-phase*.7)
                 + .035*math.sin((nx+nz)*6.2+phase*.3)
  local d=math.sqrt(nx*nx+nz*nz)/clamp(warp,.84,1.16)
  local forward=clamp(nx,0,1);local back=clamp(-nx,0,1)
  local cloudReach=cloudReachFor(c,forward,back)
  local cloudEdge=1-smooth((d/cloudReach-.38)/.62)
  local cloudBuild=cloudBuildFor(c)
  local cloudPart=cloudPartFor(c,amp,u)
  return clamp(cloudBuild*cloudPart*cloudEdge,0,1)
end

-- The cloud renderer samples this at persistent WORLD cloud-cell positions so
-- an approaching front fades in from its real direction instead of using one
-- player-centred opacity value for the whole sky. MAX_CELLS is bounded.
function C.cloudInfluenceAt(x,z)
  x,z=tonumber(x) or 0,tonumber(z) or 0
  local best=0
  for i=1,#cells do
    local v=cloudOnlyInfluence(cells[i],x,z)
    if v>best then best=v end
  end
  return best
end
-- A spatial convective proxy for NEW ambient cloud species decisions. Keep
-- the public coverage sampler unchanged. Electrical and hail channels mark
-- a modeled convective cell; this is not a numerical CAPE estimate.
function C.cloudMorphologyAt(x,z)
  x,z=tonumber(x) or 0,tonumber(z) or 0
  local best,conv=0,0
  for i=1,#cells do
    local c=cells[i];local v=cloudOnlyInfluence(c,x,z)
    if v>best then best=v end
    if v>0 then
      local d=Types.get(c.weather);local ch=d and d.ch or {}
      local energy=clamp(math.max((tonumber(ch.strike) or 0)/22,.65*(tonumber(ch.hail) or 0)),0,1)
      conv=math.max(conv,v*energy)
    end
  end
  return best,conv
end
function C.precipInfluenceAt(x,z)
  x,z=tonumber(x) or 0,tonumber(z) or 0
  local best=0
  for i=1,#cells do
    local q=influence(cells[i],x,z,pointScratch)
    local v=tonumber(q and q.precip) or 0
    if v>best then best=v end
  end
  return best
end

function C.update(dt,mapId,ambient,x,z,lifetimeScale,streamSources,blocked)
  if suspended then return C.sampleInto(x,z,current,ambient) end
  dt=clamp(tonumber(dt) or 0,0,.25);elapsed=elapsed+dt;x=tonumber(x) or 0;z=tonumber(z) or 0
  if not enabled then return C.sampleInto(x,z,current,ambient) end
  local ok,S=pcall(V.require,"WeatherWorldSpace");local ep=(ok and S and S.epoch and S.epoch()) or 0
  if ep~=lastEpoch then
    -- A map-space epoch change means the PLAYER crossed an unproved seam; it
    -- does not mean the weather entities ceased to exist. WeatherWorldSpace
    -- now preserves old origins and isolates the new root on a distant island,
    -- so keep every front alive and simply remember the observer epoch.
    lastEpoch=ep
  end
  -- Retire only optional regional primal sources when their owning permission
  -- is withdrawn. The stable suffix survives old-form cell save round trips.
  for i=#cells,1,-1 do
    local c=cells[i]
    if c._primal555==nil then
      c._primal555=type(c.sourceKey)=="string" and c.sourceKey:sub(-10)==":primal555"
    end
    if (blocked and blocked[c.weather]) or
        (c._primal555 and not V.require("RegionalWeather555").allowed(c.weather)) then table.remove(cells,i) end
  end
  for i=#cells,1,-1 do
    local c=cells[i];c.age=c.age+dt
    c.flash=math.max(0,(tonumber(c.flash) or 0)-dt*3.8)

    -- LOCKED TRAJECTORY. targetX/targetZ are the one-time spawn snapshot, not a
    -- live player destination. A player who turns around, changes maps or runs
    -- sideways can let the storm miss them; the storm never bends to chase.
    local tx,tz=tonumber(c.targetX) or c.x,tonumber(c.targetZ) or c.z
    local metric,td=footprintMetric(c,tx,tz)
    local _,lifeRadius=refreshLife(c)
    if not c.reachedTarget and metric<=lifeRadius*.98 then c.reachedTarget=true;c.contactAge=c.age end

    -- Reserve enough lifetime to cross the ORIGINAL interception point. This
    -- is evaluated against the fixed snapshot only; moving away cannot extend
    -- the life of a front or turn it into a homing system.
    if not c._s660Track and not c.reachedTarget and metric>lifeRadius and metric>.001 then
      local edgeDistance=td*math.max(0,1-lifeRadius/metric)
      local scale=tonumber(lifetimeScale) or 1
      local reserve=edgeDistance/math.max(.5,tonumber(c.speed) or 1)+math.max(120,190*scale)
      local wanted=c.age+reserve
      local cap=tonumber(c.maxLife) or (c.life+720*scale)
      if wanted>c.life then c.life=math.min(cap,wanted) end
    end

    -- Heading and translation speed are spawn-owned entity state. Wind affects
    -- the heading chosen when the front is born and the precipitation inside it,
    -- but does not continuously steer the whole system afterward.
    local l=math.sqrt((tonumber(c.vx) or 0)^2+(tonumber(c.vz) or 0)^2)
    if l>.001 then c.vx,c.vz=c.vx/l,c.vz/l else c.vx,c.vz=1,0 end
    c.x=c.x+c.vx*c.speed*dt;c.z=c.z+c.vz*c.speed*dt
    -- Charge belongs to the cloud, not the player. Growing/mature electrical
    -- cells can therefore flash and strike while still several maps away.
    local amp,_,stage=refreshLife(c);local elec=electricStrength(c.weather)
    local stageCharge=(stage=="growth" and .72) or (stage=="mature" and 1) or (stage=="weakening" and .62) or .18
    c.charge=directorLightningAllowed() and clamp(elec*amp*stageCharge,0,1) or 0
    if c.charge>.06 then
      c.nextStrike=(tonumber(c.nextStrike) or 5)-dt*(.35+c.charge*1.25)*lightningFrequencyScale()
      if c.nextStrike<=0 then
        -- Electrical geography is biased toward the same persistent updraft/
        -- hail core used by the cloud/precipitation descriptor, not the player.
        local along,cross,waitRoll
        if c._s660Track and C._S660WorldStormTrial then
          local key=c.sourceKey..":"..tostring(c.strikeSerial or 0)
          local leading=c.frontType=="cold" and (c.sizeClass=="synoptic" or c.sizeClass=="broad")
          local radius=c._lifeRadius
          if C.rainbands667(c) then
            -- Strike within the active tower root. The schedule, parent
            -- heading and independent strike serial are unchanged.
            local k=Regional420.strike667(c,hashUnit(key,34))
            along=(k.x+(hashUnit(key,31)-.5)*.50*k.rx)*c.rx*radius
            cross=(k.z+(hashUnit(key,32)-.5)*.50*k.rz)*c.rz*radius
          else
            along=((leading and .42 or -.08)+(hashUnit(key,31)-.5)*.30)*c.rx*radius
            cross=(-.10+(hashUnit(key,32)-.5)*.26)*c.rz*radius
          end
          waitRoll=hashUnit(key,33)
        else
          along=(-.08+(rand()-.5)*.46)*c.rx
          cross=(-.10+(rand()-.5)*.44)*c.rz
          waitRoll=rand()
        end
        c.strikeX=c.x+c.vx*along-c.vz*cross;c.strikeZ=c.z+c.vz*along+c.vx*cross
        c.strikeSerial=(tonumber(c.strikeSerial) or 0)+1;c.flash=1
        c.nextStrike=5+waitRoll*16/(.45+c.charge)
      end
    end
    if c.age>=c.life then table.remove(cells,i) end
  end
  ambient=tostring(ambient or Types.DEFAULT)
  local okF,F=pcall(V.require,"Fronts")
  local localSystem=(okF and F and F.systemFor and F.systemFor(mapId)) or nil

  -- V104 WORLD-SIMULATION ADMISSION
  --
  -- There is no longer an either/or choice between "the weather for this region"
  -- and approaching systems. The current regional spell is merely one persistent
  -- world source among several candidates. A rain source may therefore coexist
  -- with another rain source, snow, hail or a gale from a neighbouring region.
  -- Only one source is admitted per cadence to keep streaming bounded; existing
  -- cells keep moving independently and are never replaced when a region rerolls.
  local function alreadyAdmitted(sys,weather)
    local key=sys and sys.sourceKey or nil
    for i=1,#cells do
      local c=cells[i]
      if key then
        if c.sourceKey==key then return true end
      elseif c.weather==weather and tostring(c.source or "")~="embedded" then
        return true
      end
    end
    return false
  end

  trackingThisWorld=C._S660WorldStormTrial
  if C._S660WorldStormTrial then
    if ok and S and S.bindStorms660 and okF and F.REGIONS then
      tracks().survey(F,S,S.bindStorms660(C))
    end
    if dt>0 and streamSources~=false and #cells<MAX_CELLS and elapsed-lastSpawn>=AMBIENT_MIN_SPAWN then
      local T=tracks()
      -- Adopt active legacy sources on a live toggle. Never double-admit one.
      for _,c in ipairs(cells) do
        local st=okF and F.state and F.state[c.sourceRegion]
        if st and st.system and st.system.sourceKey==c.sourceKey then T.remember(c) end
      end
      local sys,ax,az=T.nextSource(F,ok and S or nil,spatial)
      lastSpawn=elapsed
      if sys then spawn(sys.weather,ax,az,lifetimeScale,sys) end
    end
  elseif streamSources~=false and #cells<MAX_CELLS then
    local cadence=(spatial(ambient) and AMBIENT_MIN_SPAWN or FRONT_MIN_SPAWN)
    if elapsed-lastSpawn>cadence then
      local admitted=false
      -- The local regional source gets first consideration because it is the
      -- closest scheduled air mass, but edge-lane spawn geometry is still free
      -- to miss the observer entirely. It is NOT a local-weather command.
      if spatial(ambient) and not alreadyAdmitted(localSystem,ambient) then
        admitted=spawn(ambient,x,z,lifetimeScale,localSystem or "local-front")~=nil
      end

      -- Whether or not the local region is itself rainy, neighboring world
      -- systems remain eligible. This is what permits two simultaneous storms
      -- or mixed systems to occupy different parts of the visible world.
      if not admitted then
        local list,n=nil,0
        if okF and F and F.approachingSystems then list,n=F.approachingSystems(mapId,nil,4) end
        if (not list or n==0) and okF and F and F.approachingWeather then
          local incoming=F.approachingWeather(mapId)
          if incoming and spatial(incoming) then list={{weather=incoming,sourceKey=nil,worldOwned=false}};n=1 end
        end
        for j=1,n do
          local sys=list[j];local incoming=sys and sys.weather
          if incoming and spatial(incoming) and not alreadyAdmitted(sys,incoming) then
            if spawn(incoming,x,z,lifetimeScale,sys) then admitted=true;break end
          end
        end
      end
    end
  end
  -- S23: cloud evolution belongs to this world-owned StormCell tick, NOT
  -- to sky draw or camera visibility. StormCells.update is Fronts-only.
  local CB,cloudTime=frontCloudWorldContext()
  -- The Fronts world can restore before DramalessAtmos publishes its private
  -- GPU namespace. Restore the saved catalogue on the first actual 3-D tick,
  -- BEFORE worldTick, without resetting owner identities or simulation time.
  if CB and cloudEvolutionRestorePending and CB.restore then
    CB.restore(cloudTime or elapsed)
    cloudEvolutionRestorePending=false
  end
  if CB and CB.worldTick then
    local wx,wz,ws=wind()
    CB.worldTick(cells,cloudTime or elapsed,{x=wx,z=wz,strength=ws})
  end
  C.sampleInto(x,z,current,ambient)
  return current
end
-- Shared render/audio projection of one persistent StormCell. This is the one
-- owner for lifecycle-scaled ellipse geometry consumed by DistantWeather and
-- future cloud LOD/debug passes. Fill caller-owned storage to avoid allocations.
function C.renderDescriptorInto(c,x,z,out)
  if type(c)~="table" then return nil end
  out=out or {}
  x,z=tonumber(x) or 0,tonumber(z) or 0
  local amp,lifeRadius,stage,u=refreshLife(c)
  local vx,vz=tonumber(c.vx) or 1,tonumber(c.vz) or 0
  local vl=math.sqrt(vx*vx+vz*vz);if vl>.001 then vx,vz=vx/vl,vz/vl else vx,vz=1,0 end
  local rx=math.max(1,(tonumber(c.rx) or 1)*lifeRadius);local rz=math.max(1,(tonumber(c.rz) or 1)*lifeRadius)
  local dx,dz=(tonumber(c.x) or 0)-x,(tonumber(c.z) or 0)-z;local dist=math.sqrt(dx*dx+dz*dz)
  local radius
  if dist<=.001 then radius=math.max(rx,rz) else
    local ux,uz=dx/dist,dz/dist;local along=ux*vx+uz*vz;local cross=-ux*vz+uz*vx
    local denom=math.sqrt((along/rx)^2+(cross/rz)^2);radius=(denom<=.000001) and math.max(rx,rz) or 1/denom
  end
  out.cellId,out.cloudID,out.seed=c.id,c.id,cloudSeed(c)
  out.sourceKey,out.sourceRegion,out.worldOwned=c.sourceKey,c.sourceRegion,c.worldOwned==true
  out.x,out.z=tonumber(c.x) or 0,tonumber(c.z) or 0;out.vx,out.vz=vx,vz
  out.rx,out.rz=rx,rz;out.distance,out.radius=dist,radius
  out.edge,out.insideDepth=math.max(0,dist-radius),math.max(0,radius-dist)
  out.bankX,out.bankZ=out.x+vx*rx,out.z+vz*rx
  out.systemRegime=nil;out.cloudFootprintCross=nil;out.cloudFootprintAlong=nil
  if (c._s547RegionalSize or C._S420RegionalStormTrial==true) and c._s420Regime and not c._s420Regime.legacy then
    -- Stationary regional canopy is centred on its persistent weather source.
    -- The original marching leading-edge presentation remains for fronts.
    if C._S660WorldStormTrial then
      if c._s420Regime.settled then out.bankX,out.bankZ=out.x,out.z end
    else
      out.bankX,out.bankZ=Regional420.cloudAnchor(c._s420Regime,c)
    end
    out.systemRegime=c._s420Regime.kind
    out.cloudFootprintCross=2*rz*(c._s420Regime.cloudOverhang or 1)
    out.cloudFootprintAlong=2*rx*(c._s420Regime.cloudOverhang or 1)
  end
  -- S593: existing cloud-only reach upper envelope, derived from persistent
  -- source dimensions and velocity. Render support may use it, never rain state.
  out.cloudReachMax=math.max(cloudReachFor(c,1,0),cloudReachFor(c,0,1))
  out.amp,out.lifeU,out.lifeRadius,out.stage=amp,u,lifeRadius,stage
  out.cloudPart=cloudPartFor(c,amp,u)
  out._s608Visual=nil
  local decay608=V.require('CloudDecay608')
  if decay608._S608FrontErosionTrial then
    local visual=decay608.frontVisual(c,out)
    visual.part=out.cloudPart
    -- A travelling S660 line's physical bank follows its shrinking rain
    -- radius. Hold the S608 visual anchor at the mature leading edge too,
    -- otherwise the full-size cloud retreats through its own moving source.
    if u>.72 and C._S660WorldStormTrial and out.systemRegime and not c._s420Regime.settled then
      visual.bankX,visual.bankZ=out.x+vx*visual.rx,out.z+vz*visual.rx
    end
    out._s608Visual=visual
  end
  out.cloudBuild=cloudBuildFor(c);out.cloudFormationSeconds=tonumber(c.cloudFormationSeconds) or ((CLOUD_FORM_MIN+CLOUD_FORM_MAX)*.5)
  out.lifecycle=visualLifecycle(u);out.sizeClass=c.sizeClass or "regional"
  -- Observer sample of the SAME coarse storm structure used by precipitation.
  local odx,odz=x-out.x,z-out.z
  local along=odx*vx+odz*vz;local cross=-odx*vz+odz*vx
  C.structureInto(c,along/rx,cross/rz,amp,out)
  -- Publish canonical world-space anchors for the SAME coarse anatomy. These
  -- are derived from the persistent StormCell basis; they are not a second
  -- precipitation/electrical map. Distant precipitation and cloud illumination
  -- can therefore originate under the visible storm structure instead of the
  -- generic leading-edge midpoint.
  local function worldPoint(nx,nz)
    local ax=out.x+vx*(nx*rx)-vz*(nz*rz)
    local az=out.z+vz*(nx*rx)+vx*(nz*rz)
    return ax,az
  end
  -- V10R267 QA: publish the same organized-front leading updraft used by
  -- structureInto so cloud, precipitation relief and storm accessories share
  -- one canonical world-space anatomy.
  local organizedCold=(tostring(c.frontType or "")=="cold")
    and (tostring(c.sizeClass or "")=="synoptic" or tostring(c.sizeClass or "")=="broad")
  local upAlong=organizedCold and .42 or -.08
  out.updraftX,out.updraftZ=worldPoint(upAlong,-.10)
  out.downdraftX,out.downdraftZ=worldPoint(.12,.08)
  out.rainX,out.rainZ=worldPoint(.10,.08)
  -- Leading hydrometeor edge. The rain core itself is centred farther back in
  -- the storm, but the first visible precipitation should advance beneath the
  -- incoming shelf/anvil rather than materialize around the player after cloud
  -- coverage is already overhead. This point remains owned by the same cell.
  out.precipEdgeX,out.precipEdgeZ=worldPoint(.70,.08)
  out.hailX,out.hailZ=worldPoint(-.02,.10)
  out.electricalX,out.electricalZ=worldPoint(-.05,.01)
  if c._s660Track and C._S660WorldStormTrial then out.electricalX,out.electricalZ=out.updraftX,out.updraftZ end
  if C.rainbands667(c) and (c.flash or 0)>0 and c.strikeX and c.strikeZ then
    out.electricalX,out.electricalZ=c.strikeX,c.strikeZ
  end
  out.clearSlotX,out.clearSlotZ=worldPoint(.34,-.38)
  out.precipX,out.precipZ=out.rainX,out.rainZ
  return out
end
-- S149 PRIVATE E1: one read-only StormCell material-space authority.
-- This is a coordinate/material sampler, NOT another weather manager, cloud
-- identity, save channel, source texture or precipitation simulation. Existing
-- update/persist paths and the authoritative rain footprint remain untouched.
-- Normalized x=along direction of travel, z=across it, y=shared volume height.
-- Pass the actual authored rain-root/anvil vertical bounds; never create an
-- unrelated vertical offset for VDB, Cb, Ns, or the hydrometeors.
function C.materialFrameInto(c,baseY,topY,out)
  if type(c)~='table' then return nil end
  out=out or {}
  local amp,lifeRadius,stage,u=refreshLife(c)
  local vx,vz=tonumber(c.vx) or 1,tonumber(c.vz) or 0
  local vl=math.sqrt(vx*vx+vz*vz)
  if vl>.000001 then vx,vz=vx/vl,vz/vl else vx,vz=1,0 end
  local low=tonumber(baseY) or 0
  local high=tonumber(topY) or low+1
  if high<=low then return nil end
  out.stableOwnerId=tonumber(c.id)
  out.sourceKey=tostring(c.sourceKey or '')
  out.field8SourceId=cloudSeed(c) -- test binds actual catalogue Field 8 separately
  out.x,out.z=tonumber(c.x) or 0,tonumber(c.z) or 0
  out.dirX,out.dirZ=vx,vz
  out.crossX,out.crossZ=-vz,vx
  out.rx=math.max(1,(tonumber(c.rx) or 1)*lifeRadius)
  out.rz=math.max(1,(tonumber(c.rz) or 1)*lifeRadius)
  out.baseY,out.topY=low,high
  out.lifeU,out.lifeAmp,out.stage=u,amp,stage
  out.precipMaturity=precipMaturityFor(c)
  out.organizedCold=(c.frontType=='cold' and (c.sizeClass=='broad' or c.sizeClass=='synoptic'))
  return out
end

-- S149 offline/native QA oracle. Same parent footprint + structureInto as
-- the existing local weather channel, not a second rain system. Liquid/ice
-- are material SUPPORT channels; this function does not mint cloud density.
function C.materialSupportInto(c,x,y,z,baseY,topY,out)
  out=out or {}
  local f=C.materialFrameInto(c,baseY,topY,out)
  if not f then return nil end
  local dx=(tonumber(x) or 0)-f.x
  local dz=(tonumber(z) or 0)-f.z
  local along=(dx*f.dirX+dz*f.dirZ)/f.rx
  local cross=(dx*f.crossX+dz*f.crossZ)/f.rz
  local h=clamp(((tonumber(y) or 0)-f.baseY)/(f.topY-f.baseY),0,1)
  local structure={}
  C.structureInto(c,along,cross,f.lifeAmp,structure)
  local distance=math.sqrt(along*along+cross*cross)
  local edge=1-smooth(clamp((distance-.36)/.64,0,1))
  local rain=clamp(edge^1.55*clamp(.58+.58*structure.rainFootprint-.30*structure.clearSlot,.34,1.12)*f.lifeAmp*f.precipMaturity,0,1)
  if C._S660WorldStormTrial then
    rain=influence(c,tonumber(x) or 0,tonumber(z) or 0,pointScratch).precip
  end
  out.u,out.v,out.h=along,cross,h
  out.updraft,out.clearSlot=structure.updraft,structure.clearSlot
  out.precipitationSupport=rain
  -- The cloud material channels preserve real vertical depth. They are not
  -- rendered density on their own; the source VDB/Ns sampler must provide it.
  out.cloudLiquid=clamp((.27+.68*math.max(rain,structure.updraft))*(1-smooth(clamp((h-.55)/.42,0,1))),0,1)
  out.cloudIce=clamp((.25+.75*structure.updraft)*smooth(clamp((h-.48)/.48,0,1)),0,1)
  return out
end

-- S169: expose the composition through the SAME existing StormCell.
-- This is a descriptor for future cloud rendering, NOT extra cells, weather
-- simulation, light or particle ownership. Kept separate from hotpoint samplers.
function C.stormCompositionInto(c,out)
  return Recipe.intoCell(c,out)
end
-- S169: seed-origin macro phenotype consumed only by the opt-in Field8 3D
-- source test. Existing CloudShapeGenome (not a second cloud generator) owns
-- these trait values. Cache by immutable StormCell birth coords/seed; neither
-- camera nor rendering time can regenerate a different genetic identity.
function C.cloudMorphologyInto(c,out)
  if type(c)~='table' then return nil end
  local seed=cloudSeed(c)
  local anchorX=math.floor((tonumber(c.targetX) or tonumber(c.x) or 0)/180)
  local anchorZ=math.floor((tonumber(c.targetZ) or tonumber(c.z) or 0)/180)
  local rec=c._s169MorphCache
  if not rec or rec.seed~=seed or rec.x~=anchorX or rec.z~=anchorZ then
    local ok,G=pcall(V.require,'CloudShapeGenome')
    if not (ok and G and G.derive) then return nil end
    local genome=G.derive(anchorX,anchorZ,seed)
    rec={seed=seed,x=anchorX,z=anchorZ,
      width=genome.width,depth=genome.depth,height=genome.height,
      towerLean=genome.towerLean,branch=genome.branchCode,
      anvil=genome.anvilSpread,gap=genome.gapCode,
      asymmetry=genome.asymmetry}
    c._s169MorphCache=rec
  end
  out=out or {}
  for k,v in pairs(rec) do out[k]=v end
  out.ownerId=c.id;out.recipeId=c.recipeId
  return out
end
function C.recipeFor(c) return c and c.recipeId or nil end
function C.cloudSeed(c) return cloudSeed(c) end
function C.visualLifecycle(c) local _,_,_,u=refreshLife(c);return visualLifecycle(u),u end

function C.sampleInto(x,z,out,ambient)
  out=out or {};for k in pairs(out) do out[k]=nil end
  if not enabled then
    out.strength,out.precip,out.cloud,out.core,out.edge=0,0,0,0,0
    out.weather=nil;out.cloudWeather=nil;out.stage="disabled";out.distance=1e9;out.ambient=ambient
    return out
  end
  local bestP,bestC=0,0;local best=nil;local cloudWeather=nil
  local cloudStage,cloudDistance,cloudCellId,cloudX,cloudZ,cloudRx,cloudRz=nil,1e9,nil,nil,nil,nil,nil
  local cloudSourceKey,cloudSourceRegion,cloudWorldOwned=nil,nil,false
  for i=1,#cells do
    local q=influence(cells[i],x,z,scratch)
    if q.cloud>bestC then
      bestC=q.cloud;cloudWeather=cells[i].weather;cloudStage=q.stage;cloudDistance=q.distance;cloudCellId=q.cellId
      cloudX,cloudZ,cloudRx,cloudRz=q.x,q.z,q.rx,q.rz
      cloudSourceKey,cloudSourceRegion,cloudWorldOwned=cells[i].sourceKey,cells[i].sourceRegion,cells[i].worldOwned==true
    end
    if q.precip>bestP then bestP=q.precip;best=cells[i]
      for k,v in pairs(q) do out[k]=v end
    end
  end
  if best then
    -- An older cell can legitimately have no source. pairs(q) skips nil
    -- fields, so clear any weaker contender's identity before S661 matches it.
    out.sourceKey,out.sourceRegion=best.sourceKey,best.sourceRegion
  else
    out.strength,out.precip,out.core,out.edge=0,0,0,0;out.cloud=bestC;out.weather=nil;out.stage=cloudStage or "none";out.distance=cloudDistance
  end
  out.cloud=math.max(tonumber(out.cloud) or 0,bestC);out.cloudWeather=cloudWeather
  out.cloudStage,out.cloudDistance,out.cloudCellId=cloudStage,cloudDistance,cloudCellId
  out.cloudX,out.cloudZ,out.cloudRx,out.cloudRz=cloudX,cloudZ,cloudRx,cloudRz
  out.cloudSourceKey,out.cloudSourceRegion,out.cloudWorldOwned=cloudSourceKey,cloudSourceRegion,cloudWorldOwned
  out.ambient=ambient
  return out
end
function C.sampleAt(x,z,ambient) return C.sampleInto(x,z,{},ambient) end
function C.peek() return current end
-- Local cold-pool surge normal to the curved S667 shelf. Use the material
-- ellipse, not the visual crop. WindEngine adds this to surface flow only.
function C.gust667(state)
  if not C._S667RainbandTrial or not enabled or state.pinnedBy~='front_physical'
      or state._wasIndoors or not state._worldX or not state._worldZ
      or (state.directorAllows and not state.directorAllows('wind')) then return end
  local q=current
  local id,key,weather
  if (q.precip or 0)>.008 then
    if state._cellWeather~=q.weather or state._frontLocalWeather~=q.weather then return end
    id,key,weather=q.cellId,q.sourceKey,q.weather
  elseif state._frontLocalWeather==Types.DEFAULT then
    id,key,weather=q.cloudCellId,q.cloudSourceKey,q.cloudWeather
  end
  if weather~='STORM' and weather~='THUNDERSNOW' then return end
  for _,c in ipairs(cells) do
    if c.id==id and c.sourceKey==key and c.weather==weather and C.rainbands667(c) then
      local amp,scale=lifeProfile(c)
      local dx,dz=state._worldX-c.x,state._worldZ-c.z
      local x=(dx*c.vx+dz*c.vz)/(scale*c.rx)
      local z=(dz*c.vx-dx*c.vz)/(scale*c.rz)-.08
      local edge=.70-.48*z*z
      local surge=smooth((.22-math.abs(x-edge))/.18)*smooth((.84-math.abs(z))/.36)
      local slope=.96*z*c.rx/c.rz
      local force=.66*surge*amp*precipMaturityFor(c)/math.sqrt(1+slope*slope)
      return (c.vx-slope*c.vz)*force,(c.vz+slope*c.vx)*force,key
    end
  end
end
function C.isSpatialWeather(id) return spatial(id) end
function C.effectiveWeather(ambient,x,z)
  if C._S660WorldStormTrial then
    -- The influence scratch belongs to sampleInto, never its result. A dry
    -- local forecast can be crossed by a wet source from another region.
    local q=C.sampleAt(x,z,ambient)
    if q.weather and q.precip>.008 then return q.weather,q.precip,q end
    if V.require("RegionalWeather555").dryAir(ambient) then return ambient,1,q end
    return Types.DEFAULT,0,q
  end
  if not spatial(ambient) then return ambient,1,current end
  -- scratch is the per-cell temporary. Never let the next cell (or query)
  -- overwrite the winning sample returned to a caller.
  local q=C.sampleAt(x,z,ambient)
  if q.weather and q.precip>.012 then return q.weather,q.precip,q end
  return Types.DEFAULT,0,q
end
function C.rescaleRemaining(oldScale,newScale)
  oldScale=tonumber(oldScale) or 1;newScale=tonumber(newScale) or 1;if oldScale<=0 or newScale<=0 then return end
  local ratio=newScale/oldScale
  for i=1,#cells do
    local c=cells[i]
    local remain=math.max(0,c.life-c.age)
    c.life=c.age+remain*ratio
    if c._s660Track then c.maxLife=c.life end
    refreshLife(c)
  end
end
function C.cells() return cells end
-- A style change pauses this world's physical clock. Hide the cells from
-- all presentation queries, but keep their exact positions and ages.
-- An explicit Director disable still clears its sources.
function C.suspendForStyle()
  if not enabled then return end
  suspended={cells=cells,tracked=trackingThisWorld}
  cells={};enabled=false
  current={strength=0,precip=0,cloud=0,core=0,edge=0,weather=nil,stage="disabled",distance=1e9}
end
function C.setEnabled(v)
  local on=(v~=false)
  if suspended then
    cells=suspended.cells;suspended=nil;enabled=true
    if on then return true end
  end
  if on==enabled then return false end
  enabled=on
  if not enabled then
    cells={};current={strength=0,precip=0,cloud=0,core=0,edge=0,weather=nil,stage="disabled",distance=1e9};lastSpawn=elapsed
    if tracks660 then tracks660.reset() end
  else
    -- Fresh spatial weather after re-enable; never resurrect a stale hidden cell.
    lastSpawn=elapsed-999
  end
  return true
end
function C.enabled() return enabled end
function C.stats() local p=C.peek();return {cells=#cells,strength=p.strength or 0,cloud=p.cloud or 0,stage=p.stage,weather=p.weather,enabled=enabled,memory="bounded"} end
function C.reset()
  trackingThisWorld=false
  if suspended then suspended=nil;enabled=true end
  cells={};nextId=1;elapsed=0;lastSpawn=0
  current={strength=0,precip=0,cloud=0,core=0,edge=0,weather=nil,stage="none",distance=1e9}
  lastEpoch=0;worldRestoreAttempted=false;cloudEvolutionRestorePending=false
  if tracks660 then tracks660.reset() end
end
function C.persist()
  -- S30: the save bucket may have changed after an earlier title-screen or
  -- previous-slot restore. Do not overwrite nonempty world data until that
  -- EXACT new snapshot has been loaded by StormCells.restore().
  local previous=mod.save:get('frontCbEvolutionS23',nil)
  local storms=mod.save:get('stormCellsV1',nil)
  if (type(previous)=='string' and previous~='' and
        previous~=admittedCloudSnapshot) or
     (type(storms)=='string' and storms~='' and
        storms~=admittedStormSnapshot) then return end
  if cloudEvolutionRestorePending and type(previous)=='string' and previous~='' then return end
  pcall(function()
    local rows={}
    local source=suspended and suspended.cells or cells
    for i=1,#source do
      local c=source[i]
      local cols={c.id,c.weather,c.x,c.z,c.rx,c.rz,c.age,c.life,c.vx,c.vz,c.speed,c.phase or 0,c.targetX or c.x,c.targetZ or c.z,c.reachedTarget and 1 or 0,c.charge or 0,c.flash or 0,c.strikeSerial or 0,c.strikeX or "",c.strikeZ or "",c.nextStrike or 6,c.source or "persisted",c.sizeClass or "regional",c.speedMul or 1,c.maxLife or c.life,c.contactAge or "",c.trajectoryLocked==false and 0 or 1,c.frontType or "",cloudSeed(c),c.cloudFormationSeconds or ((CLOUD_FORM_MIN+CLOUD_FORM_MAX)*.5),c.sourceKey or "",c.sourceRegion or "",c.worldOwned and 1 or 0,c.recipeId or ""}
      -- Exact S200 save layout while the experimental air-mass model is OFF.
      -- Extra source-owned climate columns are written ONLY in its private trial.
      if WorldAtmosphere.enabled() then
        cols[#cols+1]=c.sourceShear or ""
        cols[#cols+1]=c.sourceTemperature or ""
      end
      -- A trailing text token is safe for readers that only know the numeric
      -- climate columns. Reading by value also supports saves with those columns.
      if c._s660Track then
        for j,v in ipairs(cols) do if type(v)=="number" then cols[j]=("%.17g"):format(v) end end
        cols[#cols+1]="s660-track-v1"
      end
      if c._s547RegionalSize then cols[#cols+1]="s547-regional-v1" end
      rows[#rows+1]=table.concat(cols,",")
    end
    if C._S660WorldStormTrial or (suspended and suspended.tracked) then tracks().append(rows,elapsed,lastSpawn,nextId) end
    mod.save:set("stormCellsV1",table.concat(rows,";"))
    local CB=frontCloudWorldContext()
    if CB and CB.persist then CB.persist() end
    admittedStormSnapshot=mod.save:get('stormCellsV1',nil)
    admittedCloudSnapshot=mod.save:get('frontCbEvolutionS23',nil)
  end)
end
function C.restore()
  trackingThisWorld=C._S660WorldStormTrial
  if suspended then suspended=nil;enabled=true end
  cells={}
  if tracks660 or C._S660WorldStormTrial then
    tracks().reset()
    elapsed,lastSpawn,nextId,lastEpoch=0,0,1,0
    C.sampleInto(0,0,current)
  end
  worldRestoreAttempted=true
  admittedStormSnapshot=mod.save:get('stormCellsV1',nil)
  admittedCloudSnapshot=mod.save:get('frontCbEvolutionS23',nil)
  pcall(function()
    local s=mod.save:get("stormCellsV1",nil);if type(s)~="string" then return end
    local seen={}
    for row in s:gmatch("[^;]+") do
      if row:sub(1,6)=="@s660|" then
        if C._S660WorldStormTrial then
          local t,l,n=tracks().restore(row)
          if t then elapsed,lastSpawn,nextId=t,l,math.max(nextId,n) end
        end
      elseif not C._S660WorldStormTrial or (#cells<MAX_CELLS and #row<=4096) then
      local a={};for v in (row..","):gmatch("(.-),") do a[#a+1]=v end
      if #a>=11 and (not C._S660WorldStormTrial or tracks().validCell(a,seen)) then
        -- Canonical V95+ layout is seed(29), formation(30), sourceKey(31),
        -- sourceRegion(32), worldOwned(33). A short-lived internal continuation
        -- accidentally duplicated the seed at 31 and shifted source metadata by
        -- one; accept that 34-field shape too so QA/dev saves remain recoverable.
        local duplicatedSeed=(#a>=34 and tonumber(a[31])~=nil)
        local sourceIndex=duplicatedSeed and 32 or 31
        local c={id=tonumber(a[1]) or nextId,weather=a[2],x=tonumber(a[3]) or 0,z=tonumber(a[4]) or 0,rx=tonumber(a[5]) or 700,rz=tonumber(a[6]) or 1100,age=tonumber(a[7]) or 0,life=tonumber(a[8]) or 420,vx=tonumber(a[9]) or 1,vz=tonumber(a[10]) or 0,speed=tonumber(a[11]) or 2.6,phase=tonumber(a[12]) or ((tonumber(a[1]) or nextId)*1.731),targetX=tonumber(a[13]) or tonumber(a[3]) or 0,targetZ=tonumber(a[14]) or tonumber(a[4]) or 0,reachedTarget=tonumber(a[15])==1,charge=tonumber(a[16]) or 0,flash=tonumber(a[17]) or 0,strikeSerial=tonumber(a[18]) or 0,strikeX=tonumber(a[19]),strikeZ=tonumber(a[20]),nextStrike=tonumber(a[21]) or 6,source=a[22] or "persisted",sizeClass=a[23] or "regional",speedMul=tonumber(a[24]) or 1,maxLife=tonumber(a[25]),contactAge=tonumber(a[26]),trajectoryLocked=(a[27]==nil or a[27]=="" or tonumber(a[27])~=0),frontType=(a[28] and a[28]~="") and a[28] or frontTypeFor(a[2]),cloudSeed=tonumber(a[29]),cloudFormationSeconds=tonumber(a[30]) or ((CLOUD_FORM_MIN+CLOUD_FORM_MAX)*.5),sourceKey=(a[sourceIndex] and a[sourceIndex]~="") and a[sourceIndex] or nil,sourceRegion=(a[sourceIndex+1] and a[sourceIndex+1]~="") and a[sourceIndex+1] or nil,worldOwned=tonumber(a[sourceIndex+2])==1,sourceShear=tonumber(a[sourceIndex+4]),sourceTemperature=tonumber(a[sourceIndex+5])};
        -- Saved recipe ID is immutable during ordinary storm lifetime. Old
        -- 33-field saves derive a stable fallback from their original cloudSeed.
        local priorRecipe=a[sourceIndex+3]
        if priorRecipe and priorRecipe~='' and Recipe.get(priorRecipe) then
          c.recipeId=priorRecipe
        else
          local ch=(Types.get(c.weather) or {}).ch or {}
          c.recipeId=Recipe.choose(c.weather,c.cloudSeed or cloudSeedValues(c.id,c.phase),{
            rain=ch.rain,snow=ch.snow,hail=ch.hail,strike=ch.strike,
            sand=ch.sand,ash=ch.ash,sizeClass=c.sizeClass,
            shear=c.sourceShear,temperature=c.sourceTemperature,
          })
        end
        c.cloudSeed=c.cloudSeed or cloudSeedValues(c.id,c.phase)
        c._s547RegionalSize=a[#a]=="s547-regional-v1" or nil
        if c.worldOwned and c.sourceKey and (a[#a]=="s660-track-v1" or a[#a-1]=="s660-track-v1") then
          c._s660Track=true
        end
        if (c._s547RegionalSize or C._S420RegionalStormTrial==true) and c.worldOwned and c.sourceKey then
          c._s420Regime=Regional420.profile(c.sourceKey,0,(Types.get(c.weather) or {}).ch)
        end
        c.maxLife=c.maxLife or (c.life+720);local vl=math.sqrt(c.vx*c.vx+c.vz*c.vz);if vl>.001 then c.vx,c.vz=c.vx/vl,c.vz/vl else c.vx,c.vz=1,0 end;refreshLife(c);cells[#cells+1]=c;nextId=math.max(nextId,(tonumber(a[1]) or 0)+1)
      end
      end
    end
  end)
  local CB,cloudTime=frontCloudWorldContext()
  if CB and CB.restore then
    CB.restore(cloudTime or 0)
    cloudEvolutionRestorePending=false
  else
    local raw=mod.save:get('frontCbEvolutionS23',nil)
    cloudEvolutionRestorePending=type(raw)=='string' and raw~=''
  end
end
return C
