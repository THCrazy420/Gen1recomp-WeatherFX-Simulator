local V = ...

local Surface = {}
local ChunkSim = V.require("ChunkSim")
local MaterialSystem = V.require("MaterialSystem")

local sim = ChunkSim.new({chunkSize=256,activeRadius=2,sleepRadius=5})
local tileSize=16
local lastX,lastZ=0,0
local accum=0
local compactAccum=0
local _FlatWorld=nil
local _WeatherLightingState=nil
local MATERIAL_IDS={soil=1,grass=2,stone=3,pavement=4,roof=5,wood=6,metal=7,sand=8,water=9,ice=10}
local ID_MATERIAL={}; for k,v in pairs(MATERIAL_IDS) do ID_MATERIAL[v]=k end

local function unpackChunk(chunk)
  local packed=chunk and chunk.data and chunk.data.__packed
  if type(packed)~="table" then return end
  chunk.data={}
  -- Internal sleeping-chunk format. Rime is distinct from ordinary frost:
  -- `rime` is freezing-fog accretion and rimeX/Z preserve the incident wind
  -- direction that built it. EnvironmentPersistence serializes unpacked rows,
  -- so changing this private stride does not invalidate older save snapshots.
  local stride=15
  for i=1,#packed,stride do
    local c={x=packed[i],z=packed[i+1],wet=packed[i+2],snow=packed[i+3],leaves=packed[i+4],scorch=packed[i+5],ice=packed[i+6],temp=packed[i+7],puddle=packed[i+8],mud=packed[i+9],frost=packed[i+10],rime=packed[i+11],rimeX=packed[i+12],rimeZ=packed[i+13],material=ID_MATERIAL[packed[i+14]] or "soil"}
    chunk.data[tostring(c.x)..":"..tostring(c.z)]=c
  end
end

local function packChunk(chunk)
  if not chunk or chunk.active or not chunk.data or chunk.data.__packed then return 0 end
  local flat={}; local n=0
  for k,c in pairs(chunk.data) do
    if k~="__packed" and type(c)=="table" then
      n=n+1; local b=#flat
      flat[b+1],flat[b+2]=c.x,c.z; flat[b+3],flat[b+4],flat[b+5]=c.wet or 0,c.snow or 0,c.leaves or 0
      flat[b+6],flat[b+7],flat[b+8]=c.scorch or 0,c.ice or 0,c.temp or 0
      flat[b+9],flat[b+10],flat[b+11]=c.puddle or 0,c.mud or 0,c.frost or 0
      flat[b+12],flat[b+13],flat[b+14]=c.rime or 0,c.rimeX or 0,c.rimeZ or 0
      flat[b+15]=MATERIAL_IDS[MaterialSystem.normalize(c.material)] or 1
    end
  end
  if n>0 then chunk.data={__packed=flat} end
  return n
end

local function clamp01(v) if v<0 then return 0 elseif v>1 then return 1 end return v end
local _WeatherState=nil
local _CelestialEngine=nil
local _Settings=nil
local _WindFlow=nil
local _WeatherWorldSpace=nil
local _rimeScratch={}
local function directorEnvironmentAllowed()
  if not _WeatherState then
    local ok,m=pcall(V.require,"WeatherState")
    if ok and m then _WeatherState=m end
  end
  if _WeatherState and _WeatherState.directorAllows then
    local ok,v=pcall(_WeatherState.directorAllows,"environment")
    if ok then return v~=false end
  end
  return true
end
local function settingsModule()
  if _Settings==nil then local ok,m=pcall(V.require,"Settings");_Settings=(ok and m) or false end
  return _Settings or nil
end
local function weatherStateModule()
  if not _WeatherState then local ok,m=pcall(V.require,"WeatherState");if ok and m then _WeatherState=m end end
  return _WeatherState
end
local function windFlowModule()
  if _WindFlow==nil then local ok,m=pcall(V.require,"WindFlow");_WindFlow=(ok and m) or false end
  return _WindFlow or nil
