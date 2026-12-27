local V=...
-- S428 independent OFF-by-default source-geometry reference. This module
-- cannot create weather, own a cloud, edit global sky, or activate the trial.
local M={}
local function finite(x)
  return type(x)=='number' and x==x and x>-math.huge and x<math.huge
end
function M.qualified(p,area,mat,eyeY,focalY)
  if not(type(p)=='table' and p.worldOwned==true and
    (p.regime=='regional-canopy' or p.regime=='synoptic-shield' or p.regime=='frontal-line') and
    type(p.sourceKey)=='string' and #p.sourceKey>0 and
    finite(p.x) and finite(p.z) and finite(p.relativeX) and finite(p.relativeZ) and
    finite(p.rx) and finite(p.rz) and finite(p.coverage) and
    finite(p.seed) and p.coverage>.06 and p.coverage<=1 and
    p.rx>=1400 and p.rz>=1700 and finite(eyeY) and finite(focalY) and focalY>0 and
    type(area)=='table' and type(mat)=='table') then return false end
  for i=1,4 do if not(finite(area[i]) and finite(mat[i])) then return false end end
  if not (math.abs(area[1]-p.relativeX)<.001 and math.abs(area[2]-p.relativeZ)<.001 and
    math.abs(area[3]-p.rx)<.001 and math.abs(area[4]-p.rz)<.001 and
    math.abs(mat[1]-p.coverage)<.00001 and math.abs(mat[2]-p.seed)<.00001 and
    mat[4]>mat[3]+50 and eyeY>-10000 and eyeY<40000) then return false end
  return true
end
-- Finite ray against the same 225..485 Y slab and 1.09-radius XY footprint
-- used by the S422 shader. The sky shader calls the equivalent GLSL.
-- r=(dx,dy,dz) is a normalized world ray and p is observer-relative source.
function M.intersect(dx,dy,dz,eyeY,cx,cz,wx,wz,low,high,maxDistance)
  if not(finite(dx) and finite(dy) and finite(dz) and finite(eyeY) and
    finite(cx) and finite(cz) and finite(wx) and finite(wz) and
    finite(low) and finite(high) and low<high and wx>0 and wz>0 and
    finite(maxDistance) and maxDistance>0) then return nil end
  local lo,hi=0,maxDistance
  if math.abs(dy)>1e-6 then
    local t1,t2=(low-eyeY)/dy,(high-eyeY)/dy
    lo=math.max(lo,math.min(t1,t2))
    hi=math.min(hi,math.max(t1,t2))
  elseif eyeY<low or eyeY>high then return nil end
  if hi<=lo then return nil end
  local px,pz=-cx/wx,-cz/wz
  local nx,nz=dx/wx,dz/wz
  local a,b=nx*nx+nz*nz,px*nx+pz*nz
  local c=px*px+pz*pz-1.09^2
  if a<1e-12 then return c<0 and lo or nil,c<0 and hi or nil end
  local disc=b*b-a*c
  if disc<=0 then return nil end
  local mid,half=-b/a,math.sqrt(math.max(0,disc))/a
  lo,hi=math.max(lo,mid-half),math.min(hi,mid+half)
  if hi<=lo then return nil end
  return lo,hi
end
function M.integrate(fn,lo,hi,coverage,steps)
  assert(type(fn)=='function' and finite(lo) and finite(hi) and hi>=lo and
    finite(coverage) and coverage>=0 and coverage<=1 and
    steps==math.floor(steps) and steps>=1 and steps<=96)
  local h=(hi-lo)/steps
  local tau=0
  for i=0,steps-1 do tau=tau+math.max(0,fn(lo+(i+.5)*h))*h*coverage/260 end
  return tau
end
return M
