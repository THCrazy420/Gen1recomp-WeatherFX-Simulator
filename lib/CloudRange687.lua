-- Distance-dependent quadrature for the continuous resident cloud field.
-- This is a presentation decision only. Never edit a descriptor, source,
-- quality receipt, physical density, light direction or clipping interval.
local M={}
local slot='wxRange687'
local binding=setmetatable({},{__mode='k'})

-- The 344-input SHA-verified master can be a reflection-only receiver.
-- Keep its ABI intact. Register a dynamic, non-keyed replay value for its
-- actual programs. Standalone hardware shaders receive the same switch.
function M.bind(shader,programs,enabled,sameOwner692)
  if not shader then return end
  local value=enabled and 1 or 0
  local rec=programs and programs.watched[shader]
  -- The S654 handoff disables distance scaling on its last parent
  -- draw. Keep that same owner's verified texture bindings until replay.
  if rec and not sameOwner692 then rec.entry691,rec.entry692=nil,nil end
  if rec and not programs.same675(rec,slot,value) then programs.record(rec,slot,value) end
  if rec and rec.order675 then return end
  local previous=binding[shader]
  if previous==false or previous==value then return end
  if previous==nil then
    if not shader.hasUniform then return end
    local ok,active=pcall(shader.hasUniform,shader,slot)
    if not ok then return end
    if not active then binding[shader]=false;return end
  end
  if pcall(shader.send,shader,slot,value) then binding[shader]=value end
end

local path='float pathLen=max(0.001,exitT-enter);'
local function makeBudget(fraction)
  return [[
    // WX687. Keep the requested count for opacity, debug and light calibration.
    // Only the positions and widths of the actual viewing cells change.
    float viewSteps687=marchSteps;
    float range687=0.0;
    if(wxRange687>0.5 && frontVolume<0.5 && frontS100ProbeMode<0.5 &&
       s533OpticalProbe<0.5 && s415AmbientGeneratedValid>0.5) {
      // Nearest footprint protects a deck overhead, including inside the box.
      // Clip the per-ray distance by that edge so a bank spanning the eye
      // cannot lose detail at grazing incidence. Horizontal range is stable
      // under yaw and independent of altitude, opacity and generation age.
      vec2 edge687=max(abs(volumeCenter.xz-cameraPos.xz)-volumeExtent.xz,vec2(0.0));
      float reach687=min(length(edge687)+112.0,enter*length(ray.xz));
      range687=smoothstep(230.0,690.0,reach687);
      // Preserve more samples for delicate ice and long oblique chords.
      // Never exceed the existing user ceiling, even at the lowest preset.
      bool ice687=abs(volumeMode-3.0)<0.5 || abs(volumeMode-7.5)<1.0;
      float floor687=max(ice687?10.0:8.0,max(marchSteps*]]..fraction..[[,pathLen/22.0));
      viewSteps687=marchSteps-range687*max(0.0,marchSteps-floor687);
    }
]]
end
local budget=makeBudget('0.3125')
-- S534 midpoint programs previously ran at full count even on the horizon.
-- Keep at least 90% there. A steeper cut undersamples thin, lit banks.
local midpointBudget=makeBudget('0.90')
local function replace(s,a,b)
  if not s then return end
  local i,j=s:find(a,1,true)
  if not i or s:find(a,j+1,true) then return end
  return s:sub(1,i-1)..b..s:sub(j+1)
end

