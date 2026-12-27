local V = ...

-- Weather FX 8.4.0 World Event Director
--
-- A bounded presentation authority for short, memorable weather moments. It
-- observes existing Weather FX state only; it does not move actors, change
-- encounters, mutate Pokemon stats, or edit story scripts. Both flat and voxel
-- renderers consume the same event descriptors.

local D={version=1}
local active={}
local history={}
local MAX_ACTIVE=4
local MAX_HISTORY=64
local serial=0
local elapsed=0
local previous={precip=0,storm=0,wind=0,temp=14,visibility=1,lightningSerial=0,season='SPRING'}
local seen={rain=false,snow=false}
local cooldown={}
local dustClock=0
local groundScratch={}
local kinds={
  rain_onset={duration=3.4,cooldown=18},
  storm_arrival={duration=5.2,cooldown=35},
  storm_departure={duration=5.8,cooldown=35},
  sun_break={duration=5.0,cooldown=32},
  leaf_gust={duration=3.6,cooldown=18},
  petal_gust={duration=3.8,cooldown=18},
  snow_dump={duration=4.4,cooldown=25},
  dust_swirl={duration=3.6,cooldown=20},
  thunder_reaction={duration=2.2,cooldown=2.0},
  first_snow={duration=6.0,cooldown=99999},
  first_rain={duration=5.0,cooldown=99999},
  frost_sparkle={duration=4.0,cooldown=26},
  dew_sparkle={duration=4.0,cooldown=26},
  heat_haze={duration=5.0,cooldown=38},
  fog_tendrils={duration=5.2,cooldown=26},
}
local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end;return v end
local function req(n) local ok,m=pcall(V.require,n);if ok then return m end end
local function season()
  local S=req('Seasons');if S and S.current then local ok,v=pcall(S.current);if ok and v then return tostring(v):upper() end end
  return 'SPRING'
end
local function tod()
  local T=req('TimeOfDay');return T and tonumber(T.hour) or 13
end
local function worldPos()
  local H=req('HostAdapter');if H and H.worldPosition then local ok,x,z=pcall(H.worldPosition);if ok then return tonumber(x) or 0,tonumber(z) or 0 end end
  return 0,0
end
local function worldGroundY(x,z)
  local F=req('FlatWorldInteraction')
  if F and type(F.sampleAt)=='function' then
    local ok,q=pcall(F.sampleAt,x,z,groundScratch)
    if ok and type(q)=='table' and tonumber(q.groundY) then return tonumber(q.groundY) end
  end
  return 0
end
local function intensity(e)
  local age=elapsed-e.started;local d=e.duration
  if age<0 or age>=d then return 0 end
  local attack=math.min(.55,d*.18);local release=math.min(1.25,d*.28)
  local a=attack>0 and math.min(1,age/attack) or 1
  local r=release>0 and math.min(1,(d-age)/release) or 1
  return clamp(math.min(a,r)*(e.strength or 1),0,1)
end
local function publish(kind,e)
  local E=req('EnvironmentalEvents');if E and E.publish then pcall(E.publish,'world_event_'..kind,e) end
