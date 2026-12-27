local V=...
local W={};local scratch={};local verts={};local vn=0;local mesh,cap,shader
local sin,cos,sqrt,pi=math.sin,math.cos,math.sqrt,math.pi;local TAU=pi*2
local FMT={{'VertexPosition','float',3},{'Tint','float',4},{'Soft','float',1},{'UnitPos','float',2}}
local surfaceScratch={}
local function req(n)local ok,m=pcall(V.require,n);return ok and m or nil end
local function sceneAllowsWorldEvents(explicitOutdoor)
  if explicitOutdoor~=nil then return explicitOutdoor~=false end
  local S=req('Scene');if not S then return true end
  local scene=S.now
  if type(scene)~='table' and S.sample then local ok,v=pcall(S.sample);if ok then scene=v end end
  if type(scene)~='table' then return true end
  if scene.indoors==true or scene.outdoor==false then return false end
  local vis=scene.visible
  if vis~=nil and vis~='world' and vis~='overworld' then return false end
  return true
end
local function h(a,b)local n=sin(a*127.1+b*311.7)*43758.5453;return n-math.floor(n) end
local function push(x,y,z,r,g,b,a,soft,u,v)vn=vn+1;local q=verts[vn] or {0,0,0,0,0,0,0,0,0,0};verts[vn]=q;q[1],q[2],q[3],q[4],q[5],q[6],q[7],q[8],q[9],q[10]=x,y,z,r,g,b,a,soft or 0,u or 0,v or 0 end
local function quad(cx,cy,cz,rx,rz,hw,hh,r,g,b,a,soft)local lx,lz=cx-rx*hw,cz-rz*hw;local hx,hz=cx+rx*hw,cz+rz*hw;local ss=soft or 0;push(lx,cy-hh,lz,r,g,b,a,ss,-1,-1);push(hx,cy-hh,hz,r,g,b,a,ss,1,-1);push(hx,cy+hh,hz,r,g,b,a,ss,1,1);push(lx,cy-hh,lz,r,g,b,a,ss,-1,-1);push(hx,cy+hh,hz,r,g,b,a,ss,1,1);push(lx,cy+hh,lz,r,g,b,a,ss,-1,1)end
local function flatQuad(cx,cy,cz,ux,uz,vx,vz,hu,hv,r,g,b,a,soft)local ax,az=ux*hu,uz*hu;local bx,bz=vx*hv,vz*hv;local ss=soft or 0;push(cx-ax-bx,cy,cz-az-bz,r,g,b,a,ss,-1,-1);push(cx+ax-bx,cy,cz+az-bz,r,g,b,a,ss,1,-1);push(cx+ax+bx,cy,cz+az+bz,r,g,b,a,ss,1,1);push(cx-ax-bx,cy,cz-az-bz,r,g,b,a,ss,-1,-1);push(cx+ax+bx,cy,cz+az+bz,r,g,b,a,ss,1,1);push(cx-ax+bx,cy,cz-az+bz,r,g,b,a,ss,-1,1)end
local function right(V3,x,z)local e=V3.eye or {};local dx,dz=(tonumber(e[1])or 0)-x,(tonumber(e[3])or 0)-z;local l=sqrt(dx*dx+dz*dz);if l<.001 then return 1,0 end;return dz/l,-dx/l end
local function shaderGet()
 if shader~=nil then return shader or nil end
 local ok,s=pcall(love.graphics.newShader,[[
#ifdef VERTEX
extern mat4 vp;
attribute vec4 Tint;
attribute float Soft;
attribute vec2 UnitPos;
varying vec4 vTint;
varying float vSoft;
varying vec2 vUnit;
vec4 position(mat4 t, vec4 v) {
  vTint=Tint;
  vSoft=Soft;
  vUnit=UnitPos;
  return vp*vec4(v.xyz,1.0);
}
#endif
#ifdef PIXEL
varying vec4 vTint;
varying float vSoft;
varying vec2 vUnit;
vec4 effect(vec4 c, Image t, vec2 tc, vec2 sc) {
  float radial=1.0-smoothstep(0.42,1.0,length(vUnit));
  float alphaMix=mix(1.0,radial,clamp(vSoft,0.0,1.0));
  return vec4(vTint.rgb,vTint.a*alphaMix)*c;
}
#endif
]])
 shader=ok and s or false
 return shader or nil
