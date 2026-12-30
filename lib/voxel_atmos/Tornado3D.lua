-- World-space 3D Gale tornado renderer.
-- Procedural geometry only: no texture assets, no per-particle simulation and
-- no persistent GPU uploads. At most three ordinary funnels are expected; the
-- config hard-caps four. Terrain/buildings occlude the translucent funnel via
-- the host depth buffer.
local V = ...
local T3={}
local floor,sin,cos,sqrt,max,min,pi=math.floor,math.sin,math.cos,math.sqrt,math.max,math.min,math.pi
local verts={}; local vertCount=0; local mesh=nil; local meshCap=0; local shader=nil
local stormR,stormG,stormB,stormFlow=1,1,1,0
local emitCenterX,emitCenterZ=0,0
local classicRenderer=nil
local function chosenTier()
  local ok,S=pcall(V.require,"Settings")
  if ok and S and type(S.get)=="function" then
    local good,v=pcall(S.get,"tornadoRealism")
    if good and (v=="low" or v=="medium" or v=="hyper") then return v end
  end
  return "hyper" -- existing saves/tests retain their current full appearance
end
T3.realismTier=chosenTier
local FMT={{"VertexPosition","float",3},{"TornadoTint","float",4},{"TornadoAge","float",1},{"TornadoCenter","float",2}}

local function clamp(v,a,b) if v<a then return a elseif v>b then return b end return v end
local function smooth(t) t=clamp(t,0,1); return t*t*(3-2*t) end
local function hash(a,b,c)
  local n=sin((a or 0)*12.9898+(b or 0)*78.233+(c or 0)*37.719)*43758.5453
  return n-floor(n)
end
local function clear() vertCount=0 end
local function push(x,y,z,r,g,b,a)
  vertCount=vertCount+1
  local row=verts[vertCount]
  if not row then row={0,0,0,0,0,0,0,0,0,0};verts[vertCount]=row end
  row[1],row[2],row[3],row[4],row[5],row[6],row[7],row[8],row[9],row[10]=x,y,z,r*stormR,g*stormG,b*stormB,a,stormFlow,emitCenterX,emitCenterZ
end
local function quadS(x1,y1,z1,x2,y2,z2,x3,y3,z3,x4,y4,z4,r,g,b,a)
  push(x1,y1,z1,r,g,b,a);push(x2,y2,z2,r,g,b,a);push(x3,y3,z3,r,g,b,a)
  push(x1,y1,z1,r,g,b,a);push(x3,y3,z3,r,g,b,a);push(x4,y4,z4,r,g,b,a)
end

local function shaderGet()
  if shader~=nil then return shader or nil end
  if not (love and love.graphics and love.graphics.newShader) then shader=false;return nil end
  local ok,s=pcall(love.graphics.newShader,[[
#ifdef VERTEX
  extern mat4 vp;
  attribute vec4 TornadoTint;
  attribute float TornadoAge;
  attribute vec2 TornadoCenter;
  varying vec4 vCol;
  varying vec3 vWorld;
  varying float vStormFlow;
  vec4 position(mat4 t, vec4 v){
    vCol=TornadoTint;
    // Rotate a relative horizontal sample frame. Cartesian coordinates keep
    // condensation continuous across the old atan branch cut and vortex eye.
    vec2 p=v.xz-TornadoCenter;
    float cs=cos(TornadoAge), sn=sin(TornadoAge);
    vWorld=vec3(cs*p.x+sn*p.y,v.y,-sn*p.x+cs*p.y);
    vStormFlow=TornadoAge;
    return vp*vec4(v.xyz,1.0);
  }
#endif
#ifdef PIXEL
  varying vec4 vCol;
  varying vec3 vWorld;
  varying float vStormFlow;
  extern float hyperDetail;
  vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc){
    // Advect low-frequency rolls and rising filaments with the same
    // material as the mesh, independent of the camera and map origin.
    vec3 p=vWorld;
    float flow=vStormFlow;
    float lift=p.y-flow*4.1;
    float bend=sin(p.x*.26+p.z*.17-lift*.12);
    float roll=sin(-p.x*.21+p.z*.23+lift*.15+1.9*bend);
    float wisp=sin(p.x*.48-p.z*.31+lift*.09+2.7*roll);
    float optical=.82+.18*roll+.14*wisp;
    if (hyperDetail>.5) {
      // Narrow twisting streamers follow the large rising rolls. The
      // product breaks up repeat bands without another sine per fragment.
      float fine=sin(p.z*.91+p.x*.43-lift*.19+2.4*wisp+1.3*bend);
      optical+=fine*(.15+.065*roll);
    }
    optical=clamp(optical,.28,1.);
    vec4 smoke=vCol*color;
    smoke.rgb*=.78+.22*optical;
    smoke.a*=optical;
    return smoke;
  }
#endif
]])
  shader=(ok and s) or false;return shader or nil