-- Transform only the known post-pruning integration layout. A partially
-- matched, instrumented or foreign program keeps its original quadrature.
function M.compile(source,range690)
  if not source:find('#define WX_S16_SOURCE_VOLUME 1',1,true)
      or source:find(slot,1,true)
      or not source:find('float segWeight=(segDt/pathLen)*min(marchSteps,24.0);',1,true)
      or not source:find('float s533OpticalProbe',1,true)
      or not source:find('float s415AmbientGeneratedValid',1,true)
      or not source:find('float frontS100ProbeMode',1,true) then return source end
  local key='uniform float frontRaySteps;'
  local s=replace(source,key,key..'\n  uniform float wxRange687;')
  s=replace(s,path,path..'\n'..(range690 and midpointBudget or budget))
  s=replace(s,'if (float(i)>=marchSteps) break;','if (float(i)>=viewSteps687) break;')
  s=replace(s,'float u0=fi/marchSteps;','float u0=fi/viewSteps687;')
  -- All previous cells move continuously. A new final cell starts at zero
  -- width. Both Beer and legacy paths still integrate up to the exact exit.
  s=replace(s,'float u1=(fi+1.0)/marchSteps;','float u1=min(1.0,(fi+1.0)/viewSteps687);')
  -- Compute thin fractional widths before adding the distant entry value.
  -- This avoids subtractive cancellation and the legacy 0.001 length floor.
  s=replace(s,'float segDt=max(0.001,segHi-segLo);',
    'float segDt=viewSteps687<marchSteps ? (w1-w0)*pathLen : max(0.001,segHi-segLo);')
  if not s then return source end
  -- The optional detailed S671 direct beam already integrates normalized
  -- intervals. Apply a separate, gentler reduction and retain the original
  -- quadratic spacing, last endpoint and total length. Never change the
  -- two-tap diffuse sky or the conventional three-tap path.
  for _,suffix in ipairs({'671','672'}) do
    local step='i'..suffix
    local f=suffix=='671' and 'hi671' or 't673'
    local a='if('..step..'>n673) break;'
    local b='float '..f..'=float('..step..')/float(n673);'
    if s:find(a,1,true) and s:find(b,1,true) then
      local t=replace(s,a,[[float lightSteps687=float(n673)-range687*max(0.0,float(n673)-4.0);
            if(float(]]..step..[[-1)>=lightSteps687) break;]])
      t=replace(t,b,'float '..f..'=min(1.0,float('..step..')/lightSteps687);')
      if t then s=t end
    end
  end
  return s
end

-- S690. Only complete generated R16F pairs use this bound. In the
-- texture the world vertical axis is the slice axis, after the XZY
-- swizzle. Store empty fractions, so even a never-bound uniform (0,0)
-- is exactly the original cube. A missing or stale receipt also sends
-- (0,0), including a handoff back to an older owner.
local emptySlot='wxEmpty690'
local empty={0,0}
local function bounds(e,a,b)
  if type(e)=='table' and e._s561Compact and e.state=='ready' and a and b and
      e.textureA==a and e.textureB==b and type(e.dims)=='table' then
    local lo,hi,d=e.firstLayer690,e.lastLayer690,e.dims[2]
    if type(lo)=='number' and type(hi)=='number' and type(d)=='number'
        and 1<=lo and lo<=hi and hi<=d and d<=512
        and lo%1==0 and hi%1==0 and d%1==0 then
      -- Texel centres are half a slice in. Keep the adjacent empty
      -- slice on each side: linear filtering plus half a slice of guard.
      return math.max(0,lo-2)/d,math.max(0,d-hi-1)/d
    end
  end
  return 0,0
end
function M.bind690(shader,programs,entry,a,b)
  -- The receiver snapshots vectors, and direct sends consume them
  -- synchronously. No allocations or cache key changes per owner.
  empty[1],empty[2]=bounds(entry,a,b)
  local rec=programs and programs.watched[shader]
  if entry and entry.crop691 then
    if not rec or rec.entry691~=entry or entry.textureA~=a or entry.textureB~=b then return false end
  elseif entry and entry.pair692 then
    if not rec or rec.entry692~=entry or entry.textureA~=a or entry.textureB~=b or a~=b then return false end
  elseif rec then rec.entry691,rec.entry692=nil,nil end
  if rec then
    if not programs.same675(rec,emptySlot,empty) then programs.record(rec,emptySlot,empty) end
    if rec.order675 then return true end
  end
  local ok,active=pcall(shader.hasUniform,shader,emptySlot)
  if not ok then return false end
  if not active or pcall(shader.send,shader,emptySlot,empty) then return true end
  -- A failed update may leave another owner's narrower bound live.
  -- Restore the whole cube or reject this generated pair.
  empty[1],empty[2]=0,0
  return pcall(shader.send,shader,emptySlot,empty)
end

-- S691. Only a verified live receiver can guarantee the crop-aware
-- shader is the shader that will actually draw. Resolve unsupported
-- paths to a full pair before their ordinary texture bindings.
local function restore691(generator,catalog,e)
  local a,b=generator.restore691(catalog,e)
  if a and b and not e.crop691 and not e.pair692 and a==e.textureA and b==e.textureB then return a,b end
