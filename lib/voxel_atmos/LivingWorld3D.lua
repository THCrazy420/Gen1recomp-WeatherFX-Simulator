local V = ...

-- World-space presentation for LivingWorld. This is deliberately cosmetic:
-- it consumes the same read-only weather/actor intents as the flat renderer
-- and never moves an entity, edits a companion renderer, or changes gameplay.
-- Supported voxel hosts all expose the shared Voxel3D vp/eye contract used by
-- Weather FX's other private atmospheric passes.

local W={}
local floor,sin,cos,sqrt,max,min,pi=math.floor,math.sin,math.cos,math.sqrt,math.max,math.min,math.pi
local TAU=pi*2
local FMT={{"VertexPosition","float",3},{"Tint","float",4}}
local verts={}; local vn=0; local mesh=nil; local cap=0; local shader=nil
local actorMotion=setmetatable({}, {__mode="k"})
local trailScratch={}

local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end;return v end
local function hash(i,s) local n=sin(i*127.1+s*311.7)*43758.5453;return n-floor(n) end
local function req(name) local ok,m=pcall(V.require,name);return ok and m or nil end
local function push(x,y,z,r,g,b,a)
  vn=vn+1;local q=verts[vn];if not q then q={0,0,0,0,0,0,0};verts[vn]=q end
  q[1],q[2],q[3],q[4],q[5],q[6],q[7]=x,y,z,r,g,b,a
end
local function quad(cx,cy,cz,rx,rz,halfW,halfH,r,g,b,a)
  local lx,lz=cx-rx*halfW,cz-rz*halfW;local hx,hz=cx+rx*halfW,cz+rz*halfW
  push(lx,cy-halfH,lz,r,g,b,a);push(hx,cy-halfH,hz,r,g,b,a);push(hx,cy+halfH,hz,r,g,b,a)
  push(lx,cy-halfH,lz,r,g,b,a);push(hx,cy+halfH,hz,r,g,b,a);push(lx,cy+halfH,lz,r,g,b,a)
end
local function cameraRight(Voxel3D,cx,cz)
  local eye=Voxel3D and Voxel3D.eye
  if type(eye)~="table" then return 1,0 end
  local dx,dz=(tonumber(eye[1]) or 0)-cx,(tonumber(eye[3]) or 0)-cz
  local l=sqrt(dx*dx+dz*dz);if l<1e-5 then return 1,0 end
  dx,dz=dx/l,dz/l;return dz,-dx
end
local function getShader()
  if shader~=nil then return shader or nil end
  if not (love and love.graphics and love.graphics.newShader) then shader=false;return nil end
  local ok,s=pcall(love.graphics.newShader,[[
#ifdef VERTEX
  extern mat4 vp;
  attribute vec4 Tint;
  varying vec4 vTint;
  vec4 position(mat4 t, vec4 v) { vTint=Tint; return vp*vec4(v.xyz,1.0); }
#endif
#ifdef PIXEL
  varying vec4 vTint;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) { return vTint*color; }
#endif
]])
  shader=(ok and s) or false;return shader or nil
end
local function upload()
  if vn<3 or not (love and love.graphics and love.graphics.newMesh) then return nil end
  if not mesh or cap<vn then
    local want=floor(vn*1.35)+96;local ok,m=pcall(love.graphics.newMesh,FMT,want,"triangles","stream")
    if not ok or not m then return nil end
    if mesh and mesh.release then pcall(mesh.release,mesh) end
    mesh,cap=m,want
  end
  if not pcall(mesh.setVertices,mesh,verts,1,vn) then
    local t={};for i=1,vn do t[i]=verts[i] end;if not pcall(mesh.setVertices,mesh,t) then return nil end
  end
  if mesh.setDrawRange then pcall(mesh.setDrawRange,mesh,1,vn) end
  return mesh