end

local function cloudY(T)
  local ok,C=pcall(V.require,"CinematicAtmos")
  if ok and C and C.precipitationDeck then
    local good,y=pcall(C.precipitationDeck); if good and tonumber(y) then return tonumber(y)+5 end
  end
  return tonumber(T.cloudBase and T.cloudBase()) or 122
end
local function ropeFraction(r)
  if r.stage~="rope" then return 0 end
  return smooth((tonumber(r.ropeAge) or 0)/max(1,tonumber(r.ropeFor) or 12))
end

local function surfaceContact(r,progress)
  if r.stage=="forming" then
    return smooth((progress-.70)/.30)
  end
  -- Dust and spray stop feeding from ground while the condensation neck
  -- ropes away; no contact ring should stay pinned under a sky-only funnel.
  if r.stage=="rope" then return smooth((progress-.70)/.30)*(1-smooth(ropeFraction(r)*3)) end
  return 1
end

-- A single, bounded local flow drives the body and all sub-layers. Use the
-- simulation age, not WeatherState.elapsed (that clock resets on weather changes).
local wx,wz,lightX,lightZ,key=1,0,.8,.6,.16
local eyeX,eyeZ,deck=0,0,122
local width,lean,rope,span,suspended,windBend,turn,id,phase,ground
local function centerAt(r,f,t)
  -- Root is the simulated surface circulation. Shear and the oscillating
  -- bend increase with altitude. During occlusion a filament pulls away
  -- from the base, but stays attached to the lowering at the cloud.
  local bow=4*f*(1-f)
  local along=lean*f*(.7+.3*f)+windBend*bow
  local across=bow*(sin(t*.35+phase+f*4.1)*2.5+rope*7*sin(f*6+t*.7+phase))
              +f*2.4*cos(t*.28+phase)
  local slip=rope*(1-f)*lean*1.4
  return r.x+wx*(along-slip)-wz*across,r.z+wz*(along-slip)+wx*across
end
local function radiusAt(f)
  -- A family of narrow tubes, flared cones and broad lower barrels. The
  -- high top spreads into the underside of the same rotating wall cloud.
  local neck=1-.16*max(0,1-((f-.38)/.30)^2)^2
  local stem=width+(18-width)*f*f+2.5*sin(f*pi)
  local shoulder=12*smooth((f-.66)/.34)
  -- An airborne condensation tip thins as it evaporates. Open it into
  -- the full lower barrel continuously over the last few units of descent.
  local tip=1-.88*suspended*(1-smooth(f/.27))
  return tip*(neck*stem+shoulder)*(1-rope*(.85-.64*f*f*f))
end

-- Reuse the same two scratch rings across all layers and tornadoes. Both
-- sides of every panel share position, shade and opacity, including the seam.
local previous,current,sides={},{},{}
local function corner(row,i,cr,cg,cb)
  local k=i*5
  local gain=row[k+4]
  push(row[k+1],row[k+2],row[k+3],cr*gain,cg*gain,cb*gain,row[k+5])
