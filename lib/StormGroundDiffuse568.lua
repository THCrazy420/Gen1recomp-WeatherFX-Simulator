-- S568 PRIVATE: directional diffuse sky attenuation on the actual opaque
-- terrain. Integrate the identical storm density used by the body and the
-- direct receiver. Keep optical depths separate until all owners contribute.
-- No weather-ID tint or global light modulation. S566 remains the fallback.
local V=...
local Direct=V.require('StormGroundReceiver566')
local Light=V.require('WeatherLightingState')
local M={last={},privateEnabled=false}
local Field=V.require('StormDiffuseField568')
local g=love.graphics
local programs=setmetatable({},{__mode='k'})
local masks,resolve
local max,min,sqrt=math.max,math.min,math.sqrt
local function luma(c) return .2126*c[1]+.7152*c[2]+.0722*c[3] end
-- Four equal weights in projected solid angle: integrate mu^2 uniformly
-- with two Gauss nodes, and opposite, staggered azimuths at each elevation.
-- World-space directions are invariant to observer position and rotation.
local lo,hi=sqrt(.5-1/sqrt(12)),sqrt(.5+1/sqrt(12))
local dirs={{sqrt(1-lo*lo),lo,0},{-sqrt(1-lo*lo),lo,0},
            {0,hi,sqrt(1-hi*hi)},{0,hi,-sqrt(1-hi*hi)}}
M.directions=dirs
function M.weights(lights,st)
  local direct=Direct.weights(lights)
  local energy=luma(lights.sky)
  local diffuse=max(0,1-direct[1]-direct[2])
  local result={};local total=0
  for i,d in ipairs(dirs) do
    local e=math.asin(d[2])/(math.pi*.5)
    local base={}
    for k=1,3 do base[k]=st.horizonColor[k]+e*(st.zenithColor[k]-st.horizonColor[k]) end
    local r,b,c=Light.gradeSkyColor(base[1],base[2],base[3],d[1],d[3],e,true)
    result[i]=max(0,luma({r,b,c}));total=total+result[i]
  end
  for i=1,4 do result[i]=energy>1e-6 and diffuse*(total>1e-6 and result[i]/total or .25) or 0 end
  return direct,result
end
local marker='vec4 effect(vec4 color,Image tex,vec2 uv,vec2 sc) {'
function M.source(nativeSource,atlas)
  local src=Direct.source(nativeSource)
  local at=assert(src:find(marker,1,true),'missing native terrain receiver effect')
  -- Retain the original direct quadrature, but store tau instead of exp(-tau).
  local head=src:sub(1,at-1)
  head=head:gsub('float groundTransmission566%(', 'float groundTau568(')
  head=head:gsub('vec3 direction%) {','vec3 direction, bool diffuse568) {')
  head=head:gsub('if%(hit.y<=hit.x%) return 1%.;', 'if(hit.y<=hit.x) return 0.;')
  head=head:gsub('24%.,96%.%)%)','diffuse568 ? 16. : 24.,diffuse568 ? 64. : 96.))')
  head=head:gsub('if%(tau>12%.%) break;', 'if(tau>(diffuse568 ? 80. : 12.)) break;')
  head=head:gsub('return exp%(%-tau%);','return tau;')
  assert(head:find('bool diffuse568',1,true) and head:find('return tau;',1,true),'tau rewrite failed')
  local literals={}
  for i,d in ipairs(dirs) do literals[i]=('vec3(%.12f,%.12f,%.12f)'):format(d[1],d[2],d[3]) end
  local out=head..([[
uniform int receiverPass568;
uniform vec4 diffuseWeights568;
const vec3 skyRays568[4]=vec3[4](DIRECTIONS);
float skyTau568(int index) {
  return diffuseWeights568[index]>.0001 ? groundTau568(receiverWorld566,skyRays568[index],true) : 0.;
}
vec4 effect(vec4 color,Image tex,vec2 uv,vec2 sc) {
  if(Texel(tex,uv).a<.5) discard;
  if(receiverPass568==0) {
    float s=receiverWeights566.x>.0001 ? groundTau568(receiverWorld566,sunDir,false) : 0.;
    float m=receiverWeights566.y>.0001 ? groundTau568(receiverWorld566,moonDir,false) : 0.;
    return vec4(s,m,skyTau568(0),1.);
  }
  return vec4(skyTau568(1),skyTau568(2),skyTau568(3),1.);
}
#endif
]]):gsub('DIRECTIONS',table.concat(literals,','))
  if not atlas then return out end
  local before='float skyTau568(int index) {'
  local helper=[[
uniform Image field568;
uniform int fieldActive568;
uniform vec3 fieldOrigin568;
uniform vec4 fieldGrid568;
float fieldTau568(int index) {
    if(fieldActive568==0) return -1.;
    vec3 q=(receiverWorld566-fieldOrigin568)/fieldGrid568.w;
    vec3 extent=fieldGrid568.xzy-vec3(1.);
    if(any(lessThan(q,vec3(0.)))||any(greaterThan(q,extent))) return -1.;
    float y0=floor(q.y),y1=min(y0+1.,extent.y);
    vec2 dim=vec2(fieldGrid568.x,fieldGrid568.y*fieldGrid568.z);
    vec2 uv0=(vec2(q.x,q.z+y0*fieldGrid568.y)+.5)/dim;
    vec2 uv1=(vec2(q.x,q.z+y1*fieldGrid568.y)+.5)/dim;
    return mix(Texel(field568,uv0)[index],Texel(field568,uv1)[index],fract(q.y));
}
]]
  local i,j=assert(out:find(before,1,true));out=out:sub(1,i-1)..helper..before..[[
  float cached=fieldTau568(index);
  if(cached>=0.) return cached;
]]..out:sub(j+1)
  return out
