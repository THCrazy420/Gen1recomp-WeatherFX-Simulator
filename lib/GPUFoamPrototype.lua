-- Weather FX 8.5.5 performance pass 14: procedural foam GPU-oracle prototype.
--
-- This file intentionally does NOT replace production foam yet. Production
-- ConnectedWater3D now submits the exact existing foam rows through the shared
-- binary stream. This module defines the compact ribbon descriptor and exact
-- CPU expansion oracle required before a future shader is allowed to synthesize
-- those rows on GPU. No density, candidate, wave, or visual equation changes.
local V=...
local F={}
local floor,max,min,sqrt,sin,pi=math.floor,math.max,math.min,math.sqrt,math.sin,math.pi
local TAU=pi*2
local function hash(x,y)local n=(x*374761393+y*668265263)%2147483647;n=(n*48271)%2147483647;return n/2147483647 end

-- desc = {cx,cz,ax,az,half,halfWidth,strength,seed,yLift}
-- heightFn(x,z) must return the exact authored water Y for the current frame.
function F.expandRibbon(desc,heightFn,out)
  out=out or {};local n=0
  local cx,cz=desc[1],desc[2];local ax,az=desc[3],desc[4];local half,halfWidth=desc[5],desc[6]
  local strength=max(0,min(1,tonumber(desc[7]) or 0));if strength<=0 then return out,0 end
  local seed=desc[8] or 0;local yLift=desc[9] or .09
  local al=sqrt(ax*ax+az*az);if al<1e-6 then ax,az,al=1,0,1 end;ax,az=ax/al,az/al
  local bx,bz=-az,ax;local vis=sqrt(strength);half=half*vis;halfWidth=halfWidth*strength
  local plx,ply,plz,prx,pry,prz,prevU=nil,nil,nil,nil,nil,nil,nil
  local function push(x,y,z,u,v)
    n=n+1;local r=out[n];if not r then r={};out[n]=r end;r[1],r[2],r[3],r[4],r[5],r[6]=x,y,z,u,v,1
  end
  for j=0,4 do
    local u=j/4;local s=(u*2-1)*half;local taper=.10+.90*(sin(pi*u)^.72)
    local crooked=(hash(seed+j*37,19+j*11)-.5)*halfWidth*.80
    local ccx=cx+ax*s+bx*crooked;local ccz=cz+az*s+bz*crooked;local w=halfWidth*taper
    local lx,lz=ccx+bx*w,ccz+bz*w;local rx,rz=ccx-bx*w,ccz-bz*w
    local lift=yLift+.025*sin((u+seed*.013)*TAU)
    local ly=(heightFn and heightFn(lx,lz) or 0)+lift;local ry=(heightFn and heightFn(rx,rz) or 0)+lift
    if plx then
      push(plx,ply,plz,prevU,0);push(prx,pry,prz,prevU,1);push(rx,ry,rz,u,1)
      push(plx,ply,plz,prevU,0);push(rx,ry,rz,u,1);push(lx,ly,lz,u,0)
    end
    plx,ply,plz,prx,pry,prz,prevU=lx,ly,lz,rx,ry,rz,u
  end
  for i=#out,n+1,-1 do out[i]=nil end
  return out,n
end

function F.descriptorFloats() return 9 end
function F.verticesPerRibbon() return 24 end
function F.uploadReductionRatio() return 9/(24*6) end -- descriptor floats / expanded legacy floats
function F.status() return {productionEnabled=false,reason='native shader/framebuffer parity not yet qualified',descriptorFloats=9,legacyFloats=24*6} end
return F