end
-- Blend the far half before the near half. Alternating near/far faces
-- in height order caused moving horizontal bands when looking up. Fill
-- opposing ends of the existing mesh range, with no sort or extra draw.
local function join(n,cr,cg,cb,back,front)
  for k=0,n-1 do
    local nextK=(k+1)%n
    if sides[k]+sides[nextK]>0 then
      front=front-6
      vertCount=front
    else
      vertCount=back
      back=back+6
    end
    corner(previous,k,cr,cg,cb);corner(previous,nextK,cr,cg,cb);corner(current,nextK,cr,cg,cb)
    corner(previous,k,cr,cg,cb);corner(current,nextK,cr,cg,cb);corner(current,k,cr,cg,cb)
  end
  return back,front
end

local function column(r,t,bottom,top,alpha,n,m,scale,depth,opacity,cr,cg,cb)
  local back,stop=vertCount,vertCount+6*n*m
  local front=stop
  local spin=turn*t*.16
  for j=0,n do
    local f=j/n
    local cx,cz=centerAt(r,f,t)
    local y=bottom+span*f
    local size=radiusAt(f)*scale
    local angle=spin+depth+f*1.18+.11*sin(t*.43+f*5+phase)
    local eyex,eyez=eyeX-cx,eyeZ-cz
    local range2=eyex*eyex+eyez*eyez
    local inv=1/sqrt(max(1,range2))
    -- A pickup can put the camera on the axis. Keep the inside wall
    -- visible even when there is no horizontal view vector to normalize.
    local interior=.66*max(0,1-range2/(size*size))
    eyex,eyez=eyex*inv,eyez*inv
    -- Fade into the moving wall, so a view from below never catches
    -- the hard lip of the last ring through a translucent deck.
    local moisture=alpha*opacity*(.68+.32*smooth(f/.16))*smooth((1-f)/.14)
    local endFade=.32+.68*smooth(f/.065)
    endFade=endFade+suspended*(smooth(f/.19)-endFade)
    local gust=.95+.06*sin(t*.83+phase-f*9.7)
    local rough=.068+.042*f+.022*depth
    for k=0,m-1 do
      local q=k*(2*pi/m)
      local a=angle+q
      local dx,dz=cos(a),sin(a)
      local lobe=sin(3*q+f*8.4+phase-t*.33)
      local curl=cos(5*q-f*7.6+t*.46+phase)
      local radius=size*(gust+rough*lobe+.046*curl)
      local facing=dx*eyex+dz*eyez
      sides[k]=facing
      local thickness=max(interior,math.abs(facing))
      local veil=.87+.15*lobe-.10*curl+.09*sin(q*2+phase+t*.7-f*12)
      local i=k*5
      current[i+1],current[i+2],current[i+3]=cx+dx*radius,y,cz+dz*radius
      current[i+4]=(.88+.08*f+.085*lobe+.04*curl)*(1+key*(dx*lightX+dz*lightZ))
      current[i+5]=moisture*endFade*veil*(.05+.95*thickness)
    end
    if j>0 then back,front=join(m,cr,cg,cb,back,front) end
    previous,current=current,previous
  end
  vertCount=stop
end

local function billboardAxes(x,z)
  local dx,dz=eyeX-x,eyeZ-z
  local l=sqrt(dx*dx+dz*dz);if l<1e-4 then return 1,0 end
  return dz/l,-dx/l
end

