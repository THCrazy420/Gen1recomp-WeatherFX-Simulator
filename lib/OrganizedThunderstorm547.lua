-- A compact local-coordinate ray marcher for a persistent terrestrial or Dragon StormCell.
-- The storm owns position, life, wind, rain/flash timing and all rendering dimensions.
local V=...
local Cells=V.require('StormCells')
local World=V.require('WeatherWorldSpace')
local Rays=V.require('FarStormBounds320')
local M={mode='off',qaOmit=false,last={draws=0,owners={}}}
local min,max,sqrt=math.min,math.max,math.sqrt
local Regional=V.require("RegionalStormSystems420")
local fallstreaks,fallstreakFailure
local cores,coreShader,coreFailure
local evolvingShader,evolvingFailure
local localFlashes=setmetatable({},{__mode='k'})
local function loadCores()
  if not cores and not coreFailure then
    local ok,module=pcall(V.require,'RegionalCoreTowers549')
    if ok then cores=module else coreFailure=tostring(module) end
  end
  return cores
end
local function clamp(x,a,b) return min(b,max(a,x)) end
local function ownerKey(c) return tostring(c.id)..':'..tostring(Cells.cloudSeed(c)) end

local function flashScale(power)
  if power<=0 then return 0 end
  local settings=V.require('Settings')
  if settings.get('lightning')=='off' then return 0 end
  local config=V.require('Config')
  if config.visual and config.visual('lightning')==false then return 0 end
  return clamp(tonumber(settings.lightningFlashScale()) or 0,0,2)
end

function M.describe(c,mapId)
  if type(c)~='table' or c.worldOwned~=true or not c.sourceKey or not Regional.organizedWeather(c.weather) then return nil end
  if not c.id or not c.x or not c.z then return nil end
  local d=Cells.renderDescriptorInto(c,c.x,c.z,{})
  if not d or d.cloudBuild<=.005 or d.amp<=.006 then return nil end
  local x,z=World.toLocal(c.x,c.z,mapId)
  if not x or not z then return nil end
  local fantasy=c.weather=='DRAGONSTORM'
  local seed=Cells.cloudSeed(c)
  -- The shelf and adjacent towers share the owner's canonical forward/cross frame.
  -- Depth is the along-flow extent, breadth is the across-flow extent.
  local rx,rz=max(180,d.rx)*1.22,max(190,d.rz)*1.55
  local height=clamp(sqrt(rx*rz)*(.72+.10*((seed%29)/28)),300,1380)
  if fantasy then height=height*1.26;rz=rz*1.13 end
  local base=clamp(.12*height,64,146)
  local build=d.cloudBuild
  local top=base+height*(.32+.68*build)*(.63+.37*d.amp)
  local strikeX,strikeZ
  if tonumber(c.strikeX) and tonumber(c.strikeZ) then strikeX,strikeZ=World.toLocal(c.strikeX,c.strikeZ,mapId) end
  local pulse=(strikeX and strikeZ) and clamp(tonumber(c.flash) or 0,0,1) or 0
  local localY
  local event=localFlashes[c]
  if event then
    local t=(c.age-event.age)/event.duration
    if t<0 or t>=1 or not Cells.rainbands667(c) then
      localFlashes[c]=nil
    elseif event.power*(1-t)^2>pulse then
      -- Keep the registered channel in world space over a map rebase.
      strikeX,strikeZ=World.toLocal(event.x,event.z,mapId)
      localY,pulse=event.y,event.power*(1-t)^2
    end
  end
  local scale=flashScale(pulse)
  local rainX,rainZ=World.toLocal(d.rainX,d.rainZ,mapId)
  local precipEdgeX,precipEdgeZ=World.toLocal(d.precipEdgeX,d.precipEdgeZ,mapId)
  local liftRoot
  if M.structureMode=='on' then
    local dx,dz=(d.updraftX or c.x)-c.x,(d.updraftZ or c.z)-c.z
    liftRoot={.5+.5*(dx*d.vx+dz*d.vz)/rx,.5+.5*(-dx*d.vz+dz*d.vx)/rz}
  end
  local descriptor={structure548=liftRoot~=nil,liftRoot=liftRoot,rainX=rainX,rainZ=rainZ,precipEdgeX=precipEdgeX,precipEdgeZ=precipEdgeZ,strikeX=strikeX,strikeZ=strikeZ,id=c.id,key=ownerKey(c),sourceKey=c.sourceKey,seed=seed,weather=c.weather,fantasy=fantasy,
    x=x,z=z,wx=c.x,wz=c.z,base=base,top=top,rx=rx,rz=rz,vx=d.vx,vz=d.vz,age=c.age,build=build,localFlashY667=localY,
    amp=d.amp,lifeU=d.lifeU,stage=d.lifecycle,flashPower=pulse,flashScale=scale,flash=pulse*scale,
    variant=1+((seed%2147483629)%2),
    -- Match the broad deck's optical tail without extending the rain clock.
    lifeScale=build*((c._s660Track and d.lifeU>.72 and d.cloudPart) or d.amp),
    precipMaturity=Cells.precipMaturity(c),sourceShear=c.sourceShear}
  if liftRoot and M.coreMode=='on' and d.systemRegime and not coreFailure and loadCores() then
    cores.describe(c,d,descriptor)
  end
  if M.stormAppearanceMode=='on' then
    descriptor.precipRadiusX550=d.rx
    descriptor.precipRadiusZ550=d.rz
  end
  return descriptor
end

