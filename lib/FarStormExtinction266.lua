-- Weather FX S266 — private, opt-in sky-ray precipitation extinction.
-- Rasterized clip-space geometry is ONLY a depth-tested receiver for physical
-- world-ray sampling; all storm density is evaluated from persistent StormCell
-- coordinates. It never moves the weather or affects simulation/wetness.
local V=...
local M={}
local state={mesh=nil,shader=nil,failed=false,reason=nil,draws=0,skips=0,eye=nil,corner=nil}
local abs,max,min,sqrt=math.abs,math.max,math.min,math.sqrt
local SHADER=[[
varying vec2 vUv;
#ifdef VERTEX
vec4 position(mat4 transform_projection,vec4 vertex_position){
  vUv=vertex_position.xy*.5+.5;
  return vec4(vertex_position.xy,0.9995,1.0);
}
#endif
#ifdef PIXEL
uniform vec3 eyePos;
uniform vec3 rayBL;
uniform vec3 rayBR;
uniform vec3 rayTL;
uniform vec3 rayTR;
uniform vec2 stormCenter;
uniform vec2 stormForward;
uniform vec2 stormCross;
uniform vec2 stormRadii;
uniform vec2 stormHeight;
uniform vec3 stormTint;
uniform float stormPhase;
uniform float stormAlpha;
uniform float farPlane;
uniform float stormKind;
uniform float updraftAlong;
float ss(float a,float b,float x){float t=clamp((x-a)/max(.0001,b-a),0.0,1.0);return t*t*(3.0-2.0*t);}
float blob(vec2 n,vec2 c,vec2 rad){vec2 q=(n-c)/rad;return 1.0-ss(.08,1.0,length(q));}
float density(vec3 world){
 vec2 p=world.xz-stormCenter;
 vec2 n=vec2(dot(p,stormForward)/stormRadii.x,dot(p,stormCross)/stormRadii.y);
 float warp=1.0+.075*sin(n.x*3.1+stormPhase)+.055*sin(n.y*4.3-stormPhase*.7)
               +.035*sin((n.x+n.y)*6.2+stormPhase*.3);
 float d=length(n)/clamp(warp,.84,1.16);
 float edge=1.0-ss(.36,1.0,d);
 float up=blob(n,vec2(updraftAlong,-.10),vec2(.34,.30));
 float clear=blob(n,vec2(.34,-.38),vec2(.28,.25));
 float rain=blob(n,vec2(.10,.08),vec2(.62,.58))*(1.0-.42*up)*(1.0-.62*clear);
 float form=clamp(.58+.58*rain-.30*clear,.34,1.12);
 // Preserve real rain-voids and storm fringes; never paint a uniform wall.
 return pow(max(0.0,edge),1.55)*form;
}
vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc){
  vec3 ray=normalize(mix(mix(rayBL,rayBR,vUv.x),mix(rayTL,rayTR,vUv.x),vUv.y));
  vec2 p=eyePos.xz-stormCenter;
  vec2 ro=vec2(dot(p,stormForward),dot(p,stormCross))/stormRadii;
  vec2 rd=vec2(dot(ray.xz,stormForward),dot(ray.xz,stormCross))/stormRadii;
  float A=dot(rd,rd);
  if(A<.000000001) return vec4(0.0);
  float B=2.0*dot(ro,rd),C=dot(ro,ro)-1.0;
  float disc=B*B-4.0*A*C;
  if(disc<=0.0) return vec4(0.0);
  float rt=sqrt(disc);
  float t0=max(0.0,(-B-rt)/(2.0*A));
  float t1=min(6400.0,(-B+rt)/(2.0*A));
  float dy=ray.y;
  if(abs(dy)<.000001){
    if(eyePos.y<stormHeight.x || eyePos.y>stormHeight.y) return vec4(0.0);
  }else{
    float y0=(stormHeight.x-eyePos.y)/dy;
    float y1=(stormHeight.y-eyePos.y)/dy;
    t0=max(t0,min(y0,y1));t1=min(t1,max(y0,y1));
  }
  if(t1<=t0) return vec4(0.0);
  float dt=(t1-t0)/12.0;
  float sigma=stormKind<.5 ? .00116 : .00094;
  float tau=0.0;
  for(int i=0;i<12;i++){
    float t=t0+(float(i)+.5)*dt;
    float distant=ss(farPlane*.69,farPlane*.93,t);
    if(distant>.0001){
      vec3 wp=eyePos+ray*t;
      float src=density(wp);
      float depthVisibility=exp(-max(0.0,t-1400.0)*.00013);
      tau+=sigma*dt*src*distant*depthVisibility;
    }
  }
  float a=clamp((1.0-exp(-tau))*stormAlpha,0.0,.34);
  // Rain shafts have colder scattering than snow, yet use the same lighting.
  return vec4(stormTint,a)*color;
}
#endif
]]
-- Invert row-major clip-from-world VP for four world-space corner rays.
local function inverse(m)
  if type(m)~='table' then return nil end
  local a={}
  for i=1,4 do
    local row={}
    for j=1,4 do row[j]=tonumber(m[(i-1)*4+j]) or 0 end
    for j=1,4 do row[4+j]=(i==j) and 1 or 0 end
    a[i]=row
  end
  for i=1,4 do
    local k=i;for j=i+1,4 do if abs(a[j][i])>abs(a[k][i]) then k=j end end
    if abs(a[k][i])<1e-11 then return nil end
    a[k],a[i]=a[i],a[k]
    local inv=1/a[i][i]
    for j=i,8 do a[i][j]=a[i][j]*inv end
    for n=1,4 do if n~=i then
      local x=a[n][i];for j=i,8 do a[n][j]=a[n][j]-x*a[i][j] end
    end end
  end
  return a
