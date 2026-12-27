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

-- Vertex-opacity gradients are used instead of rectangle-shaped sprites or
-- extra textures: the dust/spray actually feathers into the lower vortex.
-- The host's existing depth buffer still resolves buildings and terrain.
local function quadFade(x1,y1,z1,x2,y2,z2,x3,y3,z3,x4,y4,z4,r,g,b,a1,a2,a3,a4)
  push(x1,y1,z1,r,g,b,a1);push(x2,y2,z2,r,g,b,a2);push(x3,y3,z3,r,g,b,a3)
  push(x1,y1,z1,r,g,b,a1);push(x3,y3,z3,r,g,b,a3);push(x4,y4,z4,r,g,b,a4)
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
  varying vec2 vCenter;
  varying float vStormFlow;
  vec4 position(mat4 t, vec4 v){
    vCol=TornadoTint;vWorld=v.xyz;vCenter=TornadoCenter;vStormFlow=TornadoAge;
    return vp*vec4(v.xyz,1.0);
  }
#endif
#ifdef PIXEL
  varying vec4 vCol;
  varying vec3 vWorld;
  varying vec2 vCenter;
  varying float vStormFlow;
  extern float hyperDetail;
  vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc){
    // Condensation breaks up IN WORLD SPACE, not into visible mesh polygons,
    // repeated diagonal stripes or pixels stuck to the viewer. Three slow,
    // incommensurate cloud scales; no extra texture/particle/mesh dependency.
    float broad=sin(vWorld.y*.135+vWorld.x*.085+sin(vWorld.z*.075+vStormFlow*.19)-vStormFlow*.26);
    float billow=sin(vWorld.x*.31-vWorld.z*.19+vWorld.y*.29+vStormFlow*.37);
    float feather=sin(vWorld.z*.51+vWorld.y*.46-vWorld.x*.15-vStormFlow*.53);
    float optical=clamp(.72+.17*broad+.115*billow+.065*feather,.22,1.0);
    vec4 smoke=vCol*color;
    // HYPER adds advected, height-sheared optical cloud structure, not a
    // brighter helix or extra rigid cone; MEDIUM retains original simple shader.
    vec2 localXZ=vWorld.xz-vCenter;
    float spin=atan(localXZ.y,localXZ.x)-vStormFlow*.13;
    float shear=spin*2.15+vWorld.y*.22;
    float cloud=sin(shear+sin(vWorld.x*.19-vWorld.z*.14+vStormFlow*.31)*2.1);
    float curl=sin(shear*1.9-vWorld.y*.37+vStormFlow*.71);
    float fog=clamp(.63+.27*cloud+.18*curl+.12*broad,.18,1.0);
    // CINEMATIC must read as torn condensation, not a translucent plastic
    // sleeve. This second local-space density field is funnel-relative and
    // height-sheared, so it travels with the roaming vortex instead of the
    // camera or global origin. DYNAMIC (hyperDetail=0) stays byte-for-byte in
    // its original optical path.
    float torn=clamp(.72+.18*sin(spin*3.15+vWorld.y*.18-vStormFlow*.31)
                         +.10*sin(spin*6.05-vWorld.y*.29+vStormFlow*.47),.34,1.0);
    float hyperOpt=clamp((optical*.38+fog*.66)*torn,.12,1.0);
    optical=mix(optical,hyperOpt,hyperDetail);
    smoke.rgb*=.86+.14*optical;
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

local function surfaceContact(r)
  if r.stage=="forming" then
    return smooth(((tonumber(r.age) or 0)/max(1,tonumber(r.formation) or 8)-.70)/.30)
  end
  -- Dust and spray stop feeding from ground while the condensation neck
  -- ropes away; no contact ring should stay pinned under a sky-only funnel.
  if r.stage=="rope" then return 1-smooth(ropeFraction(r)*3) end
  return 1
end

local function stageGeometry(r,T)
  local top=cloudY(T); local gy=tonumber(r.groundY) or 0
  local form=smooth((tonumber(r.age) or 0)/max(1,tonumber(r.formation) or 8))
  local rope=(r.stage=="rope") and smooth((tonumber(r.ropeAge) or 0)/max(1,tonumber(r.ropeFor) or 12)) or 0
  local bottom
  if r.stage=="forming" then bottom=top-5-(top-gy-5)*form
  elseif r.stage=="rope" then bottom=gy+.25+(top-gy-6)*rope
  else bottom=gy+.25 end
  local alpha=max(.05,form)*(1-rope)
  if r.stage=="pickup" or r.stage=="depart" or r.stage=="transfer" or r.stage=="arrival" or r.stage=="landing" then alpha=1 end
  return bottom,top,alpha,form,rope
end

local function centerAt(r,yf,time)
  -- Keep the ground contact centred on the simulated funnel while letting the
  -- condensation column lean/writhe progressively with height. Real funnels
  -- are rarely perfect vertical cones; the broad wall cloud can be displaced
  -- several metres from the surface circulation.
  local lean=.35+5.4*yf+ropeFraction(r)*(2.2+4.6*yf)
  local bend=sin(yf*pi)*1.35
  return r.x+sin(time*.47+r.id*1.9+yf*4.2)*lean+cos(time*.21+r.id)*bend,
         r.z+cos(time*.41+r.id*2.3+yf*3.7)*lean+sin(time*.19+r.id*.7)*bend
end

-- Shared angular turbulence: low-frequency, advected pressure lobes avoid a
-- perfectly machined cone while keeping both edges of each triangle joined.
-- No random allocations or per-particle simulation; all offsets follow world
-- position, funnel identity and simulation time, never the camera.
local function vortexRadius(r,yf,angle,time,base,water)
  local id=tonumber(r.id) or 0
  local a=1+.13*sin(angle*3+time*.66+yf*7.1+id*.73)
           +.08*sin(angle*5-time*.39+yf*11.6+id*1.31)
  local throat=.105*sin(time*1.3+yf*18+id)*(1-yf)
  -- A variable throat and upper condensation shoulder replace the machined
  -- straight-sided cone. Keep a positive radius for every camera and stage.
  local neck=(yf-.50)/.24
  local narrowing=1-.15*(max(0,1-neck*neck)^2)
  local shoulder=1+.22*smooth((yf-.72)/.28)
  return max(.8,base*(a+throat)*narrowing*shoulder*(1-.65*ropeFraction(r)))
end
T3._vortexRadius=vortexRadius

-- Material rotation is coherent at every altitude. The old shaderless shell
-- multiplied elapsed time by a DIFFERENT angular speed at each ring; after
-- twenty seconds adjacent cross sections were rotated hundreds of degrees
-- relative to each other and the submitted triangles crossed into a diamond
-- wire cage. Local height shear must be BOUNDED, not grow with tornado age.
local function shellPhase(r,yf,time)
  return time*(tonumber(r.spin) or 4.5)*.48
    +yf*1.45+.11*sin(time*.31+yf*4.5+(tonumber(r.id) or 0))
end
T3._shellPhase=shellPhase

-- HYPER-only large-scale pressure lobes roughen the visible condensation edge
-- without moving gameplay, camera, or DYNAMIC geometry. Same angle/height/time
-- always returns the same factor, so neighbouring panels share their boundary.
local function cinematicEdge(r,yf,a,time,medium)
  if medium then return 1 end
  return 1+.080*sin(a*2.0+yf*12.7+time*.23+(tonumber(r.id) or 0)*.61)
          +.050*sin(a*6.0-yf*18.1-time*.31+(tonumber(r.id) or 0)*1.17)
end
T3._cinematicEdge=cinematicEdge

local function funnelShell(r,T,time,medium)
  local bottom,top,alpha=stageGeometry(r,T); if top-bottom<2 or alpha<=.01 then return end
  local rings,segs=medium and 13 or 15,16; local water=0 -- column is the SAME tornado over land and water
  for j=0,rings-1 do
    local y0=j/rings;local y1=(j+1)/rings
    local yy0=bottom+(top-bottom)*y0;local yy1=bottom+(top-bottom)*y1
    local c0x,c0z=centerAt(r,y0,time);local c1x,c1z=centerAt(r,y1,time)
    local rr0=(4.3+22.0*(y0^1.32))*(.94+.06*sin(time*.85+r.id+y0*9))
    local rr1=(4.3+22.0*(y1^1.32))*(.94+.06*sin(time*.85+r.id+y1*9))
    -- Radius becomes locally ragged by azimuth below. Avoid identical fixed
    -- rings, but preserve the same sample along adjacent panel boundaries.
    local shade=.75+.14*y0; local wet=water*(1-smooth(y0/.34)); local br=.49*(1-wet)+.53*wet;local bg=.51*(1-wet)+.64*wet;local bb=.53*(1-wet)+.72*wet
    -- Storm-cloud scattering is muted: formerly / .42 made the night-time
    -- shell almost white and its 16 flat triangles painfully obvious.
    local cr,cg,cb,ca=br*shade/.73,bg*shade/.73,bb*shade/.73,alpha*(.34+.15*(1-y0))*(medium and 1 or 1.08)
    for k=0,segs-1 do
      local phase0,phase1=shellPhase(r,y0,time),shellPhase(r,y1,time)
      local a0=(k/segs)*2*pi+phase0
      local a1=((k+1)/segs)*2*pi+phase0
      local b0=(k/segs)*2*pi+phase1
      local b1=((k+1)/segs)*2*pi+phase1
      local r0=vortexRadius(r,y0,a0,time,rr0,water);local r1=vortexRadius(r,y0,a1,time,rr0,water)
      local r2=vortexRadius(r,y1,b1,time,rr1,water);local r3=vortexRadius(r,y1,b0,time,rr1,water)
      local x0,z0=c0x+cos(a0)*r0,c0z+sin(a0)*r0;local x1,z1=c0x+cos(a1)*r1,c0z+sin(a1)*r1
      local x2,z2=c1x+cos(b1)*r2,c1z+sin(b1)*r2;local x3,z3=c1x+cos(b0)*r3,c1z+sin(b0)*r3
      -- Non-uniform condensation creates moving darker streaks rather than an
      -- evenly translucent plastic sleeve. Entire layer remains depth tested.
      local roll=time*.42+r.id*.81
      local bands=.74+.13*sin(y0*16+a0*2.4+roll)+.09*sin(y0*37-a0*5.1+roll*.7)
      local veil=clamp(bands+.12*sin(time*.85+y0*12+a0*2+r.id),.18,1)
      -- The lower condensation can look broken even when surface circulation is
      -- fully active; the actual collision/pickup footprint is independent.
      local moist=.58+.42*wet
      local lower=clamp((y0-.02)/.31,0,1)
      local visible=(moist+(1-moist)*smooth(lower))
      local side=.64+.36*(.5+.5*cos(a0-1.12)) -- shadow side of the real rotating column
      -- HYPER's visible edge gets a second slower world-space pressure lobe.
      r0,r1,r2,r3=r0*cinematicEdge(r,y0,a0,time,medium),r1*cinematicEdge(r,y0,a1,time,medium),
                   r2*cinematicEdge(r,y1,b1,time,medium),r3*cinematicEdge(r,y1,b0,time,medium)
      x0,z0=c0x+cos(a0)*r0,c0z+sin(a0)*r0; x1,z1=c0x+cos(a1)*r1,c0z+sin(a1)*r1
      x2,z2=c1x+cos(b1)*r2,c1z+sin(b1)*r2; x3,z3=c1x+cos(b0)*r3,c1z+sin(b0)*r3
      local foot=smooth(y0/.075)
      local foot1=smooth(y1/.075)
      -- Condensation may break short of contact; dust/water spray alone then
      -- reveals the ground vortex. Neither physical pickup nor ground collision
      -- follows these artistic alpha gates.
      quadFade(x0,yy0,z0,x1,yy0,z1,x2,yy1,z2,x3,yy1,z3,cr*side,cg*side,cb*side,
        ca*veil*visible*(.30+.70*foot)*.89,ca*veil*visible*(.30+.70*foot),
        ca*veil*(.82+.18*bands)*(.30+.70*foot1),ca*veil*(.78+.22*bands)*(.30+.70*foot1))
    end
  end
end

local billboardAxes

-- A stratified condensation interior: the shell alone reads as a hollow polygon
-- in true FPV. A darker, semi-occluding inner mantle gives it optical thickness,
-- with lower, broken patches and broad advected density that never draws an
-- unphysical bright continuous helix. Every point is world-space, bounded in
-- count, and shares shellPhase to avoid intersecting diamond-strip geometry.
local function condensateCore(r,T,time,medium)
  local bottom,top,alpha=stageGeometry(r,T);if top-bottom<4 or alpha<=.01 then return end
  if T3._lastLayers then T3._lastLayers.core=true end
  local water=0 -- condensate body does not turn blue or expand on water
  local rings,segs=medium and 8 or 9,12
  for j=0,rings-1 do
    local yf=j/rings;local yn=(j+1)/rings
    local yy0=bottom+(top-bottom)*yf;local yy1=bottom+(top-bottom)*yn
    local c0x,c0z=centerAt(r,yf,time);local c1x,c1z=centerAt(r,yn,time)
    local rad0=(4.3+22*yf^1.32)*.66;local rad1=(4.3+22*yn^1.32)*.66
    for k=0,segs-1 do
      local a0=2*pi*k/segs+shellPhase(r,yf,time)
      local a1=2*pi*(k+1)/segs+shellPhase(r,yf,time)
      local b0=2*pi*k/segs+shellPhase(r,yn,time)
      local b1=2*pi*(k+1)/segs+shellPhase(r,yn,time)
      local d=.72+.18*sin(yf*20+a0*3-time*.72+r.id)+.10*sin(yf*43-a0*2+time*.23)
      local ca=alpha*(.09+.085*smooth(clamp(yf/.20,0,1)))*clamp(d,.26,1)*(medium and 1 or 1.50)
      local wet=water*(1-smooth(yf/.34))
      local cr,cg,cb=.36+.04*wet,.39+.11*wet,.42+.17*wet
      local r0=vortexRadius(r,yf,a0,time,rad0,water);local r1=vortexRadius(r,yf,a1,time,rad0,water)
      local r2=vortexRadius(r,yn,b1,time,rad1,water);local r3=vortexRadius(r,yn,b0,time,rad1,water)
      quadFade(c0x+cos(a0)*r0,yy0,c0z+sin(a0)*r0,
        c0x+cos(a1)*r1,yy0,c0z+sin(a1)*r1,
        c1x+cos(b1)*r2,yy1,c1z+sin(b1)*r2,
        c1x+cos(b0)*r3,yy1,c1z+sin(b0)*r3,
        cr,cg,cb,ca*.67,ca*.9,ca*.85,ca*.63)
    end
  end
end

local function outerSheath(r,T,time,medium)
  local bottom,top,alpha=stageGeometry(r,T); if top-bottom<3 or alpha<=.01 then return end
  if T3._lastLayers then T3._lastLayers.sheath=true end
  local rings,segs=medium and 6 or 10,medium and 10 or 12;local water=0 -- same optical sheath
  for j=0,rings-1 do
    local y0=j/rings;local y1=(j+1)/rings
    local yy0=bottom+(top-bottom)*y0;local yy1=bottom+(top-bottom)*y1
    local c0x,c0z=centerAt(r,y0,time);local c1x,c1z=centerAt(r,y1,time)
    local base0=4.4+23.7*(y0^1.32);local base1=4.4+23.7*(y1^1.32)
    local rr0=base0*(1.16+.10*sin(time*.73+r.id+y0*13.0))
    local rr1=base1*(1.16+.10*sin(time*.73+r.id+y1*13.0))
    rr0=rr0*(1+water*(1-y0)*.22);rr1=rr1*(1+water*(1-y1)*.22)
    for k=0,segs-1 do
      if hash(r.id,j*31+k,71)>.24 then
        local a0=(k/segs)*2*pi+time*(tonumber(r.spin) or 4.5)*.36+j*.13
        local a1=((k+1)/segs)*2*pi+time*(tonumber(r.spin) or 4.5)*.36+j*.13
        local b0=(k/segs)*2*pi+time*(tonumber(r.spin) or 4.5)*.36+(j+1)*.13
        local b1=((k+1)/segs)*2*pi+time*(tonumber(r.spin) or 4.5)*.36+(j+1)*.13
        local wet=water*(1-smooth(y0/.34))
        local cr,cg,cb,ca=.50-.12*wet,.51-.04*wet,.53+.08*wet,alpha*(.045+.042*(1-y0))*(medium and 1 or 1.22)
        local aR0,aR1=vortexRadius(r,y0,a0,time,rr0,water),vortexRadius(r,y0,a1,time,rr0,water)
        local bR0,bR1=vortexRadius(r,y1,b0,time,rr1,water),vortexRadius(r,y1,b1,time,rr1,water)
        quadS(c0x+cos(a0)*aR0,yy0,c0z+sin(a0)*aR0,c0x+cos(a1)*aR1,yy0,c0z+sin(a1)*aR1,
          c1x+cos(b1)*bR1,yy1,c1z+sin(b1)*bR1,c1x+cos(b0)*bR0,yy1,c1z+sin(b0)*bR0,cr,cg,cb,ca)
      end
    end
  end
end

-- Broad intermittent condensation billows around the column. Earlier narrow
-- opaque four-sided bands turned into little rigid tiles when viewed from FPV.
-- These are world-POSITIONED opacity-gradient cloud puffs: only their plane
-- faces the live eye, as with other voxel weather particles. They do not follow
-- the player, camera position or map seam. Continuous material turbulence
-- stays inside the inexpensive reused GPU tornado mesh.
local function condensatePockets(r,T,Voxel3D,time,medium)
  local bottom,top,alpha=stageGeometry(r,T)
  if top-bottom<6 or alpha<=.01 then return end
  if T3._lastLayers then T3._lastLayers.condensation=true end
  local water=0 -- billows keep their sky color/geometry across coast
  for j=1,(medium and 30 or 92) do
    local height=.035+.92*hash(r.id,j,121)
    local cx,cz=centerAt(r,height,time)
    local a=2*pi*hash(r.id,j,122)+shellPhase(r,height,time)*(.54+.25*hash(r.id,j,123))
    local base=4.3+22*height^1.32
    local rad=vortexRadius(r,height,a,time,base*(.81+.41*hash(r.id,j,124)),water)
    local x,z=cx+cos(a)*rad,cz+sin(a)*rad
    local rx,rz=billboardAxes(Voxel3D,x,z)
    local width=medium and (2.8+4.1*hash(r.id,j,125)) or (4.5+6.4*hash(r.id,j,125))
    local h=(top-bottom)*(.035+.045*hash(r.id,j,126))
    local y0=bottom+(top-bottom)*height-h*.5
    local y1=y0+h
    local lateral=(.6+1.2*hash(r.id,j,127))*sin(time*.19+j*2.1)
    local topX,topZ=x+cos(a)*lateral,z+sin(a)*lateral
    local wet=water*(1-smooth(height/.34))
    local alphaP=alpha*(medium and (.10+.15*hash(r.id,j,128)) or (.30+.23*hash(r.id,j,128)))*(.58+.42*wet)
    local cr,cg,cb=.43-.09*wet,.46+.02*wet,.49+.10*wet
    -- Center weighted four-triangle fan, transparent at ALL four corners.
    -- Sparse billows visibly curl rather than drawing a rectangular patch.
    local ix,iy,iz=(x+topX)*.5,y0+h*.55,(z+topZ)*.5
    local x1,z1=x-rx*width,z-rz*width
    local x2,z2=x+rx*width,z+rz*width
    local x3,z3=topX+rx*width*.79,topZ+rz*width*.79
    local x4,z4=topX-rx*width*.79,topZ-rz*width*.79
    push(ix,iy,iz,cr,cg,cb,alphaP);push(x1,y0,z1,cr,cg,cb,0);push(x2,y0,z2,cr,cg,cb,0)
    push(ix,iy,iz,cr,cg,cb,alphaP);push(x2,y0,z2,cr,cg,cb,0);push(x3,y1,z3,cr,cg,cb,0)
    push(ix,iy,iz,cr,cg,cb,alphaP);push(x3,y1,z3,cr,cg,cb,0);push(x4,y1,z4,cr,cg,cb,0)
    push(ix,iy,iz,cr,cg,cb,alphaP);push(x4,y1,z4,cr,cg,cb,0);push(x1,y0,z1,cr,cg,cb,0)
  end
end

-- HYPER ONLY: two staggered, depth-tested condensation banks enlarge the
-- apparent optical volume. Rather than just more MEDIUM dots, these occupy
-- separate inner/outer radii with ragged broken vertical fades and advected
-- density. Never used for CLASSIC or DYNAMIC; one mesh, stable bounded budget.
local function cinematicBanks(r,T,time)
  local bottom,top,alpha=stageGeometry(r,T)
  if top-bottom<6 or alpha<=.01 then return end
  if T3._lastLayers then T3._lastLayers.cinematicBanks=true end
  local water=0 -- cinematic condensation banks remain unchanged at sea
  local rings,segs=11,12
  for layer=1,2 do
    local mul=(layer==1) and .79 or 1.14
    for j=0,rings-1 do
      local y0,y1=j/rings,(j+1)/rings
      local c0x,c0z=centerAt(r,y0,time);local c1x,c1z=centerAt(r,y1,time)
      local yy0,yy1=bottom+(top-bottom)*y0,bottom+(top-bottom)*y1
      local b0=(4.3+22.0*y0^1.32)*mul;local b1=(4.3+22.0*y1^1.32)*mul
      local wet=water*(1-smooth(y0/.33))
      for k=0,segs-1 do
        local a0=2*pi*k/segs+shellPhase(r,y0,time)+(layer-1)*.34
        local a1=2*pi*(k+1)/segs+shellPhase(r,y0,time)+(layer-1)*.34
        local a2=2*pi*(k+1)/segs+shellPhase(r,y1,time)+(layer-1)*.34
        local a3=2*pi*k/segs+shellPhase(r,y1,time)+(layer-1)*.34
        local r0=vortexRadius(r,y0,a0,time,b0,water)
        local r1=vortexRadius(r,y0,a1,time,b0,water)
        local r2=vortexRadius(r,y1,a2,time,b1,water)
        local r3=vortexRadius(r,y1,a3,time,b1,water)
        local n=.63+.21*sin(y0*27+a0*3-time*.62+r.id+layer)+.13*sin(y0*49-a0*4+time*.29)
        local fade0=smooth(y0/.07);local fade1=smooth(y1/.07)
        local ca=alpha*clamp(n,.15,1)*((layer==1) and .33 or .275)
        local cr,cg,cb=.32+.05*wet,.35+.08*wet,.38+.11*wet
        quadFade(c0x+cos(a0)*r0,yy0,c0z+sin(a0)*r0,
          c0x+cos(a1)*r1,yy0,c0z+sin(a1)*r1,
          c1x+cos(a2)*r2,yy1,c1z+sin(a2)*r2,
          c1x+cos(a3)*r3,yy1,c1z+sin(a3)*r3,
          cr,cg,cb,ca*fade0*.75,ca*fade0*.85,ca*fade1,ca*fade1*.75)
      end
    end
  end
end

local function wallCloud(r,T,time,medium)
  local bottom,top,alpha=stageGeometry(r,T);if alpha<=.01 then return end
  if T3._lastLayers then T3._lastLayers.wallCloud=true end
  local segs=medium and 14 or 20;local cx,cz=centerAt(r,1,time)
  for k=0,segs-1 do
    local a0=(k/segs)*2*pi+time*.16;local a1=((k+1)/segs)*2*pi+time*.16
    local wob0=1+.10*sin(k*1.9+r.id);local wob1=1+.10*sin((k+1)*1.9+r.id)
    local ri=17;local ro0=(34+7*hash(r.id,k,81))*wob0;local ro1=(34+7*hash(r.id,k+1,81))*wob1
    local y0=top-2.4-2.2*hash(r.id,k,82);local y1=top-2.4-2.2*hash(r.id,k+1,82)
    local cr,cg,cb,ca=.34,.35,.37,alpha*(.045+.025*hash(r.id,k,83))
    quadS(cx+cos(a0)*ri,y0+.5,cz+sin(a0)*ri,cx+cos(a1)*ri,y1+.5,cz+sin(a1)*ri,
      cx+cos(a1)*ro1,y1,cz+sin(a1)*ro1,cx+cos(a0)*ro0,y0,cz+sin(a0)*ro0,cr,cg,cb,ca)
  end
end

local function groundSkirt(r,T,Voxel3D,time,medium)
  local bottom,top,alpha=stageGeometry(r,T);if alpha<=.01 then return end
  local water=clamp(tonumber(r.waterBlend) or 0,0,1);if water>=.999 then return end
  local contact=surfaceContact(r)
  if contact<=.01 then return end
  alpha=alpha*contact
  if T3._lastLayers then T3._lastLayers.groundSkirt=true end
  local cx,cz=centerAt(r,0,time);local gy=tonumber(r.groundY) or bottom
  for j=1,(medium and 18 or 26) do
    local a=time*(2.2+.7*hash(r.id,j,90))+hash(r.id,j,91)*2*pi
    local rad=4+21*hash(r.id,j,92);local h=.8+6.5*(hash(r.id,j,93)^1.8)
    local x,z=cx+cos(a)*rad,cz+sin(a)*rad;local rx,rz=billboardAxes(Voxel3D,x,z)
    local half=.72+2.0*hash(r.id,j,94);local ca=alpha*(1-water)*(.09+.15*hash(r.id,j,95))
    local curl=.8+1.4*hash(r.id,j,96)
    -- Broad at the earth, narrowing through a locally sheared updraft; fade
    -- at both ends so the footprint reads as billowing dust, not fence posts.
    quadFade(x-rx*half,gy+.06,z-rz*half,x+rx*half,gy+.06,z+rz*half,
      x+rx*.76*half+cos(a)*curl,gy+h*.56,z+rz*.76*half+sin(a)*curl,
      x-rx*.76*half+cos(a)*curl,gy+h*.56,z-rz*.76*half+sin(a)*curl,
      .30,.27,.23,ca*.12,ca*.16,ca,ca*.82)
    quadFade(x-rx*.76*half+cos(a)*curl,gy+h*.56,z-rz*.76*half+sin(a)*curl,
      x+rx*.76*half+cos(a)*curl,gy+h*.56,z+rz*.76*half+sin(a)*curl,
      x+rx*.24*half+cos(a)*curl*1.5,gy+h,z+rz*.24*half+sin(a)*curl*1.5,
      x-rx*.24*half+cos(a)*curl*1.5,gy+h,z-rz*.24*half+sin(a)*curl*1.5,
      .33,.30,.27,ca*.82,ca,0,0)
  end
end

local function waterSprayBase(r,T,Voxel3D,time,medium)
  local bottom,top,alpha=stageGeometry(r,T);if alpha<=.01 then return end
  local water=clamp(tonumber(r.waterBlend) or 0,0,1);if water<.04 then return end
  local contact=surfaceContact(r)
  if contact<=.01 then return end
  alpha=alpha*contact
  if T3._lastLayers then T3._lastLayers.waterSpray=true end
  local cx,cz=centerAt(r,0,time);local gy=tonumber(r.groundY) or bottom;local segs=medium and 20 or 24
  for ring=1,(3) do
    local ri=2.5+(ring-1)*4;local ro=ri+4.8+ring*1.7;local lift=.10+(ring-1)*.23;local phase=time*(1.65+.34*ring)+r.id*.71
    local cr,cg,cb,ca=.55+.08*ring,.76+.04*ring,.90+.02*ring,alpha*water*(.055+.018*ring)
    for k=0,segs-1 do
      local a0=(k/segs)*2*pi+phase;local a1=((k+1)/segs)*2*pi+phase
      local wob0=1+.13*sin(k*1.73+time*2.2+ring);local wob1=1+.13*sin((k+1)*1.73+time*2.2+ring)
      quadFade(cx+cos(a0)*ri,gy+lift,cz+sin(a0)*ri,cx+cos(a1)*ri,gy+lift,cz+sin(a1)*ri,
        cx+cos(a1)*ro*wob1,gy+lift+.12,cz+sin(a1)*ro*wob1,cx+cos(a0)*ro*wob0,gy+lift+.12,cz+sin(a0)*ro*wob0,
        cr,cg,cb,ca*.78,ca,ca*.10,ca*.10)
    end
  end
  for j=1,(medium and 30 or 40) do
    local h=hash(r.id,j,141);local a=time*(4.5+1.8*hash(r.id,j,142))+h*2*pi;local rad=3.5+15.5*hash(r.id,j,143);local rise=.3+9*(hash(r.id,j,144)^1.35)
    local x,z=cx+cos(a)*rad,cz+sin(a)*rad;local rx,rz=billboardAxes(Voxel3D,x,z)
    local half=.30+.82*hash(r.id,j,145);local ca=alpha*water*(.10+.17*hash(r.id,j,146))
    -- Former solid blue-white vertical quads read as rows of fence posts when
    -- a waterspout reaches the sea. Gradients now close to ZERO at all edges;
    -- the drifting mist has a broad irregular center, not a hard 9-unit pole.
    -- The actual sea surface and spray must own WORLD positions, not the eye.
    local gy0=gy+.10+2.1*hash(r.id,j,147)
    local h=1.4+rise*.76
    local curl=.50+1.6*hash(r.id,j,148)
    local lx,lz=x+cos(a)*curl,z+sin(a)*curl
    local ix,iy,iz=(x+lx)*.5,gy0+h*.48,(z+lz)*.5
    local x1,z1=x-rx*half,z-rz*half
    local x2,z2=x+rx*half,z+rz*half
    local x3,z3=lx+rx*half*.87,lz+rz*half*.87
    local x4,z4=lx-rx*half*.87,lz-rz*half*.87
    local cr,cg,cb=.49,.69,.77
    push(ix,iy,iz,cr,cg,cb,ca);push(x1,gy0,z1,cr,cg,cb,0);push(x2,gy0,z2,cr,cg,cb,0)
    push(ix,iy,iz,cr,cg,cb,ca);push(x2,gy0,z2,cr,cg,cb,0);push(x3,gy0+h,z3,cr,cg,cb,0)
    push(ix,iy,iz,cr,cg,cb,ca);push(x3,gy0+h,z3,cr,cg,cb,0);push(x4,gy0+h,z4,cr,cg,cb,0)
    push(ix,iy,iz,cr,cg,cb,ca);push(x4,gy0+h,z4,cr,cg,cb,0);push(x1,gy0,z1,cr,cg,cb,0)
  end
end

-- No continuous four-strand spiral mesh: on a real night-sky/sea framebuffer
-- that old striping read as a bright woven wire cage. The rotating shell lobes,
-- density pockets and separate ground suction now carry the visual motion.

-- HYPER-only wrapping precipitation/condensation curtain. It submits a fixed
-- 26-card budget every frame; the rear-flank clear slot is represented by
-- opacity, not geometry deletion, so performance and vertex allocation stay
-- constant while the storm reads as an organized supercell circulation.
local function hyperRainWrap(r,T,Voxel3D,time,medium)
  if medium then return end
  local bottom,top,alpha=stageGeometry(r,T);if alpha<=.01 then return end
  if T3._lastLayers then T3._lastLayers.rainWrap=true end
  local W=nil;pcall(function() W=V.require("WindEngine") end)
  local wx,wz=1,0
  if W and W.direction then local ok,x,z=pcall(W.direction);if ok and tonumber(x) then wx,wz=x,z end end
  local wl=sqrt(wx*wx+wz*wz);if wl<1e-4 then wx,wz=1,0 else wx,wz=wx/wl,wz/wl end
  local cx,cz=centerAt(r,.08,time);local gy=tonumber(r.groundY) or bottom
  for j=1,26 do
    local a=(j-1)/26*2*pi+time*.055+(tonumber(r.id) or 0)*.13
    local ux,uz=cos(a),sin(a)
    local rad=26+16*hash(r.id,j,201)
    local x,z=cx+ux*rad,cz+uz*rad;local rx,rz=billboardAxes(Voxel3D,x,z)
    local half=1.2+2.4*hash(r.id,j,202);local h=10+18*hash(r.id,j,203)
    -- RFD clear slot sits preferentially downwind/rear-flank and drifts only
    -- with the real wind plus a very slow circulation component.
    local clearDot=ux*(-wx)+uz*(-wz)
    local clear=clamp((clearDot-.48)/.34,0,1)
    local ca=alpha*(.055+.075*hash(r.id,j,204))*(1-.88*clear)
    local lean=2.0+4.0*hash(r.id,j,205)
    quadFade(x-rx*half,gy+.18,z-rz*half,x+rx*half,gy+.18,z+rz*half,
      x+rx*.68*half-ux*lean,gy+h,z+rz*.68*half-uz*lean,
      x-rx*.68*half-ux*lean,gy+h,z-rz*.68*half-uz*lean,
      .30,.34,.38,ca*.10,ca*.12,ca,ca*.82)
  end
end

-- HYPER-only broad inflow tail. Twelve fixed wisps align to the shared world
-- wind and curve into the low wall cloud, giving the funnel environmental
-- context without adding a free-running particle system.
local function hyperInflowTail(r,T,Voxel3D,time,medium)
  if medium then return end
  local bottom,top,alpha=stageGeometry(r,T);if alpha<=.01 then return end
  if T3._lastLayers then T3._lastLayers.inflow=true end
  local W=nil;pcall(function() W=V.require("WindEngine") end)
  local wx,wz=1,0;if W and W.direction then local ok,x,z=pcall(W.direction);if ok and tonumber(x) then wx,wz=x,z end end
  local wl=sqrt(wx*wx+wz*wz);if wl<1e-4 then wx,wz=1,0 else wx,wz=wx/wl,wz/wl end
  local cx,cz=centerAt(r,.72,time)
  for j=1,12 do
    local u=(j-.5)/12;local side=(hash(r.id,j,211)-.5)*24
    local dist=30+u*76;local x=cx-wx*dist-wz*side;local z=cz-wz*dist+wx*side
    local rx,rz=billboardAxes(Voxel3D,x,z);local half=3.0+5.0*hash(r.id,j,212)
    local y=bottom+(top-bottom)*(.58+.20*u)+2*sin(time*.14+j)
    local lift=5+9*(1-u);local ca=alpha*(.020+.036*(1-u))
    quadFade(x-rx*half,y,z-rz*half,x+rx*half,y,z+rz*half,
      x+wx*8+rx*half*.62,y+lift,z+wz*8+rz*half*.62,
      x+wx*8-rx*half*.62,y+lift,z+wz*8-rz*half*.62,
      .35,.37,.40,0,0,ca,ca*.72)
  end
end

-- Small secondary suction vortices wander around the basal circulation. They
-- extend the visible capture footprint toward the dust ring, revealing why a
-- player can be pulled in before reaching the thin central condensation tube.
-- HYPER uses four independent basal subvortices; DYNAMIC keeps one. The count
-- is fixed so realism never becomes an unbounded particle budget.
local function suctionVortices(r,T,time,medium)
  local bottom,top,alpha=stageGeometry(r,T)
  if alpha<=.01 or top-bottom<8 then return end
  local water=clamp(tonumber(r.waterBlend) or 0,0,1)
  local contact=surfaceContact(r)
  alpha=alpha*contact
  if alpha<=.01 then return end
  if T3._lastLayers then T3._lastLayers.suction=true end
  local strands=medium and 1 or 4
  for strand=1,strands do
    local px,py,pz,qx,qy,qz=nil,nil,nil,nil,nil,nil
    for j=0,12 do
      local yf=j/12*.30;local y=bottom+(top-bottom)*yf
      local cx,cz=centerAt(r,yf,time)
      local a=strand*2*pi/strands+time*(tonumber(r.spin) or 4.5)*.75
        +yf*8+r.id+.14*sin(time*.28+yf*5+r.id)
      local rad=10*(1-smooth(yf/.34))+1.6
      local x,z=cx+cos(a)*rad,cz+sin(a)*rad
      local dx,dz=cos(a+pi*.5)*(.32+.52*yf),sin(a+pi*.5)*(.32+.52*yf)
      local xx,xy,xz=x-dx,y-.32,z-dz
      local yy,yY,yz=x+dx,y+.32,z+dz
      if px then
        local c=alpha*(.027+.047*(1-yf/.30));local cr,cg,cb=.49-.12*water,.51+.04*water,.53+.11*water
        quadS(px,py,pz,qx,qy,qz,yy,yY,yz,xx,xy,xz,cr,cg,cb,c)
      end
      px,py,pz,qx,qy,qz=xx,xy,xz,yy,yY,yz
    end
  end
end

billboardAxes=function(Voxel3D,x,z)
  local ex,ez=(Voxel3D.eye and Voxel3D.eye[1]) or x+1,(Voxel3D.eye and Voxel3D.eye[3]) or z
  local dx,dz=ex-x,ez-z;local l=sqrt(dx*dx+dz*dz);if l<1e-4 then return 1,0 end
  dx,dz=dx/l,dz/l;return dz,-dx
end
local function debris(r,T,Voxel3D,time,medium)
  local bottom,top,alpha=stageGeometry(r,T);if alpha<=.01 then return end
  if T3._lastLayers then T3._lastLayers.debris=true end
  local water=clamp(tonumber(r.waterBlend) or 0,0,1)
  for j=1,(medium and 22 or 42) do
    local h=hash(r.id,j,3);local yf=.03+h*.62;local y=bottom+(top-bottom)*yf
    local a=time*((tonumber(r.spin) or 4.5)*(1.85-yf*.7))+hash(r.id,j,8)*2*pi
    local rad=(4+14*yf)*(1+hash(r.id,j,9)*.5)
    local cx,cz=centerAt(r,yf,time);local x,z=cx+cos(a)*rad,cz+sin(a)*rad
    local rx,rz=billboardAxes(Voxel3D,x,z);local half=.18+hash(r.id,j,12)*.58
    local cr,cg,cb,ca
    -- The tornado never loses its midair debris at the coastline. Only the
    -- near-surface debris transitions continuously into spray, at every blend
    -- fraction, instead of popping abruptly at waterBlend=.15 or .55.
    local sea=water*(1-smooth(yf/.22))
    cr,cg,cb=.31+.29*sea,.27+.51*sea,.22+.68*sea
    ca=alpha*(.22+.20*hash(j,r.id,5))*(1-.20*sea)
    quadS(x-rx*half,y-half,z-rz*half,x+rx*half,y-half,z+rz*half,x+rx*half,y+half,z+rz*half,x-rx*half,y+half,z-rz*half,cr,cg,cb,ca)
  end
  if water>.02 then
    for j=1,(medium and 12 or 24) do
      local yf=hash(r.id,j,31)*.42;local y=bottom+.15+(top-bottom)*yf
      local a=time*6.2+hash(r.id,j,34)*2*pi+yf*8
      local rad=3+11*(1-yf)*hash(r.id,j,38);local cx,cz=centerAt(r,yf,time)
      local x,z=cx+cos(a)*rad,cz+sin(a)*rad;local rx,rz=billboardAxes(Voxel3D,x,z);local half=.22+hash(j,r.id,40)*.45;local ca=alpha*water*(.10+.22*(1-yf))
      quadS(x-rx*half,y-half,z-rz*half,x+rx*half,y-half,z+rz*half,x+rx*half,y+half,z+rz*half,x-rx*half,y+half,z-rz*half,.60,.78,.90,ca)
    end
  end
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
  if type(list)~="table" or #list==0 then return false end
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
  stormFlow=time
  T3._lastAtmosphereTint={stormR,stormG,stormB}
  T3._lastLayers={shell=false,core=false,sheath=false,condensation=false,cinematicBanks=false,wallCloud=false,groundSkirt=false,waterSpray=false,debris=false,suction=false,rainWrap=false,inflow=false}
  for i=1,#list do
    local r=list[i]
    if not r.offscreen then
      -- Every submitted vertex carries its funnel's own persistent world-space
      -- center. CINEMATIC optical rotation must follow a roaming tornado, not
      -- orbit the global map origin. This is display-only; no gameplay/world
      -- position is changed and the original CLASSIC renderer stays untouched.
      emitCenterX,emitCenterZ=tonumber(r.x) or 0,tonumber(r.z) or 0
      local rt=tonumber(r.age) or time
      funnelShell(r,T,rt,medium);T3._lastLayers.shell=true
      condensateCore(r,T,rt,medium)
      if not medium then cinematicBanks(r,T,rt) end
      outerSheath(r,T,rt,medium)
      condensatePockets(r,T,Voxel3D,rt,medium)
      wallCloud(r,T,rt,medium)
      hyperRainWrap(r,T,Voxel3D,rt,medium)
      hyperInflowTail(r,T,Voxel3D,rt,medium)
      suctionVortices(r,T,rt,medium)
      groundSkirt(r,T,Voxel3D,rt,medium)
      waterSprayBase(r,T,Voxel3D,rt,medium)
      debris(r,T,Voxel3D,rt,medium)
    end
  end
  T3._lastVertexCount=vertCount
  if vertCount<3 then return false end
  if not mesh or meshCap<vertCount then
    -- Grow in small 256-vertex pages instead of reserving a fixed 4096 rows for
    -- every first funnel. A mature waterspout is ~3.5K rows, so this trims VRAM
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
  verts={};vertCount=0
end
return T3