end
local function weatherWorldSpaceModule()
  if _WeatherWorldSpace==nil then local ok,m=pcall(V.require,"WeatherWorldSpace");_WeatherWorldSpace=(ok and m) or false end
  return _WeatherWorldSpace or nil
end
local function settingScale(method,default)
  local S=settingsModule();if S and type(S[method])=="function" then local ok,v=pcall(S[method]);if ok and tonumber(v) then return math.max(0,tonumber(v)) end end
  return default or 1
end

local function flatWorld()
  if _FlatWorld~=nil then return _FlatWorld or nil end
  local ok,m=pcall(V.require,"FlatWorldInteraction");_FlatWorld=(ok and m) or false;return _FlatWorld or nil
end
local function exposureAt(x,z)
  local F=flatWorld()
  if F and F.ready and F.ready() then
    if F.waterAt and F.waterAt(x,z) then return 0,true end
    if F.exposureAt then return clamp01(F.exposureAt(x,z)),false end
  end
  return 1,false
end

local function directLightNow()
  -- Material heating/drying is a receiver problem, not a raw celestial one.
  -- Prefer the shared *solar* receiver irradiance so an approaching Front can
  -- soften drying/melt before rain while moonlight never heats the surface.
  if _WeatherLightingState==nil then
    local ok,m=pcall(V.require,"WeatherLightingState");_WeatherLightingState=(ok and m) or false
  end
  if _WeatherLightingState and _WeatherLightingState.peek then
    local ok,q=pcall(_WeatherLightingState.peek)
    if ok and q and q.receiverSunIntensity~=nil then return clamp01(tonumber(q.receiverSunIntensity) or 0),q end
  end
  if _CelestialEngine==nil then
    local ok,m=pcall(V.require,"CelestialEngine");_CelestialEngine=(ok and m) or false
  end
  if _CelestialEngine and _CelestialEngine.state then
    local ok,q=pcall(_CelestialEngine.state)
    if ok and q then return clamp01(tonumber(q.directLight) or 0),q end
  end
  return 0,nil
end

local getCell

-- Freezing fog is a CONTACT weather, not only an airborne tint.  The renderer
-- already owns suspended supercooled droplets / sparse ice bloom, while this
-- seam feeds the existing persistent frost material on genuinely exposed world
-- cells.  No camera coordinates participate: cell identity is canonical world
-- X/Z and survives connected-map rebases through EnvironmentSurface persistence.
local function freezingFogRimeGate(atmo)
  atmo=atmo or {}
  local temp=tonumber(atmo.temperature) or 8
  local humidity=clamp01(tonumber(atmo.humidity) or 0)
  local visibility=clamp01(tonumber(atmo.visibility) or 1)
  local W=weatherStateModule()
  local named=false
  if W and W.isFogWeather then local ok,v=pcall(W.isFogWeather,W.id);named=ok and v==true end
  local lowVis=clamp01((.84-visibility)/.34)
  local fogPresence=math.max(named and 1 or 0,lowVis)
  local cold=clamp01((-temp)/10)
  local moist=clamp01((humidity-.62)/.38)
  return cold*moist*fogPresence
end
Surface._freezingFogRimeGate=freezingFogRimeGate

local function hashRime(cx,cz,salt)
  local n=math.sin(cx*71.31+cz*131.73+(salt or 0)*17.19)*43758.5453
  return n-math.floor(n)
end
local function rimeMaterial(q)
  if not q then return "soil" end
  if q.canopy then return "grass" end
  if q.roof then return "roof" end
  if q.solid then return "stone" end
  local c=tostring(q.class or ""):lower()
  if c:find("sand",1,true) then return "sand" end
  if c:find("road",1,true) or c:find("path",1,true) then return "pavement" end
  if c:find("grass",1,true) or c:find("plant",1,true) then return "grass" end
  return "soil"
end

