-- Weather FX S271 / 8.5.7-dev.165 (PRIVATE, OFF) source-owned far precipitation.
-- Correct Beer-Lambert integration: authoritative physical flux scales density,
-- not a final post-extinction opacity ceiling. One StormCell x/z footprint,
-- true world-space clipping and depth, same source cloud dock, no camera cloud.
-- Keep S267 and S269 far shaders byte-for-byte for exact rollback comparisons.
-- Rasterized clip-space geometry is ONLY a depth-tested receiver for physical
-- world-ray sampling; all storm density is evaluated from persistent StormCell
-- coordinates. It never moves the weather or affects simulation/wetness.
local V=...
local M={_S269ProbeMode=0}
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
uniform float s269ProbeMode; // diagnostic ONLY; false by default
uniform float stormKind;
uniform float stormTime;
uniform float updraftAlong;
float ss(float a,float b,float x){float t=clamp((x-a)/max(.0001,b-a),0.0,1.0);return t*t*(3.0-2.0*t);}
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453123);}
float blob(vec2 n,vec2 c,vec2 rad){vec2 q=(n-c)/rad;return 1.0-ss(.08,1.0,length(q));}
float stormFootprint(vec2 n){
  float warped=1.0+.070*sin(n.x*3.1+stormPhase)+.061*sin(n.y*4.3-stormPhase*.7)
    +.040*sin((n.x+n.y)*5.9+stormPhase*.3);
  float edge=1.0-ss(.32,1.01,length(n)/clamp(warped,.81,1.19));
  float up=blob(n,vec2(updraftAlong,-.10),vec2(.32,.30));
  float clear=blob(n,vec2(.34,-.38),vec2(.28,.24));
  float shower=blob(n,vec2(.10,.08),vec2(.62,.58));
  return pow(max(0.0,edge),1.22)*clamp(.43+.88*shower-.43*up-.36*clear,.04,1.16);
}
float rainShafts(vec3 wp,vec2 n){
  // Source-seeded mesoscale cells, with different widths, darkness and spacing.
  // A continuous world-XZ front has streaking rain but NO uniform barcode.
  float drift=n.x*.075*sin(stormPhase*.29)+.32*sin(n.x*4.1+stormPhase*.37);
  float coord=n.y*7.4 + drift + .19*sin(n.y*5.2+n.x*2.4);
  float laneId=floor(coord);
  float u=fract(coord);
  float seed=hash21(vec2(laneId+stormPhase*.001,4.19));
  float seed2=hash21(vec2(laneId+stormPhase*.001,17.4));
  float center=.31+.38*seed;
  float width=.19+.19*seed2;
  float body=1.0-ss(width*.51,width*1.15,abs(u-center));
  // Vary contiguous heavy cores with longitudinal shower dynamics, not camera.
  float wave=.5+.5*sin(n.x*4.3+n.y*2.3+stormPhase*.08);
  float cells=ss(.11,.77,wave);
  float wet=body*(.42+.58*cells)*(.45+.55*seed);
  // Sparse rain filaments; tilt/shear with height and time. Fine detail is
  // intentionally weak at long range to avoid aliasing and jitter.
  float tilt=n.y*39.0+n.x*17.0+.009*wp.y+.05*sin(wp.y*.040-stormTime*.50);
  float fine=ss(.68,.92,.5+.5*sin(tilt*3.2));
  float trail=.72+.28*sin(wp.y*.075-stormTime*1.31+n.x*6.8);
  float broad=ss(.17,.86,.5+.5*sin(n.y*2.4+n.x*1.8+stormPhase*.11));
  return (.07+.94*wet+.18*broad+.20*fine*body)*clamp(trail,.54,1.0);
}
float snowCurtains(vec3 wp,vec2 n){
  // Irregular coherent snowfall bands (not vertical rain recoloured white).
  // World XZ cell coordinates remain fixed when the camera turns. Flakes drift
  // from actual wind/time in the same front frame as storm ownership.
  float sweep=n.y*4.3+n.x*2.1+sin(n.x*4.4+stormPhase*.12)*.53;
  float broad=ss(.19,.82,.5+.5*sin(sweep+.6*sin(n.y*3.1+stormPhase*.19)));
  float front=ss(.21,.76,.5+.5*sin(n.y*7.4+n.x*2.7+stormPhase*.21));
  vec2 adv=wp.xz*.047+vec2(stormTime*.028,-stormTime*.045);
  vec2 cell=floor(adv);vec2 sub=fract(adv)-.5;
  float seed=hash21(cell+stormPhase*.013);
  vec2 flake=vec2(hash21(cell+vec2(13.0,1.0)),hash21(cell+vec2(7.0,19.0)))-.5;
  float grain=1.0-ss(.13,.42,length(sub-flake*.55));
  float sparkle=grain*step(.29,seed);
  float fall=.74+.26*sin(wp.y*.065-stormTime*.62+n.y*8.3);
  float blizzard=stormKind>1.5 ? .62+.38*ss(.14,.77,.5+.5*sin(sweep*.71+wp.y*.075+stormTime*.21)) : 1.0;
  return (.21+.55*broad+.43*front+.34*sparkle)*fall*blizzard;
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
  float t1=min(9500.0,(-B+rt)/(2.0*A));
  float dy=ray.y;
  if(abs(dy)<.000001){
    if(eyePos.y<stormHeight.x || eyePos.y>stormHeight.y) return vec4(0.0);
  }else{
    float y0=(stormHeight.x-eyePos.y)/dy;
    float y1=(stormHeight.y-eyePos.y)/dy;
    t0=max(t0,min(y0,y1));t1=min(t1,max(y0,y1));
  }
  if(t1<=t0) return vec4(0.0);
  if(s269ProbeMode>0.5) return vec4(.90,.04,.16,.92); // exact world-slab mask
  // S270: 16 samples give distant dense-band cores a repeatable world-volume
  // integral. Extinction and a distinct snow single-scattering term are separate.
  float dt=(t1-t0)/16.0;
  float sigma=stormKind<.5 ? .0065 : (stormKind>1.5 ? .0072 : .0067);
  float tau=0.0;
  float snowScattering=0.0;
  for(int i=0;i<16;i++){
    float t=t0+(float(i)+.5)*dt;
    // At close range the original real falling particles and WorldPrecip own
    // visibility. A smooth far-optics handoff avoids sudden full-screen fog.
    float distant=ss(farPlane*.64,farPlane*1.08,t);
    if(distant>.0001){
      vec3 wp=eyePos+ray*t;
      vec2 dl=wp.xz-stormCenter;
      vec2 n=vec2(dot(dl,stormForward)/stormRadii.x,
                  dot(dl,stormCross)/stormRadii.y);
      float core=stormFootprint(n);
      float shaft=(stormKind<.5) ? rainShafts(wp,n) : snowCurtains(wp,n);
      // Beyond the geometric cloud far plane rain/snow must remain separable
      // from the clear sky; limit distant air extinction without wiping out
      // the actual shafts. No remote uniform fog layer is introduced.
      float atmos=exp(-max(0.0,t-3400.0)*.000065);
      // The flux/maturity/source alpha is a medium density multiplier INSIDE
      // the exponential, never a second cap on output optical depth. A heavy
      // remote front can therefore occlude the background without painting an
      // unbounded haze outside its source-owned footprint.
      float density=clamp(stormAlpha,0.0,1.0)*core*shaft*distant*atmos;
      tau+=sigma*dt*density;
      if(stormKind>.5) {
        // Snow scatters daylight. This shares the same actual sampled falling
        // material and height; NO full-frame whites, no invented distant cloud.
        float crystalLight=.64+.36*ss(.16,.83,.5+.5*sin(wp.y*.097+wp.x*.037-stormTime*.72));
        snowScattering+=dt*density*crystalLight;
      }
    }
  }
  float opacity=1.0-exp(-max(0.0,tau));
  float rain=1.0-step(.5,stormKind);
  float a=clamp(opacity,0.0,stormKind<.5 ? .79 : .72);
  // Gray-blue absorbing rain shaft; bright diffuse icy snow and blizzard
  // filaments. Both remain resolved against ordinary daylight and darkness.
  vec3 rainy=stormTint*vec3(.67,.72,.77);
  vec3 snowy=stormTint*vec3(1.19,1.20,1.20);
  float scatter=clamp(snowScattering*.00055,0.0,.22);
  vec3 opticalTint=mix(mix(snowy,vec3(.95,.965,.985),scatter),rainy,rain);
  return vec4(clamp(opticalTint,vec3(0.0),vec3(1.0)),a)*color;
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
function M.draw(Voxel3D,owner,region,farPlane,tint,alpha,worldTime)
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
    good=send(sh,'stormTime',tonumber(worldTime) or 0) and good
    good=send(sh,'stormAlpha',max(0,min(1,alpha or 0))) and good
    good=send(sh,'stormKind',(owner.kind=='rain') and 0 or ((owner.kind=='blizzard') and 2 or 1)) and good
    good=send(sh,'updraftAlong',region.coldFront and .42 or -.08) and good
    good=send(sh,'farPlane',max(120,farPlane or 900)) and good
    good=send(sh,'s269ProbeMode',M._S269ProbeMode==1 and 1 or 0) and good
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