end
local function valid691(e)
  local c=e.crop691
  if type(c)~='table' or type(e.dims)~='table' or e.state~='ready' then return false end
  if c.inset699 then
    if c.inset699~=1 or e._s561Compact or not e.backup699 or e.dims[1]~=128
        or e.dims[2]~=24 or e.dims[3]~=96 then return false end
  elseif not e._s561Compact then return false end
  local o,n,d=c.offset,c.depth,e.dims[2]
  local lo,hi=e.firstLayer690,e.lastLayer690
  return type(o)=='number' and type(n)=='number' and type(d)=='number' and
    type(lo)=='number' and type(hi)=='number' and 1<=lo and lo<=hi and hi<=d and d<=512 and
    0<=o and 0<n and n<d and o+n<=d and o%1==0 and n%1==0 and d%1==0 and
    lo%1==0 and hi%1==0 and o<=math.max(0,lo-2) and o+n>=math.min(d,hi+1)
end
local scale691={0,0,0}
local function check691(rec,cache,shader,programs)
  -- Run before sampler replay, including the desktop generic retry.
  -- A compiler fallback may have lost the remap despite a valid source
  -- receipt. Never offer a short texture to such a program.
  local owner=rec.entry692
  if owner and rec.uniforms.s415AmbientGeneratedValid[1]==1 then
    assert(owner.pair692 and owner.textureA==owner.textureB and
      rec.uniforms.frontNativeCbA[1]==owner.textureA and rec.uniforms.frontNativeCbB[1]==owner.textureB,
      'S692 stale source pair')
    if not cache.pair692 then
      -- A shader retry, ordinary hardware draw or diagnostic must have
      -- two complete ages before replay, even after a packed draw.
      local a,b=restore691(rec.generator691,rec.catalog691,owner)
      assert(a and b,'S692 unable to restore separate ages')
      programs.record(rec,'frontNativeCbA',a)
      programs.record(rec,'frontNativeCbB',b)
      rec.entry692=nil
    end
  elseif cache.pair692 then error('S692 missing packed source') end
  local e=rec.entry691
  if e and rec.uniforms.s415AmbientGeneratedValid[1]==1 then
    local c=e.crop691
    assert(c and rec.uniforms.frontNativeCbA[1]==e.textureA and
      rec.uniforms.frontNativeCbB[1]==e.textureB,'S691 stale source pair')
    if cache.cropActive691==nil then cache.cropActive691=shader:hasUniform('wxCrop691') end
    if cache.cropActive691 then
      local s,t=e.dims[2]/c.depth-1,c.offset/c.depth
      local x=c.inset699 and 1/126 or 0
      if cache.scale691==s and cache.shift691==t and cache.inset699==x then return end
      scale691[1],scale691[2],scale691[3]=s,t,x
      if pcall(shader.send,shader,'wxCrop691',scale691) then
        cache.scale691,cache.shift691,cache.inset699=s,t,x
        return
      end
      -- Even a partially failed update must be reset before a retry.
      cache.scale691=false
    end
    local a,b=restore691(rec.generator691,rec.catalog691,e)
    assert(a and b,'S691 unable to restore full pair')
    programs.record(rec,'frontNativeCbA',a)
    programs.record(rec,'frontNativeCbB',b)
    rec.entry691=nil
  end
  if cache.scale691~=nil then
    scale691[1],scale691[2],scale691[3]=0,0,0
    shader:send('wxCrop691',scale691)
    cache.scale691,cache.shift691,cache.inset699=nil,nil,nil
  end
end
function M.pair691(shader,programs,generator,catalog,e,allow)
  local rec=programs and programs.watched[shader]
  if rec then rec.entry691,rec.entry692=nil,nil end
  if e.pair692 then
    if allow and rec and rec.order675 and rec.empty690==M.compile691 and
        (rec.bindingOnly or rec.compact674) and not rec.noPair692 and not rec.failed671 and
        e._s561Compact and e.family=='stratocumulus' and e.state=='ready' and
        e.textureA and e.textureA==e.textureB and not e.crop691 then
      rec.entry692,rec.generator691,rec.catalog691=e,generator,catalog
      rec.check691=check691
      return e.textureA,e.textureB
    end
    return restore691(generator,catalog,e)
  end
  if not e.crop691 then return e.textureA,e.textureB end
  if allow and catalog.crop691==true and rec and rec.order675 and
      rec.empty690==M.compile691 and valid691(e) then
    rec.entry691,rec.generator691,rec.catalog691=e,generator,catalog
    rec.check691=check691
    return e.textureA,e.textureB
  end
  return restore691(generator,catalog,e)