-- All four edges fade out. A sheared fan reads as one lifting eddy even
-- when seen through the transparent shell from inside a pickup.
local function tuft(x,y,z,h,w,sx,sz,cr,cg,cb,a)
  local dx,dz=billboardAxes(x,z)
  dx,dz=dx*w,dz*w
  local lx,lz=x-sx,z-sz
  local ux,uz=x+sx,z+sz
  local l,u=y-h,y+h
  local x1,z1,x2,z2=lx-dx,lz-dz,lx+dx,lz+dz
  local x3,z3,x4,z4=ux+dx*.82,uz+dz*.82,ux-dx*.82,uz-dz*.82
  push(x,y,z,cr,cg,cb,a);push(x1,l,z1,cr,cg,cb,0);push(x2,l,z2,cr,cg,cb,0)
  push(x,y,z,cr,cg,cb,a);push(x2,l,z2,cr,cg,cb,0);push(x3,u,z3,cr,cg,cb,0)
  push(x,y,z,cr,cg,cb,a);push(x3,u,z3,cr,cg,cb,0);push(x4,u,z4,cr,cg,cb,0)
  push(x,y,z,cr,cg,cb,a);push(x4,u,z4,cr,cg,cb,0);push(x1,l,z1,cr,cg,cb,0)
end

-- Make the sheath out of rising, separated wisps. This avoids shading
-- two complete extra faces of a third cylinder at every covered pixel.
local function pockets(r,t,bottom,alpha,medium)
  for j=1,medium and 28 or 58 do
    -- Fade into and out of the lifting stream before wrapping its age.
    local f=(hash(id,j,121)+t*(.044+.022*hash(id,j,123)))%1
    local cx,cz=centerAt(r,f,t)
    local a=2*pi*hash(id,j,122)+turn*t*(.18+.10*hash(id,j,125))-2.8*f
    local radius=radiusAt(f)
    local rad=radius*(.89+.37*hash(id,j,124))
    local dx,dz=cos(a),sin(a)
    local lift=span*(.045+.049*hash(id,j,126))
    local size=min(radius*.60,3.4+5*hash(id,j,127))
    local shear=.63*size
    local gain=1+key*(lightX*dx+lightZ*dz)
    local amount=alpha*(.31+.22*hash(id,j,128))*smooth(f/.16)*smooth((1-f)/.15)
    tuft(cx+dx*rad,bottom+span*f,cz+dz*rad,lift,size,-dz*shear,dx*shear,
      .48*gain,.50*gain,.54*gain,amount)
  end
end

-- Two overlapping, ragged belts of scud lower into the updraft. The
-- inside turns faster and hangs lower. Every edge tapers to zero so
-- there is no annulus or polygonal silhouette when viewed from below.
local function wall(r,t,top,alpha,medium)
  local cx,cz=centerAt(r,1,t)
  local spread=1-.22*rope
  local count=medium and 11 or 18
  for belt=1,2 do
    local inner=belt==1
    local spin=t*turn*(inner and .085 or .045)+phase+belt
    for j=1,count do
      local k=j+belt*count
      local a=j*2*pi/count+spin
      local dx,dz=cos(a),sin(a)
      local flank=dx*wx+dz*wz
      local roll=sin(3*a-.61*t+phase)+.62*cos(5*a-.28*t)
      local rad=((inner and 19 or 32)+8*hash(id,k,81)+2*roll-5*flank)*spread
      local h=(inner and 10 or 7)+5*hash(id,k,82)
      local y=top-h*.58-3*roll-3*flank
      local w=(medium and 12 or 10)+5*hash(id,k,84)
      local gain=(.91+.09*roll)*(1+key*(dx*lightX+dz*lightZ))
      local strength=(inner and .52 or .38)+.18*hash(id,k,86)
      tuft(cx+dx*rad,y,cz+dz*rad,h,w,-dz*5+dx*3,dx*5+dz*3,
        .365*gain,.395*gain,.43*gain,alpha*strength)
    end
  end
  if medium then return end
  for j=1,12 do
    local u=(j-.5)/12
    local dist=22+u*72
    local side=sin(u*4+t*.21+phase)*12+16*(hash(id,j,211)-.5)
    tuft(cx-wx*dist-wz*side,top-12-u*8+sin(j+t*.38)*3,cz-wz*dist+wx*side,
       6+4*hash(id,j,212),13+6*hash(id,j,213),wx*9,wz*9,.37,.4,.42,alpha*.28*(1-u))
  end
