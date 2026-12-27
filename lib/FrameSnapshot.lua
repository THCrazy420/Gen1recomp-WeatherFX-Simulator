-- Weather FX 8.5.5 performance foundation: authoritative per-frame environment snapshot.
--
-- This module owns no simulation. Producers publish their already-computed live
-- state once and all later consumers reuse those references/scalars. Dependency
-- serials only advance when the corresponding dependency changes, allowing
-- slow/invariant work to become change-driven without throttling frame-live art.
local V = ...
local F={}

local S={
  frame=0,dt=0,realDt=0,simTime=0,realTime=0,worldX=0,worldZ=0,playerCellX=0,playerCellZ=0,
  map=nil,mapId=nil,indoors=false,camera={},surface={},weather=nil,weatherChannels=nil,
  wind=nil,season=nil,climate=nil,microclimate=nil,time=nil,celestial=nil,waterBody=nil,
  serials={weatherSerial=0,windSerial=0,mapSerial=0,waterTopologySerial=0,seasonSerial=0,
    settingsSerial=0,cameraSerial=0,surfaceSerial=0,timeSerial=0,celestialSerial=0},
  _lastMapId=nil,_lastMapRevision=nil,_lastSettingsRevision=nil,_lastSeason=nil,
  _lastTime=nil,_lastWeatherId=nil,_lastWeatherLevel=nil,_lastWeatherChecksum=nil,
  _lastWindSerial=nil,_lastWindChecksum=nil,_lastWaterTopologySerial=nil,_lastCelestialSerial=nil,
  _lastSurfaceChecksum=nil,_lastSurfaceMaterial=nil,_cameraValid=false,_surfaceEpoch=0,
}

local function finite(v)
  v=tonumber(v)
  if not v or v~=v or v==math.huge or v==-math.huge then return 0 end
  return v
end

local function mapRevision(map)
  return tostring(map and (map.revision or map._revision or map.serial or map.version) or "")
end

local function mapIdentity(scene)
  local map=scene and scene.map
  return tostring((scene and scene.mapId) or (map and (map.id or (map.def and (map.def.id or map.def.name)))) or map or "nil")
end

local function bump(name) S.serials[name]=(tonumber(S.serials[name]) or 0)+1 end

local function cameraChanged(src)
  local c=S.camera
  if not src then
    if S._cameraValid then S._cameraValid=false; return true end
    return false
  end
  local e,f=src.eye,src.focus
  local ex,ey,ez=finite(e and e[1]),finite(e and e[2]),finite(e and e[3])
  local fx,fy,fz=finite(f and f[1]),finite(f and f[2]),finite(f and f[3])
  local far=finite(src.far)
  local changed=(not S._cameraValid) or ex~=S._lastEyeX or ey~=S._lastEyeY or ez~=S._lastEyeZ
    or fx~=S._lastFocusX or fy~=S._lastFocusY or fz~=S._lastFocusZ
    or far~=S._lastFar or src.vp~=S._lastVp
  S._lastEyeX,S._lastEyeY,S._lastEyeZ=ex,ey,ez
  S._lastFocusX,S._lastFocusY,S._lastFocusZ=fx,fy,fz
  S._lastFar,S._lastVp=far,src.vp
  c.eye,c.focus,c.far,c.vp=e,f,src.far,src.vp
  S._cameraValid=true
  return changed
end

-- Begin the frame with data that is authoritative before staged producers run.
-- `surface` is the EngineRuntime reusable sample table; we retain the same table
-- rather than cloning it.
function F.begin(frame,dt,realDt,scene,worldX,worldZ,surface,settingsRevision,camera)
  S.frame=tonumber(frame) or S.frame
  S.dt=finite(dt);S.realDt=finite(realDt)
  S.simTime=(tonumber(S.simTime) or 0)+S.dt;S.realTime=(tonumber(S.realTime) or 0)+S.realDt
  S.worldX,S.worldZ=finite(worldX),finite(worldZ)
  S.playerCellX=math.floor(S.worldX/16);S.playerCellZ=math.floor(S.worldZ/16)
  S.map=scene and scene.map or nil;S.mapId=scene and scene.mapId or nil;S.indoors=scene and scene.indoors==true or false
  S.surface=surface or S.surface

  local id=mapIdentity(scene);local rev=mapRevision(S.map)
  if id~=S._lastMapId or rev~=S._lastMapRevision then
    S._lastMapId,S._lastMapRevision=id,rev;bump("mapSerial")
  end
  local sr=tonumber(settingsRevision) or 0
  if sr~=S._lastSettingsRevision then S._lastSettingsRevision=sr;bump("settingsSerial") end
  if cameraChanged(camera) then bump("cameraSerial") end
  return S
end