end
local function drawMesh(Voxel3D)
  local m,sh=upload(),getShader();if not (m and sh and Voxel3D and Voxel3D.vp) then return false end
  local oldShader,oldDepth,oldWrite,oldBlend,oldAlpha,cr,cg,cb,ca
  pcall(function() oldShader=love.graphics.getShader() end)
  pcall(function() oldDepth,oldWrite=love.graphics.getDepthMode() end)
  pcall(function() oldBlend,oldAlpha=love.graphics.getBlendMode() end)
  pcall(function() cr,cg,cb,ca=love.graphics.getColor() end)
  pcall(love.graphics.setBlendMode,"alpha","alphamultiply");pcall(love.graphics.setDepthMode,"lequal",false)
  local began=false;if Voxel3D.beginEffect then local ok,v=pcall(Voxel3D.beginEffect,sh);began=ok and v==true end
  if not began then pcall(love.graphics.setShader,sh) end
  -- Voxel3D supplies a row-major matrix. A second upload using the implicit
  -- layout can transpose a successful first upload on some LÖVE versions.
  if not pcall(sh.send,sh,"vp","row",Voxel3D.vp) then pcall(sh.send,sh,"vp",Voxel3D.vp) end
  pcall(love.graphics.setColor,1,1,1,1)
  local ok=pcall(love.graphics.draw,m)
  if Voxel3D.endEffect and began then pcall(Voxel3D.endEffect) elseif oldShader then pcall(love.graphics.setShader,oldShader) else pcall(love.graphics.setShader) end
  if oldDepth then pcall(love.graphics.setDepthMode,oldDepth,oldWrite) else pcall(love.graphics.setDepthMode,"lequal",true) end
  if oldBlend then pcall(love.graphics.setBlendMode,oldBlend,oldAlpha) end;if cr then pcall(love.graphics.setColor,cr,cg,cb,ca) end
  return ok
end
local function worldPos(e,p)
  if type(p)=="table" then
    local x,z=tonumber(p.px),tonumber(p.py);if x and z then return x+8,tonumber(p.gh) or 0,z+8 end
  end
  if type(e)~="table" then return nil end
  local x,z=tonumber(e.px or e.x),tonumber(e.py or e.y)
  if not x and tonumber(e.cellX or e.tileX) then x=tonumber(e.cellX or e.tileX)*16 end
  if not z and tonumber(e.cellY or e.tileY) then z=tonumber(e.cellY or e.tileY)*16 end
  if x and z then return x+8,0,z+8 end
end
local function focus(player,posed)
  local x,y,z=worldPos(player,nil);if x then return x,y,z end
  if type(posed)=="table" and posed[1] then return worldPos(posed[1].entity,posed[1]) end
  return 0,0,0
end
local function actorList(posed,player,maxActors)
  local out,seen={},{}
  if type(posed)=="table" then
    for i=1,#posed do
      local p=posed[i];local e=type(p)=="table" and p.entity or nil
      if e and not seen[e] and #out<maxActors then seen[e]=true;out[#out+1]={entity=e,pose=p,isPlayer=(e==player)} end
    end
  end
  if player and not seen[player] and #out<maxActors then out[#out+1]={entity=player,pose=nil,isPlayer=true} end
  return out
end
local function puff(cx,cy,cz,Voxel3D,level,t,seed,steam)
  if level<=.02 then return end
  local rx,rz=cameraRight(Voxel3D,cx,cz)
  local rate=steam and .42 or .32;local count=steam and 3 or 2
  for j=0,count-1 do
    local u=(t*rate+hash(seed+j,20))%1
    if steam or u<.52 then
      if not steam then u=u/.52 end
      local a=level*(1-u)*(steam and .20 or .24)
      local side=sin(t*1.3+j+seed)*.55;local rise=u*(steam and 8.5 or 4.8)
      local half=(steam and 1.0 or .72)+u*(steam and 1.7 or 1.35)
      quad(cx+rx*side,cy+10+rise,cz+rz*side,rx,rz,half,half*.72,.90,.95,1,a)
    end
  end
end
local function sparks(cx,cy,cz,Voxel3D,level,t,seed)
  if level<=.02 then return end
  local rx,rz=cameraRight(Voxel3D,cx,cz)
  for j=1,4 do
    local ang=t*7+j*TAU/4+hash(seed+j,60)*2;local r=4+hash(seed+j,61)*4
    local side=cos(ang)*r;local yy=cy+9+sin(ang)*3
    quad(cx+rx*side,yy,cz+rz*side,rx,rz,.55,.55,1,.91,.18,level*.80)
  end
