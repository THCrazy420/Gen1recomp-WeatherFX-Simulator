-- Weather FX S196 / REFERENCE-GUIDED RECONSTRUCTION, not recovered S190/S191 source.
-- Real 3-D, camera-independent, cloud-identity-seeded cirrus ice anatomy.
-- PRIVATE opt-in only; caller defaults OFF and retains exact earlier code paths.
-- World-space geometry remains separate from fade, ambient, phase and opacity.
local sin,cos,sqrt,abs,max,min,floor,pi=math.sin,math.cos,math.sqrt,math.abs,math.max,math.min,math.floor,math.pi
local M={version='S196-3D-ANATOMY-TRIAL-1'}
local function clamp(x,a,b) return max(a,min(b,x)) end
local function smooth(a,b,x)
  local t=clamp((x-a)/(b-a),0,1)
  return t*t*(3-2*t)
end
local function lerp(a,b,t) return a+(b-a)*t end
local function addLobe(s,x,y,z,rx,ry,rz,weight,seedphase)
  s.lobes[#s.lobes+1]={x=x,y=y,z=z,rx=rx,ry=ry,rz=rz,
    ix=1/rx,iy=1/ry,iz=1/rz,weight=weight,phase=seedphase or 0}
end
-- Store a polygonal approximation of a smooth physical 3D ice-filament path.
-- All segment bounding and scaled closest-point coefficients are prepared once;
-- a volume voxel pays for only intersecting local segments.
local function addStrand(s,n,evaluator)
  local previous=nil
  for i=0,n do
    local t=i/n
    local x,y,z,radXY,radZ,intensity=evaluator(t)
    local p={x=x,y=y,z=z,rx=max(.045,radXY),rz=max(.055,radZ),intensity=intensity or 1}
    if previous then
      local a=previous
      local r=(a.rx+p.rx)*.5
      local rz=(a.rz+p.rz)*.5
      local vx,vy,vz=p.x-a.x,p.y-a.y,p.z-a.z
      local ix,iz=1/r,1/rz
      local sx,sy,sz=vx*ix,vy*ix,vz*iz
      local len2=max(.000001,sx*sx+sy*sy+sz*sz)
      s.paths[#s.paths+1]={
        x=a.x,y=a.y,z=a.z,ix=ix,iz=iz,vx=sx,vy=sy,vz=sz,invLen2=1/len2,
        loX=min(a.x,p.x)-r*1.20,hiX=max(a.x,p.x)+r*1.20,
        loY=min(a.y,p.y)-r*1.20,hiY=max(a.y,p.y)+r*1.20,
        loZ=min(a.z,p.z)-rz*1.20,hiZ=max(a.z,p.z)+rz*1.20,
        weight=(a.intensity+p.intensity)*.5
      }
    end
    previous=p
  end
