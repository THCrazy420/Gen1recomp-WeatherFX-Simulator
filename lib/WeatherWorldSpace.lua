local V = ...

-- Canonical continuous X/Z space for outdoor Weather FX simulation.
-- Voxel hosts re-base local coordinates whenever a connected map becomes the
-- render root. Neighbor offsets tell us how those local frames touch. This
-- module converts every current-map coordinate into one stable weather-world
-- coordinate so cloud/storm fields can physically straddle map boundaries.
local W={}
local origins={}
local currentMap=nil
local originX,originZ=0,0
local epoch=0
local serial=0
local continuous=true
local lastTransition="boot"
local neighborOrigins={}
local surveyVersion,stormOwner660=0,nil
function W.bindStorms660(owner)
  stormOwner660=owner
  return surveyVersion
end
-- Disconnected roots (interiors, warps, fly destinations, unsupported seams)
-- get their own far-separated coordinate island instead of destroying the
-- origins already learned for the overworld. This lets persistent storm/front
-- entities keep living in their original world space and resume exactly when
-- the player returns, while preventing unrelated maps from overlapping them.
local ISLAND_STRIDE=65536

local function mapIdOf(m) return m and m.id and tostring(m.id) or nil end
local function clear(t) for k in pairs(t) do t[k]=nil end end
-- Same units as DramalessAtmos receiverRow. The map bounds are optional
-- observations. A disconnected map never borrows the current map's origin.
local function rememberSize(p,map)
  if not p.measured then p.measured=true;surveyVersion=surveyVersion+1 end
  local def=map.def or {}
  local w=tonumber(map.widthCells) or (tonumber(def.width) or 0)*2
  local h=tonumber(map.heightCells) or (tonumber(def.height) or 0)*2
  if w>0 and h>0 and w<=2048 and h<=2048 and not p[3] then
    p[3],p[4]=w*8,h*8
    surveyVersion=surveyVersion+1
  end
end
function W.mapCenter660(id)
  local p=origins[tostring(id)]
  if p then return p[1]+(p[3] or 0),p[2]+(p[4] or 0),p[1],p[2] end
end

function W.observeVoxelState(state)
  if type(state)~="table" then return false end
  local id=mapIdOf(state.map); if not id then return false end
  local changed=currentMap and id~=currentMap
  if not origins[id] then
    if currentMap and neighborOrigins[id] then
      origins[id]={neighborOrigins[id][1],neighborOrigins[id][2]}
      continuous=true;lastTransition="connected"
    elseif not currentMap then
      origins[id]={0,0}; continuous=true;lastTransition="initial"
    else
      -- No proved spatial seam (warp/fly/interior/new disconnected root). Keep
      -- every previously learned origin alive and place this root on a distant
      -- coordinate island. Older code erased `origins` here; StormCells then
      -- saw the epoch change and deleted every live front/cloud entity. A door
      -- or warp must change only the observer's space, never destroy weather.
      epoch=epoch+1
      origins[id]={epoch*ISLAND_STRIDE,0}
      continuous=false;lastTransition="disconnected"
    end
  elseif changed then
    continuous=neighborOrigins[id]~=nil
    lastTransition=continuous and "connected" or "known"
  end
  currentMap=id; originX,originZ=origins[id][1] or 0,origins[id][2] or 0
  rememberSize(origins[id],state.map)

  clear(neighborOrigins)
  for _,nb in ipairs(state.neighbors or {}) do
    local nid=mapIdOf(nb and nb.map)
    if nid then
      local ox=tonumber(nb.ox) or tonumber(nb.offsetX) or 0
      local oz=tonumber(nb.oy) or tonumber(nb.offsetZ)
      if not oz and stormOwner660 and stormOwner660._S660WorldStormTrial and stormOwner660.enabled() then
        oz=tonumber(nb.oz)
      end
      oz=oz or 0
      local nx,nz=originX+ox,originZ+oz
      origins[nid]=origins[nid] or {nx,nz}
      rememberSize(origins[nid],nb.map)
      neighborOrigins[nid]={nx,nz}
    end
  end
  serial=serial+1
  return true
end

function W.toWorld(x,z,mapId)
  local ox,oz=originX,originZ
  if mapId and origins[tostring(mapId)] then ox,oz=origins[tostring(mapId)][1],origins[tostring(mapId)][2] end
  return (tonumber(x) or 0)+(tonumber(ox) or 0),(tonumber(z) or 0)+(tonumber(oz) or 0)
end
function W.toLocal(x,z,mapId)
  local ox,oz=originX,originZ
  if mapId and origins[tostring(mapId)] then ox,oz=origins[tostring(mapId)][1],origins[tostring(mapId)][2] end
  return (tonumber(x) or 0)-(tonumber(ox) or 0),(tonumber(z) or 0)-(tonumber(oz) or 0)
end
function W.currentOrigin() return originX,originZ,currentMap end
function W.epoch() return epoch end
function W.serial() return serial end
function W.continuous() return continuous end
function W.describe() return string.format("map=%s origin=(%.0f,%.0f) epoch=%d %s",tostring(currentMap or "-"),originX,originZ,epoch,lastTransition) end
function W.reset()
  origins={};neighborOrigins={};currentMap=nil;originX,originZ=0,0
  epoch=0;serial=0;continuous=true;lastTransition="reset"
  surveyVersion=surveyVersion+1
end
-- A persisted storm stores absolute world coordinates. Store the map origins
-- that give those numbers meaning, together with the last outdoor receiver.
-- An unused/old/corrupt slot starts its own coordinate registry.
local function escape(s)
  return (tostring(s or ""):gsub("[^%w_%-%.]",function(c)return ("%%%02X"):format(c:byte()) end))
end
local function unescape(s)return (s:gsub("%%(%x%x)",function(h)return string.char(tonumber(h,16)) end)) end
local function num(s)
  local n=tonumber(s)
  if n and n==n and math.abs(n)<math.huge then return n end
end
function W.persist(map,x,z)
  local rows={}
  for id,p in pairs(origins) do
    rows[#rows+1]=("%s,%.17g,%.17g,%d"):format(escape(id),p[1],p[2],neighborOrigins[id] and 1 or 0)
  end
  table.sort(rows)
  local rec=table.concat({"v1",epoch,escape(currentMap),escape(map),("%.17g"):format(num(x) or 0),
    ("%.17g"):format(num(z) or 0),table.concat(rows,";")},"|")
  V.mod.save:set("worldSpace555",rec)
end
function W.restore()
  local data=V.mod.save:get("worldSpace555",nil)
  W.reset()
  if type(data)~="string" then return end
  local e,root,last,x,z,rows=data:match("^v1|(%d+)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
  e,x,z=num(e),num(x),num(z)
  if not (e and x and z) then return end
  root,last=unescape(root),unescape(last)
  local known,near={},{}
  for row in rows:gmatch("[^;]+") do
    local id,ax,az,adj=row:match("^([^,]+),([^,]*),([^,]*),([01])$")
    ax,az=num(ax),num(az)
    if not (id and ax and az) then return end
    id=unescape(id)
    if known[id] then return end
    known[id]={ax,az}
    if adj=="1" then near[id]=known[id] end
  end
  if root~="" and not known[root] then return end
  origins,neighborOrigins,epoch=known,near,e
  if root~="" then currentMap=root;originX,originZ=known[root][1],known[root][2] end
  lastTransition="restore"
  if last~="" then return last,x,z end
end

return W