local function seedFreezingFogRime(dt,x,z,atmo,gate)
  if gate<=.015 then return 0 end
  local F=flatWorld()
  if not (F and F.ready and F.ready() and F.sampleAt) then return 0 end
  local WF=windFlowModule();local flow=WF and WF.sampleAt and WF.sampleAt(x,z) or nil
  local WS=weatherWorldSpaceModule()
  local wx,wz=tonumber(flow and flow.x) or 0,tonumber(flow and flow.z) or 0
  local wl=math.sqrt(wx*wx+wz*wz);if wl<1e-5 then wx,wz,wl=.7071,.7071,1 end
  wx,wz=wx/wl,wz/wl
  local baseX=math.floor((tonumber(x) or 0)/tileSize)
  local baseZ=math.floor((tonumber(z) or 0)/tileSize)
  local seeded=0
  -- A 7x7 deterministic contact window is bounded (<=49 surface probes per
  -- quarter-second surface tick) and streams over canonical world cells.
  -- Structures/canopy are favoured because rime is recognized on exposed thin
  -- edges; open ground is admitted sparsely so the world never becomes snow-white.
  for dz=-3,3 do for dx=-3,3 do
    local cx,cz=baseX+dx,baseZ+dz
    local px,pz=(cx+.5)*tileSize,(cz+.5)*tileSize
    -- EnvironmentSurface lives in canonical WeatherWorldSpace; the live flat
    -- terrain classifier lives in the current render-root local frame. Convert
    -- only for the contact probe, while the persistent cell stays canonical.
    local lx,lz=px,pz
    if WS and WS.toLocal then local ok,a,b=pcall(WS.toLocal,px,pz);if ok then lx,lz=a,b end end
    local q=F.sampleAt(lx,lz,_rimeScratch,wx,wz)
    if q and not q.water then
      local exposure=clamp01(tonumber(q.windExposure) or 1)
      local feature=q.canopy and .96 or ((q.roof or q.solid) and .82 or .34)
      local admit=clamp01(feature*(.48+.52*exposure)*(.40+.60*gate))
      if hashRime(cx,cz,811)<admit then
        local c=getCell(px,pz,true)
        if c then
          c.material=rimeMaterial(q)
          -- Temperature still relaxes through the normal surface integrator;
          -- this is only a gentle contact nudge so newly exposed cells do not
          -- begin at the historical 0 C default while the air is deeply cold.
          local t=tonumber(atmo and atmo.temperature) or 0
          c.temp=(tonumber(c.temp) or 0)*.84+t*.16
          -- Rime is its own contact material. Do not fold it into `frost`:
          -- frost can form on clear radiatively-cooled nights, while rime here
          -- requires supercooled fog contact. Persist the deposition direction
          -- so an established fringe does not rotate when later wind veers.
          local growth=(.010+.040*gate)*dt*feature*(.58+.42*exposure)
          c.rime=clamp01((tonumber(c.rime) or 0)+growth)
          local ox,oz=tonumber(c.rimeX) or 0,tonumber(c.rimeZ) or 0
          local keep=clamp01((tonumber(c.rime) or 0)*.88)
          local nx,nz=ox*keep+wx*(1-keep),oz*keep+wz*(1-keep)
          local nl=math.sqrt(nx*nx+nz*nz)
          if nl>1e-5 then c.rimeX,c.rimeZ=nx/nl,nz/nl else c.rimeX,c.rimeZ=wx,wz end
          c._rimeTouched=true
          seeded=seeded+1
        end
      end
    end
  end end
  return seeded
end
Surface._seedFreezingFogRime=seedFreezingFogRime

local function cellKey(x,z)
  local lx=math.floor((tonumber(x) or 0)/tileSize)
  local lz=math.floor((tonumber(z) or 0)/tileSize)
  return tostring(lx)..":"..tostring(lz),lx,lz
end

getCell=function(x,z,create)
  local chunk=sim:at(x,z,create)
  if not chunk then return nil end
  if chunk.data and chunk.data.__packed then unpackChunk(chunk) end
  local k,lx,lz=cellKey(x,z); local c=chunk.data[k]
  if not c and create~=false then c={x=lx,z=lz,wet=0,snow=0,leaves=0,scorch=0,ice=0,temp=0,puddle=0,mud=0,frost=0,rime=0,rimeX=0,rimeZ=0,material="soil"}; chunk.data[k]=c end
  return c,chunk,k
