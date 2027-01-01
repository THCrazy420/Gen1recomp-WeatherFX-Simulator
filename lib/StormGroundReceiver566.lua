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
-- A directional ray through a receiver below the entire
-- cloud crosses the same material as its projection onto world Y=0. Trace
-- both lights on a bounded ground lattice every draw, without camera history.
-- Keep M.source unchanged: private diffuse QA derives its own quadrature there.
-- One texture across quality changes. The low tiers only write the active
-- square, while the finer grids preserve sub-tile detail for High and Max.
local SIDE=64
local fields=setmetatable({},{__mode='k'})
local field
local fieldEnd=[[
uniform vec4 grid721;
vec4 effect(vec4 color,Image tex,vec2 uv,vec2 sc) {
    vec2 xz=grid721.xy+floor(sc)*grid721.z;
    vec3 node=vec3(xz.x,0.,xz.y);
    // Keep the density march at a single call site for both lights.
    vec2 transmission=vec2(1.);
    for(int light721=0;light721<2;light721++) {
        if(receiverWeights566[light721]>.0001) {
            vec3 ray721=light721==0 ? sunDir : moonDir;
            transmission[light721]=groundTransmission566(node,ray721);
        }
        if(receiverWeights566.y<=.0001) break;
    }
    return vec4(transmission,1.,1.);
}
#endif
]]
local sampleEnd=[[
uniform Image transmission721;
uniform vec4 grid721;
float projected721(vec3 w,vec3 d,int channel) {
    // No projection through a partial column, horizon singularity or
    // unpopulated border. In those cases run the original integration.
    if(grid721.w>0. && w.y<origin.y-halfSize.z && d.y>.0001) {
        vec2 q=(w.xz-d.xz*(w.y/d.y)-grid721.xy)/grid721.z;
        if(all(greaterThanEqual(q,vec2(0.))) && all(lessThanEqual(q,vec2(grid721.w-1.)))) {
            return Texel(transmission721,(q+.5)/vec2(textureSize(transmission721,0)))[channel];
        }
    }
    return groundTransmission566(w,d);
}
vec4 effect(vec4 color,Image tex,vec2 uv,vec2 sc) {
    if(Texel(tex,uv).a<.5) discard;
    // Keep the density march at a single call site for both lights.
    vec2 transmission=vec2(1.);
    for(int light721=0;light721<2;light721++) {
        if(receiverWeights566[light721]>.0001) {
            vec3 ray721=light721==0 ? sunDir : moonDir;
            transmission[light721]=projected721(receiverWorld566,ray721,light721);
        }
        if(receiverWeights566.y<=.0001) break;
    }
    return vec4(transmission,1.,1.);
}
#endif
]]
local function fieldPrograms(p)
  local exact=M.source(p.source)
  local pixel=assert(exact:find('#ifdef PIXEL',1,true))
  local at=assert(exact:find('vec4 effect(vec4 color,Image tex,vec2 uv,vec2 sc) {',pixel,true))
  return {trace=g.newShader('#pragma language glsl3\n'..exact:sub(pixel,at-1)..fieldEnd),
          sample=g.newShader(exact:sub(1,at-1)..sampleEnd)}
end
local function receiverGrid(voxel,p,w,h)
  local d=p.owner721
  if not d or not d.visible or not d.sourceKey or not voxel.eye or
     not (d.rx and d.rz and d.range and d.base and d.base>0) or
     math.min(d.rx,d.rz)<1536 or d.range>math.min(d.rx,d.rz) or
     not (voxel.eye[2] and voxel.eye[2]<d.base) or
     M.qaReadback or not V.peek or not g.rectangle then return end
  local quality,world=V.peek('Quality'),V.peek('WeatherWorldSpace')
  if not (quality and quality.tier and world and world.currentOrigin) then return end
  local tier=quality.tier()
  local side,step=SIDE,16
  if tier=='potato' or tier=='low' then side=48
  elseif tier=='max' or tier=='high' then
    -- Reserve the finer interpolation path for broad bodies with a
    -- horizontal voxel spacing of at least 42 world units.
    if math.min(d.rx,d.rz)<3072 then return end
    -- A larger cell has coarser native voxels. Keep at least four
    -- terrain samples per horizontal voxel and cover distant meshes.
    if math.min(d.rx,d.rz)<4608 then step=tier=='max' and 10 or 12 end
  elseif tier~='medium' then return end
  if w*h<side*side*4 then return end
  -- Snap the window to the canonical chart, including across map rebases.
  -- Moving the window never changes the coordinates of overlapping nodes.
  local ox,oz=world.currentOrigin()
  local x,z=voxel.eye[1],voxel.eye[3]
  if not (ox and oz and x and z) then return end
  local x0=(math.floor((x+ox)/step)-side/2)*step-ox
  local z0=(math.floor((z+oz)/step)-side/2)*step-oz
  return {x0,z0,step,side}
end
local function bindReceiver(sh,p,lights,weights)
  p.bind(sh)
  sh:send('receiverWeights566',weights)
  if weights[1]>.0001 then sh:send('sunDir',lights.sunDir) end
  if weights[2]>.0001 then sh:send('moonDir',lights.moonDir) end