end
function D.trigger(kind,data)
  local spec=kinds[kind];if not spec then return nil end
  local now=elapsed;if (cooldown[kind] or -1e9)>now then return nil end
  data=data or {};serial=serial+1
  local x,z=worldPos()
  x,z=tonumber(data.x) or x,tonumber(data.z) or z
  local driftX,driftZ=tonumber(data.vx),tonumber(data.vz)
  if kind=='dust_swirl' and data.x==nil and data.z==nil then
    -- Spawn beside the player, never ON the player. The offset is deterministic
    -- from the event serial so retries/replays stay stable without a second RNG.
    local W=req('WindEngine');local wx,wz=.86,.28
    if W and type(W.direction)=='function' then local ok,dx,dz=pcall(W.direction);if ok and tonumber(dx) and tonumber(dz) then wx,wz=tonumber(dx),tonumber(dz) end end
    local wl=math.sqrt(wx*wx+wz*wz);if wl<.001 then wx,wz=.86,.28 else wx,wz=wx/wl,wz/wl end
    local baseX,baseZ=x,z
    local side=((serial%2)==0) and 1 or -1
    local radius=34+((serial*17)%31)
    local ahead=10+((serial*11)%17)
    local F=req('FlatWorldInteraction');local found=false
    for attempt=0,3 do
      local as=(attempt%2==0) and side or -side
      local ar=radius+attempt*13;local aa=ahead+attempt*5
      local cx=baseX+wx*aa-wz*ar*as;local cz=baseZ+wz*aa+wx*ar*as
      local good=true
      if F and type(F.sampleAt)=='function' then
        local ok,q=pcall(F.sampleAt,cx,cz,groundScratch,wx,wz)
        good=ok and type(q)=='table' and q.water~=true and q.solid~=true and q.roof~=true and (tonumber(q.openFraction) or 0)>=.18
      end
      if good then x,z=cx,cz;found=true;break end
    end
    if not found then return nil end
    local speed=1.6+.9*clamp(data.strength or 1,.1,1)
    driftX,driftZ=wx*speed,wz*speed
  end
  local groundY=tonumber(data.groundY);if groundY==nil then groundY=worldGroundY(x,z) end
  local e={serial=serial,kind=kind,started=now,duration=tonumber(data.duration) or spec.duration,
    strength=clamp(data.strength or 1,.1,1),x=x,z=z,groundY=groundY,vx=driftX or 0,vz=driftZ or 0,
    mapId=data.mapId,season=data.season or season(),weather=data.weather,source=data.source or 'director'}
  cooldown[kind]=now+(tonumber(data.cooldown) or spec.cooldown)
  active[#active+1]=e;if #active>MAX_ACTIVE then table.remove(active,1) end
  history[#history+1]=e;if #history>MAX_HISTORY then table.remove(history,1) end
  publish(kind,e);return e
end
local function fire(kind,strength,scene,extra)
  extra=extra or {};extra.strength=strength;extra.mapId=scene and scene.mapId;return D.trigger(kind,extra)
end
function D.update(dt,climate,surface,scene)
  dt=math.max(0,math.min(.5,tonumber(dt) or 0));elapsed=elapsed+dt
  climate=climate or {};surface=surface or {};scene=scene or {}
  for i=#active,1,-1 do if intensity(active[i])<=0 then table.remove(active,i) end end
  if scene.indoors or (scene.visible and scene.visible~='world' and scene.visible~='overworld') then return end
  local precip=clamp(climate.precip,0,1);local storm=clamp(climate.storm,0,1);local wind=clamp(climate.wind,0,1.5)
  local temp=tonumber(climate.temperature) or 14;local vis=clamp(climate.visibility or 1,0,1);local humid=clamp(climate.humidity or 0,0,1)
  local seas=season();local hour=tod();local material=tostring(surface.material or 'soil'):lower()
  local L=req('Lightning');local ls=L and tonumber(L.strikeSerial) or 0
  if previous.precip<.14 and precip>=.22 and temp>1 then fire('rain_onset',clamp(.45+precip*.6,0,1),scene) end
  if previous.storm<.36 and storm>=.52 then fire('storm_arrival',clamp(.55+storm*.5,0,1),scene) end
  if previous.storm>.48 and storm<=.16 then fire('storm_departure',clamp(.65+previous.storm*.3,0,1),scene) end
  if previous.precip>.25 and precip<.08 and storm<.14 and hour>=6 and hour<19 then fire('sun_break',.78,scene) end
  if seas=='AUTUMN' and previous.wind<.50 and wind>=.68 then fire('leaf_gust',clamp(.48+wind*.42,0,1),scene) end
  if seas=='SPRING' and previous.wind<.38 and wind>=.52 and precip<.18 then fire('petal_gust',clamp(.48+wind*.42,0,1),scene) end
  if temp<=1 and previous.precip<.36 and precip>=.52 then fire('snow_dump',clamp(.52+precip*.45,0,1),scene) end
  -- Dust devils are an extension of the existing dust_swirl owner, not a second
  -- weather simulation. Sustained dry wind accumulates deterministic opportunity
  -- time; the player frequency setting changes recurrence only. Once spawned the
  -- event keeps its world x/z and never follows the camera/player.
  local dustScale=1
  do local S=req('Settings');if S and type(S.dustDevilScale)=='function' then local ok,v=pcall(S.dustDevilScale);if ok and tonumber(v) then dustScale=tonumber(v) end end end
  local dustSuitable=dustScale>0 and (material=='sand' or material=='soil') and precip<.05 and humid<.48 and wind>=.62 and temp>5
  if dustSuitable then
    dustClock=dustClock+dt*dustScale*(.45+.70*clamp((wind-.55)/.65,0,1))
    local interval=7.5+8.5*(1-clamp(dustScale,0,1))
    if dustClock>=interval or (previous.wind<.62 and wind>=.78 and dustClock>=1.2) then
      dustClock=math.max(0,dustClock-interval)
      fire('dust_swirl',clamp(.42+wind*.42,0,1),scene,{cooldown=math.max(6,18-10*dustScale)})
    end
  else
    dustClock=math.max(0,dustClock-dt*.5)
  end
  if ls~=0 and ls~=previous.lightningSerial then fire('thunder_reaction',1,scene,{cooldown=1.2}) end
  if not seen.rain and precip>=.20 and temp>1 then seen.rain=true;fire('first_rain',.92,scene) end
  if not seen.snow and precip>=.16 and temp<=1 then seen.snow=true;fire('first_snow',1,scene) end
  if (surface.frost or 0)>.38 and previous.temp>1 and temp<=1 and precip<.10 then fire('frost_sparkle',.82,scene) end
  if humid>.78 and precip<.06 and hour>=5 and hour<=9 and (surface.wet or 0)>.08 and previous.humidity and previous.humidity<=.78 then fire('dew_sparkle',.76,scene) end
  if previous.temp<28 and temp>=29 and precip<.05 then fire('heat_haze',clamp(.55+(temp-29)*.07,0,1),scene) end
  if previous.visibility>.62 and vis<=.50 and humid>.65 then fire('fog_tendrils',clamp(.55+(1-vis)*.55,0,1),scene) end
  previous.precip,previous.storm,previous.wind,previous.temp,previous.visibility=precip,storm,wind,temp,vis
  previous.lightningSerial,previous.season,previous.humidity=ls,seas,humid
end
function D.active(out)
  out=out or {};for i=#out,1,-1 do out[i]=nil end
  for i=1,#active do local e=active[i];local q={};for k,v in pairs(e) do q[k]=v end;q.age=elapsed-e.started;q.intensity=intensity(e);out[#out+1]=q end
  return out
end
function D.peek() return active end
function D.history(out)
  out=out or {};for i=#out,1,-1 do out[i]=nil end;for i=1,#history do out[#out+1]=history[i] end;return out
end
function D.capabilities() local out={};for k,v in pairs(kinds) do out[k]={duration=v.duration,cooldown=v.cooldown} end;return out end
function D.stats() return {version=D.version,serial=serial,active=#active,history=#history,seenRain=seen.rain,seenSnow=seen.snow} end
function D.resetSession() active={};history={};cooldown={};seen={rain=false,snow=false};serial=0;elapsed=0;dustClock=0 end
return D
