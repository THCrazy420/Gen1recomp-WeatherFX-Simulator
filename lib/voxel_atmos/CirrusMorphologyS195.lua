-- Weather FX S195 / PRIVATE CIRRUS MORPHOLOGY RECONSTRUCTION, NOT S190 ORIGINAL.
-- Based on separately recovered S190/S191 visual references and WMO five-species
-- descriptions. Returns true 3-D density. Does not read camera/screen/time.
-- Never enabled by default. S193 shapes remain bit-exact in the OFF path.
local sin,cos,sqrt,abs,max,min=math.sin,math.cos,math.sqrt,math.abs,math.max,math.min
local M={version='S195-REFERENCE-RECONSTRUCTION-1'}
local function clamp(x,a,b) return max(a,min(b,x)) end
local function smooth(a,b,x)
  x=clamp((x-a)/(b-a),0,1)
  return x*x*(3-2*x)
end
-- Positive taper from an ellipsoid's core to its edge, stable and continuous.
local function ellipsoid(dx,dy,dz,rx,ry,rz)
  local d=sqrt((dx/rx)^2+(dy/ry)^2+(dz/rz)^2)
  return 1-smooth(.62,1.15,d)
end
local function fiber(dx,dy,r1,r2)
  local d=sqrt((dx/r1)^2+(dy/r2)^2)
  return 1-smooth(.68,1.24,d)
end
function M.prepare(c,b,rand,cloudKey)
  local id=cloudKey(c)
  local species=tostring(c.subtype or 'fibratus')
  local s={
    id=id,kind=species,
    cx=b.cx,cy=b.cy,cz=b.cz, co=b.co,si=b.si,dx=b.dx,dy=b.dy,dz=b.dz,
    arc=b.curvature*.72,
    curl=(rand(id,144)*2-1)*.22,
    arch=(rand(id,149)*2-1)*.65,
    wPhase=rand(id,145)*6.2831853,
    wFreq=3.8+rand(id,146)*3.2,
    thickness=.55+rand(id,147)*.47,
    shear=(rand(id,148)*2-1)*.36,
    tufts={},strands={},
    count=0,
  }
  local strandN=(species=='spissatus' and 4) or (species=='fibratus' and 3)
    or (species=='uncinus' and 2) or (species=='floccus' and 2)
    or (species=='castellanus' and 2) or 3
  for i=1,strandN do
    local u=rand(id,200+i)
    s.strands[i]={
      lateral=(u-.5)*.85+(i-(strandN+1)*.5)*.24,
      vertical=(rand(id,210+i)-.5)*.65,
      time=(rand(id,220+i)-.5)*.20,
      len=.69+rand(id,230+i)*.30,
      width=(.085+rand(id,240+i)*.065)*s.thickness,
      height=(.12+rand(id,250+i)*.09)*s.thickness,
      amp=.70+.30*rand(id,260+i),
      bend=(rand(id,270+i)*2-1)*.14,
      phase=rand(id,280+i)*6.2831853,
    }
  end
  local tuftN=(species=='floccus' and (2+math.floor(rand(id,300)*2)))
      or (species=='castellanus' and (3+math.floor(rand(id,301)*2)))
      or (species=='spissatus' and 3) or 0
  for i=1,tuftN do
    s.tufts[i]={
      u=-.68+(i-.5)*(1.32/tuftN)+(rand(id,310+i)-.5)*.24,
      lateral=(rand(id,320+i)-.5)*.6,
      y=(rand(id,330+i)-.5)*.24,
      width=.22+rand(id,340+i)*.10,
      height=.20+rand(id,350+i)*.13,
      depth=.17+rand(id,360+i)*.13,
      amp=.5+.5*rand(id,370+i),
    }
  end
  return s
end

