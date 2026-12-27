-- S513 PRIVATE: original per-member world-height field for existing S512 Sc regions.
-- Does not create, discard, reassign, cull or otherwise alter a cloud owner.
-- Four source-weighted knots are evaluated on a shared world lattice; adjacent
-- cells receive IDENTICAL world-space values along their common edge.
local M={}
local floor,abs,max,min=math.floor,math.abs,math.max,math.min
local huge=math.huge
local TILE=12
local function finite(x)
  return type(x)=='number' and x==x and x~=huge and x~=-huge
end
local function owner(c)
  if type(c)~='table' or tostring(c.cloudType or c.family)~='stratocumulus' or
      c._frontCloud==true or c._s490CohortRole~=nil or c._s490CohortRegime~=nil then return nil end
  local ix,iz,cx,cy,cz=tonumber(c.ix),tonumber(c.iz),tonumber(c.cx),tonumber(c.cy),tonumber(c.cz)
  local sy,sx,sz=tonumber(c.spanY),tonumber(c.spanX),tonumber(c.spanZ)
  if not (finite(ix) and finite(iz) and finite(cx) and finite(cy) and finite(cz) and
          finite(sx) and finite(sy) and finite(sz)) then return nil end
  if abs(ix-floor(ix))>1e-7 or abs(iz-floor(iz))>1e-7 or
      sx<8 or sy<6 or sz<8 or sx>1400 or sy>350 or sz>1400 then return nil end
  return {ix=ix,iz=iz,x=cx,y=cy,z=cz,sx=sx,sy=sy,sz=sz,
    a=max(.02,min(1,tonumber(c.fadeAlpha) or .8)),
    -- Clouds have a common condensation level but independently varying
    -- lower mass and vertical thickness; no invented heights or templates.
    base=cy-.38*sy}
end
local function evaluate(items,x,z,mean)
  local weighted,amount=0,0
  for i=1,#items do
    local c=items[i]
    local dx,dz=x-c.x,z-c.z
    local radius=max(90,min(340,.95*max(c.sx,c.sz)))
    local d=(dx*dx+dz*dz)/(radius*radius)
    local w=c.a/((1+d)*(1+d))
    weighted=weighted+w*c.base;amount=amount+w
  end
  if amount<1e-9 then return mean end
  return max(mean-18,min(mean+18,weighted/amount))
end
function M.prepare(clouds,regions,cell)
  -- Clear prior-frame evidence before every validation path, including bad input.
  if type(regions)=='table' then
    for i=1,#regions do
      if type(regions[i])=='table' then regions[i]._S513ScBaseField=nil end
    end
  end
  if type(clouds)~='table' or type(regions)~='table' then
    return {accepted=false,reason='missing-source'}
  end
  cell=tonumber(cell) or 120
  if not finite(cell) or cell<48 or cell>240 then
    return {accepted=false,reason='invalid-world-cell'}
  end
  local items,sumX,sumZ,sumB,sumW={},0,0,0,0
  for i=1,#clouds do
    local c=clouds[i]
    if type(c)=='table' and tostring(c.cloudType or c.family)=='stratocumulus' and
       c._frontCloud~=true and c._s490CohortRole==nil and c._s490CohortRegime==nil then
      local v=owner(c)
      if not v then return {accepted=false,reason='invalid-owner'} end
      items[#items+1]=v
      if #items>128 then return {accepted=false,reason='owner-budget'} end
      -- Original ix/iz are immutable; cx/cz may advect with the weather,
      -- so the offset is measured from THE SAME source field every frame.
      local w=v.a
      sumX=sumX+(v.x-v.ix*cell)*w
      sumZ=sumZ+(v.z-v.iz*cell)*w
      sumB=sumB+v.base*w;sumW=sumW+w
    end
  end
  if #items<4 or sumW<=0 then return {accepted=false,reason='insufficient-source'} end
  local base=sumB/sumW
  local ox,oz=sumX/sumW,sumZ/sumW
  local fills=0
  local cache={}
  local function corner(ix,iz)
    local key=ix..':'..iz
    local h=cache[key]
    if not h then
      h=evaluate(items,ox+ix*cell,oz+iz*cell,base)
      cache[key]=h
    end
    return h
  end
  local result={accepted=true,reason='original-source-base',members=#items,
    mean=base,originX=ox,originZ=oz,regions=0}
  for i=1,#regions do
    local r=regions[i]
    r._S513ScBaseField=nil -- every frame clears stale source identity
    if r._S512ScSourceWorldRegion==true and r.mode==5 and
       r.family=='stratocumulus' and r.front~=true and
       type(r.members)=='table' and r.n==#r.members and
       r.n>=1 and finite(r.rx) and finite(r.rz) then
      local ix,iz=r.rx*TILE,r.rz*TILE
      local loX,hiX=ox+ix*cell,ox+(ix+TILE)*cell
      local loZ,hiZ=oz+iz*cell,oz+(iz+TILE)*cell
      local f={bounds={loX,hiX,loZ,hiZ},
        heights={corner(ix,iz),corner(ix,iz+TILE),
                 corner(ix+TILE,iz),corner(ix+TILE,iz+TILE)},
        mean=base,realMembers=r.n,sourceMembers=#items}
      r._S513ScBaseField=f;fills=fills+1
    end
  end
  if fills<2 then
    for i=1,#regions do regions[i]._S513ScBaseField=nil end
    return {accepted=false,reason='insufficient-regions',members=#items,regions=fills}
  end
  result.regions=fills
  return result
end
function M.mode(r,front,mode,s137,physical,s512,trial)
  local f=r and r._S513ScBaseField
  if (trial~=1 and trial~=2) or s137~=true or physical~=true or s512~=true or
     front~=false or mode~=5 or type(r)~='table' or
     r._S512ScSourceWorldRegion~=true or r.family~='stratocumulus' or
     r.frontOwned or r.stormOwned or r.convective or type(f)~='table' then return 0 end
  if type(f.bounds)~='table' or type(f.heights)~='table' or
     not finite(f.mean) or #f.bounds~=4 or #f.heights~=4 then return 0 end
  for i=1,4 do if not finite(f.bounds[i]) or not finite(f.heights[i]) then return 0 end end
  if f.bounds[2]<=f.bounds[1] or f.bounds[4]<=f.bounds[3] then return 0 end
  return trial
end
return M