end
local function draw(V3)
 if vn<3 then return false end
 local sh=shaderGet();if not sh then return false end
 if not mesh or cap<vn then
  cap=math.floor(vn*1.35)+96
  local ok,m=pcall(love.graphics.newMesh,FMT,cap,'triangles','stream');if not ok then return false end;mesh=m
 end
 local uploaded=pcall(mesh.setVertices,mesh,verts,1,vn)
 if not uploaded then
  local t={};for i=1,vn do t[i]=verts[i] end
  uploaded=pcall(mesh.setVertices,mesh,t)
 end
 if not uploaded then return false end
 if mesh.setDrawRange then pcall(mesh.setDrawRange,mesh,1,vn)end
 local os=love.graphics.getShader();local od,ow=love.graphics.getDepthMode();local ob,oa=love.graphics.getBlendMode();local cr,cg,cb,ca=love.graphics.getColor()
 pcall(love.graphics.setBlendMode,'alpha','alphamultiply');pcall(love.graphics.setDepthMode,'lequal',false)
 -- Some voxel hosts keep their world render target/effect state behind
 -- beginEffect/endEffect. Binding our shader directly can succeed yet draw to
 -- the wrong target (or outside the host effect lifetime), producing a false
 -- positive pass record with no visible pixels. Join the same effect contract
 -- used by LivingWorld3D and only fall back to a direct shader bind when the
 -- host does not expose it.
 local began=false;if V3.beginEffect then local bok,bv=pcall(V3.beginEffect,sh);began=bok and bv==true end
 if not began then pcall(love.graphics.setShader,sh) end
 pcall(sh.send,sh,'vp','row',V3.vp);pcall(sh.send,sh,'vp',V3.vp);pcall(love.graphics.setColor,1,1,1,1)
 local ok=pcall(love.graphics.draw,mesh)
 if V3.endEffect and began then pcall(V3.endEffect) elseif os then pcall(love.graphics.setShader,os) else pcall(love.graphics.setShader) end
 pcall(love.graphics.setDepthMode,od,ow);pcall(love.graphics.setBlendMode,ob,oa);pcall(love.graphics.setColor,cr,cg,cb,ca)
 return ok
end
local function addSurfaceGlints(e,V3,fx,fz,isFrost,rx,rz)
 local F=req('FlatWorldInteraction');local C=req('CelestialSim')
 if not(F and type(F.sampleAt)=='function' and C and type(C.sample)=='function') then return end
 local ok,sky=pcall(C.sample);if not ok or type(sky)~='table' then return end
 local sun,moon=sky.sun,sky.moon;local src=nil
 if type(sun)=='table' and sun.above~=false and (tonumber(sun.intensity) or 0)>.04 then src=sun
 elseif type(moon)=='table' and moon.above~=false and (tonumber(moon.intensity) or 0)>.006 then src=moon end
 if not src then return end
 local sx,sy,sz=tonumber(src.dx) or 0,tonumber(src.dy) or 0,tonumber(src.dz) or 0
 local sl=sqrt(sx*sx+sy*sy+sz*sz);if sl<.001 then return end;sx,sy,sz=sx/sl,sy/sl,sz/sl
 local col=type(src.color)=='table' and src.color or {1,1,1}
 local cr,cg,cb=tonumber(col[1]) or 1,tonumber(col[2]) or 1,tonumber(col[3]) or 1
 local eye=V3.eye or {};local ex,ey,ez=tonumber(eye[1]),tonumber(eye[2]),tonumber(eye[3]);if not(ex and ey and ez) then return end
 -- WorldEventDirector captures x/z when the frost/dew event is born.  Surface
 -- candidates therefore stay in the world instead of rebuilding around the
 -- live player/camera every frame.
 local ax,az=tonumber(e.x) or fx,tonumber(e.z) or fz;local serial=tonumber(e.serial) or 1
 local count=isFrost and 42 or 34
 for i=1,count do
  local a=h(i,serial+21)*TAU;local d=3.0+h(i,serial+22)*50.0
  local x,z=ax+cos(a)*d,az+sin(a)*d
  local sok,q=pcall(F.sampleAt,x,z,surfaceScratch)
  if sok and type(q)=='table' and q.water~=true and q.roof~=true then
   local gy=tonumber(q.groundY)
   if gy then
    -- Each deterministic candidate represents a tiny attached facet/droplet.
    -- Slightly different facet normals make only a sparse subset satisfy the
    -- reflection geometry at any one view, so glints appear/disappear because
    -- the camera/light angle changes rather than because particles orbit/twinkle.
    local nx=(h(i,serial+31)*2-1)*(isFrost and .34 or .22)
    local nz=(h(i,serial+32)*2-1)*(isFrost and .34 or .22)
    local ny=1;local nl=sqrt(nx*nx+ny*ny+nz*nz);nx,ny,nz=nx/nl,ny/nl,nz/nl
    local ix,iy,iz=-sx,-sy,-sz;local idn=ix*nx+iy*ny+iz*nz
    local rfx,rfy,rfz=ix-2*idn*nx,iy-2*idn*ny,iz-2*idn*nz
    local vx,vy,vz=ex-x,ey-(gy+.12),ez-z;local vl=sqrt(vx*vx+vy*vy+vz*vz)
    if vl>.001 then
     vx,vy,vz=vx/vl,vy/vl,vz/vl
     local align=vx*rfx+vy*rfy+vz*rfz
     local gate=math.max(0,math.min(1,(align-.80)/.18));gate=gate*gate
     local eligibility=1
     if q.solid==true then eligibility=isFrost and .82 or .34
     elseif q.canopy==true then eligibility=isFrost and .78 or 1.0
     elseif q.class=='open' then eligibility=isFrost and .92 or .72 end
     local alpha=(tonumber(e.intensity) or 0)*gate*eligibility
     if alpha>.012 then
      local size=(isFrost and .12 or .10)+h(i,serial+41)*(isFrost and .20 or .16)
      -- A small attached point with source-coloured specular response.  Frost
      -- gets a slight cold/white lift; dew keeps more of the actual source hue.
      local rr,gg,bb=cr,cg,cb
      if isFrost then rr=.72+.28*rr;gg=.82+.18*gg;bb=.94+.06*bb end
      quad(x,gy+.08+h(i,serial+42)*.12,z,rx,rz,size,size*.72,rr,gg,bb,alpha*.92,1)
     end
    end
   end
  end
 end