function M.density(s,wx,wy,wz)
  local dx,dz=wx-s.cx,wz-s.cz
  local u=(dx*s.co+dz*s.si)/s.dx
  local v=(-dx*s.si+dz*s.co)/s.dz
  local y=(wy-s.cy)/s.dy
  if abs(u)>1.55 or abs(v)>1.7 or abs(y)>1.65 then return 0 end
  -- All displacements remain in an attached world-frame. The z (v) axis is
  -- physical cloud thickness, not a flat screen-space ribbon or sky card.
  local c=s.arc*(u*u-.22)+.10*sin(u*s.wFreq+s.wPhase)
  local lift=.26*u*s.arch + s.shear*.18*u*u
  local wispy=0
  for _,f in ipairs(s.strands) do
    local t=u+f.time
    local fade=1-smooth(f.len-.20,f.len+.06,abs(t))
    if fade>0 then
      local centerV=c+f.lateral +f.bend*t
      local centerY=lift+f.vertical +.06*sin(t*4.2+f.phase)
      if s.kind=='uncinus' and f==s.strands[1] then
        local hook=smooth(.19,.84,t)
        centerV=centerV+ (.75+s.curl)*hook*hook
        centerY=centerY+(.92+s.arch*.20)*hook*hook
      end
      if s.kind=='fibratus' then
        centerV=centerV+.10*sin(2.5*t+f.phase)*(.4+abs(t))
      end
      local width=f.width
      local height=f.height
      if s.kind=='spissatus' then
        local swollen=.16+.20*sin(t*3.5+f.phase)^2
        width=width+swollen*.33; height=height+swollen*.24
      elseif s.kind=='uncinus' and f==s.strands[1] then
        width=width*(1+.25*smooth(.36,.75,t))
        -- Curved uncinus tip: a world-space ice-fibre hook above the fallstreak,
    -- not a screen-space curl decal. The head remains finite in z/depth.
  elseif s.kind=='uncinus' then
    local tail= s.strands[1]
    if tail then
      local centerV=c+tail.lateral+(.75+s.curl)
      local capY=lift+tail.vertical+(.92+s.arch*.20)
      local tip=ellipsoid(u-.72,y-capY,v-centerV,.21,.20,.20)
      local bridge=ellipsoid(u-.66,y-(capY-.19),v-(centerV-.20),.25,.30,.21)
      wispy=max(wispy,tip*.58,bridge*.56)
    end
  elseif s.kind=='castellanus' then
        height=height*.65
      elseif s.kind=='floccus' then
        width=width*.60; height=height*.65
        fade=fade*(1-smooth(.17,.53,abs(t)))
      end
      local fill=fiber(v-centerV,y-centerY,width,height)*fade*f.amp
      -- Local air entrainment is a subtraction from source density, not a
      -- screen-coordinate opacity adjustment. Each seed has a different gap.
      local erode=.76+.24*sin(t*6.7+f.phase)*sin(v*5.2+f.phase)
      wispy=max(wispy,fill*max(.30,erode)*(s.kind=='floccus' and .25 or 1))
    end
  end
  if s.kind=='floccus' then
    for _,t in ipairs(s.tufts) do
      local body=ellipsoid(u-t.u,y-t.y,v-t.lateral,t.width,t.height,t.depth)
      local fall=1-smooth(.3,1.1,abs(u-(t.u-.35)))
      local trail=fiber(v-t.lateral-(t.u-u)*.25,y-t.y+(t.u-u)*.5,t.depth*.48,t.height*.48)
          *fall*smooth(.05,.28,t.u-u)
      wispy=max(wispy,body*.77*t.amp,trail*.38)
    end
    -- Curved uncinus tip: a world-space ice-fibre hook above the fallstreak,
    -- not a screen-space curl decal. The head remains finite in z/depth.
  elseif s.kind=='uncinus' then
    local tail= s.strands[1]
    if tail then
      local centerV=c+tail.lateral+(.75+s.curl)
      local capY=lift+tail.vertical+(.92+s.arch*.20)
      local tip=ellipsoid(u-.72,y-capY,v-centerV,.21,.20,.20)
      local bridge=ellipsoid(u-.66,y-(capY-.19),v-(centerV-.20),.25,.30,.21)
      wispy=max(wispy,tip*.58,bridge*.56)
    end
  elseif s.kind=='castellanus' then
    local base=wispy*.55
    for _,t in ipairs(s.tufts) do
      local tower=ellipsoid(u-t.u,y-(t.y+.50),v-t.lateral,t.width*.70,t.height*1.90,t.depth)
      local foot=ellipsoid(u-t.u,y-(t.y+.04),v-t.lateral,t.width*.8,t.height*.65,t.depth*.82)
      base=max(base,tower*.88*t.amp,foot*.55)
    end
    wispy=max(wispy,base)
  elseif s.kind=='spissatus' then
    for _,t in ipairs(s.tufts) do
      local puff=ellipsoid(u-t.u,y-t.y,v-t.lateral,t.width*1.5,t.height*1.1,t.depth*1.0)
      wispy=max(wispy,puff*.28*t.amp)
    end
  end
  return clamp(wispy,0,1)
end
return M