local program=[[
#pragma language glsl3
varying vec2 rayUV;
#ifdef VERTEX
vec4 position(mat4 transform_projection,vec4 pos) {
    rayUV=.5*pos.xy+.5;
    return vec4(pos.xy,.999999,1.);
}
#endif
#ifdef PIXEL
uniform VolumeImage water;
uniform vec3 eye, corner00,corner10,corner01,corner11;
uniform vec3 origin,halfSize;
uniform vec2 heading;
uniform vec3 sunDir,moonDir,sunRGB,moonRGB,skyRGB;
uniform vec4 flashPoint;
uniform vec4 flashColor; // rgb = source spectrum, w = Dragon ice
uniform vec4 life;
uniform float airVisibility;
uniform float sceneExposure;
vec3 boxDir(vec3 d) {
    return vec3(dot(d.xz,heading),dot(d.xz,vec2(-heading.y,heading.x)),d.y);
}
vec2 boxRange(vec3 o,vec3 d) {
    vec3 inv=1./mix(vec3(.0000001),d,greaterThan(abs(d),vec3(.0000001)));
    vec3 a=(-halfSize-o)*inv,b=(halfSize-o)*inv;
    vec3 lo=min(a,b),hi=max(a,b);
    return vec2(max(0.,max(lo.x,max(lo.y,lo.z))),min(hi.x,min(hi.y,hi.z)));
}
float rho(vec3 p) {
    vec3 u=p/(2.*halfSize)+.5;
    if(any(lessThanEqual(u,vec3(0.)))||any(greaterThanEqual(u,vec3(1.)))) return 0.;
    // Stretch and slowly shear the existing connected field using ONLY owner age and material coordinates.
    float wave=sin(7.0*u.y+life.y)+.48*sin(11.0*u.x-4.0*u.z+life.y*.73);
    u.x+=.009*wave*smoothstep(.12,.85,u.z);
    u.y+=.007*sin(6.0*u.z+3.0*u.x-life.y*.52);
    float density=Texel(water,u).r*life.x;
    // Condensation climbs from the low shelf into increasingly tall turrets.
    // Old feeder cores wane sooner than their downwind high ice remnant.
    float ceiling=.28+.79*life.z;
    float growth=1.-smoothstep(ceiling-.10,ceiling+.10,u.z);
    float retired=smoothstep(.70,.98,life.w)*smoothstep(.26,.65,u.z)*smoothstep(.18,.56,u.x);
    return density*growth*(1.-.83*retired);
}
float extinction() { return 15.0/max(65.,halfSize.z*2.); }
float lightTau(vec3 p,vec3 d) {
    float endT=boxRange(p,d).y;
    if(endT<=0.) return 0.;
    // The first two fixed physical probes catch self-shadow at the scale
    // of an attached turret, even when the rest of the long ray is empty ice.
    float a=min(endT*.09,halfSize.z*.052),b=min(endT*.21,halfSize.z*.16);
    float c=mix(b,endT,.17),e=mix(b,endT,.44);
    return extinction()*(a*rho(p+d*(.5*a))+(b-a)*rho(p+d*(a+b)*.5)+
        (c-b)*rho(p+d*(b+c)*.5)+(e-c)*rho(p+d*(c+e)*.5)+(endT-e)*rho(p+d*(endT+e)*.5));
}
vec3 scatter(vec3 p,vec3 rd,vec3 dir,vec3 source,float edgeLight) {
    if(max(max(source.r,source.g),source.b)<.0001) return vec3(0.);
    float tau=min(16.,lightTau(p,boxDir(dir)));
    float g=.41;
    float mu=clamp(dot(rd,dir),-1.,1.);
    float phase=(1.-g*g)/pow(1.+g*g-2.*g*mu,1.5);
    // First scattering retains phase; higher orders use progressively shorter effective extinction.
    return .70*source*((.61+.39*min(2.5,phase))*exp(-tau)*edgeLight
        +.31*exp(-.36*tau)+.105*exp(-.11*tau));
}
vec4 effect(vec4 color,Image unused,vec2 uv,vec2 sc) {
    vec3 rd=normalize(mix(mix(corner00,corner10,rayUV.x),mix(corner01,corner11,rayUV.x),rayUV.y));
    vec3 o=boxDir(eye-origin),d=boxDir(rd);
    vec2 hit=boxRange(o,d);
    if(hit.y<=hit.x) discard;
    const int N=48;
    float dt=(hit.y-hit.x)/float(N);
    // Stable midpoint quadrature has no screen-space noise or alternating frame index.
    float T=1.;vec3 L=vec3(0.);
    // Integrate visible ice, water loading and haze with the actual
    // extinction weights. This also handles paired diffuse samples.
    vec3 layer715=vec3(0.);
    for(int i=0;i<N;i++) {
        float t=hit.x+(float(i)+.5)*dt;
        vec3 p=o+d*t;
        float w=rho(p);
        if(w>.003) {
            float a=1.-exp(-extinction()*dt*w);
            float skyTau=lightTau(p,vec3(0.,0.,1.));
            // A finite directional density difference resolves the near-face
            // relief that four long secondary samples alone cannot resolve.
            // Interior and optically thin voxels still use volumetric lighting.
            float delta=clamp(halfSize.z*.055,3.,25.);
            vec3 sunLocal=boxDir(sunDir),moonLocal=boxDir(moonDir);
            float sunEdge=clamp(1.+1.65*(w-rho(p+delta*sunLocal)),.64,1.35);
            float moonEdge=clamp(1.+1.65*(w-rho(p+delta*moonLocal)),.64,1.35);
            vec3 radiance=.69*skyRGB*(.20+.80*exp(-.55*skyTau));
            radiance+=scatter(p,rd,sunDir,sunRGB,sunEdge)+scatter(p,rd,moonDir,moonRGB,moonEdge);
            if(flashPoint.w>.0001) {
                vec3 f=(p-flashPoint.xyz)/vec3(halfSize.xy*.19,halfSize.z*.62);
                radiance+=flashColor.rgb*flashPoint.w*exp(-dot(f,f)*1.7)*1.9;
                // A real discharge lights a second, broader region of
                // suspended ice up and downwind of the same strike.
                if(flashColor.w>.5) {
                    f.x=(f.x+.72*f.z)*.45;
                    f.y=(f.y-.28*f.z)*.62;
                    f.z=(f.z-.76)*.71;
                    radiance+=vec3(.46,.24,1.)*(flashPoint.w*1.60*exp(-dot(f,f)));
                }
            }
            // Atmospheric visibility attenuates contrast with distance. Sampling distance is physical.
            float haze=1.-exp(-t/max(1400.,airVisibility));
            if(flashColor.w>.5) {
                float h715=.5+.5*p.z/halfSize.z;
                layer715+=T*a*(1.-haze)*vec3(h715,w,1.);
            }
            radiance=mix(radiance,skyRGB,haze*.57);
            L+=T*a*radiance;T*=1.-a;
            if(T<.012) break;
        }
    }
    float alpha=1.-T;
    if(alpha<.001) discard;
    vec3 mapped=L/max(.001,alpha)*sceneExposure;
    if(flashColor.w>.5) {
        // Cold electric ice above indigo rain. Transmission, apparent
        // height and density control the colour split. No emission
        // without incident light or a real flash. Leave distant haze alone.
        vec2 state715=layer715.xy/max(.00001,layer715.z);
        float ice715=smoothstep(.20,.65,state715.x-.14*state715.y);
        float load715=smoothstep(.045,.37,state715.y);
        vec3 iceTint715=mix(vec3(.68,.49,.94),vec3(.26,1.15,1.48),ice715);
        vec3 tint715=mix(iceTint715,vec3(.35,.24,.64),load715*.74);
        mapped*=mix(vec3(1.),tint715,layer715.z/max(.001,alpha));
    }
    // A unit-slope shoulder from .72 retains solar highlights and preserves
    // spectral ratios, including warm twilight. The darker side is unchanged.
    float peak=max(mapped.r,max(mapped.g,mapped.b));
    if(peak>.72) mapped*=(.72+.255*(1.-exp(-((peak-.72)/.255))))/peak;
    return vec4(mapped,alpha)*color;
}
#endif
]]