end
local function addEvent(e,V3,fx,fy,fz)
 local I=e.intensity or 0;if I<=.01 then return end;local k=e.kind;local age=e.age or 0;local rx,rz=right(V3,fx,fz)
 if k=='rain_onset' or k=='first_rain' then
  -- 8.5.5 candidate: these events are semantic-only in 3D. Both can fire
  -- immediately when the game cold-boots into rain. The previous 38 tall
  -- blue-white cards EACH were rebuilt around live player/focus every draw,
  -- so the 76-card ring appeared as white sticks above the avatar and moved
  -- with the avatar rather than falling through a fixed world volume.
  -- WorldPrecip is the sole owner of real 3D rain; keep director/history and
  -- the independent original-2D presentation unchanged.
  return
 elseif k=='snow_dump' or k=='first_snow' then
  -- 8.5.5 WIP: 56 billboard snow squares per event previously spawned
  -- y=focus+3..41 every draw. Cold-boot first_snow and snowfall snow_dump
  -- can overlap, making a player-following cluster above the avatar. These
  -- neither simulate falling nor persist at a world coordinate. WorldPrecip
  -- owns voxel snowfall; 2D world events and event history remain unchanged.
  return
 elseif k=='leaf_gust' or k=='petal_gust' then for i=1,34 do local u=(age*.24+h(i,e.serial))%1;local lane=h(i,2)*2-1;local x=fx-52+u*104;local z=fz+lane*42+sin(age*2+i)*5;local y=fy+3+h(i,3)*18;if k=='leaf_gust' then quad(x,y,z,rx,rz,1.15,.48,.72,.42,.12,I*.78)else quad(x,y,z,rx,rz,1.18,.46,1,.62,.78,I*.80)end end
 elseif k=='dust_swirl' then
  local ex,ez=tonumber(e.x) or fx,tonumber(e.z) or fz
  ex=ex+(tonumber(e.vx) or 0)*age;ez=ez+(tonumber(e.vz) or 0)*age
  local gy=tonumber(e.groundY);if gy==nil then gy=fy end
  local topDown=(tonumber(V3.descent) or 0)>.45
  -- A tapered, helical column plus a low debris skirt reads as a small dust
  -- devil rather than the former flat orbiting ring. X/Z AND ground Y are
  -- captured at spawn, so crossing/rotating the camera or walking onto a
  -- different voxel support cannot drag the vortex or sink it underground.
  -- Many small translucent motes produce a continuous dusty helix at normal
  -- gameplay distance without the old handful of large square cards. Keep the
  -- count bounded and reuse the same stream mesh/draw call.
  for i=1,88 do
   local q=h(i,6);local y=gy+.45+q*22.5
   local a=age*(2.35+1.15*h(i,7))+h(i,4)*TAU+q*4.7
   -- Keep the shell visually connected. The previous broad random radius could
   -- scatter upper motes across most of the screen in FPV, reading as unrelated
   -- floating dust blobs instead of one vortex. A narrow stochastic envelope
   -- around a single widening cone preserves turbulence without losing shape.
   local d=(1.05+q*4.10)*(.78+.42*h(i,5))
   local lean=2.0*q*q
   local x=ex+cos(a)*d+(tonumber(e.vx) or 0)*lean
   local z=ez+sin(a)*d+(tonumber(e.vz) or 0)*lean
   local wide=.34+.44*q+h(i,12)*.14
   local tall=.50+.58*q+h(i,13)*.20
   local shade=.57+.15*h(i,14)
   quad(x,y,z,rx,rz,wide,tall,shade,.39+.10*h(i,15),.20,I*(.175-.050*q)*(topDown and .62 or 1),1)
  end
  -- Soft inner column: sparse vertically stretched wisps imply suspended dust
  -- volume while remaining depth-tested and transparent instead of a solid
  -- opaque cone.
  for i=1,28 do
   local q=(i-.5)/28;local a=age*(1.65+.18*h(i,18))+h(i,16)*TAU+q*3.3
   local d=.38+h(i,17)*(.82+q*1.45)
   local x=ex+cos(a)*d+(tonumber(e.vx) or 0)*1.35*q*q
   local z=ez+sin(a)*d+(tonumber(e.vz) or 0)*1.35*q*q
   quad(x,gy+.7+q*20.5,z,rx,rz,.32+.12*q,.88+.54*q,.66,.46,.27,I*(.155-.038*q),1)
  end
  -- A faint stacked core connects the shell visually without making an opaque
  -- tube. It shares the same world anchor/advection and the same single mesh.
  for i=1,20 do
   local q=(i-.5)/20;local a=age*1.45+q*2.7
   local d=.16+q*.52
   local x=ex+cos(a)*d+(tonumber(e.vx) or 0)*1.15*q*q
   local z=ez+sin(a)*d+(tonumber(e.vz) or 0)*1.15*q*q
   local shade=.55+.10*q
   quad(x,gy+.55+q*20.5,z,rx,rz,.74+.40*q,1.10+.22*q,shade,.37+.08*q,.18+.07*q,I*(.205-.070*q),1)
  end
  -- Fine ground skirt: short fast-moving debris near the pickup surface rather
  -- than the former large orbiting floor squares.
  for i=1,28 do
   local a=age*(3.1+.7*h(i,20))+h(i,9)*TAU;local d=2.2+h(i,10)*13.5
   quad(ex+cos(a)*d,gy+.22+h(i,11)*1.35,ez+sin(a)*d,rx,rz,.22+.16*h(i,21),.12+.10*h(i,22),.54+.14*h(i,23),.36,.18,I*.28,1)
  end
  -- Low-frequency body envelope.  The detailed helix above carries rotation,
  -- but at the normal 34-65 world-unit spawn range those fine motes can project
  -- as unrelated dots.  A small stack of broad, low-alpha, overlapping wisps
  -- preserves one patchy vortex silhouette without turning it into an opaque
  -- cylinder or changing event/world ownership.
  for i=1,12 do
   local q=(i-.5)/12;local a=age*(1.10+.14*h(i,31))+h(i,30)*TAU+q*2.2
   local d=.28+h(i,32)*(.52+q*.62)
   local lean=1.30*q*q
   local x=ex+cos(a)*d+(tonumber(e.vx) or 0)*lean
   local z=ez+sin(a)*d+(tonumber(e.vz) or 0)*lean
   local bodyW=1.40+1.05*q+h(i,33)*.44
   local bodyH=1.42+.30*q+h(i,34)*.28
   local shade=.56+.08*h(i,35)
   quad(x,gy+.70+q*20.1,z,rx,rz,bodyW,bodyH,shade,.39+.06*h(i,36),.20,I*(.185-.040*q)*(topDown and 1.08 or 1),1)
  end
  -- World-horizontal dust foot.  Vertical billboard debris nearly vanishes in
  -- the 35-degree camera, so keep the event's major footprint with irregular
  -- soft patches attached to the actual support plane.  These are not a perfect
  -- ring and remain subtle from FPV, but from above they preserve the defining
  -- ground-fed source of the vortex.
  for i=1,10 do
   local a=age*(1.35+.25*h(i,40))+h(i,37)*TAU;local d=1.0+h(i,38)*9.2
   local x,z=ex+cos(a)*d,ez+sin(a)*d
   local ca,sa=cos(a),sin(a)
   local long=2.20+h(i,39)*3.60;local short=1.00+h(i,41)*2.00
   local footAlpha=topDown and (.205+.055*h(i,44)) or (.120+.035*h(i,44))
   flatQuad(x,gy+.14,z,ca,sa,-sa,ca,long,short,.56+.10*h(i,42),.38+.06*h(i,43),.18,I*footAlpha,1)
  end
 elseif k=='fog_tendrils' then for i=1,40 do local a=age*.55+h(i,4)*TAU;local d=5+h(i,5)*42;local x,z=fx+cos(a)*d,fz+sin(a)*d;local y=fy+1.5+h(i,6)*9;quad(x,y,z,rx,rz,5.2,1.35,.82,.90,.95,I*.19)end
 elseif k=='frost_sparkle' or k=='dew_sparkle' then addSurfaceGlints(e,V3,fx,fz,k=='frost_sparkle',rx,rz)
 elseif k=='storm_arrival' then
  -- The old 18 blue-white vertical cards had the same live-player anchor as
  -- the rain onset cards, even though the storm is world-locked. Clouds,
  -- precipitation, wind and actual WorldLightning already own its 3D visual.
  return
 elseif k=='thunder_reaction' then
  -- 8.4.10: semantic-only in 3D. This event fires from the same lightning serial
  -- that schedules thunder audio. The old renderer drew 18 tall, thin blue-white
  -- billboards around the player, so every audible strike looked like a ring of
  -- glowing sticks that followed the player/camera. Real lightning already owns
  -- bolt geometry plus localized cloud/ground illumination; adding player-centred
  -- reaction cards duplicates that presentation and is physically wrong. Keep the
  -- event in the director/history for gameplay/SDK consumers, but submit no 3D
  -- geometry for it.
  return
 elseif k=='storm_departure' or k=='sun_break' then
  -- Do not invent 20-unit player-centred vertical light columns as the storm
  -- eases. The actual cloud/sky/light response remains active through its
  -- normal weather systems; 2D event artistry remains unchanged.
  return
 elseif k=='heat_haze' then for i=1,30 do local a=h(i,2)*TAU;local d=4+h(i,3)*50;local y=fy+1+h(i,4)*6+sin(age*3+i)*.9;quad(fx+cos(a)*d,y,fz+sin(a)*d,rx,rz,2.4,.58,1,.70,.30,I*.20)end end
