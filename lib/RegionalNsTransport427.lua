local V = ...
-- S427 PRIVATE, OFF by default. This gate owns NO weather state and creates
-- NO cloud. Only source-registered S424 regional Ns with the original active
-- S404 Field8 physical VDB is allowed to change S108 optical integration.
local M={}
local function finite(v)
  return type(v)=='number' and v==v and v>-math.huge and v<math.huge
end
function M.qualified(field,front,owner,vdbReady,field8Qualified)
  return type(field)=='table' and field.worldOwned==true and
    type(field.sourceKey)=='string' and #field.sourceKey>0 and
    type(field.ownerKey)=='string' and #field.ownerKey>0 and
    finite(field.x) and finite(field.z) and
    finite(field.rx) and finite(field.rz) and
    finite(field.low) and finite(field.high) and finite(field.coverage) and
    field.rx>=1400 and field.rz>=1700 and field.high>field.low+50 and
    field.coverage>.06 and field.coverage<=1 and
    type(front)=='table' and front.front==true and front.mode==2 and
    front.key==field.ownerKey and front._detachedWispOnly~=true and
    type(owner)=='table' and owner.field==8 and
    vdbReady==true and field8Qualified==true
end
-- A deterministic scalar reference of the GLSL normalized footprint clip.
-- The production shader performs the same computation in the existing ray.
-- Used by source/geometry regression, never by a render loop.
function M.clipFootprint(px,pz,dx,dz,cx,cz,rx,rz,lo,hi)
  if not (finite(px) and finite(pz) and finite(dx) and finite(dz) and
      finite(cx) and finite(cz) and finite(rx) and finite(rz) and
      finite(lo) and finite(hi) and rx>0 and rz>0 and hi>=lo) then return nil end
  local x,z=(px-cx)/rx,(pz-cz)/rz
  local u,v=dx/rx,dz/rz
  local a=u*u+v*v
  local b=x*u+z*v
  local c=x*x+z*z-1.09*1.09
  if a<1e-12 then return c<0 and lo or nil,c<0 and hi or nil end
  local disc=b*b-a*c
  if disc<=0 then return nil end
  local center,half=-b/a,math.sqrt(math.max(0,disc))/a
  local l,h=math.max(lo,center-half),math.min(hi,center+half)
  if h<=l then return nil end
  return l,h
end
function M.integrateDensity(fn,lo,hi,coverage)
  assert(type(fn)=='function' and finite(lo) and finite(hi) and hi>=lo and
    finite(coverage) and coverage>=0 and coverage<=1)
  local d=hi-lo
  local v=(5*fn(lo+d*.1127016654)+8*fn(lo+d*.5)+
       5*fn(lo+d*.8872983346))/18
  return math.max(0,v)*d*coverage
end
return M
