-- S512 private Stratocumulus genuine-source region plan. Camera-independent.
-- No creation, mutation, selection or deletion of CloudArchitecture owners.
local M={}
local floor=math.floor
local TILE=12 -- source lattice cells, stable across maps/times
local function valid(c,family)
  if type(c)~='table' or family~='stratocumulus' or c._frontCloud==true or
      c._s490CohortRole~=nil or c._s490CohortRegime~=nil then return false end
  -- Source CloudArchitecture owner identity is its immutable ix/iz lattice.
  -- Its ambient descriptors do NOT expose c.id/cloudID; never fabricate one.
  local x,z=tonumber(c.ix),tonumber(c.iz)
  local cx,cy,cz=tonumber(c.cx),tonumber(c.cy),tonumber(c.cz)
  if not x or not z or not cx or not cy or not cz then return false end
  for _,v in ipairs({x,z,cx,cy,cz}) do
    if v~=v or v==math.huge or v==-math.huge then return false end
  end
  return true
end
function M.ownerKey(c,family)
  if not valid(c,family) then return nil end
  local x,z=floor(floor(tonumber(c.ix))/TILE),floor(floor(tonumber(c.iz))/TILE)
  return 'stratocumulus:s512-source:'..x..':'..z,x,z
end
function M.plan(clouds,maxRegions)
  if type(clouds)~='table' then return {accepted=false,reason='missing-source',regions=0,members=0} end
  maxRegions=math.max(1,math.min(12,math.floor(tonumber(maxRegions) or 12)))
  local count,keys,regions=0,{},0
  for _,c in ipairs(clouds) do
    local family=tostring(c and (c.cloudType or c.family) or '')
    if family=='stratocumulus' and c and c._frontCloud~=true and
       c._s490CohortRole==nil and c._s490CohortRegime==nil then
      count=count+1
      local key=M.ownerKey(c,family)
      if not key then return {accepted=false,reason='invalid-real-owner',regions=0,members=count} end
      if not keys[key] then
        keys[key]=true;regions=regions+1
        if regions>maxRegions then
          return {accepted=false,reason='world-region-budget',regions=regions,members=count}
        end
      end
    end
  end
  if count<4 or regions<2 then return {accepted=false,reason='insufficient-independent-regions',regions=regions,members=count} end
  return {accepted=true,reason='source-regions',regions=regions,members=count}
end
return M
