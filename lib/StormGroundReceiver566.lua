-- S566 PRIVATE: actual native opaque terrain receives the organized owner's
-- exact density along physical celestial rays. All owners multiply optical
-- transmission before the single direct/diffuse receiver resolve. No screen
-- tint, weather-ID darkness, owner motion changes, or camera-derived light.
local V=...
local M={last={}}
local g=love.graphics
local programs=setmetatable({},{__mode='k'})
local mask,resolve
local function luma(a) return .2126*a[1]+.7152*a[2]+.0722*a[3] end
function M.weights(lights)
  local s=luma(lights.sunRGB)*math.max(0,lights.sunDir[2])
  local m=luma(lights.moonRGB)*math.max(0,lights.moonDir[2])
  local diffuse=math.max(0,luma(lights.sky))
  local total=math.max(.00001,s+m+diffuse)
  return {s/total,m/total}
end
local vertex=[[
varying vec3 receiverWorld566;
#ifdef VERTEX
uniform mat4 vp,model566;
uniform vec3 curve566;
vec4 position(mat4 transform_projection,vec4 pos) {
    vec4 w=model566*pos;
    receiverWorld566=w.xyz;
    if(curve566.z>0.) { vec2 cd=w.xz-curve566.xy; w.y-=dot(cd,cd)*curve566.z; }
    return vp*w;
}
#endif
]]
local effect=[[
uniform vec2 receiverWeights566;
float groundTransmission566(vec3 w, vec3 direction) {
    vec3 o=boxDir(w-origin), d=boxDir(normalize(direction));
    vec2 hit=boxRange(o,d);
    if(hit.y<=hit.x) return 1.;
    // Use the exact organized water/extinction functions, including parent
    // shape, terrain-independent age/shear, material variation and core towers.
    // Bound the quadrature by the density material's actual voxel scale. At
    // shallow light angles more samples are needed than for a near-vertical
    // ray. The 96-step ceiling is a private performance/accuracy compromise.
    int count=int(clamp(ceil(length(d*vec3(72./halfSize.x,72./halfSize.y,40./(halfSize.z*PARENT566)))*(hit.y-hit.x)),24.,96.));
    float dt=(hit.y-hit.x)/float(count);
    float tau=0.;
    for(int i=0;i<96;i++) {
        if(i>=count) break;
        tau+=rho(o+d*(hit.x+(float(i)+.5)*dt))*dt*extinction();
        if(tau>12.) break;
    }
    return exp(-tau);
}
vec4 effect(vec4 color,Image tex,vec2 uv,vec2 sc) {
    // Match the native terrain atlas cutout and native depth exactly. Do not
    // cover sprites in front, sky, water, or mesh alpha holes.
    if(Texel(tex,uv).a<.5) discard;
    float s=receiverWeights566.x>0.0001 ? groundTransmission566(receiverWorld566,sunDir) : 1.;
    float m=receiverWeights566.y>0.0001 ? groundTransmission566(receiverWorld566,moonDir) : 1.;
    return vec4(s,m,1.,1.);
}
#endif
]]
function M.source(source)
  local a=assert(source:find('#ifdef VERTEX',1,true))
  local b=assert(source:find('#ifdef PIXEL',a,true))
  local c=assert(source:find('vec4 effect(vec4 color,Image unused,vec2 uv,vec2 sc) {',b,true))
  local parent=source:find('uniform float parentFraction549;',1,true) and 'parentFraction549' or '1.'
  return '#pragma language glsl3\n'..vertex..source:sub(b,c-1)..effect:gsub('PARENT566',parent)
end
function M.program(native,source)
  local r=programs[native]
  if not r then
    local ok,p=pcall(function() return g.newShader(M.source(source)) end)
    r=ok and {shader=p} or {error=tostring(p)};programs[native]=r
  end
  if not r.shader then error(r.error,0) end
  return r.shader
end
local resolveSource=[[
uniform vec2 receiverWeights566;
vec4 effect(vec4 color,Image tex,vec2 uv,vec2 sc) {
    vec2 t=Texel(tex,uv).rg;
    float f=clamp(1.-dot(receiverWeights566,1.-t),0.,1.);
#ifndef LOVE_GAMMA_CORRECT
    f=linearToGammaPrecise(vec3(f)).r;
#endif
    return vec4(vec3(f),1.);
}
]]
local function translation(x,z)
  return {1,0,0,x, 0,1,0,0, 0,0,1,z, 0,0,0,1}