end

-- Rain curtains wrap around the downdraft with a persistent clear slot.
local function rainWrap(r,t,alpha)
  local cx,cz=centerAt(r,.10,t)
  for j=1,20 do
    local a=j*(2*pi/20)+t*.055+phase
    local dx,dz=cos(a),sin(a)
    local exposed=smooth((dx*wx+dz*wz+.60)/.48)
    local radius=28+19*hash(id,j,201)
    local h=12+13*hash(id,j,203)
    tuft(cx+dx*radius,ground+h,cz+dz*radius,h,4+5*hash(id,j,202),
      -wx*4-dz*3,-wz*4+dx*3,.33,.38,.43,alpha*exposed*(.085+.095*hash(id,j,204)))
  end
end

-- Dust and condensed spray expand continuously into a low, irregular
-- shroud. Entrained fragments have separate faster orbital and lift speeds.
-- Only surface material responds to waterBlend, never the parent funnel.
local function foot(r,t,alpha,water,medium)
  local red,green,blue=.36+.26*water,.30+.43*water,.24+.56*water
  -- A continuous tapered ring looked like a rigid cup at low angles.
  -- Use overlapping, edge-faded eddies at different orbital radii instead.
  local n=medium and 12 or 18
  for j=1,n do
    local a=t*turn*.22+2*pi*j/n
    local dx,dz=cos(a),sin(a)
    local roll=sin(3*a-t*1.4+phase)
    local rad=(width+5)*(1+.23*roll)
    local h=(3.7+2.3*hash(id,j,72)-roll)*(1+.23*water)
    local gain=(.94+.07*roll)+key*(dx*lightX+dz*lightZ)
    tuft(r.x+dx*rad,ground+h*.70,r.z+dz*rad,h*1.12,7+3*hash(id,j,74),
      -dz*3-dx*2,dx*3-dz*2,red*gain,green*gain,blue*gain,alpha*.55)
  end
  for j=1,medium and 15 or 26 do
    local u=(hash(id,j,91)+t*(.35+.24*hash(id,j,92)))%1
    local a=2*pi*hash(id,j,93)+turn*t*(.31+.15*hash(id,j,94))-.69*u
    local dx,dz=cos(a),sin(a)
    local rad=(width+5+12*hash(id,j,95))*(1-.56*u)
    local h=3.0+3.4*hash(id,j,96)
    local y=ground+h+u*(10+9*hash(id,j,97))
    local lift=sin(u*pi)
    tuft(r.x+dx*rad,y,r.z+dz*rad,h*(1+water*.40),h*1.42,
      -dz*2-dx,dx*2-dz,red,green,blue,alpha*.57*lift)
  end
  -- Secondary vortices tilt into the central updraft. Root them at
  -- terrain height even while the descending condensation is still aloft.
  local strands=medium and 1 or 4
  for k=1,strands do
    local a=2*pi*k/strands+t*turn*.33+id
    for j=1,6 do
      local u=(j-.5)/6
      local q=a-1.7*u
      local dx,dz=cos(q),sin(q)
      local rad=(width+7)*(1-u*u)
      local h=clamp(deck-ground,12,135)*.19
      tuft(r.x+dx*rad,ground+u*h,r.z+dz*rad,h*.21,1.35+1.7*u,
        dz*rad*.23-dx*u*4,-dx*rad*.23-dz*u*4,red,green,blue,alpha*.37*(1-u))
    end
  end
  for j=1,medium and 15 or 27 do
    local u=(hash(id,j,3)+t*(.23+.13*hash(id,j,6)))%1
    local a=t*turn*(.52+.28*hash(id,j,7))+hash(id,j,8)*2*pi-1.4*u
    local rad=(width+4+8*hash(id,j,9))*(1-.48*u)
    local y=ground+1+u*clamp(deck-ground,12,120)*(.19+.19*hash(id,j,11))
    local x,z=r.x+cos(a)*rad,r.z+sin(a)*rad
    local rx,rz=billboardAxes(x,z)
    local half=.13+.46*hash(id,j,12)
    local roll=sin(t*4+j)*half
    local opacity=alpha*sin(u*pi)*(.50+.24*hash(id,j,13))
    quadS(x-rx*half,y-.48*half-roll,z-rz*half,x+rx*half,y-.48*half+roll,z+rz*half,
      x+rx*half,y+.48*half+roll,z+rz*half,x-rx*half,y+.48*half-roll,z-rz*half,
      red*.8,green*.8,blue*.8,opacity)
  end
