local V = ...

-- Immutable lightning-event registry. Every visual/audio/fog consumer may read
-- these records; no consumer is allowed to rebuild a strike around the camera.
local R={}
local records={};local byKey={};local maxRecords=96;local serial=0
local CLASSES={"ground","branched_ground","cloud_to_cloud","intracloud","sheet","large_fork"}
local function hash(a,b,c)
  -- Sine mix avoids the nearly-linear neighbouring bolt-index correlation of
  -- the old modulo LCG while remaining deterministic on Lua 5.1+ hosts.
  local x=(tonumber(a) or 0)*12.9898+(tonumber(b) or 0)*78.233+(tonumber(c) or 0)*37.719
  local v=math.sin(x)*43758.5453123;return v-math.floor(v)
end
function R.chooseClass(rootSerial,boltIndex,charge,weatherId)
  local q=math.max(0,math.min(1,tonumber(charge) or .5));local r=hash(rootSerial,boltIndex,#tostring(weatherId or ""))
  if q>.82 and r<.08 then return "large_fork" end
  if r<.18 then return "intracloud" end
  if r<.30 then return "cloud_to_cloud" end
  if r<.40 then return "sheet" end
  if r<.68 then return "branched_ground" end
  return "ground"
end
local function freezeCopy(src)
  local d={};for k,v in pairs(src or {}) do if type(v)~="table" then d[k]=v end end
  -- Proxy instead of putting values directly on the public table: __newindex
  -- now rejects changes to BOTH existing and new keys. The backing table is
  -- private, so every render/light/audio consumer sees one immutable record.
  local proxy={}
  return setmetatable(proxy,{__index=d,__newindex=function() error("immutable strike record",2) end,__pairs=function() return next,d,nil end,__metatable=false})
end
function R.record(rootSerial,boltIndex,src)
  rootSerial=tonumber(rootSerial) or 0;boltIndex=tonumber(boltIndex) or 1
  if rootSerial<=0 then return nil end
  local key=tostring(rootSerial)..":"..tostring(boltIndex);if byKey[key] then return byKey[key] end
  serial=serial+1;src=src or {}
  local row=freezeCopy({registrySerial=serial,serial=rootSerial,boltIndex=boltIndex,class=src.class or "ground",
    x=tonumber(src.x) or 0,y=tonumber(src.y) or 0,z=tonumber(src.z) or 0,
    topX=tonumber(src.topX) or tonumber(src.x) or 0,topY=tonumber(src.topY) or 0,topZ=tonumber(src.topZ) or tonumber(src.z) or 0,
    sourceX=tonumber(src.sourceX) or tonumber(src.topX) or 0,sourceY=tonumber(src.sourceY) or tonumber(src.topY) or 0,sourceZ=tonumber(src.sourceZ) or tonumber(src.topZ) or 0,
    distance=math.max(0,tonumber(src.dist or src.distance) or 0),dx=tonumber(src.dx) or 0,dz=tonumber(src.dz) or 0,
    power=tonumber(src.power) or 1,cloudCharge=tonumber(src.cloudCharge) or 0,visibleBolt=src.visibleBolt~=false,
    soundClass=src.soundClass or src.class or "ground",weatherId=src.weatherId,createdAt=tonumber(src.createdAt) or 0})
  records[#records+1]=row;byKey[key]=row
  while #records>maxRecords do local old=table.remove(records,1);byKey[tostring(old.serial)..":"..tostring(old.boltIndex)]=nil end
  return row
end
function R.get(s,i) return byKey[tostring(tonumber(s) or 0)..":"..tostring(tonumber(i) or 1)] end
function R.latest() return records[#records] end
function R.records() return records end
function R.classes() return CLASSES end
function R.snapshot() return {count=#records,max=maxRecords,serial=serial,latest=records[#records]} end
function R.clear() records={};byKey={};serial=0 end
return R
