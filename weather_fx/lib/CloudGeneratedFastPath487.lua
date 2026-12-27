-- Weather FX S487 PRIVATE/UNAPPROVED: compact GPU integration of the original
-- stable-owner S415 R16F pair. Purpose: recover original-source *native pixels*
-- without executing the monolithic, storm-specialized shader on llvmpipe.
-- This is an opt-in diagnostic/alternative renderer, not legacy art parity.
-- No fabricated cloud density, no new owner, no camera-attached coordinates.
local V = ...
local M = { _shader=nil, _failure=nil, _draws=0, _bound=0 }
M.shaderSource = [[
varying vec3 vProxyWorld;
#ifdef VERTEX
uniform mat4 vp;
uniform vec3 axisR,axisU,volumeCenter;
uniform float proxyRadius;
vec4 position(mat4 transform_projection, vec4 vertex_position) {
  vec3 p=volumeCenter+axisR*(vertex_position.x*proxyRadius)+axisU*(vertex_position.y*proxyRadius);
  vProxyWorld=p;
  return vp*vec4(p,1.0);
}
#endif
#ifdef PIXEL
uniform vec3 cameraPos,volumeCenter,volumeExtent,cloudCool,cloudWarm;
uniform VolumeImage frontNativeCbA,frontNativeCbB;
uniform float frontNativeCbMix,volumeOpacity,s487ViewSteps,s488ProbeMode;
vec4 effect(vec4 vertexColor,Image tex,vec2 uv,vec2 pixelCoord) {
  vec3 direction=normalize(vProxyWorld-cameraPos);
  vec3 bmin=volumeCenter-volumeExtent,bmax=volumeCenter+volumeExtent;
  float tmin=0.0,tmax=100000000.0;
  // Exact world-space slab handling: don't invent a direction for parallel rays.
  for(int ax=0;ax<3;ax++) {
    if(abs(direction[ax])<0.0000001) {
      if(cameraPos[ax]<bmin[ax] || cameraPos[ax]>bmax[ax]) discard;
    }else{
      float lo=(bmin[ax]-cameraPos[ax])/direction[ax];
      float hi=(bmax[ax]-cameraPos[ax])/direction[ax];
      tmin=max(tmin,min(lo,hi));tmax=min(tmax,max(lo,hi));
    }
  }
  if(tmax<=tmin) discard;
  // S488 PRIVATE diagnosis: outline the *actual* owner AABB/proxy coverage;
  // never infer that a projected box proves real cloud material.
  if(s488ProbeMode>1.5) return vec4(1.0,0.0,1.0,0.9)*vertexColor;
  float steps=clamp(s487ViewSteps,12.0,128.0);
  float ds=(tmax-tmin)/steps;
  float tr=1.0;
  vec3 integrated=vec3(0.0);
  // Exactly the original S415 source axes: world XYZ -> 3D texture XZY.
  // Original two R16F temporal ages are blended once per sample; no new noise.
  for(int k=0;k<128;k++) {
    if(float(k)>=steps) break;
    vec3 wp=cameraPos+direction*(tmin+(float(k)+0.5)*ds);
    vec3 q=(wp-volumeCenter)/(2.0*volumeExtent)+vec3(0.5);
    if(any(lessThan(q,vec3(0.0))) || any(greaterThan(q,vec3(1.0)))) continue;
    vec3 tc=vec3(q.x,q.z,q.y);
    float rho=mix(Texel(frontNativeCbA,tc).r,
                  Texel(frontNativeCbB,tc).r,frontNativeCbMix);
    // Beer-Lambert view integration; diagnostic optical calibration only.
    float a=1.0-exp(-max(rho,0.0)*ds*0.12);
    integrated+=tr*a*mix(cloudCool,cloudWarm,clamp(q.y,0.0,1.0));
    tr*=1.0-a;
    if(tr<0.015) break;
  }
  float a=(1.0-tr)*clamp(volumeOpacity,0.0,1.0);
  // S488 PRIVATE density-only mask: the existing R16F source must actually
  // integrate to the same nonempty optical threshold as the ordinary renderer.
  if(s488ProbeMode>0.5) {
    if(a<0.001) discard;
    return vec4(0.0,1.0,0.20,0.9)*vertexColor;
  }
  if(a<0.001) discard;
  return vec4(integrated/max(0.001,1.0-tr),a)*vertexColor;
}
#endif
]]

function M.ensure()
  if M._shader then return M._shader end
  if M._failure then return nil,M._failure end
  local g=love and love.graphics
  if not(g and type(g.newShader)=='function') then return nil,'no shader API' end
  local ok,shader=pcall(g.newShader,M.shaderSource)
  if not(ok and shader) then M._failure=tostring(shader);return nil,M._failure end
  M._shader=shader
  return shader
end

local function send(shader,field,...)
  local ok,v=pcall(shader.send,shader,field,...)
  return ok and v~=false
end
local function number(v)
  return type(v)=='number' and v==v and math.abs(v)<1e9
end
local function vec3(v)
  return type(v)=='table' and number(v[1]) and number(v[2]) and number(v[3])
end
-- Bind all data to the SAME original world owner and frame. False means
-- original cards retain ownership; never silently claim a 3D draw.
function M.bind(shader,p)
  if not shader or type(p)~='table' or type(p.sourceOwner)~='string' or
     not(p.textureA and p.textureB and p.worldOwnerReady==true) or
     not(vec3(p.center) and vec3(p.extent) and vec3(p.camera) and
         vec3(p.axisR) and vec3(p.axisU) and vec3(p.cool) and vec3(p.warm)) or
     type(p.vp)~='table' or #p.vp~=16 or not(number(p.radius) and p.radius>0) then
    return false,'invalid original world-source contract'
  end
  if p.extent[1]<=0 or p.extent[2]<=0 or p.extent[3]<=0 then
    return false,'non-positive actual volume extent'
  end
  local count=tonumber(p.steps) or 12
  if count~=12 and count~=24 and count~=32 and count~=48 and
      count~=64 and count~=96 and count~=128 then count=12 end
  local mix=tonumber(p.mix) or 0
  if not number(mix) or mix<0 or mix>1 then return false,'invalid temporal age' end
  local opacity=tonumber(p.opacity) or 0
  if not number(opacity) or opacity<0 then return false,'invalid opacity' end
  local probeMode=tonumber(p.probeMode) or 0
  if probeMode~=0 and probeMode~=1 and probeMode~=2 then
    return false,'invalid S488 diagnostic mode'
  end
  local checks={
    send(shader,'vp','row',p.vp),
    send(shader,'axisR',p.axisR),send(shader,'axisU',p.axisU),
    send(shader,'volumeCenter',p.center),send(shader,'volumeExtent',p.extent),
    send(shader,'cameraPos',p.camera),send(shader,'proxyRadius',p.radius),
    send(shader,'frontNativeCbA',p.textureA),send(shader,'frontNativeCbB',p.textureB),
    send(shader,'frontNativeCbMix',mix),send(shader,'volumeOpacity',opacity),
    send(shader,'cloudCool',p.cool),send(shader,'cloudWarm',p.warm),
    send(shader,'s487ViewSteps',count),send(shader,'s488ProbeMode',probeMode)
  }
  for _,ok in ipairs(checks) do if not ok then return false,'missing GPU uniform' end end
  M._bound=M._bound+1
  return true
end
return M