end

function Surface.depositWet(x,z,amount,material,originX,originZ)
  if not directorEnvironmentAllowed() then return false end
  local exposure,water=exposureAt(x,z)
  if water or exposure<=.06 then return false end
  -- Voxel exposure is local. S661 deposits persist in WeatherWorldSpace,
  -- matching EngineRuntime.refreshSurface across connected map rebases.
  if originX and originZ then x,z=x+originX,z+originZ end
  local c=getCell(x,z,true); if not c then return false end
  if material then c.material=MaterialSystem.normalize(material) end
  local p=MaterialSystem.profile(c.material)
  local accumulationScale=settingScale("rainAccumulationScale",1)
  if accumulationScale<=0 then return false end
  local a=(tonumber(amount) or .08)*(1-(p.drainage or 0)*.28)*exposure*accumulationScale
  c.wet=clamp01((c.wet or 0)+a)
  if c.temp and c.temp<0 then c.ice=clamp01((c.ice or 0)+a*.35) end
  return true
end

function Surface.depositSnow(x,z,amount,material)
  if not directorEnvironmentAllowed() then return false end
  local exposure,water=exposureAt(x,z)
  if water then return false end
  local c=getCell(x,z,true); if not c then return false end
  if material then c.material=MaterialSystem.normalize(material) end
  local p=MaterialSystem.profile(c.material)
  local canopyFloor=.34
  local retained=math.max(canopyFloor,exposure)
  c.snow=clamp01((c.snow or 0)+(tonumber(amount) or .04)*(p.snowRetention or 1)*retained); c.wet=math.max(c.wet or 0,c.snow*.12)
  return true
end

function Surface.depositLeaves(x,z,amount)
  if not directorEnvironmentAllowed() then return false end
  local c=getCell(x,z,true); if not c then return end
  c.leaves=clamp01((c.leaves or 0)+(tonumber(amount) or .03))
end

function Surface.scorch(x,z,amount)
  local c=getCell(x,z,true); if not c then return end
  c.scorch=clamp01((c.scorch or 0)+(tonumber(amount) or .35)); c.snow=(c.snow or 0)*.2; c.wet=(c.wet or 0)*.65
end

function Surface.setTemperature(x,z,temp)
  local c=getCell(x,z,true); if c then c.temp=tonumber(temp) or 0 end
end

function Surface.setMaterial(x,z,material)
  local c=getCell(x,z,true); if c then c.material=MaterialSystem.normalize(material); return c.material end
end

function Surface.materialAt(x,z)
  local c=getCell(x,z,false); return MaterialSystem.normalize(c and c.material or "soil")
end

function Surface.sampleInto(x,z,out)
  out=out or {}; local c=getCell(x,z,false)
  out.wet=c and (c.wet or 0) or 0; out.snow=c and (c.snow or 0) or 0; out.leaves=c and (c.leaves or 0) or 0; out.scorch=c and (c.scorch or 0) or 0; out.ice=c and (c.ice or 0) or 0
  out.temp=c and (c.temp or 0) or 0; out.puddle=c and (c.puddle or 0) or 0; out.mud=c and (c.mud or 0) or 0; out.frost=c and (c.frost or 0) or 0
  out.rime=c and (c.rime or 0) or 0; out.rimeX=c and (c.rimeX or 0) or 0; out.rimeZ=c and (c.rimeZ or 0) or 0
  out.material=MaterialSystem.normalize(c and c.material or "soil")
  out.puddleIce=clamp01((out.puddle or 0)*(out.ice or 0)); out.puddleFrozen=out.puddleIce>=.18
  -- Lightweight material descriptors for the one authoritative puddle/ice renderer.
  -- These are derived from persistent surface state rather than a second ice sim.
  local ice=clamp01(out.ice or 0);local snow=clamp01(out.snow or 0);local frost=clamp01(out.frost or 0)
  local detail=settingScale("iceSurfaceDetailScale",.75)
  out.puddleClearIce=clamp01(out.puddleIce*(1-snow*.72)*(1-frost*.38))*detail
  out.puddleCloudyIce=clamp01(out.puddleIce*(.22+snow*.58+frost*.44))*detail
  out.puddleCracks=clamp01(out.puddleIce*(.18+math.min(1,math.abs(tonumber(out.temp) or 0)/12)*.42+(1-ice)*.28))*detail
  out.puddleMelt=(ice>.025 and clamp01((out.puddle or 0)*(1-ice)*1.55*clamp01(((tonumber(out.temp) or 0)+2)/9)) or 0)*detail
  return MaterialSystem.responseInto(out.material,out,out)
