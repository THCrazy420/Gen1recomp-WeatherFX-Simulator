-- Weather FX S515 PRIVATE / OFF: original-member 3D underface support for Sc.
-- No new cloud owners, sprites or camera-owned density.  The real source
-- members determine every footprint, thickness and connected shared knot.
local M={}
local abs,max,min,sqrt,floor=math.abs,math.max,math.min,math.sqrt,math.floor
local huge=math.huge
local function finite(v)
  return type(v)=='number' and v==v and v~=huge and v~=-huge
end
local function clear(regions)
  if type(regions)=='table' then
    for i=1,#regions do
      if type(regions[i])=='table' then regions[i]._S515ScMemberShapeField=nil end
    end
  end
end
local function originalMember(c,cell)
  if type(c)~='table' or tostring(c.cloudType or c.family)~='stratocumulus' or
      c._frontCloud==true or c._s490CohortRole~=nil or c._s490CohortRegime~=nil then return nil end
  local x,y,z,sx,sy,sz=tonumber(c.cx),tonumber(c.cy),tonumber(c.cz),
    tonumber(c.spanX),tonumber(c.spanY),tonumber(c.spanZ)
  local ix,iz=tonumber(c.ix),tonumber(c.iz)
  if not (finite(x) and finite(y) and finite(z) and finite(sx) and
      finite(sy) and finite(sz) and finite(ix) and finite(iz)) or
      abs(ix-floor(ix))>1e-7 or abs(iz-floor(iz))>1e-7 or
      sx<8 or sy<6 or sz<8 or sx>1400 or sy>350 or sz>1400 then return nil end
  return {x=x,y=y,z=z,sx=sx,sy=sy,sz=sz,
    rx=max(cell*.70,sx*.75),rz=max(cell*.70,sz*.75),
    alpha=max(.02,min(1,tonumber(c.fadeAlpha) or .8))}
end
local function originalFootprint(members,x,z,mean)
  local sum,weight=0,0
  local maxPeak=0
  for i=1,#members do
    local c=members[i]
    local dx=(x-c.x)/c.rx
    local dz=(z-c.z)/c.rz
    local r2=dx*dx+dz*dz
    -- Finite overlapping ellipsoid section of THE ORIGINAL source cloudlet.
    -- These spans are descriptors from CloudArchitecture, not hand-tuned
    -- templates or fixed per-species randomly seeded geometry.
    local support=max(0,1-r2*.42)
    local projected=sqrt(support)
    local localLower=c.y-c.sy*(.35+.37*projected)
    local w=c.alpha/((1+1.7*r2)*(1+1.7*r2)*(1+1.7*r2))
    sum=sum+w*localLower
    weight=weight+w
    maxPeak=max(maxPeak,w)
  end
  if weight<1e-11 then return mean end
  -- Retain connected carrier between authentic cloudlet centres, but allow
  -- stronger convex mass where one original footprint dominates.
  local dominant=max(0,min(1,maxPeak))
  local h=sum/weight - 6.0*dominant
  return max(mean-42,min(mean+32,h))
end
function M.prepare(clouds,regions,cell,parent)
  clear(regions)
  if type(clouds)~='table' or type(regions)~='table' or
      type(parent)~='table' then
    return {accepted=false,reason='missing-original-source-or-legacy'}
  end
  cell=tonumber(cell) or 120
  if not finite(cell) or cell<48 or cell>240 then
    return {accepted=false,reason='invalid-world-cell'}
  end
  -- Reuse the S514 preflight result from this SAME source update, avoiding
  -- duplicate scanning/allocation or a second weather ownership pass.
  if parent.accepted~=true or parent.regions<2 or parent.regions>12 then
    return {accepted=false,reason='S514-preflight:'..tostring(parent.reason)}
  end
  local members={}
  for i=1,#clouds do
    local c=clouds[i]
    if type(c)=='table' and tostring(c.cloudType or c.family)=='stratocumulus' and
        c._frontCloud~=true and c._s490CohortRole==nil and c._s490CohortRegime==nil then
      local m=originalMember(c,cell)
      if not m then return {accepted=false,reason='malformed-original-member'} end
      members[#members+1]=m
    end
  end
  if #members~=parent.members then return {accepted=false,reason='member-count-drift'} end
  local cache,knots={},0
  local total,minimum,maximum=0,huge,-huge
  local function node(ix,iz)
    local key=ix..':'..iz
    local h=cache[key]
    if h==nil then
      h=originalFootprint(members,parent.originX+ix*cell,
        parent.originZ+iz*cell,parent.mean)
      cache[key]=h
      knots=knots+1
      total=total+h
      minimum=min(minimum,h)
      maximum=max(maximum,h)
    end
    return h
  end
  local fields={}
  for i=1,#regions do
    local r=regions[i]
    if r._S512ScSourceWorldRegion==true and r.mode==5 and
        r.family=='stratocumulus' and r.front~=true and
        type(r._S514ScFineMemberField)=='table' and
        r.n==#r.members and r.n>=1 then
      local ix,iz=r.rx*12,r.rz*12
      if not finite(ix) or not finite(iz) then clear(regions);return {accepted=false,reason='invalid-region'} end
      local rows,edge={},{}
      local last=0
      for j=0,4 do
        local row={}
        for k=0,4 do
          local h=node(ix+k*3,iz+j*3)
          if k<4 then row[k+1]=h
          elseif j<4 then edge[j+1]=h
          else last=h end
        end
        rows[j+1]=row
      end
      fields[#fields+1]={region=r,bounds=r._S514ScFineMemberField.bounds,
        rows=rows,edge=edge,last=last,owners=#members,resolution=5}
    end
  end
  if #fields~=parent.regions or knots<4 then
    clear(regions);return {accepted=false,reason='partial-source-region-support'}
  end
  local globalMean=total/knots
  for i=1,#fields do
    local f=fields[i]
    f.mean=globalMean
    f.region._S515ScMemberShapeField=f
    f.region=nil
  end
  return {accepted=true,reason='real-member-lower-mass-overlap',regions=#fields,
    members=#members,knotsWorld=knots,knotsPerRegion=25,
    minHeight=minimum,maxHeight=maximum,amplitude=maximum-minimum,
    mean=globalMean,sourceMean=parent.mean}
end
function M.mode(r,front,mode,s137,physical,s512,trial)
  local f=r and r._S515ScMemberShapeField
  if (trial~=1 and trial~=2) or s137~=true or physical~=true or
      s512~=true or front~=false or mode~=5 or type(r)~='table' or
      r.family~='stratocumulus' or r._S512ScSourceWorldRegion~=true or
      r.frontOwned or r.stormOwned or r.convective or type(f)~='table' or
      f.resolution~=5 or type(f.bounds)~='table' or #f.bounds~=4 or
      type(f.rows)~='table' or #f.rows~=5 or
      type(f.edge)~='table' or #f.edge~=4 or
      not finite(f.mean) or not finite(f.last) then return 0 end
  for i=1,4 do
    if not finite(f.bounds[i]) or not finite(f.edge[i]) then return 0 end
  end
  if f.bounds[2]<=f.bounds[1] or f.bounds[4]<=f.bounds[3] then return 0 end
  for i=1,5 do
    if type(f.rows[i])~='table' or #f.rows[i]~=4 then return 0 end
    for j=1,4 do if not finite(f.rows[i][j]) then return 0 end end
  end
  return trial+2 -- 3 gentle and 4 strong, reusing the verified S514 uniforms
end
return M