end
local function groundKick(cx,cy,cz,Voxel3D,splash,snow,t,seed)
  splash=clamp(splash,0,1);snow=clamp(snow,0,1);if splash<=.03 and snow<=.03 then return end
  local rx,rz=cameraRight(Voxel3D,cx,cz)
  if splash>.03 then
    local u=(t*3.0+hash(seed,70))%1
    if u<.30 then u=u/.30;local a=splash*(1-u)*.42;local half=.8+u*3.7;quad(cx,cy+.35,cz,rx,rz,half,.18,.64,.82,1,a) end
  end
  if snow>.03 then
    local u=(t*2.2+hash(seed,72))%1
    if u<.38 then u=u/.38;for j=1,4 do local side=(hash(seed+j,73)*2-1)*(1+u*4);local yy=cy+.5+u*(1.5+hash(seed+j,74)*3);quad(cx+rx*side,yy,cz+rz*side,rx,rz,.35,.35,.98,1,1,snow*(1-u)*.48) end end
  end
end

local function groundRect(cx,cy,cz,dx,dz,halfL,halfW,r,g,b,a)
  local l=sqrt(dx*dx+dz*dz);if l<1e-5 then dx,dz,l=0,1,1 end;dx,dz=dx/l,dz/l
  local rx,rz=-dz,dx
  local ax,az=cx-dx*halfL-rx*halfW,cz-dz*halfL-rz*halfW
  local bx,bz=cx+dx*halfL-rx*halfW,cz+dz*halfL-rz*halfW
  local cx2,cz2=cx+dx*halfL+rx*halfW,cz+dz*halfL+rz*halfW
  local dx2,dz2=cx-dx*halfL+rx*halfW,cz-dz*halfL+rz*halfW
  push(ax,cy,az,r,g,b,a);push(bx,cy,bz,r,g,b,a);push(cx2,cy,cz2,r,g,b,a)
  push(ax,cy,az,r,g,b,a);push(cx2,cy,cz2,r,g,b,a);push(dx2,cy,dz2,r,g,b,a)
end
local function trailMarks(L,map)
  if not (L and L.surfaceMarks) then return end
  local list=L.surfaceMarks(map,trailScratch) or trailScratch
  for i=1,#list do
    local m=list[i];local life=max(.1,tonumber(m.life) or 1);local fade=max(0,1-(tonumber(m.age) or 0)/life)
    if fade>.01 then
      local x,y,z=tonumber(m.x) or 0,tonumber(m.y) or .05,tonumber(m.z) or 0
      local dx,dz=tonumber(m.dirX) or 0,tonumber(m.dirZ) or 1;local kind=tostring(m.kind or 'foot');local size=clamp(m.size or 1,.35,2.4)
      local strength=clamp(m.strength or .4,.08,1);local a=fade*strength
      if kind=='wake' then
        local rx,rz=-dz,dx
        groundRect(x-dx*2.5,y+.02,z-dz*2.5,dx*.78+rx*.62,dz*.78+rz*.62,3.5,.18,.72,.89,1,a*.32)
        groundRect(x-dx*2.5,y+.021,z-dz*2.5,dx*.78-rx*.62,dz*.78-rz*.62,3.5,.18,.72,.89,1,a*.32)
      elseif kind=='wheel' then
        local rx,rz=-dz,dx;local pale=(tonumber(m.snow) or 0)>(tonumber(m.mud) or 0);local c1,c2,c3=pale and .53 or .20,pale and .62 or .14,pale and .70 or .10
        groundRect(x+rx*1.35,y+.012,z+rz*1.35,dx,dz,2.7,.15,c1,c2,c3,a*.42)
        groundRect(x-rx*1.35,y+.013,z-rz*1.35,dx,dz,2.7,.15,c1,c2,c3,a*.42)
      elseif kind=='slide' then
        groundRect(x,y+.012,z,dx,dz,2.4*size,.5*size,.26,.24,.22,a*.30)
      elseif kind=='talon' then
        local rx,rz=-dz,dx;groundRect(x,y+.014,z,dx,dz,1.1*size,.15,.25,.22,.19,a*.40)
        groundRect(x+dx*.5,y+.015,z+dz*.5,dx*.7+rx*.7,dz*.7+rz*.7,.7*size,.12,.25,.22,.19,a*.36)
        groundRect(x+dx*.5,y+.016,z+dz*.5,dx*.7-rx*.7,dz*.7-rz*.7,.7*size,.12,.25,.22,.19,a*.36)
      else
        local pale=(tonumber(m.snow) or 0)>(tonumber(m.mud) or 0);local c1,c2,c3=pale and .52 or .22,pale and .61 or .15,pale and .69 or .11
        local halfL=(kind=='heavy' and 1.5 or kind=='tiny' and .42 or .9)*size;local halfW=halfL*.48
        local rx,rz=-dz,dx
        groundRect(x+rx*halfW*.85,y+.012,z+rz*halfW*.85,dx,dz,halfL,halfW,c1,c2,c3,a*.40)
        groundRect(x-rx*halfW*.85,y+.013,z-rz*halfW*.85,dx,dz,halfL,halfW,c1,c2,c3,a*.40)
      end
    end
  end
