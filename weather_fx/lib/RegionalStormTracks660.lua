-- S660. Admission state for the existing StormCells owner. The 22 regional
-- clocks stay in Fronts. An unmapped region keeps its forecast, but cannot
-- mint a physical storm in an unrelated player's coordinate space.
local V=...
local M={}
local anchors,admitted,cursor={},{},1
local surveyed
local function number(s,limit)
  local n=tonumber(s)
  if n and n==n and math.abs(n)<=limit then return n end
end
function M.reset()
  anchors,admitted,cursor={},{},1
  surveyed=nil
end

local suffixes={"","_CITY","_TOWN","_ISLAND","_FOREST","_PLATEAU","_NORTH","_SOUTH","_EAST","_WEST"}
local function anchor(region,W)
  local a=anchors[region.id]
  if a then
    local _,_,ox,oz=W.mapCenter660(a.map)
    if ox==a.ox and oz==a.oz then return a end
    anchors[region.id]=nil
  end
  -- Never substitute the Pokegear panel or current player as geography.
  -- Use the first surveyed outdoor source, fixed even when more maps load.
  for _,prefix in ipairs(region.maps) do
    for _,suffix in ipairs(suffixes) do
      local id=prefix..suffix
      local x,z,ox,oz=W.mapCenter660(id)
      if x then
        a={map=id,x=x,z=z,ox=ox,oz=oz}
        anchors[region.id]=a
        return a
      end
    end
  end
end

function M.survey(F,W,version)
  if surveyed==version then return end
  for _,r in ipairs(F.REGIONS) do anchor(r,W) end
  surveyed=version
end

function M.remember(c)
  if c.worldOwned and c.sourceRegion and c.sourceKey then admitted[c.sourceRegion]=c.sourceKey end
end
function M.validCell(a,seen)
  local id=number(a[1],2147483647)
  if not id or id<1 or id%1~=0 or seen[id] then return false end
  local def=V.require("Types").get(a[2])
  if not def or def.id~=a[2] then return false end
  for i=3,21 do
    if (i<=11 or (a[i] and a[i]~="")) and not number(a[i],1e10) then return false end
  end
  for _,i in ipairs({24,25,26,29,30}) do
    if a[i] and a[i]~="" and not number(a[i],1e10) then return false end
  end
  if tonumber(a[5])<=0 or tonumber(a[6])<=0 or tonumber(a[7])<0 or
      tonumber(a[8])<=tonumber(a[7]) or tonumber(a[11])<0 then return false end
  seen[id]=true
  return true
end
function M.nextSource(F,W,spatial)
  if not (F and F.REGIONS and W and W.mapCenter660) then return end
  local count=#F.REGIONS
  -- A bounded round-robin considers the whole surveyed world, including
  -- distant sources. No extra physical cells beyond the original six.
  for delta=0,count-1 do
    local idx=(cursor+delta-1)%count+1
    local r=F.REGIONS[idx]
    local st=F.state[r.id]
    local sys=st and st.system
    if sys and st.left>0 and admitted[r.id]~=sys.sourceKey and spatial(st.id) then
      local a=anchor(r,W)
      if a then
        cursor=idx%count+1
        return sys,a.x,a.z
      end
    end
  end
end

-- A source-local wind frame. Prefer the atmospheric model's midlevel flow.
-- Fallback is the prevailing StormCells direction with the existing bounded
-- synoptic variation, independent of the observer's current gust channel.
function M.wind(climate)
  local x,z=.82,.28
  if climate and climate.windMidX and climate.windMidZ then
    x,z=climate.windMidX,climate.windMidZ
  end
  local l=math.sqrt(x*x+z*z)
  if l<.001 then return 1,0,.3 end
  return x/l,z/l,climate and math.min(1,l) or .3
end
function M.lane(x,z,vx,vz,speed,life,rx,rz,settled,u)
  -- Absolute game-world units. A translating front's closest pass is during
  -- growth/maturity, with possible lateral misses. A settled canopy starts
  -- near its source. Lifetime cannot be extended by chasing the observer.
  local cross=(u-.5)*rz*(settled and .78 or 2.16)
  local tx,tz=x-vz*cross,z+vx*cross
  local entry=math.min(speed*life*.42,rx*(settled and .14 or 1.12))
  return tx-vx*entry,tz-vz*entry,tx,tz
end

-- Old StormCellsV1 readers ignore a row with fewer than 11 comma fields.
-- Store one compact bounded trailer in the same atomic string as the cells.
function M.append(rows,elapsed,last,nextId)
  local list={("@s660|%.17g|%.17g|%d|%d"):format(elapsed,last,nextId,cursor)}
  local F=V.require("Fronts")
  local W=V.require("WeatherWorldSpace")
  for _,r in ipairs(F.REGIONS) do
    local key=admitted[r.id]
    -- Capture surveyed dimensions for queued sources too. The legacy space
    -- snapshot has origins only, so otherwise reload shifts the next lane.
    local a=anchor(r,W)
    if key then list[#list+1]=r.id.."="..key end
    if a then
      list[#list+1]=("%s~%s~%.17g~%.17g~%.17g~%.17g"):format(r.id,a.map,a.x,a.z,a.ox,a.oz)
    end
  end
  rows[#rows+1]=table.concat(list,"|")
end
function M.restore(row)
  if #row>8192 then return end
  local t,s,n,i,tail=row:match("^@s660|([^|]+)|([^|]+)|(%d+)|(%d+)(.*)$")
  t,s,n,i=number(t,1e10),number(s,1e10),number(n,2147483647),number(i,256)
  local F=V.require("Fronts")
  if not (t and t>=0 and s and s>=-999 and s<=t and n and n>=1 and i and i>=1 and i<=#F.REGIONS) then return end
  cursor=i
  for part in tail:gmatch("[^|]+") do
    local rid,key=part:match("^([%w_]+)=(front:[%w_:]+)$")
    if rid and F.byId[rid] and #key<96 and key:find("front:"..rid..":",1,true)==1 then
      admitted[rid]=key
    else
      local id,map,x,z,ox,oz=part:match("^([%w_]+)~([%w_]+)~([^~]+)~([^~]+)~([^~]+)~([^~]+)$")
      if id and F.byId[id] and F.regionFor(map)==F.byId[id] then
        x,z,ox,oz=number(x,1e10),number(z,1e10),number(ox,1e10),number(oz,1e10)
        if x and z and ox and oz and x>=ox and x-ox<=16384 and z>=oz and z-oz<=16384 then
          anchors[id]={map=map,x=x,z=z,ox=ox,oz=oz}
        end
      end
    end
  end
  return t,s,n
end
return M