local adaptive549
-- Keep the base source for lighting variants, the close storm receiver
-- and the terrain pass. Range integration applies to the view ray only.
local adaptiveSources549=setmetatable({}, {__mode='k'})
local rangePrograms687=setmetatable({}, {__mode='k'})
-- Source text is shared by the direct and compatibility selectors. Never
-- ask the driver twice about the same rejected program. There are only four
-- body types, three lighting choices and two variation states, independent
-- of camera, seed and time.
local accepted700,rejected700={},{}
local optimized701=setmetatable({}, {__mode='k'})
local function compileView701(source)
  local ok,shader=pcall(function()
    local view=V.require('StormLightProbes701').apply(source)
    if view:find('uniform int skyCount721;',1,true) then
      local fused,s=pcall(function()
        return love.graphics.newShader(V.require('StormProbes723').apply(view))
      end)
      if fused then return s end
      M.probeFailure723=M.probeFailure723 or tostring(s)
    end
    return love.graphics.newShader(view)
  end)
  if ok then
    optimized701[shader]=true
    return shader
  end
  -- Preserve S700's full view on an unknown layout or driver rejection.
  -- If that also fails, the original selector handles the lower tiers.
  if not M.probeFailure701 then M.probeFailure701=tostring(shader) end
  return love.graphics.newShader(source)
end
local function newStructuredShader549(source)
  if accepted700[source] then return accepted700[source] end
  if rejected700[source] then error(rejected700[source],0) end
  local compiled
  if source:find('void opticalBin548(',1,true) then
    local sky=V.require('StormSkyTransport548')
    -- Avoid compiling both native and adaptive forms at first contact.
    -- The disabled resolve branch is the original native view. Register it
    -- as its own adaptive variant only after successful compilation.
    local ok,result=false
    if M.economyMode=='on' then
      ok,result=pcall(function()
        adaptive549=adaptive549 or V.require('StormRender549')
        local s=compileView701(sky.range687(adaptive549.adaptiveSource722(source)))
        adaptive549.register722(s)
        return s
      end)
    end
    if not ok then
      ok,result=pcall(function() return compileView701(sky.range687(source)) end)
    end
    if ok then
      compiled=result
      rangePrograms687[compiled]=sky
    elseif not M.rangeFailure687 then
      M.rangeFailure687=tostring(result)
      print('[WX-S687] retaining full storm integration: '..M.rangeFailure687)
    end
  end
  if not compiled then
    local ok,result=pcall(love.graphics.newShader,source)
    if not ok then rejected700[source]=tostring(result);error(result,0) end
    compiled=result
  end
  accepted700[source]=compiled
  adaptiveSources549[compiled]=source
  return compiled
end
local function selectAdaptive549(sh,voxel,d)
  if M.economyMode~='on' then return sh end
  local ok,result=pcall(function()
    adaptive549=adaptive549 or V.require('StormRender549')
    local registered=adaptiveSources549[sh]
    local range=rangePrograms687[sh]
    -- Transform this source once, when the adaptive variant is actually
    -- compiled. The receiver still uses the unmodified density program.
    adaptive549.remember(sh,registered)
    local create=optimized701[sh] and compileView701 or love.graphics.newShader
    if range then
      local base=create
      create=function(source)
        local ok,target=pcall(function() return base(range.range687(source)) end)
        if not ok then return base(source) end
        rangePrograms687[target]=range
        return target
      end
    end
    return adaptive549.select(sh,voxel,d,create)
  end)
  if ok then return result end
  d.economy549='native-fallback';d.economyError=tostring(result)
  return sh