end
-- Some companion versions return a batch of terrain parts rather than
-- a textured Mesh. Never claim just the compatible tiles or allocate a
-- receiver shader for a batch we cannot replay at matching depth.
function M.supported698(rows)
  local any=false
  for _,row in ipairs(rows) do
    local mesh=row.mesh
    if mesh then
      local t=type(mesh)
      if (t~='table' and t~='userdata') or type(mesh.getTexture)~='function' then return false end
      any=true
    end
  end
  return any
end
function M.draw(voxel,lights,packets,terrain)
  local stats={owners=#packets,draws=0,applied=false,reason='inactive',claimed={}};M.last=stats
  if #packets==0 then return stats end
  if M.qaOmit then stats.reason='qa-omitted';return stats end
  if not terrain or not terrain.rows or #terrain.rows==0 then stats.reason='native-terrain-unavailable';return stats end
  if not M.supported698(terrain.rows) then stats.reason='unsupported-terrain-batch';return stats end
  local weights=M.weights(lights);stats.sunWeight,stats.moonWeight=weights[1],weights[2]
  if weights[1]+weights[2]<.0001 then stats.reason='no-direct-irradiance';return stats end
  local bound=g.getCanvas()
  local canvas=type(bound)=='table' and (bound[1] or bound.color)
  local depth=type(bound)=='table' and (bound.depthstencil or bound.depth)
  if type(canvas)=='table' then canvas=canvas[1] end
  if type(depth)=='table' then depth=depth[1] end
  -- Without a persistent native depth attachment, never draw unoccluded or
  -- substitute a fake screen overlay. The existing ambient shadow pass remains.
  if not(canvas and depth and type(depth)=='userdata' and depth.getFormat and depth:getFormat():sub(1,5)=='depth') then stats.reason='native-depth-unavailable';return stats end
  local w,h=canvas:getDimensions()
  local ok,err
  g.push('all')
  ok,err=pcall(function()
    if not mask or mask:getWidth()~=w or mask:getHeight()~=h then
      if mask then mask:release();mask=nil end
      mask=g.newCanvas(w,h,{format='rgba16f',readable=true,dpiscale=1,msaa=depth:getMSAA()});mask:setFilter('nearest','nearest')
    end
    if not resolve then resolve=g.newShader(resolveSource) end
    g.setCanvas({mask,depthstencil=depth});g.origin();g.setScissor();g.setStencilTest();g.setColorMask(true,true,true,true)
    -- Never clear the host depth/stencil while sharing its attachment.
    g.clear(1,1,1,1,false,false)
    g.setDepthMode('equal',false);g.setMeshCullMode('none');g.setBlendMode('multiply','premultiplied');g.setColor(1,1,1,1)
    for _,p in ipairs(packets) do
      local sh=M.program(p.native,p.source)
      p.bind(sh)
      sh:send('receiverWeights566',weights)
      if weights[1]>.0001 then sh:send('sunDir',lights.sunDir) end
      if weights[2]>.0001 then sh:send('moonDir',lights.moonDir) end
      sh:send('vp','row',voxel.vp);sh:send('curve566',{voxel.curveX or 0,voxel.curveZ or 0,voxel.curveK or 0})
      g.setShader(sh)
      for _,row in ipairs(terrain.rows) do
        if row.mesh and row.mesh:getTexture() then
          sh:send('model566','row',translation(row.x,row.z));g.draw(row.mesh);stats.draws=stats.draws+1
        end
      end
    end
    if stats.draws==0 then error('no textured native terrain submitted') end
    if M.qaReadback then
      g.setCanvas(bound)
      local im=mask:newImageData();local n,lo,hi,mean,moonLo=0,1,0,0,1
      for y=0,h-1 do for x=0,w-1 do local r,b=im:getPixel(x,y);lo=math.min(lo,r);hi=math.max(hi,r);mean=mean+r;moonLo=math.min(moonLo,b);if r<.999 or b<.999 then n=n+1 end end end
      im:release();stats.attenuatedPixels=n;stats.sunMin=lo;stats.sunMax=hi;stats.sunMean=mean/(w*h);stats.moonMin=moonLo
    end
    g.setCanvas(bound);g.setDepthMode();g.setShader(resolve);resolve:send('receiverWeights566',weights)
    g.draw(mask);stats.applied=true;stats.reason='same-density-native-terrain'
    for _,packet in ipairs(packets) do stats.claimed[packet.ownerKey]=true end
  end)
  g.pop();g.setCanvas(bound)
  if not ok then stats.reason='failed';stats.error=tostring(err);print('[WX-S566-RECEIVER]',stats.error) end
  return stats
end
return M