end
function M.rays(vp,eye)
  local a=inverse(vp);if not a then return nil end
  local ans={}
  for _,corner in ipairs({{-1,-1},{1,-1},{-1,1},{1,1}}) do
    local x,y,z=corner[1],corner[2],1
    local u=a[1][5]*x+a[1][6]*y+a[1][7]*z+a[1][8]
    local v=a[2][5]*x+a[2][6]*y+a[2][7]*z+a[2][8]
    local w=a[3][5]*x+a[3][6]*y+a[3][7]*z+a[3][8]
    local h=a[4][5]*x+a[4][6]*y+a[4][7]*z+a[4][8]
    if abs(h)<1e-9 then return nil end
    local dx,dy,dz=u/h-eye[1],v/h-eye[2],w/h-eye[3]
    local length=sqrt(dx*dx+dy*dy+dz*dz)
    if length<1e-9 then return nil end
    ans[#ans+1]={dx/length,dy/length,dz/length}
  end
  return ans
end
function M.referenceOpticalDepth(C,S,cell,eye,ray,farPlane)
  if not C or not C.referenceOpticalDepth then return 0 end
  return C.referenceOpticalDepth(S,cell,eye,ray,(tonumber(farPlane) or 900)*.84,6400,36)
end
local function ensure()
  if state.failed then return false end
  if state.mesh and state.shader then return true end
  local g=love and love.graphics
  if not(g and g.newShader and g.newMesh) then state.reason='graphics API unavailable';return false end
  local ok,sh=pcall(g.newShader,SHADER)
  if not ok or not sh then state.failed=true;state.reason='native shader: '..tostring(sh);return false end
  local ok2,mesh=pcall(g.newMesh,{{'VertexPosition','float',3}},{{-1,-1,0},{1,-1,0},{1,1,0},{-1,1,0}},'triangles','static')
  if not ok2 or not mesh then state.failed=true;state.reason='depth receiver mesh: '..tostring(mesh);return false end
  if not pcall(mesh.setVertexMap,mesh,{1,2,3,1,3,4}) then state.failed=true;state.reason='mesh vertex map';return false end
  state.mesh,state.shader=mesh,sh
  return true
end
local function send(sh,name,v) return pcall(sh.send,sh,name,v) end
function M.draw(Voxel3D,owner,region,farPlane,tint,alpha)
  if not(ensure() and Voxel3D and Voxel3D.vp and Voxel3D.eye and region and owner) then state.skips=state.skips+1;return false end
  local eye=Voxel3D.eye
  local eyePos={tonumber(eye[1]) or 0,tonumber(eye[2]) or 0,tonumber(eye[3]) or 0}
  local rays=M.rays(Voxel3D.vp,eyePos)
  if not rays then state.skips=state.skips+1;return false end
  local g=love.graphics;local sh=state.shader
  local prevSh= g.getShader and g.getShader() or nil
  local oldBlend,oldAlpha=g.getBlendMode and g.getBlendMode() or 'alpha','alphamultiply'
  local blendAlpha
  if g.getBlendMode then oldBlend,blendAlpha=g.getBlendMode();oldAlpha=blendAlpha end
  local depthMode,depthWrite=g.getDepthMode and g.getDepthMode() or 'lequal',true
  local r,gc,b,ac=1,1,1,1
  if g.getColor then r,gc,b,ac=g.getColor() end
  local ok,res=pcall(function()
    g.setShader(sh);g.setBlendMode('alpha','alphamultiply');g.setColor(1,1,1,1)
    g.setDepthMode('lequal',false)
    local good=true
    good=send(sh,'eyePos',eyePos) and good
    good=send(sh,'rayBL',rays[1]) and good
    good=send(sh,'rayBR',rays[2]) and good
    good=send(sh,'rayTL',rays[3]) and good
    good=send(sh,'rayTR',rays[4]) and good
    good=send(sh,'stormCenter',region.center) and good
    good=send(sh,'stormForward',region.forward) and good
    good=send(sh,'stormCross',region.cross) and good
    good=send(sh,'stormRadii',region.radii) and good
    good=send(sh,'stormHeight',region.height) and good
    good=send(sh,'stormTint',tint) and good
    good=send(sh,'stormPhase',region.phase) and good
    good=send(sh,'stormAlpha',max(0,min(1,alpha or 0))) and good
    good=send(sh,'stormKind',(owner.kind=='rain') and 0 or 1) and good
    good=send(sh,'updraftAlong',region.coldFront and .42 or -.08) and good
    good=send(sh,'farPlane',max(120,farPlane or 900)) and good
    if not good then return false end
    g.draw(state.mesh)
    return true
  end)
  -- Restore every presentation attribute even when GLSL upload/draw fails.
  pcall(g.setShader,prevSh);pcall(g.setBlendMode,oldBlend,oldAlpha)
  pcall(g.setDepthMode,depthMode,depthWrite);pcall(g.setColor,r,gc,b,ac)
  if not ok or res~=true then state.reason=tostring(ok and 'uniform upload refused' or res);return false end
  state.draws=state.draws+1;return true
end
function M.status() return {failed=state.failed,reason=state.reason,draws=state.draws,skips=state.skips} end
function M.shaderSource() return SHADER end
return M