end
local mesh,shader
local shapedShader,structure,structureError
local textures,materialFailures={},{}
local resourceFailure
local function loadMaterial(key,full)
  local raw=assert(V.mod:read('assets/organized_storms/'..key..'.r8'))
  local size=144*144
  assert(#raw==size*80,'invalid organized storm volume length')
  local layers={}
  for i=1,80 do layers[i]=love.image.newImageData(144,144,'r8',raw:sub((i-1)*size+1,i*size)) end
  local texture=love.graphics.newVolumeImage(layers,{mipmaps=false,linear=true})
  texture:setFilter('linear','linear')
  for _,layer in ipairs(layers) do layer:release() end
  -- S715. The organized path samples the whole column for strike and
  -- rain attachment. Reuse the decoded volume instead of reading it twice
  -- and pinning a duplicate of its bottom 24 slices. Basic storms with no
  -- structure or variation keep only their short rain-attachment column.
  if full then return {volume=texture,base=raw,dockWater=raw} end
  return {volume=texture,base=raw:sub(1,24*size)}
end
local function material(d)
  local key=(d.fantasy and 'dragon' or 'thunder')..d.variant
  if materialFailures[key] then error(materialFailures[key],0) end
  if not textures[key] then
    local ok,texture=pcall(loadMaterial,key,d.structure548 or d.sourceVariation555)
    if not ok then materialFailures[key]=tostring(texture);error(texture,0) end
    textures[key]=texture
  end
  local m=textures[key]
  if (d.structure548 or d.sourceVariation555) and not m.dockWater then
    -- The lifted shelf may dock above layer 24. Load full source bytes only
    -- when the optional shape is used; S547 retains its small base cache.
    local bytes=assert(V.mod:read('assets/organized_storms/'..key..'.r8'))
    assert(#bytes==144*144*80,'invalid S548 rain attachment source')
    m.base,m.dockWater=bytes,bytes
  end
  return m
end
local function makeResources()
  mesh=love.graphics.newMesh({{'VertexPosition','float',3}},{{-1,-1,0},{1,-1,0},{1,1,0},{-1,1,0}},'triangles','static')
  mesh:setVertexMap({1,2,3,1,3,4})
end
local function resources()
  if resourceFailure then error(resourceFailure,0) end
  if not mesh then
    local ok,err=pcall(makeResources)
    if not ok then resourceFailure=tostring(err);error(err,0) end
  end
end

-- Bilinear XY lookup at each actual GPU slice center. The source shader's
-- age offsets run in normalized forward/cross/height coordinates.
local function waterAtLayer(raw,x,z,layer,phase,d)
  local y=(layer+.5)/80
  local t=clamp((y-.12)/(.85-.12),0,1)
  x=x+.009*(math.sin(7*z+phase)+.48*math.sin(11*x-4*y+phase*.73))*t*t*(3-2*t)
  z=z+.007*math.sin(6*y+3*x-phase*.52)
  if d and d.sourceVariation555 then return d.sourceModel555.sample(raw,d.sourceVariation555,x,z,y) end
  x=clamp(x*144-.5,0,142.999)
  z=clamp(z*144-.5,0,142.999)
  local ix,iz=math.floor(x),math.floor(z)
  local fx,fz=x-ix,z-iz
  local i=(layer*144+iz)*144+ix+1
  local a,b=raw:byte(i,i+1)
  local c,e=raw:byte(i+144,i+145)
  return ((a+(b-a)*fx)*(1-fz)+(c+(e-c)*fx)*fz)/255
end
local function rainDock(d,source,phase,parcels,u,v)
  if not u then
    if not d.precipEdgeX or not d.precipEdgeZ then return nil end
    local dx,dz=d.precipEdgeX-d.x,d.precipEdgeZ-d.z
    u=.5+.5*(dx*d.vx+dz*d.vz)/d.rx
    v=.5+.5*(-dx*d.vz+dz*d.vx)/d.rz
  end
  if u<=0 or u>=1 or v<=0 or v>=1 then return nil end
  -- First contiguous low water at the existing emitter. Linear interpolation
  -- in height matches trilinear hardware sampling to the slice-center spacing.
  local prev=0
  local q=parcels and structure.parcels(d,parcels,u,v)
  local levels=d.coreTowers549 and math.ceil(80/d.parentFraction549) or 80
  for layer=0,((q or d.sourceVariation555) and levels-1 or 23) do
    local height=(layer+.5)/levels
    local parentHeight=d.coreTowers549 and height/d.parentFraction549 or height
    local water
    if parentHeight>=1 then water=0
    elseif q then water=structure.queryLow(source.dockWater,d,u,v,parentHeight,phase,q)
    else water=waterAtLayer(d.sourceVariation555 and source.dockWater or source.base,u,v,layer,phase,d)*d.lifeScale end
    if d.coreTowers549 then water=max(water,cores.water(d,u,v,height)) end
    if water>=.045 then
      local fraction=(.045-prev)/max(.0000001,water-prev)
      return d.base+(d.top-d.base)*(layer-.5+fraction)/levels
    end
    prev=water
  end
end

-- WorldLightning runs after cloud submission. Search only the density program
-- that succeeded for this exact owner on this tick. Test the original impact
-- column first, then nearby water, without moving a validated terrain target.
-- The CPU probes use the same S548 parcels, S555 variation and S549 towers as
-- the shader and precipitation roof. No voxel readback or frame history.
local function electricalColumn(d,u,v,minY)
  local packet=d._strikeMaterial667
  if not packet or u<=0 or v<=0 or u>=1 or v>=1 then return end
  local q=structure.parcels(d,packet.parcels,u,v)
  local best,height=.045
  for i=1,40 do
    local h=(i-.5)/40
    local y=d.base+(d.top-d.base)*h
    if y>=minY then
      local rho=cores.water(d,u,v,h)
      local parent=h/d.parentFraction549
      if parent<1 then
        rho=max(rho,structure.queryLow(packet.bytes,d,u,v,parent,packet.phase,q))
      end
      if rho>best then best,height=rho,y end
      if best>=.36 then break end
    end
  end
  return height,best
end
function M.strikeSource667(c,mapId,x,z,minY)
  local d
  for _,owner in ipairs(M.last.owners or {}) do
    if owner.id==c.id and owner.sourceKey==c.sourceKey and owner.seed==Cells.cloudSeed(c)
        and owner.weather==c.weather and owner.age==c.age and owner.wx==c.x and owner.wz==c.z then
      d=owner;break
    end
  end
  if not (d and d._strikeMaterial667 and M.last.claimed[d.key]) then return end
  local wx,wz=World.toWorld(x,z,mapId)
  local dx,dz=wx-c.x,wz-c.z
  local along,cross=dx*d.vx+dz*d.vz,-dx*d.vz+dz*d.vx
  for ring=0,4 do
    local radius=ring==0 and 0 or 32*2^(ring-1)
    for j=0,(ring==0 and 0 or 7) do
      local a=j*math.pi*.25
      local ax,az=radius*math.cos(a),radius*math.sin(a)
      local u,v=.5+.5*(along+ax)/d.rx,.5+.5*(cross+az)/d.rz
      local y,rho=electricalColumn(d,u,v,minY)
      if y then
        return {x=x+d.vx*ax-d.vz*az,y=y,z=z+d.vz*ax+d.vx*az,
          key=d.key,sourceKey=d.sourceKey,water=rho,cell=c,mapId=mapId}
      end
    end
  end
end
function M.observeLocalBolt667(source,bolt)
  local c=source.cell
  local previous=localFlashes[c]
  local power=clamp(bolt.power,0,1)
  if previous and previous.age==c.age and previous.power>=power then return end
  local wx,wz=World.toWorld(source.x,source.z,source.mapId)
  localFlashes[c]={x=wx,z=wz,y=source.y,power=power,age=c.age,duration=bolt.life}
end
local Light=V.require('WeatherLightingState')
local Incident=V.require('CloudIllumination533')
local Sky=V.require('CloudIllumination536')
local canopy553
local canopyVariants553={}
local canopyFailures553={}
local function selectCanopy553(original,d)
  local variant=canopyVariants553[original]
  if not variant and not canopyFailures553[original] then
    local ok,result=pcall(function()
      return newStructuredShader549(canopy553.apply(adaptiveSources549[original] or program))
    end)
    if ok then
      variant=result
      canopyVariants553[original]=variant
    else
      canopyFailures553[original]=tostring(result)
    end
  end
  if not variant then d.lightError553=canopyFailures553[original];return original end
  d.lightTransport553='directional-two-stream'
  return variant
end
-- Keep the S553 program available when a platform cannot compile the
-- optional integration. Variants are bounded by the three material programs.
local reuseVariants554={}
local reuseFailure554={}
local function selectReuse554(original,d)
  local variant=reuseVariants554[original]
  if not variant and not reuseFailure554[original] then
    local ok,result=pcall(function()
      local reuse=V.require('StormDiffuseReuse554')
      return newStructuredShader549(reuse.apply(assert(adaptiveSources549[original])))
    end)
    if ok then
      variant=result
      reuseVariants554[original]=variant
    else
      reuseFailure554[original]=tostring(result)
    end
  end
  if not variant then d.lightReuseError554=reuseFailure554[original];return original end
  d.lightReuse554='paired-diffuse'
  return variant
end
-- One optional program for each existing body/lighting program. Storms share
-- these programs and their four base textures; only formation uniforms differ.
local variedPrograms555,variationErrors555={},{}
local variation555
local function sourceProgram555(original,d)
  if variationErrors555[original] then d.sourceVariationError555=variationErrors555[original];return original end
  local variant=variedPrograms555[original]
  if not variant then
    local ok,result=pcall(function()
      variation555=variation555 or V.require('StormSourceVariation555')
      return newStructuredShader549(variation555.apply(adaptiveSources549[original] or program))
    end)
    if not ok then
      variationErrors555[original]=tostring(result);d.sourceVariationError555=tostring(result);return original
    end
    variant=result;variedPrograms555[original]=variant
  end
  d.sourceModel555=variation555
  d.sourceVariation555=variation555.coefficients(d.seed,d.weather,d.sourceShear)
  return variant
end
-- An unsupported final combination still gets the original per-feature
-- fallback sequence, including the matching owner, rain and receiver state.
local baseFailure700
local function compatibility700(d,lights)
  if baseFailure700 then error(baseFailure700,0) end
  if not shader then
    local ok,result=pcall(love.graphics.newShader,program)
    if not ok then baseFailure700=tostring(result);error(result,0) end
    shader=result
  end
  local sh=shader
  local parcelOwner
  if d.structure548 then
    if not shapedShader and not structureError then
      local ok,result=pcall(function()
        structure=V.require('StormStructure548')
        local sky=V.require('StormSkyTransport548')
        local candidate=newStructuredShader549(sky.apply(structure.apply(program)))
        structure.material()
        return candidate
      end)
      if ok then shapedShader=result else structureError=tostring(result) end
    end
    if not shapedShader then
      -- Keep S547's source visible if a GPU rejects the optional program.
      d.structure548=false;d.structureError=structureError
    else
      sh=shapedShader
      parcelOwner=structure.owner(d)
      if d.coreTowers549 and not coreShader and not coreFailure then
        local ok,result=pcall(function()
          local sky=V.require('StormSkyTransport548')
          local source=cores.apply(sky.apply(structure.apply(program)))
          local compiled=newStructuredShader549(source)
          cores.material()
          return compiled
        end)
        if ok then coreShader=result else coreFailure=tostring(result) end
      end
      if d.coreTowers549 and coreShader then sh=coreShader end
    end
  end
  if d.coreTowers549 and (sh~=coreShader or not d.structure548) then
    d.top=d.parentTop549; d.coreTowers549=false; d.coreError549=coreFailure or structureError
    d.evolution667=nil
  end
  if d.evolution667 then
    if not evolvingShader and not evolvingFailure then
      local ok,result=pcall(function()
        local sky=V.require('StormSkyTransport548')
        return newStructuredShader549(cores.apply(sky.apply(structure.apply(program)),true))
      end)
      if ok then evolvingShader=result else evolvingFailure=tostring(result) end
    end
    if evolvingShader then sh=evolvingShader
    else d.evolution667=nil;d.evolutionError667=evolvingFailure end
  end
  -- Every organized owner uses the same radiance and display pipeline.
  -- Filtering again by weather left moving thundersnow and primal rain in
  -- linear light on legacy framebuffers, including their attached shafts.
  -- Sky lobes only exist when Storm Appearance and Storm Sky and Rain are on.
  if lights.skyLobes553 then
    sh=selectCanopy553(sh,d)
    if d.lightTransport553 and lights.reuse554 then sh=selectReuse554(sh,d) end
  end
  -- S549 shader selection ends here. All material and lighting uniforms follow.
  if lights.varied555 then sh=sourceProgram555(sh,d) end
  return sh,parcelOwner
end

-- Compose before compiling. The intermediate shapes and light models are
-- source transformations, not draw calls. Keep the native density source for
-- shadow receivers and for the existing adaptive-interior selector.
local programs700={}
local function compose700(body,lighting,varied)
  local source=program
  if body>0 then
    structure=structure or V.require('StormStructure548')
    local sky=V.require('StormSkyTransport548')
    source=sky.apply(structure.apply(source))
    structure.material()
    if body>=2 then
      source=cores.apply(source,body==3)
      cores.material()
    end
  end
  if lighting>0 then
    source=canopy553.apply(source)
    if lighting==2 then source=V.require('StormDiffuseReuse554').apply(source) end
  end
  if varied then
    variation555=variation555 or V.require('StormSourceVariation555')
    source=variation555.apply(source)
  end
  return newStructuredShader549(source)
end
local function select700(d,lights)
  local body=d.structure548 and (d.coreTowers549 and (d.evolution667 and 3 or 2) or 1) or 0
  local lighting=lights.skyLobes553 and (lights.reuse554 and 2 or 1) or 0
  local key=body+4*lighting+(lights.varied555 and 12 or 0)
  if key==0 or (d.coreTowers549 and body<2) or (d.evolution667 and body~=3) then
    return compatibility700(d,lights)
  end
  local compiled=programs700[key]
  if compiled==nil then
    local ok,result=pcall(compose700,body,lighting,lights.varied555)
    compiled=ok and result or false
    programs700[key]=compiled
  end
  if not compiled then return compatibility700(d,lights) end
  -- Only the shader is shared. Rebuild parcel and variation coefficients
  -- for this owner even when another storm drew the same program earlier.
  local parcelOwner
  if body>0 then parcelOwner=structure.owner(d) end
  if lighting>0 then d.lightTransport553='directional-two-stream' end
  if lighting==2 then d.lightReuse554='paired-diffuse' end
  if lights.varied555 then
    d.sourceModel555=variation555
    d.sourceVariation555=variation555.coefficients(d.seed,d.weather,d.sourceShear)
  end
  return compiled,parcelOwner
end
-- The cloud, rainfall and lightning must be live at first contact. On
-- cold regional programs stagger the optional shaft and terrain passes.
-- Existing ground shadow owners stay active until their replacement draws.
-- Use rendering frames, not owner count or simulation time. A camera turn,
-- quality edit or cloud toggle must never restart a warm program.
local birth723=setmetatable({},{__mode='k'})
local frame723=0
local function drawVolume(voxel,d,rays,lights,cell,receiverPackets)
  resources()
  local sh,parcelOwner=select700(d,lights)
  local densityProgram=sh
  if d.structure548 then
    d.quality721=V.require('Quality').tier()
    sh=selectAdaptive549(sh,voxel,d)
  end
  -- Owners can change distance, tier or render target between draws. A
  -- native draw must not sample a prior owner's low-resolution volume.
  if d.economy549~='adaptive-interior' and d.economy549~='half-volume' and sh:hasUniform('resolve549') then
    sh:send('resolve549',0)
  end
  local age723=2
  if not M.qaOmit and not M.qaFullReceiver then
    local birth=birth723[sh]
    if not birth then
      local regional=d.economy549=='adaptive-interior' or d.economy549=='half-volume'
      birth=regional and frame723 or frame723-2
      birth723[sh]=birth
    end
    age723=frame723-birth
  end
  local range=rangePrograms687[sh]
  if range then
    -- Reset even on a near draw. Different owners reuse the same shader.
    d.pairFraction687=(M.economyMode=='on' and d.flash<=.0001)
      and range.pairFraction687(d,voxel.eye) or 0
    -- Preserve the original extinction integrals. In the economy pass,
    -- shade adjacent intervals together at their absorption centroid.
    -- A weak tail of a flash must not double the whole sky workload.
    -- Keep unpaired scattering near the strike at high tiers.
    if d.economy549=='half-volume' then
      d.pairFraction687=math.max(d.pairFraction687,d.quality721=='medium' and .5 or 1)
    end
    sh:send('pairFraction687',d.pairFraction687)
  end
  if d.sourceVariation555 then variation555.send(sh,d.sourceVariation555) end
  if d.lightTransport553 then
    sh:send('skyLobes553',unpack(lights.skyLobes553))
    if sh:hasUniform('skyCount721') then sh:send('skyCount721',6) end
  end
  if d.coreTowers549 then cores.send(sh,d) end
  if parcelOwner then
    sh:send('rollMaterial',structure.material());sh:send('parcelOwner',parcelOwner);sh:send('liftRoot',d.liftRoot)
  end
  local source=material(d)
  local phase=d.age*.018+(d.seed%211)/54
  d.precipDockY=rainDock(d,source,phase,parcelOwner)
  if age723>=1 and d.precipRadiusX550 and cell and d.shaftVisible550 and not M.qaOmit then
    if not fallstreaks and not fallstreakFailure then
      local ok,result=pcall(V.require,'StormFallstreaks550')
      if ok then fallstreaks=result else fallstreakFailure=tostring(result) end
    end
    if fallstreaks then
      local g=love.graphics
      g.push('all')
      local ok,why=pcall(function()
        if d.shaftScissor550 then g.intersectScissor(unpack(d.shaftScissor550)) end
        fallstreaks.draw(voxel,d,cell,rays,lights,mesh,function(u,v)
          return rainDock(d,source,phase,parcelOwner,u,v)
        end)
      end)
      g.pop()
      if not ok then d.shaftError550=tostring(why) end
    else d.shaftError550=fallstreakFailure end
  end
  local halfY=(d.top-d.base)*.5
  local fX,fZ=d.strikeX and d.strikeX-d.x or 0,d.strikeZ and d.strikeZ-d.z or 0
  sh:send('water',source.volume);sh:send('eye',voxel.eye)
  sh:send('origin',{d.x,d.base+halfY,d.z});sh:send('halfSize',{d.rx,d.rz,halfY});sh:send('heading',{d.vx,d.vz})
  sh:send('corner00',rays[1]);sh:send('corner10',rays[2]);sh:send('corner01',rays[3]);sh:send('corner11',rays[4])
  sh:send('sunDir',lights.sunDir);sh:send('moonDir',lights.moonDir)
  sh:send('sunRGB',lights.sunRGB);sh:send('moonRGB',lights.moonRGB);sh:send('skyRGB',lights.sky)
  sh:send('sceneExposure',lights.exposure);sh:send('airVisibility',lights.visibility)
  sh:send('flashColor',d.fantasy and {.68,.78,1.,1.} or {.81,.87,1.,0.})
  local flashHeight=d.coreTowers549 and (.375*(d.parentTop549-d.base)-halfY) or (-.25*halfY)
  if d.localFlashY667 then flashHeight=d.localFlashY667-d.base-halfY end
  sh:send('flashPoint',{d.vx*fX+d.vz*fZ,-d.vz*fX+d.vx*fZ,flashHeight,d.strikeX and d.flash or 0})
  -- Use the same first-entry ramp for the visible storm and its terrain
  -- receiver. Do not weaken the actual storm used for rain and strike tests.
  local opening=V.peek and V.peek('ClearSky688')
  local visibleLife=d.lifeScale*(opening and opening.weight() or 1)
  sh:send('life',{visibleLife,phase,d.build,d.lifeU})
  love.graphics.setColor(1,1,1,1);love.graphics.setBlendMode('alpha','alphamultiply')
  love.graphics.setDepthMode('lequal',false);love.graphics.setMeshCullMode('none')
  love.graphics.setShader(sh)
  if d.visible and not M.qaOmit then
    if d.scissor then love.graphics.intersectScissor(unpack(d.scissor)) end
    if d.economy549=='adaptive-interior' or d.economy549=='half-volume' then adaptive549.draw(sh,mesh,d)
    else love.graphics.draw(mesh) end
  end
  -- Only register material that successfully reached its native draw path.
  -- The receiver shader uses the exact non-adaptive density function and
  -- rebinds the identical owner uniforms; no rain/sky authority is changed.
  if receiverPackets and not M.qaOmit then
    if d.evolution667 then
      d._strikeMaterial667={bytes=source.dockWater,phase=phase,parcels=parcelOwner}
    end
    if age723<2 then return end
    receiverPackets[#receiverPackets+1]={owner721=d,ownerKey=d.key,native=densityProgram,source=adaptiveSources549[densityProgram] or program,
      bind=function(target)
        if d.sourceVariation555 then variation555.send(target,d.sourceVariation555) end
        if d.coreTowers549 then cores.send(target,d) end
        if parcelOwner then target:send('rollMaterial',structure.material());target:send('parcelOwner',parcelOwner);target:send('liftRoot',d.liftRoot) end
        target:send('water',source.volume)
        target:send('origin',{d.x,d.base+halfY,d.z});target:send('halfSize',{d.rx,d.rz,halfY});target:send('heading',{d.vx,d.vz})
        target:send('life',{visibleLife,phase,d.build,d.lifeU})
      end}
  end
end

-- WeatherLightingState eases Cartesian components. Keep optical distances
-- and phase angles independent of the resulting vector length. S536 has
-- already replaced both local S533 diffuse buffers, so reuse those here
-- without editing the shared sky state or allocating per storm.
local function lightDirection(dir,incident)
  local x,y,z=tonumber(dir[1]),tonumber(dir[2]),tonumber(dir[3])
  local length2=x and y and z and (x*x+y*y+z*z) or 0
  if math.abs(length2-1)<=1e-7 then return dir end
  local out=incident.diffuseRGB
  if length2>1e-12 and length2<math.huge then
    local inv=1/sqrt(length2)
    out[1],out[2],out[3]=x*inv,y*inv,z*inv
  else
    -- Opposing directions can cancel at a clock cut. A directionless
    -- source contributes no direct light, including to rain and terrain.
    out[1],out[2],out[3]=0,1,0
    local rgb=incident.directRGB
    rgb[1],rgb[2],rgb[3]=0,0,0
  end
  return out
end

function M.draw(voxel,mapId)
  local result={draws=0,visible=0,owners={},claimed={},docks={},omitted=M.qaOmit==true}
  M.last=result
  if M.mode~='on' or not voxel or not voxel.eye or not voxel.vp then return result end
  local rays=Rays.rays(voxel.vp,voxel.eye)
  if not rays then return result end
  local st=Light.peek()
  local s=Incident.resolve(st,'sun');local m=Incident.resolve(st,'moon')
  local k=s and Sky.correct(st,s)
  if not(s and m and k) then return result end
  local lights={sunRGB=s.directRGB,moonRGB=m.directRGB,sky=k.diffuseRGB,
    sunDir=lightDirection(st.sunDirection,s),moonDir=lightDirection(st.moonDirection,m),
    exposure=clamp(tonumber(st.skyExposure) or 1,.35,1.6),visibility=12000*clamp(tonumber(st.atmosphericVisibility) or 1,.30,1)}
  if M.stormAppearanceMode=='on' and V.require('Settings').get('s553StormLightFoot')=='on' then
    canopy553=canopy553 or V.require('StormCanopyLight553')
    lights.skyLobes553=canopy553.sampleSky(st,k.diffuseRGB,Light)
    lights.reuse554=V.require('Settings').get('s554StormLightReuse')=='on'
  end
  lights.varied555=V.require('Settings').get('frontCloudVariation555')=='on'
  result.lighting=lights
  local appearanceOwners=M.stormAppearanceMode=='on' and {} or nil
  frame723=frame723+1
  local receiverPackets={}
  for _,c in ipairs(Cells.cells()) do
    local d=M.describe(c,mapId)
    if d then
      local dx,dz=d.x-voxel.eye[1],d.z-voxel.eye[3]
      d.range=sqrt(dx*dx+dz*dz)
      if d.range<max(d.rx,d.rz)+16000 then
        result.owners[#result.owners+1]=d
        if appearanceOwners then appearanceOwners[d]=c end
      end
    end
  end
  table.sort(result.owners,function(a,b)if a.range==b.range then return a.key<b.key end return a.range>b.range end)
  local g=love.graphics
  local bound=g.getCanvas()
  local canvas=type(bound)=='table' and (bound[1] or bound.color) or bound
  if type(canvas)=='table' then canvas=canvas[1] end
  local width,height
  if canvas and canvas.getDimensions then width,height=canvas:getDimensions()
  elseif not bound then width,height=g.getDimensions() end
  local rx,ry,rz=0,0,0
  for _,r in ipairs(rays) do rx=rx+r[1];ry=ry+r[2];rz=rz+r[3] end
  for _,d in ipairs(result.owners) do
    -- The eight oriented AABB corners are behind the eye if even the
    -- furthest corner has negative forward projection. Near-plane crossings
    -- keep the full receiver; the shader intersects the true volume.
    local heightHalf=(d.top-d.base)*.5
    local support=math.abs(rx*d.vx+rz*d.vz)*d.rx+math.abs(-rx*d.vz+rz*d.vx)*d.rz+math.abs(ry)*heightHalf
    local forward=(d.x-voxel.eye[1])*rx+(d.base+heightHalf-voxel.eye[2])*ry+(d.z-voxel.eye[3])*rz
    d.visible=forward+support>0
    if d.visible and width and height and g.intersectScissor and not M.qaFullReceiver then
      d.scissor=Rays.screenBounds(voxel.eye,rays,{center={d.x,d.z},forward={d.vx,d.vz},cross={-d.vz,d.vx},
        radii={d.rx,d.rz},height={d.base,d.top}},width,height)
      d.visible=not d.scissor or (d.scissor[3]>0 and d.scissor[4]>0)
    end
    if appearanceOwners then
      -- A low camera can see the rain below a cloud that is itself outside
      -- the viewport. Test the separate finite precipitation volume as well.
      d.shaftVisible550=true
      if width and height and g.intersectScissor and not M.qaFullReceiver then
        d.shaftScissor550=Rays.screenBounds(voxel.eye,rays,{center={d.x,d.z},forward={d.vx,d.vz},cross={-d.vz,d.vx},
          radii={1.15*d.precipRadiusX550,1.15*d.precipRadiusZ550},height={0,d.parentTop549 or d.top}},width,height)
        local sc=d.shaftScissor550
        d.shaftVisible550=not sc or (sc[3]>0 and sc[4]>0)
      end
    end
    g.push('all')
    local ok,err=pcall(drawVolume,voxel,d,rays,lights,appearanceOwners and appearanceOwners[d],receiverPackets)
    g.pop()
    if ok then
      result.claimed[d.key]=true
      result.docks[d.key]=d.precipDockY
      if d.visible then result.visible=result.visible+1 end
      if d.visible and not M.qaOmit then result.draws=result.draws+1 end
    else
      result.error=tostring(err)
      if M.lastError~=result.error then M.lastError=result.error;print('[WX-S547]',result.error) end
    end
  end
  if #receiverPackets>0 then
    local a=V.require('DramalessAtmos')
    local terrain=a._wxReceiverTerrain566
    local _,_,currentMap=World.currentOrigin()
    local expectedMap=mapId or currentMap
    if terrain and terrain.epoch==a._waterFrame and tostring(terrain.map)==tostring(expectedMap) then
      local receiver=V.require('StormGroundDiffuse568')
      local ok,report=pcall(receiver.draw,voxel,lights,receiverPackets,terrain)
      result.ground566=ok and report or {applied=false,error=tostring(report)}
    else result.ground566={applied=false,reason='no-current-terrain',terrainMap=tostring(terrain and terrain.map),mapId=tostring(mapId),currentMap=tostring(currentMap),terrainEpoch=tostring(terrain and terrain.epoch),renderEpoch=tostring(a._waterFrame),capturePending=tostring(a._wxReceiverCapture566)} end
  end
  return result
end
-- Legacy shield bridges and detached ice fragments can outlive the source
-- StormCell. Retain a presentation claim only while its exact ID:seed still
-- exists in one of those registries. A live source whose new material failed
-- always regains the original presentation immediately.
local managed={}
function M.legacyClaims(current,clouds,keyFor,shieldCache,catalog)
  local live,present,claims={},{},{}
  for _,cell in ipairs(Cells.cells()) do live[ownerKey(cell)]=true end
  for _,row in ipairs(clouds or {}) do
    if row._frontCloud then present[keyFor(row)]=true end
  end
  for key in pairs(current) do managed[key]=true;claims[key]=true end
  for key in pairs(managed) do
    if not current[key] then
      if not live[key] and (present[key] or (shieldCache and shieldCache[key]) or (catalog and catalog[key])) then
        claims[key]=true
      else
        managed[key]=nil
      end
    end
  end
  -- Only presentation snapshots are cleared. The catalog, its simulation
  -- fragments and their real physical lifetime continue unmodified.
  if shieldCache then for key in pairs(claims) do shieldCache[key]=nil end end
  return claims
end

function M.disable()
  managed={}
  localFlashes=setmetatable({},{__mode='k'})
  M.mode='off'
  M.last={draws=0,visible=0,owners={},claimed={},docks={}}
end
return M