end
function Surface.sample(x,z) return Surface.sampleInto(x,z,{}) end

function Surface.update(dt,x,z,atmo)
  dt=math.max(0,tonumber(dt) or 0); lastX,lastZ=tonumber(x) or lastX,tonumber(z) or lastZ
  sim:updateCenter(lastX,lastZ); accum=accum+dt; compactAccum=compactAccum+dt
  if compactAccum>=4 then
    compactAccum=0
    for _,chunk in pairs(sim.chunks) do if not chunk.active then packChunk(chunk) end end
  end
  if accum<.25 then return end
  dt,accum=accum,0
  local temp=(atmo and tonumber(atmo.temperature)) or 10
  local humidity=(atmo and tonumber(atmo.humidity)) or .4
  local cloud=clamp01((atmo and tonumber(atmo.cloud)) or .2)
  local wind=clamp01((atmo and tonumber(atmo.wind)) or 0)
  local precip=clamp01((atmo and tonumber(atmo.precip)) or 0)
  local sun=directLightNow()
  local allowEnvironment=directorEnvironmentAllowed()
  local rimeGate=allowEnvironment and freezingFogRimeGate(atmo) or 0
  Surface._lastRimeGate=rimeGate
  Surface._lastRimeSeeded=seedFreezingFogRime(dt,lastX,lastZ,atmo,rimeGate)
  local freezeScale=settingScale("waterFreezingScale",1)
  local puddleGrowthScale=settingScale("puddleGrowthScale",1)
  local freezingRain=allowEnvironment and math.max(0,math.min(1,(atmo and tonumber(atmo.freezingRain)) or 0)) or 0
  sim:forActive(function(chunk)
    -- Sleeping chunks may have been compacted into __packed form. updateCenter()
    -- can wake one without routing through getCell(), so normalize the storage
    -- before the active simulation walks it. This preserves persistent surface
    -- memory across compact -> sleep -> wake cycles.
    if chunk.data and chunk.data.__packed then unpackChunk(chunk) end
    for k,c in pairs(chunk.data) do
      if type(c)=="table" then
        c.temp=tonumber(c.temp) or temp
      end
      local mp=MaterialSystem.profile(c.material)
      c.temp=c.temp*.92+temp*.08
      -- Puddles are persistent weather state, not an on/off decal. Solar load,
      -- wind and low cloud cover accelerate evaporation; overcast/humid weather
      -- preserves standing water. Frozen puddles do not evaporate out from
      -- underneath their ice sheet.
      local frozenHold=clamp01((c.ice or 0)*1.18)
      local sunDry=(.30+1.95*sun)*(1-.62*cloud)
      local windDry=1+.48*wind
      local precipHold=1-.88*precip
      local dry=math.max(0,.00135*(1-humidity)*dt*(1+math.max(0,c.temp)/22)*(mp.drainage or .5)*sunDry*windDry*precipHold*(1-.92*frozenHold))
      c.wet=math.max(0,(c.wet or 0)-dry)
      if c.temp>1 then c.snow=math.max(0,(c.snow or 0)-(.0015+.003*c.temp/20)*(1+.90*sun)*dt*(1.12-(mp.snowRetention or .7)*.35)) end
      if allowEnvironment and freezingRain>.02 and c.temp<2.2 then
        -- Freezing rain arrives as liquid, then builds a thin glaze fastest on
        -- low-heat hard materials. Existing wetness/puddles remain authoritative.
        c.ice=clamp01((c.ice or 0)+(.0024+.0065*freezingRain)*dt*(1-(mp.heat or .8)*.28)*freezeScale)
        c.wet=clamp01((c.wet or 0)+.0018*freezingRain*dt)
      elseif allowEnvironment and c.temp<0 and ((c.wet or 0)>.08 or (c.puddle or 0)>.04 or (c.snow or 0)>.04) then
        -- Standing puddles freeze materially faster than a merely damp surface;
        -- active snow cover helps pull a wet puddle through the final ice stage.
        local puddleBoost=.0012+clamp01(c.puddle or 0)*.0048+clamp01(c.snow or 0)*.0022
        c.ice=clamp01((c.ice or 0)+(.0018+puddleBoost)*dt*(1-(mp.heat or .8)*.22)*freezeScale)
      else
        -- Sunlight matters to thaw as well as temperature. Moonlight/direct-light
        -- values are too small to cause a daytime-rate thaw.
        local thawSun=(c.temp>0 and sun or 0)
        c.ice=math.max(0,(c.ice or 0)-(.0008+.0018*thawSun+.0006*math.max(0,c.temp)/10)*dt*(mp.heat or .8))
      end
      -- Derived environmental materials: puddles on low-porosity wet surfaces,
      -- mud on porous soil/grass, and frost whenever cold moisture is present.
      local puddleTarget=(c.wet or 0)>.58 and clamp01(((c.wet or 0)-.58)/.42)*(1-(mp.porosity or .5)) or 0
      -- Once a puddle freezes, retain its footprint until the ice thaws. This
      -- prevents snow/cold from deleting the puddle one frame before the frozen
      -- material becomes visible.
      puddleTarget=math.max(puddleTarget,(c.puddle or 0)*clamp01((c.ice or 0)*1.22))
      local mudTarget=((c.material=="soil" or c.material=="grass") and (c.wet or 0)>.40) and clamp01(((c.wet or 0)-.40)/.60) or 0
      local frostTarget=(allowEnvironment and c.temp<1 and ((c.wet or 0)>.05 or humidity>.72)) and clamp01((1-c.temp)/8)*math.max(.2,humidity) or 0
      local f=1-math.exp(-dt/2.5)
      local puddleNow=c.puddle or 0
      local pf=f
      if puddleTarget>puddleNow then pf=(puddleGrowthScale<=0) and 1 or (1-math.exp(-dt/(2.5/math.max(.08,puddleGrowthScale)))) end
      c.puddle=puddleNow+(puddleTarget-puddleNow)*pf; c.mud=(c.mud or 0)+(mudTarget-(c.mud or 0))*f; c.frost=(c.frost or 0)+(frostTarget-(c.frost or 0))*f
      if not c._rimeTouched then
        -- Once fog clears, rime remains as material memory and melts/erodes
        -- gradually. Warmth/direct sun dominate removal; cold dry air removes
        -- it slowly, which prevents camera/map/weather changes from erasing it.
        local warm=math.max(0,tonumber(c.temp) or 0)
        local rimeDecay=(.00055+.0018*sun+.0014*(1-humidity)+.0028*warm/8)*dt
        c.rime=math.max(0,(tonumber(c.rime) or 0)-rimeDecay)
      end
      c._rimeTouched=nil
      c.leaves=math.max(0,(c.leaves or 0)-.00016*dt)
      c.scorch=math.max(0,(c.scorch or 0)-.000035*dt)
      if c.wet<.001 and c.snow<.001 and c.leaves<.001 and c.scorch<.001 and c.ice<.001 and (c.puddle or 0)<.001 and (c.mud or 0)<.001 and (c.frost or 0)<.001 and (c.rime or 0)<.001 then chunk.data[k]=nil end
    end
  end)