end
function M.prepare(c,b,rand,cloudKey)
  local id=cloudKey(c)
  local kind=tostring(c.subtype or 'fibratus')
  local R=function(salt) return rand(id, salt) end
  -- Source coordinates are oriented only by immutable descriptor world angle.
  local s={cx=b.cx,cy=b.cy,cz=b.cz,co=b.co,si=b.si,dx=b.dx,dy=b.dy,dz=b.dz,
    id=id,kind=kind,paths={},lobes={}}
  local tilt=(R(401)*2-1)*.62
  if R(402)>.79 then tilt=tilt+(R(403)>.5 and .65 or -.65) end
  local bend=(R(404)*2-1)*.36
  local shear=(R(405)*2-1)*.27
  local turn=R(406)*2*pi
  local lift=(R(407)*2-1)*.12
  local function current(u,k)
    local posY=tilt*u+bend*(u*u-.36)+.08*sin(2.5*u+turn)+lift
    local posZ=shear*u+.13*sin(2.25*u+turn*.8)+k
    return posY,posZ
  end
  if kind=='fibratus' then
    local fibers=3+floor(R(408)*2)
    for j=1,fibers do
      local shift=(j-(fibers+1)*.5)*(.12+.05*R(420+j))
      local phase=R(430+j)*6.283185307
      local yoff=(R(440+j)-.5)*.14
      local span=.75+.23*R(450+j)
      local side=(R(460+j)-.5)*.16
      local thickness=.105+.038*R(470+j)
      addStrand(s,10,function(t)
        local u=(-.92+1.86*t)*span+side
        local y,z=current(u,shift)
        y=y+yoff+.040*sin(u*3.2+phase)
        z=z+.07*sin(u*2.7+phase)
        local taper=.46+.54*sin(pi*t)^.6
        return u,y,z,thickness*taper,(.14+.04*R(480+j))*taper,(.61+.34*R(490+j))*(.38+.62*sin(pi*t)^.5)
      end)
    end
  elseif kind=='uncinus' then
    local hrad=.24+.13*R(500)
    local endX=.44+.07*(R(501)-.5)
    local tailStartY=-.38+(R(502)-.5)*.25
    local endpointY=tailStartY+.51+.17*R(503)
    local v0=(R(504)-.5)*.26
    local curlSign=(R(505)>.50) and 1 or -1
    -- Tail to a continuously attached, curling comma head: no detached cap.
    addStrand(s,21,function(t)
      local u,y,z
      if t<=.71 then
        local w=t/.71
        u=lerp(-.94,endX,w)
        y=lerp(tailStartY,endpointY,w)+.12*sin(w*pi)*bend
        z=v0+shear*u+.11*sin(w*2.7+turn)
      else
        local w=(t-.71)/.29
        local theta=w*pi*1.46
        u=endX+curlSign*hrad*sin(theta)
        y=endpointY+hrad*1.26*(1-cos(theta))
        z=v0+shear*endX+.11*sin(2.7+turn)+.13*sin(theta*.6)
      end
      local taper=.72+.26*sin(pi*t)
      return u,y,z,.13*taper,.16*taper,.63+.28*sin(pi*t)
    end)
    -- Thin downwind fallstreak, shares the exact attached head's origin.
    addStrand(s,12,function(t)
      local u=lerp(-.99,endX,t)
      local y=lerp(tailStartY-.12,endpointY,t)+.07*sin(pi*t)
      local z=v0+shear*u+.11*sin(t*2.7+turn)-.12*(1-t)
      local taper=.44+.56*sin(pi*t)^.65
      return u,y,z,.076*taper,.12*taper,.30+.40*sin(pi*t)
    end)
  elseif kind=='spissatus' then
    local fibers=4+floor(R(510)*2)
    for j=1,fibers do
      local shift=(j-(fibers+1)*.5)*.18+(R(520+j)-.5)*.22
      local yoff=(R(530+j)-.5)*.24
      local xshift=(R(540+j)-.5)*.13
      local a=R(550+j)*6.283185307
      addStrand(s,10,function(t)
        local u=-.94+1.87*t+xshift
        local y,z=current(u,shift)
        y=y+yoff+.07*sin(t*4.1+a)
        z=z+.10*sin(t*3.3+a)
        local taper=.40+.60*sin(pi*t)^.55
        return u,y,z,(.19+.055*R(560+j))*taper,(.19+.07*R(570+j))*taper,
          (.63+.31*R(580+j))*(.34+.66*sin(pi*t)^.55)
      end)
    end
    for j=1,3 do
      local u=-.55+(j-1)*.46+(R(590+j)-.5)*.22
      local y,z=current(u,(R(600+j)-.5)*.33)
      addLobe(s,u,y,z,.22+.07*R(610+j),.16+.05*R(620+j),.23+.06*R(630+j),.38,R(640+j)*6.28)
    end
  elseif kind=='floccus' then
    -- Isolated feather-like ice tufts, each with its own falling fibre.
    local n=2+floor(R(650)*3)
    for j=1,n do
      local u=-.75+1.5*(j-.5)/n+(R(660+j)-.5)*.31
      local y,z=current(u,(R(670+j)-.5)*.64)
      y=y+(R(680+j)-.5)*.32
      local rx=.15+.095*R(690+j)
      local ry=.17+.13*R(700+j)
      local rz=.18+.10*R(710+j)
      addLobe(s,u,y,z,rx,ry,rz,.63+.23*R(720+j),R(730+j)*6.28)
      addLobe(s,u+.095,y+.060,z+.035,rx*.67,ry*.65,rz*.79,.43,R(740+j)*6.28)
      local length=.25+.32*R(750+j)
      local drift=(R(760+j)*2-1)*.2
      addStrand(s,7,function(t)
        return u-length*t,y-ry*.12-.44*t,z+.04+drift*t,
          .105*(1-.60*t),.12*(1-.60*t),(.37-.25*t)
      end)
    end
  elseif kind=='castellanus' then
    -- A continuous fibrous base supports uneven, wind-leaning tall turrets.
    for j=1,2 do
      local shift=(j-1.5)*.15
      addStrand(s,11,function(t)
        local u=-.94+1.88*t
        local y,z=current(u,shift)
        local edge=.50+.5*sin(pi*t)^.65
        return u,y-.28,z,.115*edge,.15*edge,.51*edge
      end)
    end
    local n=2+floor(R(770)*4)
    for j=1,n do
      local u=-.72+1.45*(j-.5)/n+(R(780+j)-.5)*.26
      local baseY,z=current(u,(R(790+j)-.5)*.32)
      baseY=baseY-.28
      local rise=.40+.43*R(800+j)
      local lean=(R(810+j)-.5)*.39
      addStrand(s,9,function(t)
        local x=u+lean*t*t
        local y=baseY+rise*t
        local zz=z+.16*t*(R(820+j)-.5)
        local width=(.11+.055*R(830+j))*(.7+.4*sin(pi*t)^.5)
        return x,y,zz,width,width*1.3,.43+.34*sin(pi*t)
      end)
      addLobe(s,u+lean,baseY+rise,z+.05,.17+.09*R(840+j),.16+.08*R(850+j),.16+.10*R(860+j),.73,R(870+j)*6.28)
    end
  else
    -- Unknown species: fine continuous 3D filaments, not a missing-cloud fallback.
    addStrand(s,10,function(t)
      local u=-.93+1.86*t;local y,z=current(u,0)
      return u,y,z,.12,.16,.7*sin(pi*t)^.5
    end)
  end
  return s