end
function W.draw(V3,frame,map,posed,player,state,outdoor)
 if not(love and love.graphics and V3 and V3.vp) or not sceneAllowsWorldEvents(outdoor) then return false end;local D=req('WorldEventDirector');if not(D and D.active)then return false end;local list=D.active(scratch);if #list==0 then return false end;vn=0
 local fx,fy,fz=0,0,0;if type(player)=='table' then fx=tonumber(player.px or player.x or 0)+8;fz=tonumber(player.py or player.y or 0)+8 end
 if fx==0 and type(posed)=='table' and posed[1] then fx=tonumber(posed[1].px or 0)+8;fz=tonumber(posed[1].py or 0)+8;fy=tonumber(posed[1].gh or 0)or 0 end
 local vf=V3.focus;if type(vf)=='table' and tonumber(vf[1]) and tonumber(vf[3]) then
  local vx,vz=tonumber(vf[1]),tonumber(vf[3]);local dx,dz=vx-fx,vz-fz
  if fx==0 or (dx*dx+dz*dz)<=48*48 then fx,fz=vx,vz;fy=tonumber(vf[2]) or fy end
 end
 for i=1,#list do addEvent(list[i],V3,fx,fy,fz)end;return draw(V3)
end
function W.invalidate()if mesh and mesh.release then pcall(mesh.release,mesh)end;mesh=nil;cap=0;shader=nil;vn=0;scratch={}end
return W
