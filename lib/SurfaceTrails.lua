local V = ...

-- Persistent cosmetic actor marks for Living Pokemon Weather.
--
-- This module owns PRESENTATION DATA ONLY. It never changes collision, actor
-- movement, snow depth, encounter state, or map scripts. Marks are local to a
-- map key and expire naturally; fresh snowfall shortens old tracks instead of
-- mutating the authoritative SnowPack simulation.

local T={}
local marks={}
local actor=setmetatable({}, {__mode='k'})
local serial=0
local MAX_MARKS=256
local DEFAULT_LIFE={foot=28,talon=24,paw=30,hoof=34,heavy=38,tiny=18,wheel=34,wake=2.0,slide=24}

local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end;return v end
local function cfg()
  local ok,C=pcall(V.require,'Config'); if not ok or not C or not C.get then return {enabled=true,surfaceTracks=true,maxSurfaceMarks=192} end
  local ok2,c=pcall(C.get); local q=ok2 and c and c.livingWorld or nil
  if type(q)~='table' then return {enabled=true,surfaceTracks=true,maxSurfaceMarks=192} end
  return q
end
local function limit()
  local n=tonumber(cfg().maxSurfaceMarks) or 192
  return math.max(32,math.min(MAX_MARKS,math.floor(n+.5)))
end
local function add(m)
  serial=serial+1;m.serial=serial;m.age=0;m.life=tonumber(m.life) or DEFAULT_LIFE[m.kind] or 26
  marks[#marks+1]=m
  local over=#marks-limit()
  if over>0 then for _=1,over do table.remove(marks,1) end end
  return m
end

function T.update(dt,freshSnow)
  dt=math.max(0,math.min(1,tonumber(dt) or 0)); freshSnow=clamp(freshSnow,0,1)
  for i=#marks,1,-1 do
    local m=marks[i];m.age=(m.age or 0)+dt
    -- Falling snow naturally erases exposed ground marks faster. Wakes always
    -- keep their short authored lifetime and do not use this multiplier.
    if m.kind~='wake' and freshSnow>.08 then m.age=m.age+dt*freshSnow*4.0 end
    if m.age>=(m.life or 1) then table.remove(marks,i) end
  end
end

local function modeOf(entity,extra)
  extra=extra or {}; local mode=tostring(extra.mode or ''):lower()
  if mode~='' then return mode end
  if type(entity)=='table' then
    if entity.surfing==true or entity.isSurfing==true or entity.onWater==true then return 'surf' end
    if entity.biking==true or entity.onBike==true or entity.bicycle==true or entity.ridingBike==true then return 'bike' end
    local v=tostring(entity.vehicle or entity.mount or ''):lower();if v:find('bike',1,true) then return 'bike' end
  end
  return 'walk'
end

function T.record(entity,mapKey,x,y,z,profile,extra)
  local c=cfg(); if c.enabled==false or c.surfaceTracks==false then return nil end
  if type(entity)~='table' then return nil end
  x,y,z=tonumber(x),tonumber(y) or 0,tonumber(z);if not x or not z then return nil end
  extra=extra or {};profile=profile or {}
  local r=actor[entity]
  if not r then actor[entity]={x=x,z=z,dirX=0,dirZ=1,accum=0};return nil end
  local dx,dz=x-(r.x or x),z-(r.z or z);local dist=math.sqrt(dx*dx+dz*dz)
  if dist<.05 then r.x,r.z=x,z;return nil end
  local nx,nz=dx/dist,dz/dist;r.dirX,r.dirZ=nx,nz;r.accum=(r.accum or 0)+dist;r.x,r.z=x,z
  local mode=modeOf(entity,extra)
  local surf=extra.surface or {};local snow=clamp(extra.snow or surf.snow,0,1);local mud=clamp(extra.mud or surf.mud,0,1);local puddle=clamp(extra.puddle or surf.puddle,0,1)
  local kind,size,weight=profile.kind or 'foot',clamp(profile.size or 1,.35,2.5),clamp(profile.weight or .5,0,1)
  if profile.noTrack then kind='none' end
  local spacing=(mode=='bike') and 3.2 or ((kind=='heavy') and 5.0 or (3.6+size*.9))
  if mode=='surf' then
    if r.accum<3.0 then return nil end;r.accum=r.accum%3.0
    return add({mapKey=tostring(mapKey or ''),x=x-nx*3,y=y+.08,z=z-nz*3,dirX=nx,dirZ=nz,kind='wake',size=clamp(.9+size*.25,.8,1.6),strength=clamp(.35+puddle*.4+tonumber(extra.roughWater or 0)*.35,.35,1),life=1.8})
  end
  if r.accum<spacing then return nil end;r.accum=r.accum%spacing
  if mode=='bike' then
    if snow<.08 and mud<.10 then return nil end
    return add({mapKey=tostring(mapKey or ''),x=x,y=y+.03,z=z,dirX=nx,dirZ=nz,kind='wheel',size=1,strength=clamp(math.max(snow,mud),.12,1),snow=snow,mud=mud,life=30+weight*8})
  end
  if kind=='none' or (snow<.08 and mud<.10) then return nil end
  local strength=clamp(math.max(snow,mud)*(.58+weight*.52),.08,1)
  return add({mapKey=tostring(mapKey or ''),x=x,y=y+.025,z=z,dirX=nx,dirZ=nz,kind=kind,size=size,strength=strength,snow=snow,mud=mud,life=(DEFAULT_LIFE[kind] or 26)*(0.78+weight*.50)})
end

function T.marks(mapKey,out)
  out=out or {}; local n=0;local key=tostring(mapKey or '')
  for i=1,#marks do local m=marks[i];if key=='' or m.mapKey==key then n=n+1;out[n]=m end end
  for i=#out,n+1,-1 do out[i]=nil end
  return out
end
function T.stats() return {marks=#marks,actors=(function() local n=0;for _ in pairs(actor) do n=n+1 end;return n end)(),serial=serial,max=limit()} end
function T.clear(mapKey)
  if mapKey==nil then marks={};actor=setmetatable({}, {__mode='k'});return end
  local key=tostring(mapKey);for i=#marks,1,-1 do if marks[i].mapKey==key then table.remove(marks,i) end end
end
return T
