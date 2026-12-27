-- S514 PRIVATE/OFF: fine 5x5 world-shared Stratocumulus underbase field.
-- Uses existing CloudArchitecture world-lattice descriptors; never invents owners.
-- Adjacent 12-cell source regions share every boundary knot exactly.
local M={}
local abs,floor,max,min=math.abs,math.floor,math.max,math.min
local huge=math.huge
local function finite(v)
  return type(v)=='number' and v==v and v~=huge and v~=-huge
end
local function clear(regions)
  if type(regions)=='table' then
    for i=1,#regions do
      if type(regions[i])=='table' then regions[i]._S514ScFineMemberField=nil end
    end
  end
end
local function height(items,x,z,mean,cell)
  local weighted,total=0,0
  for i=1,#items do
    local c=items[i]
    local dx,dz=x-c.x,z-c.z
    local radius=max(125,min(400,.78*max(c.sx,c.sz)+.58*cell))
    local d=(dx*dx+dz*dz)/(radius*radius)
    -- Locally weighted authentic members instead of one tile-wide mean.
    -- No cutoff, arbitrary cloud template or camera-dependent selection.
    local w=c.a/((1+2.9*d)*(1+2.9*d)*(1+2.9*d))
    weighted=weighted+w*c.base;total=total+w
  end
  if total<1e-10 then return mean end
  return max(mean-30,min(mean+30,weighted/total))
end
function M.prepare(clouds,regions,cell,legacy)
  -- Clear even when a caller passes malformed source data or toggles OFF.
  clear(regions)
  if type(clouds)~='table' or type(regions)~='table' or
      type(legacy)~='table' or type(legacy.prepare)~='function' then
    return {accepted=false,reason='missing-source-or-validator'}
  end
  cell=tonumber(cell) or 120
  if not finite(cell) or cell<48 or cell>240 then
    return {accepted=false,reason='invalid-world-cell'}
  end
  local root=legacy.prepare(clouds,regions,cell)
  if not root.accepted or root.regions<2 or root.regions>12 then
    return {accepted=false,reason='S513-preflight:'..tostring(root.reason)}
  end
  local items={}
  for i=1,#clouds do
    local c=clouds[i]
    if type(c)=='table' and tostring(c.cloudType or c.family)=='stratocumulus' and
        c._frontCloud~=true and c._s490CohortRole==nil and c._s490CohortRegime==nil then
      local x,y,z,sx,sy,sz=tonumber(c.cx),tonumber(c.cy),tonumber(c.cz),
        tonumber(c.spanX),tonumber(c.spanY),tonumber(c.spanZ)
      -- These fields were already validated by S513. Keep fail-closed if
      -- descriptors changed between source passes (including missing spans).
      if not (finite(x) and finite(y) and finite(z) and
          finite(sx) and finite(sy) and finite(sz)) then
        clear(regions);return {accepted=false,reason='stale-owner'}
      end
      items[#items+1]={x=x,z=z,sx=sx,sz=sz,
        base=y-.38*sy,a=max(.02,min(1,tonumber(c.fadeAlpha) or .8))}
    end
  end
  if #items~=root.members then
    clear(regions);return {accepted=false,reason='source-count-changed'}
  end
  local cache={}
  local knotCount=0
  local function node(ix,iz)
    local key=ix..':'..iz
    local v=cache[key]
    if v==nil then
      local x=root.originX+ix*cell
      local z=root.originZ+iz*cell
      v=height(items,x,z,root.mean,cell)
      cache[key]=v
      knotCount=knotCount+1
    end
    return v
  end
  local accepted=0
  local minimum,maximum=huge,-huge
  for i=1,#regions do
    local r=regions[i]
    if type(r)=='table' and r._S512ScSourceWorldRegion==true and
        r.mode==5 and r.family=='stratocumulus' and r.front~=true and
        type(r._S513ScBaseField)=='table' and
        finite(r.rx) and finite(r.rz) and
        r.n==#r.members and r.n>=1 then
      local rows,edge={},{}
      local last=0
      local ix,iz=r.rx*12,r.rz*12
      for j=0,4 do
        local row={}
        for k=0,4 do
          local h=node(ix+k*3,iz+j*3)
          minimum=min(minimum,h);maximum=max(maximum,h)
          if k<4 then row[k+1]=h
          elseif j<4 then edge[j+1]=h
          else last=h end
        end
        rows[j+1]=row
      end
      r._S514ScFineMemberField={
        bounds=r._S513ScBaseField.bounds,mean=root.mean,
        rows=rows,edge=edge,last=last,
        rx=r.rx,rz=r.rz,owners=#items,resolution=5
      }
      accepted=accepted+1
    end
  end
  if accepted~=root.regions then
    clear(regions);return {accepted=false,reason='partial-world-regions'}
  end
  return {accepted=true,reason='shared-original-member-grid',regions=accepted,
    members=#items,knotsPerRegion=25,knotsWorld=knotCount,
    minHeight=minimum,maxHeight=maximum,amplitude=maximum-minimum,
    mean=root.mean,originX=root.originX,originZ=root.originZ}
end
function M.mode(r,front,mode,s137,physical,s512,trial)
  local f=r and r._S514ScFineMemberField
  if (trial~=1 and trial~=2) or s137~=true or physical~=true or
      s512~=true or front~=false or mode~=5 or
      type(r)~='table' or r.family~='stratocumulus' or
      r._S512ScSourceWorldRegion~=true or r.frontOwned or
      r.stormOwned or r.convective or type(f)~='table' or
      f.resolution~=5 or type(f.bounds)~='table' or
      #f.bounds~=4 or type(f.rows)~='table' or #f.rows~=5 or
      type(f.edge)~='table' or #f.edge~=4 or not finite(f.last) or
      not finite(f.mean) then return 0 end
  for i=1,4 do
    if not finite(f.bounds[i]) or not finite(f.edge[i]) then return 0 end
  end
  if f.bounds[2]<=f.bounds[1] or f.bounds[4]<=f.bounds[3] then return 0 end
  for i=1,5 do
    if type(f.rows[i])~='table' or #f.rows[i]~=4 then return 0 end
    for j=1,4 do if not finite(f.rows[i][j]) then return 0 end end
  end
  return trial
end
return M