end

-- Apply after pruning and after S688 chooses whether the shader can
-- deform its source. The same density function serves view, direct and
-- sky rays. Do not shorten ray lengths or move any integration sample.
local box690=[[      if (min(min(sourceUv.x,sourceUv.y),sourceUv.z)<0.0 ||
          max(max(sourceUv.x,sourceUv.y),sourceUv.z)>1.0) return 0.0;]]
local fetch690=[[      float genuine=mix(Texel(frontNativeCbA,vec3(sourceUv.x,sourceUv.z,sourceUv.y)).r,
                        Texel(frontNativeCbB,vec3(sourceUv.x,sourceUv.z,sourceUv.y)).r,frontNativeCbMix);]]
function M.compile690(source)
  local _,i=source:find(box690,1,true)
  local j=i and source:find(fetch690,i+1,true)
  if not j or source:find(emptySlot,1,true) or
      not source:find('uniform vec2 s416AmbientLifecycleEnvelope;',1,true) then return source end
  local gap=source:sub(i+1,j-1)
  local pad=''
  if gap:find('%S') then
    -- S673 u,v,w are in [-.5,.5]. Thus |f.y| <= .675 and the
    -- source-space vertical excursion is <= .675 * .131 < .089.
    -- Reject unrecognized displacements instead of guessing a bound.
    local data=love and love.data
    if #gap~=1573 or not (data and data.hash and data.encode) or
        data.encode('string','hex',data.hash('sha256',gap))~=
        '51366bb376112488e63ee1c3fe49b247e91f60ef3d48ad208e52e81c4b517179' then return source end
    pad='if (wxEdge688>0.5) empty690=max(vec2(0.),empty690-.09);'
  end
  local anchor='uniform float frontRaySteps;'
  local s=replace(source,anchor,anchor..'\n  uniform vec2 wxEmpty690;')
  return replace(s,box690,[[      vec2 empty690=s416AmbientLifecycleEnvelope.y>=0.?wxEmpty690:vec2(0.);
      ]]..pad..[[

      if (sourceUv.y<empty690.x || sourceUv.y>1.-empty690.y ||
          min(sourceUv.x,sourceUv.z)<0. || max(sourceUv.x,sourceUv.z)>1.) return 0.;]]) or source
end

-- The fixed Cu and Sc programs and shared thermal program retain the
-- original full textures. Their deformed edges leave little empty space
-- to reject. Do not add either the guard or the remap to these programs.
function M.compile691(source,mode,group)
  if mode==4 or mode==5 or group=='thermal' then return source end
  local s=M.compile690(source)
  if s==source or mode==6 or s:find('wxCrop691',1,true) then return s end
  -- The ordinary Sc path used a full texture without empty-slice
  -- rejection. Leave its exact unit cube even when the previous family
  -- supplied a narrower bound. check691 resets the lookup transform.
  if group=='deck717' then
    s=replace(s,'vec2 empty690=s416AmbientLifecycleEnvelope.y>=0.?',
      'vec2 empty690=volumeMode!=5. && s416AmbientLifecycleEnvelope.y>=0.?')
    if not s then return source end
  end
  local anchor='uniform vec2 wxEmpty690;'
  local mapped=replace(s,anchor,anchor..'\n  uniform vec3 wxCrop691;')
  -- Transform only the lookup. The canonical coordinate still controls
  -- boundary feather, lifecycle erosion and every other physical term.
  -- For source depth D, kept count N and omitted lower slices O, texture
  -- height (D*y-O)/N addresses exactly the old texel centres. A zero
  -- uniform is the identity. Both ages share a linear-filter guard slice.
  return replace(mapped,fetch690,[[      float y691=sourceUv.y*(1.+wxCrop691.x)-wxCrop691.y;
      float x699=sourceUv.x+(2.*sourceUv.x-1.)*wxCrop691.z;
      vec3 lookup691=vec3(x699,sourceUv.z,y691);
      float genuine=mix(Texel(frontNativeCbA,lookup691).r,
                        Texel(frontNativeCbB,lookup691).r,frontNativeCbMix);]]) or s
end
return M