end
local function fillField(p,grid,lights,weights)
  local pair=fields[p.native]
  if not pair then pair=fieldPrograms(p);fields[p.native]=pair end
  if not field then
    local tex=g.newCanvas(SIDE,SIDE,{format='rgba16f',readable=true,msaa=0,dpiscale=1})
    tex:setFilter('linear','linear')
    field=tex
  end
  local trace=pair.trace
  bindReceiver(trace,p,lights,weights)
  trace:send('grid721',grid)
  g.setShader(trace);g.setCanvas(field)
  g.setDepthMode();g.setBlendMode('replace','premultiplied')
  g.rectangle('fill',0,0,grid[4],grid[4])
  return pair.sample
end
local function prepareField(voxel,p,lights,weights,grid)
  -- Restore the shared mask and depth state even when allocation, shader
  -- creation or a packet's uniform binding rejects this optional path.
  g.push('all')
  local ok,sh=pcall(fillField,p,grid,lights,weights)
  g.pop()
  if not ok then error(sh,0) end
  bindReceiver(sh,p,lights,weights)
  sh:send('grid721',grid)
  sh:send('transmission721',field)
  return sh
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
-- The companion can promote an outdoor body mesh to a shared body +
-- border view once asynchronous meshing finishes. Resolve only the
-- companion's own non-owning view, never infer parts from table fields.
-- Both pieces use the same model and atlas. Neither may be omitted or
-- retained across frames. A missing API or incomplete pair stays on the
-- ordinary projected shadow fallback.
local partsHost,partsFor
local function bodyAndRing(mesh)
  if type(mesh)~='table' or type(mesh.getVertexCount)~='function' then return end
  local bridge=V.peek and V.peek('DramalessAtmos')
  local host=bridge and bridge._hostLib
  if not host or not host.require then return end
  if partsHost~=host then
    partsHost,partsFor=host,nil
    local ok,module=pcall(host.require,'MeshParts')
    if ok and type(module)=='table' and type(module.parts)=='function' then partsFor=module.parts end
  end
  if not partsFor then return end
  local ok,parts=pcall(partsFor,mesh)
  if not ok or type(parts)~='table' or #parts~=2 or parts[1]==parts[2] then return end
  for i=1,2 do
    local part=parts[i]
    if (type(part)~='userdata' and type(part)~='table') or type(part.getTexture)~='function' then return end
    local valid,atlas=pcall(part.getTexture,part)
    if not valid or not atlas then return end
  end
  return parts
end
local function receiverRows(rows)
  if M.supported698(rows) then return rows end
  local result={}
  for _,row in ipairs(rows) do
    local mesh=row.mesh
    if mesh then
      if (type(mesh)=='table' or type(mesh)=='userdata') and type(mesh.getTexture)=='function' then
        result[#result+1]=row
      else
        local parts=bodyAndRing(mesh)
        if not parts then return end
        for i=1,2 do result[#result+1]={mesh=parts[i],x=row.x,z=row.z} end
      end
    end
  end
  if #result>0 then return result end
end
function M.draw(voxel,lights,packets,terrain)
  local stats={owners=#packets,draws=0,applied=false,reason='inactive',claimed={}};M.last=stats
  if #packets==0 then return stats end
  if M.qaOmit then stats.reason='qa-omitted';return stats end
  if not terrain or not terrain.rows or #terrain.rows==0 then stats.reason='native-terrain-unavailable';return stats end
  local rows=receiverRows(terrain.rows)
  if not rows then stats.reason='unsupported-terrain-batch';return stats end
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
    if not mask or mask:getWidth()~=w or mask:getHeight()~=h or mask:getMSAA()~=depth:getMSAA() then
      if mask then mask:release();mask=nil end
      mask=g.newCanvas(w,h,{format='rgba16f',readable=true,dpiscale=1,msaa=depth:getMSAA()});mask:setFilter('nearest','nearest')
    end
    if not resolve then resolve=g.newShader(resolveSource) end
    g.setCanvas({mask,depthstencil=depth});g.origin();g.setScissor();g.setStencilTest();g.setColorMask(true,true,true,true)
    -- Never clear the host depth/stencil while sharing its attachment.
    g.clear(1,1,1,1,false,false)
    g.setDepthMode('equal',false);g.setMeshCullMode('none');g.setBlendMode('multiply','premultiplied');g.setColor(1,1,1,1)
    for _,p in ipairs(packets) do
      local sh
      if fields[p.native]~=false then
        local grid=receiverGrid(voxel,p,w,h)
        if grid then
          local built,result=pcall(prepareField,voxel,p,lights,weights,grid)
          if built then
            sh=result
            stats.fieldOwners=(stats.fieldOwners or 0)+1
            stats.fieldNodes=(stats.fieldNodes or 0)+grid[4]*grid[4]
          else
            fields[p.native]=false
            stats.fieldError=tostring(result)
          end
        end
      end
      if not sh then
        -- After a tier or camera change the existing sampler also serves
        -- exact pixels. Disable projection without compiling another shader.
        local pair=fields[p.native]
        if pair and field then
          sh=pair.sample
          sh:send('grid721',{0,0,1,0})
          sh:send('transmission721',field)
        else
          sh=M.program(p.native,p.source)
        end
        bindReceiver(sh,p,lights,weights)
      end
      sh:send('vp','row',voxel.vp);sh:send('curve566',{voxel.curveX or 0,voxel.curveZ or 0,voxel.curveK or 0})
      g.setShader(sh)
      for _,row in ipairs(rows) do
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