function F.publishSurface(surface,changed)
  if surface then S.surface=surface end
  if changed and type(S.surface)=="table" then
    local q=S.surface
    -- Player-surface state is a small fixed record. Compare its meaningful live
    -- values instead of advancing the serial merely because the 0.25s surface
    -- pass ran; unchanged surfaces can therefore leave dependent slow work idle.
    local checksum=finite(q.wet)*1.01+finite(q.snow)*2.03+finite(q.leaves)*3.07+finite(q.scorch)*5.11
      +finite(q.ice)*7.13+finite(q.temp)*11.17+finite(q.puddle)*13.19+finite(q.mud)*17.23+finite(q.frost)*19.29+finite(q.rime)*21.17
      +finite(q.roughness)*23.31+finite(q.reflectivity)*29.37+finite(q.friction)*31.41
      +finite(q.snowRetention)*37.43+finite(q.porosity)*41.47+finite(q.drainage)*43.53+finite(q.heat)*47.59
    local material=tostring(q.material or "")
    if checksum~=S._lastSurfaceChecksum or material~=S._lastSurfaceMaterial then
      S._lastSurfaceChecksum,S._lastSurfaceMaterial=checksum,material
      S._surfaceEpoch=S._surfaceEpoch+1;bump("surfaceSerial")
    end
  end
  return S.surface
end

-- WeatherState.ch is a stable mutable table, so reference equality is not enough.
-- A compact numeric checksum detects eased-channel changes without allocating a
-- copy. The exact live channel table remains the authoritative value consumers use.
function F.publishWeather(state,channelOrder)
  S.weather=state;S.weatherChannels=state and state.ch or nil
  local id=tostring(state and state.id or "")
  local level=tonumber(state and state.level) or 0
  local sum=0
  local ch=S.weatherChannels
  if type(ch)=="table" then
    if type(channelOrder)=="table" then
      for i=1,#channelOrder do sum=sum+finite(ch[channelOrder[i]])*(i*1.618033988749895) end
    else
      -- Fallback is intentionally order-independent so pairs() order cannot
      -- create false serial churn.
      for k,v in pairs(ch) do
        local weight=(#tostring(k)+1)*0.7548776662466927
        sum=sum+finite(v)*weight
      end
    end
  end
  if id~=S._lastWeatherId or level~=S._lastWeatherLevel or sum~=S._lastWeatherChecksum then
    S._lastWeatherId,S._lastWeatherLevel,S._lastWeatherChecksum=id,level,sum;bump("weatherSerial")
  end
  return state
end

function F.publishWind(wind)
  S.wind=wind
  local serial=tonumber(wind and wind.serial) or 0
  local checksum=finite(wind and wind.x)*1.01+finite(wind and wind.z)*2.03+finite(wind and wind.strength)*3.07
    +finite(wind and wind.envelope)*5.11+finite(wind and wind.advectX)*7.13+finite(wind and wind.advectZ)*11.17
  if serial~=S._lastWindSerial or checksum~=S._lastWindChecksum then
    S._lastWindSerial,S._lastWindChecksum=serial,checksum;bump("windSerial")
  end
  return wind
end

function F.publishSeason(season)
  S.season=season
  local id=type(season)=="table" and tostring(season.id or "") or tostring(season or "")
  if id~=S._lastSeason then S._lastSeason=id;bump("seasonSerial") end
  return season
end

function F.publishTime(timeState)
  S.time=timeState
  local key
  if type(timeState)=="table" then key=tonumber(timeState.gameDays or timeState.hour or timeState.elapsed) else key=tonumber(timeState) end
  key=key or 0
  if key~=S._lastTime then S._lastTime=key;bump("timeSerial") end
  return timeState
end

function F.publishClimate(climate) S.climate=climate;return climate end
function F.publishMicroclimate(micro) S.microclimate=micro;return micro end
function F.publishCelestial(celestial,serial)
  S.celestial=celestial
  local q=tonumber(serial) or 0
  if q~=S._lastCelestialSerial then S._lastCelestialSerial=q;bump("celestialSerial") end
  return celestial
end
function F.publishWater(body,topologySerial)
  S.waterBody=body
  local q=tonumber(topologySerial) or 0
  if q~=S._lastWaterTopologySerial then S._lastWaterTopologySerial=q;bump("waterTopologySerial") end
  return body
end

function F.get() return S end
function F.serial(name) return tonumber(S.serials[name]) or 0 end
function F.changedSince(name,serial) return F.serial(name)~=(tonumber(serial) or 0) end
function F._resetForTest()
  for k in pairs(S.serials) do S.serials[k]=0 end
  S._lastMapId,S._lastMapRevision,S._lastSettingsRevision,S._lastSeason=nil,nil,nil,nil
  S._lastTime,S._lastWeatherId,S._lastWeatherLevel,S._lastWeatherChecksum=nil,nil,nil,nil
  S._lastWindSerial,S._lastWindChecksum,S._lastWaterTopologySerial,S._lastCelestialSerial=nil,nil,nil,nil
  S._lastSurfaceChecksum,S._lastSurfaceMaterial=nil,nil
  S._cameraValid=false;S._surfaceEpoch=0;S.frame=0;S.simTime=0;S.realTime=0
end
return F
