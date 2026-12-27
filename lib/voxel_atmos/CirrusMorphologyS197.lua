-- Weather FX S197 private WMO-guided structural refinement.
-- New authored implementation; NOT recovered S190/S191/S192 source.
-- Inherits S196's validated continuous filament code for fib/unc/spiss.
-- Only floccus and castellanus use newly prepared sparse 3D geometry.
-- Identity is seeded from persistent world cloud IDs; never from the camera.
local V=...
local earlier=V.require('CirrusMorphologyS196')
local sin,cos,pi,min,max,abs,floor=math.sin,math.cos,math.pi,math.min,math.max,math.abs,math.floor
local M={version='S197-WMO-IRREGULAR-ICE-1'}
local function clamp(v,a,b) return max(a,min(b,v)) end
local function addLobe(s,x,y,z,rx,ry,rz,w,phase)
  s.lobes[#s.lobes+1]={x=x,y=y,z=z,rx=rx,ry=ry,rz=rz,
    ix=1/rx,iy=1/ry,iz=1/rz,weight=w,phase=phase or 0}
end
-- Dense control-curve precompute: closest-point interpolation is 3D, not a
-- 2D screen ribbon. Filament endpoint thickness and attenuation are continuous.
local function strand(s,steps,sample)
  local last=nil
  for i=0,steps do
    local t=i/steps
    local x,y,z,r,rz,w=sample(t)
    local p={x=x,y=y,z=z,r=max(.035,r),rz=max(.045,rz),w=w or 1}
    if last then
      local rr=(last.r+p.r)*.5
      local zz=(last.rz+p.rz)*.5
      local ix,iz=1/rr,1/zz
      local vx,vy,vz=(p.x-last.x)*ix,(p.y-last.y)*ix,(p.z-last.z)*iz
      s.paths[#s.paths+1]={x=last.x,y=last.y,z=last.z,ix=ix,iz=iz,vx=vx,vy=vy,vz=vz,
        invLen2=1/max(1e-6,vx*vx+vy*vy+vz*vz),
        loX=min(last.x,p.x)-rr*1.2,hiX=max(last.x,p.x)+rr*1.2,
        loY=min(last.y,p.y)-rr*1.2,hiY=max(last.y,p.y)+rr*1.2,
        loZ=min(last.z,p.z)-zz*1.2,hiZ=max(last.z,p.z)+zz*1.2,
        weight=(last.w+p.w)*.5}
    end
    last=p
  end