end
local function shakeDry(cx,cy,cz,Voxel3D,level,t,seed)
  if level<=.03 then return end
  local rx,rz=cameraRight(Voxel3D,cx,cz)
  for j=1,7 do
    local ang=hash(seed+j,88)*TAU+t*.28;local rad=3+hash(seed+j,89)*7
    local side=cos(ang)*rad;local yy=cy+7+sin(ang)*3+hash(seed+j,90)*3
    quad(cx+rx*side,yy,cz+rz*side,rx,rz,.28,.28,.70,.88,1,level*.42)
  end
end

local function fireflies(st,Voxel3D,fx,fy,fz,t)
  local level=clamp(st.fireflies,0,1);if level<=.015 then return end
  local n=max(2,floor(20*level+.5))
  for i=1,n do
    local radius=18+hash(i,2)*94;local ang=hash(i,3)*TAU+t*(.03+hash(i,4)*.025)
    local x=fx+cos(ang)*radius+sin(t*.31+i)*5;local z=fz+sin(ang)*radius+cos(t*.27+i)*4
    local y=fy+3+hash(i,5)*11+sin(t*(.65+hash(i,6)) + i)*1.2
    local rx,rz=cameraRight(Voxel3D,x,z);local pulse=.35+.65*(.5+.5*sin(t*(1.4+hash(i,7)*1.5)+i*1.7))
    local a=level*pulse*.82;quad(x,y,z,rx,rz,.42,.42,1,.92,.28,a)
  end