end

function Surface.stats()
  local s=sim:stats(); local cells,packedChunks,rimeCells=0,0,0
  for _,c in pairs(sim.chunks) do
    if c.data and c.data.__packed then
      local q=c.data.__packed;cells=cells+math.floor(#q/15);packedChunks=packedChunks+1
      for i=1,#q,15 do if (tonumber(q[i+11]) or 0)>.01 then rimeCells=rimeCells+1 end end
    else for _,q in pairs(c.data or {}) do cells=cells+1;if type(q)=="table" and (tonumber(q.rime) or 0)>.01 then rimeCells=rimeCells+1 end end end
  end
  s.cells=cells; s.packedChunks=packedChunks; s.rimeCells=rimeCells; return s
end

function Surface.snapshot(limit)
  limit=math.max(1,tonumber(limit) or 512); local out={}
  for _,chunk in pairs(sim.chunks) do
    if chunk.data and chunk.data.__packed then
      local q=chunk.data.__packed
      for i=1,#q,15 do
        if #out>=limit then return out end
        out[#out+1]={x=q[i],z=q[i+1],wet=q[i+2],snow=q[i+3],leaves=q[i+4],scorch=q[i+5],ice=q[i+6],temp=q[i+7],puddle=q[i+8],mud=q[i+9],frost=q[i+10],rime=q[i+11],rimeX=q[i+12],rimeZ=q[i+13],material=ID_MATERIAL[q[i+14]] or "soil"}
      end
    else
      for _,c in pairs(chunk.data or {}) do
        if #out>=limit then return out end
        out[#out+1]={x=c.x,z=c.z,wet=c.wet,snow=c.snow,leaves=c.leaves,scorch=c.scorch,ice=c.ice,temp=c.temp,puddle=c.puddle,mud=c.mud,frost=c.frost,rime=c.rime,rimeX=c.rimeX,rimeZ=c.rimeZ,material=c.material}
      end
    end
  end
  return out
end

-- The rime renderer only needs five fields. Bound the number of cells
-- visited (including clear ground) exactly as snapshot(limit) does. Sleeping
-- chunks stay packed and the caller owns the reusable rows up to the count.
local function writeRime(out,n,x,z,rime,wx,wz)
  local row=out[n]
  if not row then row={};out[n]=row end
  row.x,row.z,row.rime,row.rimeX,row.rimeZ=x,z,rime,wx,wz
end
function Surface.collectRime(limit,threshold,out)
  local seen,n=0,0
  for _,chunk in pairs(sim.chunks) do
    local data=chunk.data
    local packed=data and data.__packed
    if packed then
      for i=1,#packed,15 do
        if seen>=limit then return n end
        seen=seen+1
        local rime=tonumber(packed[i+11]) or 0
        if rime>threshold then
          n=n+1
          writeRime(out,n,packed[i],packed[i+1],rime,packed[i+12],packed[i+13])
        end
      end
    elseif data then
      for _,c in pairs(data) do
        if seen>=limit then return n end
        seen=seen+1
        local rime=tonumber(c.rime) or 0
        if rime>threshold then
          n=n+1
          writeRime(out,n,c.x,c.z,rime,c.rimeX,c.rimeZ)
        end
      end
    end
  end
  return n
end

function Surface.restore(rows)
  if type(rows)~="table" then return false end
  sim=ChunkSim.new({chunkSize=256,activeRadius=2,sleepRadius=5})
  for i=1,#rows do
    local q=rows[i]
    if type(q)=="table" and q.x~=nil and q.z~=nil then
      local c=getCell((tonumber(q.x) or 0)*tileSize,(tonumber(q.z) or 0)*tileSize,true)
      if c then for _,k in ipairs({"wet","snow","leaves","scorch","ice","temp","puddle","mud","frost","rime","rimeX","rimeZ","material"}) do if q[k]~=nil then c[k]=q[k] end end end
    end
  end
  return true
end

return Surface
