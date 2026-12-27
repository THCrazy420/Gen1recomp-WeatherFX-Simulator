-- Weather FX 8.5.5 performance pass 13: hardware-instanced ripple prototype.
--
-- IMPORTANT: this module is deliberately not production-authoritative yet.
-- ConnectedWater3D keeps the exact legacy geometry path (now binary-streamed)
-- until native framebuffer parity on Gen1Recomp 0.3.20 qualifies this shader.
-- The CPU oracle below expands instance records into the exact old 12-segment
-- annulus vertex order, so the new path can be compared without guessing.
local V=...
local R={}
local floor,max,min,cos,sin,pi=math.floor,math.max,math.min,math.cos,math.sin,math.pi
local TAU=pi*2
local SEG=12
local state={base=nil,stream=nil,data=nil,shader=nil,failed=false,reason=nil,rows={},drawCalls=0,instances=0,binaryUploads=0,tableUploads=0}

local BASE_FORMAT={{'VertexPosition','float',3},{'VertexTexCoord','float',2}}
local INSTANCE_FORMAT={{'RippleCenter','float',3},{'RippleShape','float',2}}
local BASE_ROWS={}
for i=0,SEG-1 do
  local a0=i/SEG*TAU;local a1=(i+1)/SEG*TAU
  local c0,s0=cos(a0),sin(a0);local c1,s1=cos(a1),sin(a1)
  BASE_ROWS[#BASE_ROWS+1]={c0,s0,0,0,0}
  BASE_ROWS[#BASE_ROWS+1]={c0,s0,1,1,0}
  BASE_ROWS[#BASE_ROWS+1]={c1,s1,1,1,1}
  BASE_ROWS[#BASE_ROWS+1]={c0,s0,0,0,0}
  BASE_ROWS[#BASE_ROWS+1]={c1,s1,1,1,1}
  BASE_ROWS[#BASE_ROWS+1]={c1,s1,0,0,1}
end

local SHADER=[[
#ifdef VERTEX
uniform mat4 vp;
uniform vec3 curve;
attribute vec3 RippleCenter;
attribute vec2 RippleShape;
vec4 position(mat4 transform_projection,vec4 vertex_position){
  vec2 dir=vertex_position.xy;
  float outer=vertex_position.z;
  float radius=RippleShape.x+outer*RippleShape.y;
  vec3 world=vec3(RippleCenter.x+dir.x*radius,RippleCenter.y,RippleCenter.z+dir.y*radius);
  if(curve.z>0.0){vec2 d=world.xz-curve.xy;world.y-=dot(d,d)*curve.z;}
  return vp*vec4(world,1.0);
}
#endif
#ifdef PIXEL
vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc){return Texel(tex,tc)*color;}
#endif
]]

local function safe(fn,...)
  if V and V.safeCall then return V.safeCall(fn,...) end
  return pcall(fn,...)
end
local function release(o) if o and type(o.release)=='function' then safe(o.release,o) end end

local function ensure(need)
  if state.failed then return false end
  local g=love and love.graphics
  if not(g and type(g.newMesh)=='function' and type(g.newShader)=='function' and type(g.drawInstanced)=='function') then state.reason='instancing api unavailable';return false end
  if type(g.getSupported)=='function' then local ok,s=safe(g.getSupported);if ok and type(s)=='table' and s.instancing==false then state.reason='instancing unsupported';return false end end
  if not state.base then
    local ok,m=safe(g.newMesh,BASE_FORMAT,BASE_ROWS,'triangles','static')
    if not(ok and m) then state.failed=true;state.reason='ripple base mesh failed';return false end
    state.base=m
  end
  if not state.stream then
    local okB,B=safe(V.require,'BinaryStreamMesh')
    if not(okB and B and B.new) then state.reason='BinaryStreamMesh unavailable';return false end
    local stream,err=B.new(INSTANCE_FORMAT,{mode='points',usage='stream',capacity=max(48,need or 1),chunk=64})
    if not stream then state.failed=true;state.reason='ripple instance stream failed: '..tostring(err);return false end
    state.stream=stream
  end
  local m,changed,err=state.stream:ensureCapacity(max(1,need or 1))
  if not m then state.failed=true;state.reason='ripple instance capacity failed: '..tostring(err);return false end
  if changed or state.data~=m then
    local a=safe(state.base.attachAttribute,state.base,'RippleCenter',m,'perinstance')
    local b=safe(state.base.attachAttribute,state.base,'RippleShape',m,'perinstance')
    if not(a and b) then state.failed=true;state.reason='ripple instance attribute attach failed';return false end
    state.data=m
  end
  if not state.shader then local ok,sh=safe(g.newShader,SHADER);if not(ok and sh) then state.failed=true;state.reason='ripple shader failed';return false end;state.shader=sh end
  return true
end

-- Prepare one compact record per legacy ripple. Surface Y is supplied by the
-- owner so this module never re-queries map/water state independently.
function R.prepare(rings,surfaceY)
  local rows=state.rows;local n=0
  for i=1,#(rings or{}) do
    local r=rings[i];local b=r and r.body
    if b and not b.loadBearing then
      local t=min(1,(tonumber(r.age) or 0)/max(.001,tonumber(r.life) or 1))
      local rad=.42+t*(2.75+1.45*(tonumber(r.strength) or 0));local wid=.18+.14*(1-t)
      local y=surfaceY and surfaceY(r.x,r.z,b) or 0
      n=n+1;local row=rows[n];if not row then row={};rows[n]=row end
      row[1],row[2],row[3],row[4],row[5]=r.x or 0,y,r.z or 0,rad,wid
    end
  end
  for i=#rows,n+1,-1 do rows[i]=nil end
  return rows,n
end

-- Exact CPU oracle: expands compact instance rows into the old triangle order.
function R.expand(rows,n,out)
  out=out or {};local q=0
  for ri=1,(n or #rows) do
    local r=rows[ri];local cx,cy,cz,rad,wid=r[1],r[2],r[3],r[4],r[5]
    for i=1,#BASE_ROWS do
      local b=BASE_ROWS[i];local radius=rad+b[3]*wid
      q=q+1;local v=out[q];if not v then v={};out[q]=v end
      v[1],v[2],v[3]=cx+b[1]*radius,cy,cz+b[2]*radius
      v[4],v[5],v[6]=b[4],b[5],1
    end
  end
  for i=#out,q+1,-1 do out[i]=nil end
  return out,q
end

function R.draw(Voxel3D,texture,rows,n)
  if not texture or not rows or (n or 0)<=0 or not ensure(n) then return false,0 end
  local mesh,mode=state.stream:upload(rows,n);if not mesh then return false,0 end
  state.data=mesh;if mode=='binary' then state.binaryUploads=state.binaryUploads+1 else state.tableUploads=state.tableUploads+1 end
  local g=love.graphics;local scoped=false
  if type(g.push)=='function' and type(g.pop)=='function' then scoped=safe(g.push,'all') and true or false end
  safe(g.setColor,1,1,1,1);safe(g.setBlendMode,'alpha','alphamultiply');safe(g.setDepthMode,'lequal',false)
  local began=false;if Voxel3D and Voxel3D.beginEffect then local ok,v=safe(Voxel3D.beginEffect,state.shader);began=ok and v and true or false end
  if not began then safe(g.setShader,state.shader) end
  local curve=state.curve or {0,0,0};state.curve=curve;curve[1],curve[2],curve[3]=Voxel3D and Voxel3D.curveX or 0,Voxel3D and Voxel3D.curveZ or 0,Voxel3D and Voxel3D.curveK or 0
  local okvp=safe(state.shader.send,state.shader,'vp','row',Voxel3D and Voxel3D.vp)
  local okc=safe(state.shader.send,state.shader,'curve',curve)
  if type(state.base.setTexture)=='function' then safe(state.base.setTexture,state.base,texture) end
  local drew=false;if okvp and okc then drew=safe(g.drawInstanced,state.base,n) and true or false end
  if Voxel3D and Voxel3D.endEffect and began then safe(Voxel3D.endEffect) else safe(g.setShader) end
  if scoped then safe(g.pop) else safe(g.setColor,1,1,1,1);safe(g.setDepthMode,'lequal',true) end
  if drew then state.drawCalls=state.drawCalls+1;state.instances=state.instances+n;return true,n end
  return false,0
end

function R.stats() return {failed=state.failed,reason=state.reason,drawCalls=state.drawCalls,instances=state.instances,binaryUploads=state.binaryUploads,tableUploads=state.tableUploads,segments=SEG} end
function R.invalidate() release(state.base);if state.stream and state.stream.release then state.stream:release() end;release(state.shader);state.base,state.stream,state.data,state.shader=nil,nil,nil,nil;state.failed=false;state.reason=nil end
R.BASE_ROWS=BASE_ROWS
return R