end

local function funnel(r,t,medium)
  id=tonumber(r.id) or 0
  phase=hash(id,11,1)*pi*2
  ground=tonumber(r.groundY) or 0
  local top=max(deck,ground+12)
  -- Reconstruct the length reached when the parent storm withdrew.
  -- A cancelled formation must never jump to touchdown during rope-out.
  local ageAtRelease=t-(r.stage=="rope" and (tonumber(r.ropeAge) or 0) or 0)
  local progress=ageAtRelease/max(1,tonumber(r.formation) or 8)
  local form=smooth(progress)
  rope=ropeFraction(r)
  local alpha=form*(1-rope)
  if alpha<.005 then return end
  local bottom=ground+.25
  if r.stage=="forming" or r.stage=="rope" then bottom=bottom+(top-bottom-5)*(1-form) end
  if r.stage=="rope" then bottom=bottom+max(0,top-bottom-6)*rope end
  span=top-bottom
  suspended=smooth((bottom-ground-.25)/min(6,span*.14))
  -- A linear seed distribution retains broad cones as well as narrow
  -- tubes. Rope-out, not an early seed bias, makes the thinnest strands.
  width=6.4+6.1*hash(id,1,41)
  lean=min(24,(top-ground)*(.067+.086*hash(id,42,9)))
  windBend=sin(phase+t*.30)*(2+4*rope)
  turn=tonumber(r.spin) or 4.5
  stormFlow=t*turn*.22+phase
  local layers=T3._lastLayers
  layers.shell,layers.core,layers.sheath,layers.condensation=true,true,true,true
  layers.wallCloud=true
  if not medium then
    layers.rainWrap,layers.inflow,layers.cinematicBanks=true,true,true
    rainWrap(r,t,alpha)
  end
  -- Shade the interior first, then the mantle and translucent sheath.
  column(r,t,bottom,top,alpha,medium and 6 or 9,medium and 9 or 12,
    .63,0,medium and .60 or .68,.235,.26,.30)
  column(r,t,bottom,top,alpha,medium and 12 or 17,medium and 14 or 17,
    1,.29,medium and .57 or .61,.415,.446,.482)
  pockets(r,t,bottom,alpha,medium)
  wall(r,t,top,alpha,medium)
  local contact=surfaceContact(r,progress)
  if contact>.001 then
    local water=clamp(tonumber(r.waterBlend) or 0,0,1)
    layers.suction,layers.debris=true,true
    if water<1 then layers.groundSkirt=true end
    if water>0 then layers.waterSpray=true end
    foot(r,t,alpha*contact,water,medium)
  end
end