end
-- Rounded teardrop profile in a tumbling local frame. The pale middle and
-- feathered rim share one thin petal surface; its orientation is world-owned.
local petalRim={
  {-.98,0},{-.66,-.43},{-.12,-.81},{.47,-1},{.89,-.65},
  {1,0},{.85,.71},{.40,1},{-.19,.79},{-.71,.40},
}
local function petalShape(x,y,z,length,width,yaw,pitch,roll,green,blue,alpha)
  local yawCos,yawSin=cos(yaw),sin(yaw)
  local pitchCos,pitchSin=cos(pitch),sin(pitch)
  local rollCos,rollSin=cos(roll),sin(roll)
  local ax,ay,az=yawCos*pitchCos,pitchSin,yawSin*pitchCos
  local bx=-yawSin*rollCos+yawCos*pitchSin*rollSin
  local by=-pitchCos*rollSin
  local bz=yawCos*rollCos+yawSin*pitchSin*rollSin
  local ridge=.12*width
  local cx,cy,cz=x+ridge*(ay*bz-az*by),y+ridge*(az*bx-ax*bz),z+ridge*(ax*by-ay*bx)
  local last=petalRim[#petalRim]
  local along,across=last[1]*length,last[2]*width
  local lastX,lastY,lastZ=x+ax*along+bx*across,y+ay*along+by*across,z+az*along+bz*across
  for _,cur in ipairs(petalRim) do
    along,across=cur[1]*length,cur[2]*width
    local nextX,nextY,nextZ=x+ax*along+bx*across,y+ay*along+by*across,z+az*along+bz*across
    push(cx,cy,cz,1,green,blue,alpha)
    push(lastX,lastY,lastZ,.97,green,blue,alpha*.40)
    push(nextX,nextY,nextZ,.97,green,blue,alpha*.40)
    lastX,lastY,lastZ=nextX,nextY,nextZ
  end
end
local function petals(st,Voxel3D,fx,fy,fz,t)
  local level=clamp(st.petals,0,1);if level<=.015 then return end
  local n=max(3,floor(24*level+.5));local wind=clamp(st.wind,0,1.5)
  for i=1,n do
    local life=6+hash(i,10)*8;local u=(t/life+hash(i,11))%1;local a=level*min(1,min(u/.08,(1-u)/.12))*.62
    local lane=hash(i,12)*2-1;local x=fx+lane*72+(u-.5)*(42+wind*64);local z=fz+(hash(i,13)*2-1)*80+sin(t*.22+i)*5
    local y=fy+5+hash(i,14)*17-u*6
    local warm=hash(i,15)
    -- Fade only the short near-eye crossing. The petal's actual size, position
    -- and rotation remain fixed in the world when the player turns around.
    local eye=Voxel3D.eye
    if eye then
      local dx,dy,dz=x-eye[1],y-eye[2],z-eye[3]
      local near=clamp((sqrt(dx*dx+dy*dy+dz*dz)-2)/12,0,1)
      a=a*near*near*(3-2*near)
    end
    local yaw=TAU*hash(i,16)+.29*t
    local turn=TAU*hash(i,17)+(.63+.44*warm)*t
    local length=.28+.13*hash(i,18)
    petalShape(x,y,z,length,length*(.48+.17*warm),yaw,.45*sin(turn),turn,
      .72+.18*warm,.80+.15*warm,a)
  end
end
local flight
function W.drawFrontFlight(voxel,map)
  if not (voxel and voxel.vp) then return false end
  flight=flight or req("FrontFlight550")
  if not flight then return false end
  vn=0
  flight.emit(voxel,map,push)
  if vn==0 then return false end
  return drawMesh(voxel)
end
function W.draw(Voxel3D,frame,map,posed,player,state)
  local L=req("LivingWorld");local st=L and L.peek and L.peek() or nil
  if not (st and st.enabled and st.outdoors and Voxel3D and Voxel3D.vp and love and love.graphics) then return false end
  vn=0;local t=tonumber(frame and (frame.weatherTime or frame.time)) or 0
  if t==0 then local S=req("Scene");if S and S.weatherAnimationTime then local ok,v=pcall(S.weatherAnimationTime,0);if ok and tonumber(v) then t=v end end end
  local fx,fy,fz=focus(player,posed);fireflies(st,Voxel3D,fx,fy,fz,t);petals(st,Voxel3D,fx,fy,fz,t);trailMarks(L,map)
  if st.actorFX~=false and L.actorEffects then
    local list=actorList(posed,player,L.maxActorFX and L.maxActorFX() or 12)
    for i=1,#list do
      local a=list[i];local x,y,z=worldPos(a.entity,a.pose)
      if x then
        local rec=actorMotion[a.entity] or {x=x,z=z};actorMotion[a.entity]=rec
        local dx,dz=x-(rec.x or x),z-(rec.z or z);local movement=min(2,sqrt(dx*dx+dz*dz)/4);rec.x,rec.z=x,z
        local surface=(movement>.02 and L.surfaceAt and L.surfaceAt(x,z)) or nil
        local q=L.actorEffects(a.entity,{isPlayer=a.isPlayer==true,movement=movement,puddle=surface and surface.puddle or st.wetPlay or 0,snow=surface and surface.snow or st.snowPlay or 0,mud=surface and surface.mud or 0,ice=surface and surface.ice or 0,wet=surface and surface.wet or 0})
        if q then
          puff(x,y,z,Voxel3D,clamp(q.breath,0,1),t,i*17,false)
          puff(x,y,z,Voxel3D,clamp(q.steam,0,1),t,i*23,true)
          sparks(x,y,z,Voxel3D,clamp(q.sparks,0,1),t,i*29)
          if movement>.03 then groundKick(x,y,z,Voxel3D,clamp(q.puddleSplash,0,1),clamp(q.snowEnjoy,0,1)*movement,t,i*31) end
          if q.shakeDry and q.shakeDry>.03 then shakeDry(x,y,z,Voxel3D,clamp(q.shakeDry,0,1),t,i*37) end
          if movement>.03 and L.recordSurfaceStep then pcall(L.recordSurfaceStep,a.entity,map,x,y,z,q,{surface=surface,roughWater=(st.wind or 0)*.45+(st.storm or 0)*.55}) end
        end
      end
    end
  end
  if vn<3 then return true end
  return drawMesh(Voxel3D)
end
function W.status() return {vertices=vn,actors=(function() local n=0;for _ in pairs(actorMotion) do n=n+1 end;return n end)()} end
function W.invalidate()
  if shader and shader.release then pcall(shader.release,shader) end
  if mesh and mesh.release then pcall(mesh.release,mesh) end;mesh=nil;cap=0;shader=nil;vn=0;actorMotion=setmetatable({}, {__mode="k"});trailScratch={}
end
return W