end
local resolveSource=[[
uniform Image diffuseMask568;
uniform vec2 receiverWeights566;
uniform vec4 diffuseWeights568;
vec4 effect(vec4 color,Image tex,vec2 uv,vec2 sc) {
    vec3 a=Texel(tex,uv).rgb,b=Texel(diffuseMask568,uv).rgb;
    vec2 direct=exp(-max(a.rg,vec2(0.)));
    // Apply the S553 nonabsorbing two-stream approximation AFTER summing
    // each ray's optical depth across owners. Do not multiply individual
    // diffuse transmittances (which would depend on owner partitioning).
    vec4 diffuse=1./(1.+.20*max(vec4(a.b,b),vec4(0.)));
    float f=clamp(1.-dot(receiverWeights566,1.-direct)-dot(diffuseWeights568,1.-diffuse),0.,1.);
#ifndef LOVE_GAMMA_CORRECT
    f=linearToGammaPrecise(vec3(f)).r;
#endif
    return vec4(vec3(f),1.);
}
]]
local function program(p,atlas)
  local slot=programs[p.native] or {};programs[p.native]=slot
  local key=atlas and 'field' or 'exact';local r=slot[key]
  if not r then
    local ok,sh=pcall(function()return g.newShader(M.source(p.source,atlas))end)
    r=ok and {shader=sh} or {error=tostring(sh)};slot[key]=r
  end
  return assert(r.shader,r.error)
end
local function translation(x,z) return {1,0,0,x,0,1,0,0,0,0,1,z,0,0,0,1} end
local function prepare(w,h,msaa)
  if masks and masks[1]:getWidth()==w and masks[1]:getHeight()==h and masks[1]:getMSAA()==msaa then return end
  if masks then for _,m in ipairs(masks) do m:release() end end
  masks=nil
  local a=g.newCanvas(w,h,{format='rgba16f',readable=true,dpiscale=1,msaa=msaa})
  local ok,b=pcall(g.newCanvas,w,h,{format='rgba16f',readable=true,dpiscale=1,msaa=msaa})
  if not ok then a:release();error(b,0) end
  masks={a,b};for _,m in ipairs(masks) do m:setFilter('nearest','nearest') end