local function environment(Voxel3D,T)
  eyeX,eyeZ=0,0
  if Voxel3D.eye then eyeX,eyeZ=Voxel3D.eye[1] or 0,Voxel3D.eye[3] or 0 end
  deck=cloudY(T)
  wx,wz=1,0
  local ok,W=pcall(V.require,"WindEngine")
  if ok and W and W.direction then
    local good,x,z=pcall(W.direction)
    if good and x and z then
      local length=sqrt(x*x+z*z)
      if length>.001 then wx,wz=x/length,z/length end
    end
  end
  lightX,lightZ,key=.8,.6,.16
  local okL,L=pcall(V.require,"WeatherLightingState")
  if not (okL and L and type(L.peek)=="function") then return end
  local valid,l=pcall(L.peek)
  if not valid or type(l)~="table" or (tonumber(l.serial) or 0)<1 then return end
  local solar=tonumber(l.sunIntensity) or 0
  local lunar=tonumber(l.moonIntensity) or 0
  local d=solar>=lunar and l.sunDirection or l.moonDirection
  if d then lightX,lightZ=d[1] or .8,d[3] or .6 end
  key=clamp(.12+.24*solar+.18*lunar,.12,.38)
  local flash=clamp(tonumber(l.lightningEnergy) or 0,0,1)
  local lit=clamp(.22+.94*sqrt(max(0,tonumber(l.cloudIllumination) or .67)),.28,1.09)
  local night=1-smooth(solar/.19)
  stormR=stormR*(lit*(1-.24*night)+.47*flash)
  stormG=stormG*(lit*(1-.13*night)+.50*flash)
  stormB=stormB*(lit+.55*flash)
end