end
function M.density(s,wx,wy,wz)
  local ddx,ddz=wx-s.cx,wz-s.cz
  local u=(ddx*s.co+ddz*s.si)/s.dx
  local v=(-ddx*s.si+ddz*s.co)/s.dz
  local y=(wy-s.cy)/s.dy
  if abs(u)>1.65 or abs(v)>1.65 or abs(y)>2.08 then return 0 end
  local best=0
  for i=1,#s.paths do
    local p=s.paths[i]
    if u>=p.loX and u<=p.hiX and y>=p.loY and y<=p.hiY and v>=p.loZ and v<=p.hiZ then
      local dx=(u-p.x)*p.ix
      local dy=(y-p.y)*p.ix
      local dz=(v-p.z)*p.iz
      local t=clamp((dx*p.vx+dy*p.vy+dz*p.vz)*p.invLen2,0,1)
      local ex,ey,ez=dx-t*p.vx,dy-t*p.vy,dz-t*p.vz
      local d2=ex*ex+ey*ey+ez*ez
      if d2<1.5 then
        local value=(1-smooth(.35,1.48,d2))*p.weight
        if value>best then best=value end
      end
    end
  end
  for i=1,#s.lobes do
    local l=s.lobes[i]
    local xx=(u-l.x)*l.ix
    if abs(xx)<1.25 then
      local yy=(y-l.y)*l.iy
      if abs(yy)<1.25 then
        local zz=(v-l.z)*l.iz
        local d2=xx*xx+yy*yy+zz*zz
        if d2<1.65 then
          -- Seed-local asymmetric lobes (3-D), no repeated spheres-in-a-row.
          local irregular=1+.10*sin(xx*3.4+l.phase)*sin(zz*2.9-l.phase)
          local value=(1-smooth(.27,1.48,d2*irregular))*l.weight
          if value>best then best=value end
        end
      end
    end
  end
  return clamp(best,0,1)
end
return M