end
function M.draw(voxel,lights,packets,terrain)
  local stats={owners=#packets,draws=0,applied=false,claimed={},reason='inactive'};M.last=stats
  if Direct.qaOmit or M.qaOmit then stats.reason='qa-omitted';return stats end
  if M.qaDirectOnly or not (M.privateEnabled or M.qaEnabled) then return Direct.draw(voxel,lights,packets,terrain) end
  if not terrain or not terrain.rows or #terrain.rows==0 then stats.reason='native-terrain-unavailable';return stats end
  if not Direct.supported698(terrain.rows) then stats.reason='unsupported-terrain-batch';return stats end
  if #packets==0 then return stats end
  local weights,diffuse=M.weights(lights,Light.peek())
  stats.sunWeight,stats.moonWeight=weights[1],weights[2]
  stats.diffuseWeight=diffuse[1]+diffuse[2]+diffuse[3]+diffuse[4]
  if weights[1]+weights[2]+stats.diffuseWeight<.0001 then stats.reason='no-irradiance';return stats end
  local bound=g.getCanvas()
  local canvas=type(bound)=='table' and (bound[1] or bound.color)
  local depth=type(bound)=='table' and (bound.depthstencil or bound.depth)
  if type(canvas)=='table' then canvas=canvas[1] end
  if type(depth)=='table' then depth=depth[1] end
  if not(canvas and depth and type(depth)=='userdata' and depth.getFormat and depth:getFormat():sub(1,5)=='depth') then stats.reason='native-depth-unavailable';return stats end
  local w,h=canvas:getDimensions()
  g.push('all')
  local ok,err=pcall(function()
    prepare(w,h,depth:getMSAA());if not resolve then resolve=g.newShader(resolveSource) end
    local layout,layoutError
    if M.qaAtlas then layout,layoutError=Field.layout(terrain) end
    stats.fieldNodes=layout and layout.nodes or 0;stats.fieldReason=layout and 'world-aligned' or layoutError
    -- Validate every terrain program before altering either accumulator.
    for _,p in ipairs(packets) do program(p,layout~=nil) end
    for pass=1,2 do
      g.setCanvas({masks[pass],depthstencil=depth});g.origin();g.setScissor();g.setStencilTest();g.setColorMask(true,true,true,true)
      g.clear(0,0,0,0,false,false)
    end
    for _,p in ipairs(packets) do
      local tex
      if layout then
        local built,err=pcall(Field.draw,p,M.source(p.source,false),dirs,layout)
        if built then tex=err;stats.fieldOwners=(stats.fieldOwners or 0)+1 else stats.fieldError=tostring(err) end
      end
      for pass=1,2 do
        g.setCanvas({masks[pass],depthstencil=depth});g.origin();g.setScissor();g.setStencilTest();g.setColorMask(true,true,true,true)
        g.setDepthMode('equal',false);g.setMeshCullMode('none');g.setBlendMode('add','premultiplied');g.setColor(1,1,1,1)
        local sh=program(p,layout~=nil);p.bind(sh)
        if layout then
          sh:send('fieldActive568',tex and 1 or 0);sh:send('field568',tex or Field.neutral());sh:send('fieldOrigin568',layout.origin);sh:send('fieldGrid568',layout.grid)
        end
        sh:send('receiverPass568',pass-1);sh:send('receiverWeights566',weights);sh:send('diffuseWeights568',diffuse)
        if weights[1]>.0001 then sh:send('sunDir',lights.sunDir) end
        if weights[2]>.0001 then sh:send('moonDir',lights.moonDir) end
        sh:send('vp','row',voxel.vp);sh:send('curve566',{voxel.curveX or 0,voxel.curveZ or 0,voxel.curveK or 0});g.setShader(sh)
        for _,row in ipairs(terrain.rows) do
          if row.mesh and row.mesh:getTexture() then
            sh:send('model566','row',translation(row.x,row.z));g.draw(row.mesh);stats.draws=stats.draws+1
          end
        end
      end
    end
    if stats.draws==0 then error('no textured native terrain submitted') end
    g.setCanvas(bound)
    if Direct.qaReadback or M.qaReadback then
      local a,b=masks[1]:newImageData(),masks[2]:newImageData()
      local n,dn,lo,hi,mean,moonLo,dmin,dmean=0,0,1,0,0,1,1,0
      for y=0,h-1 do for x=0,w-1 do
        local s,m,t=a:getPixel(x,y);local u,v,z=b:getPixel(x,y)
        s,m=math.exp(-max(0,s)),math.exp(-max(0,m))
        local dd=0;local ts={t,u,v,z};for i=1,4 do dd=dd+diffuse[i]/(1+.2*max(0,ts[i])) end
        local d=stats.diffuseWeight>1e-6 and dd/stats.diffuseWeight or 1
        lo=min(lo,s);hi=max(hi,s);mean=mean+s;moonLo=min(moonLo,m);dmin=min(dmin,d);dmean=dmean+d
        if d<.999 then dn=dn+1 end
        if s<.999 or m<.999 or d<.999 then n=n+1 end
      end end
      a:release();b:release();stats.attenuatedPixels=n;stats.diffusePixels=dn;stats.sunMin=lo;stats.sunMax=hi;stats.sunMean=mean/(w*h);stats.moonMin=moonLo;stats.diffuseMin=dmin;stats.diffuseMean=dmean/(w*h)
    end
    g.setDepthMode();g.setBlendMode('multiply','premultiplied');g.setShader(resolve)
    resolve:send('receiverWeights566',weights);resolve:send('diffuseWeights568',diffuse);resolve:send('diffuseMask568',masks[2])
    g.draw(masks[1]);stats.applied=true;stats.reason='same-density-directional-diffuse'
    for _,p in ipairs(packets) do stats.claimed[p.ownerKey]=true end
  end)
  g.pop();g.setCanvas(bound)
  if not ok then
    stats.error=tostring(err);stats.reason='diffuse-failed';print('[WX-S568-RECEIVER]',stats.error)
    local fallback=Direct.draw(voxel,lights,packets,terrain);fallback.diffuseError568=stats.error;return fallback
  end
  return stats
end
return M