function T3.draw(Voxel3D)
  local tier=chosenTier()
  T3._lastTier=tier
  if tier=="low" then
    -- Exact original 8.5.5 pre-realism geometry/shader. Isolate its GPU mesh
    -- and state: switching a profile cannot accidentally draw last tier's mesh.
    if not classicRenderer then
      local ok,C=pcall(V.require,"Tornado3DClassic")
      if not ok or not C or type(C.draw)~="function" then return false end
      classicRenderer=C
    end
    T3._lastVertexCount=0;T3._lastLayers=nil
    return classicRenderer.draw(Voxel3D)
  end
  local medium=tier=="medium"
  local T=V.require("Tornado");local list=T and T.renderState and T.renderState() or nil
  if type(list)~="table" or #list==0 then T3._lastVertexCount=0;T3._lastLayers=nil;return false end
  if not (Voxel3D and Voxel3D.vp and love and love.graphics and love.graphics.newMesh) then return false end
  clear();local time=0
  local okS,S=pcall(V.require,"WeatherState");if okS and S then time=tonumber(S.elapsed) or 0 end
  -- Match the SAME live storm palette driving the surrounding cloud/sky, not
  -- a separate hard-coded daytime grey. No new weather state or texture is
  -- invented; hosts without this optional existing interface stay neutral.
  stormR,stormG,stormB=1,1,1
  local okC,C=pcall(V.require,"CinematicAtmos")
  if okC and C and type(C.skyWeather)=="function" then
    local good,w=pcall(C.skyWeather)
    if good and type(w)=="table" and type(w.color)=="table" then
      local blend=clamp(tonumber(w.blend) or 0,0,1)*.27
      stormR=1-blend*(1-clamp(tonumber(w.color[1]) or 1,0,1))
      stormG=1-blend*(1-clamp(tonumber(w.color[2]) or 1,0,1))
      stormB=1-blend*(1-clamp(tonumber(w.color[3]) or 1,0,1))
    end
  end
  environment(Voxel3D,T)
  local tint=T3._lastAtmosphereTint or {}
  tint[1],tint[2],tint[3]=stormR,stormG,stormB
  T3._lastAtmosphereTint=tint
  local layers=T3._lastLayers or {}
  layers.shell,layers.core,layers.sheath,layers.condensation=false,false,false,false
  layers.cinematicBanks,layers.wallCloud,layers.groundSkirt,layers.waterSpray=false,false,false,false
  layers.debris,layers.suction,layers.rainWrap,layers.inflow=false,false,false,false
  T3._lastLayers=layers
  for i=1,#list do
    local r=list[i]
    if not r.offscreen then
      -- Every submitted vertex carries its funnel's own persistent world-space
      -- center. CINEMATIC optical rotation must follow a roaming tornado, not
      -- orbit the global map origin. This is display-only; no gameplay/world
      -- position is changed and the original CLASSIC renderer stays untouched.
      emitCenterX,emitCenterZ=tonumber(r.x) or 0,tonumber(r.z) or 0
      local rt=tonumber(r.age) or time
      funnel(r,rt,medium)
    end
  end
  T3._lastVertexCount=vertCount
  if vertCount<3 then return false end
  if not mesh or meshCap<vertCount then
    -- Grow in small 256-vertex pages instead of reserving a fixed 4096 rows for
    -- every first funnel. Round the current demand only, trimming VRAM
    -- while preserving every vertex and still avoids per-frame reallocations.
    local cap=max(1024,floor((vertCount+255)/256)*256)
    local ok,m=pcall(love.graphics.newMesh,FMT,cap,"triangles","dynamic");if not ok or not m then return false end
    local old=mesh;mesh,meshCap=m,cap
    if old and old~=m and old.release then pcall(old.release,old) end
  end
  -- Mesh rows are retained and reused. If this upload fails, the GPU still
  -- contains the PREVIOUS tornado frame: never draw those stale vertices as
  -- though the current frame succeeded. The same rule applies to the range.
  local uploaded=pcall(mesh.setVertices,mesh,verts,1,vertCount)
  if not uploaded then return false end
  if mesh.setDrawRange and not pcall(mesh.setDrawRange,mesh,1,vertCount) then return false end
  local sh=shaderGet();if not sh then return false end
  local g=love.graphics
  -- Host world renderers can have nondefault shaders, transforms, depth and
  -- tint. Preserve the entire caller state rather than hard-coding a reset.
  local scoped=g.push and g.pop
  if scoped and not pcall(g.push,"all") then return false end
  local began=false
  local okDraw=pcall(function()
    g.setBlendMode("alpha","alphamultiply")
    g.setDepthMode("lequal",false)
    if Voxel3D.beginEffect then
      local ok,v=pcall(Voxel3D.beginEffect,sh)
      began=ok and v and true or false
    end
    if not began then g.setShader(sh) end
    sh:send("vp","row",Voxel3D.vp)
    -- Older shader shims only expose `vp`; the optional new CINEMATIC detail
    -- uniform must not blank the entire storm or suppress fail-closed VP errors.
    -- Native shader declares and consumes it; legacy mocks may reject it.
    T3._lastDetailUniform=pcall(sh.send,sh,"hyperDetail",medium and 0 or 1)
    g.setColor(1,1,1,1)
    g.draw(mesh)
  end)
  -- Complete the host effect BEFORE restoring its caller-owned state.
  if began and Voxel3D.endEffect then
    local okEnd=pcall(Voxel3D.endEffect)
    if not okEnd then okDraw=false end
  elseif not scoped then
    pcall(g.setShader)
  end
  if scoped then
    local okPop=pcall(g.pop)
    if not okPop then return false end
  else
    -- Legacy graphics shims may not support full scopes; retain their old
    -- fallback without changing how a modern LÖVE host is rendered.
    pcall(g.setDepthMode,"lequal",true)
  end
  return okDraw
end

function T3.geometryStatus()
  if T3._lastTier=="low" then
    if classicRenderer and classicRenderer.geometryStatus then return classicRenderer.geometryStatus() end
    return 0,{}
  end
  return tonumber(T3._lastVertexCount) or 0,T3._lastLayers or {}
end
function T3.invalidate()
  if classicRenderer and classicRenderer.invalidate then pcall(classicRenderer.invalidate) end
  if mesh and mesh.release then pcall(mesh.release,mesh) end
  if shader and shader~=false and shader.release then pcall(shader.release,shader) end
  mesh=nil;meshCap=0;shader=nil;T3._lastVertexCount=0;T3._lastLayers=nil;T3._lastAtmosphereTint=nil;T3._lastTier=nil
  stormR,stormG,stormB,stormFlow=1,1,1,0
  -- Hard invalidation is the point where retained row capacity should return to
  -- the allocator too; active frames reuse rows and therefore allocate nothing.
  previous,current,sides={},{},{}
  verts={};vertCount=0
end
return T3