end
local function centers(R,n,salt)
  local out={}
  -- Stable rejection sampling avoids obvious equally spaced towers.
  for k=1,48 do
    local x=-.76+1.52*R(salt+2*k)
    local valid=true
    for j=1,#out do if abs(x-out[j])<.20 then valid=false;break end end
    if valid then out[#out+1]=x;if #out==n then break end end
  end
  table.sort(out)
  return out
end
function M.prepare(c,b,rand,cloudKey)
  local s=earlier.prepare(c,b,rand,cloudKey)
  local kind=s.kind
  if kind~='floccus' and kind~='castellanus' then return s end
  local id=cloudKey(c)
  local R=function(salt) return rand(id, salt) end
  s.paths={};s.lobes={}
  local shear=(R(910)*2-1)*.30
  local skew=(R(911)*2-1)*.28
  local riseAngle=(R(912)*2-1)*.26
  local phase=R(913)*2*pi
  local function base(x)
    local y=skew*x +.065*sin(2.1*x+phase)
    local z=shear*x+.095*sin(2.8*x+phase)
    return y,z
  end
  if kind=='castellanus' then
    -- Continuous common ice-fibre root: a turret MUST have a physical base.
    for j=1,2 do
      local zShift=(j==1 and -.10 or .09)
      local offset=(R(915+j)-.5)*.10
      strand(s,13,function(t)
        local x=-.98+1.96*t
        local by,bz=base(x)
        local taper=.37+.63*sin(pi*t)^.52
        return x,by-.31+offset,bz+zShift,.10*taper,.14*taper,
          (.48+.14*sin(t*3.7+phase))*taper
      end)
    end
    local n=2+floor(R(919)*3)
    local roots=centers(R,n,930)
    for j,x in ipairs(roots) do
      local by,bz=base(x)
      local rootY=by-.30
      local h=.36+.37*R(1030+j)
      local lean=(R(1050+j)-.5)*.55+riseAngle*.24
      local twist=R(1070+j)*2*pi
      local vlean=(R(1080+j)-.5)*.35
      local crownX=x+lean
      local crownZ=bz+vlean
      -- Main axis blends into its root and tapers towards a fibrous crown.
      strand(s,10,function(t)
        local x1=x+lean*t*t+.044*sin(pi*t)*sin(twist+1.8*t)
        local y1=rootY+h*t
        local z1=bz+vlean*t*t+.04*sin(pi*t)
        local taper=.66+.28*sin(pi*t)^.6
        return x1,y1,z1,.12*taper,.17*taper,.47+.20*sin(pi*t)
      end)
      -- Irregular attached crown fibres, not identically-spaced ball caps.
      local rays=2+floor(R(1090+j)*2)
      for ray=1,rays do
        local theta=twist+ray*2.3999632297+.5*(R(1100+j*7+ray)-.5)
        local reach=.17+.18*R(1150+j*7+ray)
        local rootT=.54+.17*R(1200+j*7+ray)
        local x0=x+lean*rootT*rootT
        local y0=rootY+h*rootT
        local z0=bz+vlean*rootT*rootT
        strand(s,7,function(t)
          local u=x0+lean*(1-rootT)*t + cos(theta)*reach*t
          local v=y0+h*(1-rootT)*t+sin(theta)*reach*.30*t
          local z=z0+vlean*(1-rootT)*t+sin(theta)*reach*.58*t
          local taper=.88-.69*t
          return u,v,z,.095*taper,.125*taper,.46*(1-.35*t)
        end)
      end
      -- One compact fibrous condensate nucleus; avoid identical spherical rows.
      if R(1250+j)>.42 then
        addLobe(s,crownX,rootY+h-.045,crownZ,
          .115+.055*R(1260+j),.105+.06*R(1270+j),.105+.05*R(1280+j),
          .47+.20*R(1290+j),twist)
      end
    end
  else
    -- Cirrus floccus: isolated and non-periodic tufts, each shedding trails.
    local n=2+floor(R(1310)*3)
    local roots=centers(R,n,1320)
    for j,x in ipairs(roots) do
      local yy,zz=base(x)
      yy=yy+(R(1420+j)-.5)*.55
      zz=zz+(R(1430+j)-.5)*.61
      local sx=.115+.075*R(1440+j)
      local sy=.125+.095*R(1450+j)
      local sz=.13+.065*R(1460+j)
      local turn=R(1470+j)*2*pi
      addLobe(s,x,yy,zz,sx,sy,sz,.65+.2*R(1480+j),turn)
      -- Branch fan starts inside the same tuft, not a detached row of circles.
      local rays=2+floor(R(1490+j)*2)
      for ray=1,rays do
        local theta=turn+ray*2.39996
        local length=.22+.31*R(1510+j*7+ray)
        local xdir=.42+R(1540+j*7+ray)*.5
        strand(s,9,function(t)
          local droop=t*t
          local x1=x+length*t*(xdir+.26*cos(theta))
          local y1=yy+.12*t*sin(theta)-.45*droop
          local z1=zz+.15*t*cos(theta)+.22*t*sin(theta)
          local taper=(1-.76*t)*(.82+.15*sin(pi*t))
          return x1,y1,z1,.078*taper,.091*taper,.45*(1-.56*t)
        end)
      end
    end
  end
  return s
end
function M.density(s,wx,wy,wz) return earlier.density(s,wx,wy,wz) end
return M
