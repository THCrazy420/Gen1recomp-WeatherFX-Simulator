-- World-space hydrometeors for the four storm types that own a volumetric cloud.
-- Each finite column is sampled against the physical wet footprint AND the
-- source cloud's lower condensate. The ordinary near-field particle pass owns
-- terrain, impacts and close drops. This pass integrates the unresolved veil.
local V=...
local Cells=V.require('StormCells')
local Settings=V.require('Settings')
local Config=V.require('Config')
local Types=V.require('Types')
local Ownership=V.require('RendererOwnership')
local M={}
local profiles={
  STORM={name='convective-rain',kind=0},
  HEAVY_RAIN={name='primal-deluge',kind=1},
  THUNDERSNOW={name='electrified-snow',kind=2},
  DRAGONSTORM={name='dragon-mixed-phase',kind=3},
}
local grids=setmetatable({},{__mode='k'})
local shader,failure,sectionShader,sectionFailure,passageModel
local footShader,footFailure
local footGrids=setmetatable({},{__mode='k'})
local thunderPassage
local side=25
local extent=1.15
local function clamp(x,a,b)return math.min(b,math.max(a,x))end
local function smooth(a,b,x)
  x=clamp((x-a)/(b-a),0,1)
  return x*x*(3-2*x)
end

-- RGBA encodes flux, flux-weighted cloud base, precipitation concentration
-- and the local electrical footprint. Premultiplication avoids interpolating
-- a valid wet roof toward the ground at the edge of a dry texel.
-- S567: use the actual highest accepted condensate roof, including regional
-- towers above the parent shield. Quantize only after collecting all columns.
-- Prefer floating-point storage when advertised by the native renderer; retain
-- the same decoded height contract on old RGBA8-only devices.
local floatRoofUnavailable=false
local function roofAtlas(size,rows,highest)
  local scale=math.max(1,highest)
  local formats=love.graphics.getImageFormats and love.graphics.getImageFormats() or {}
  local data
  if formats.rgba16f and not floatRoofUnavailable then
    local ok,v=pcall(love.image.newImageData,size,size,'rgba16f')
    if ok then data=v else floatRoofUnavailable=true end
  end
  data=data or love.image.newImageData(size,size,'rgba8')
  local i0,j0,i1,j1=size,size,-1,-1
  -- Keep one flat staging array per build instead of a table per texel.
  for k=1,#rows,6 do
    local x,y,flux=rows[k],rows[k+1],rows[k+2]
    data:setPixel(x,y,flux,flux*clamp(rows[k+3]/scale,0,1),rows[k+4],rows[k+5])
    i0,j0=math.min(i0,x),math.min(j0,y)
    i1,j1=math.max(i1,x),math.max(j1,y)
  end
  -- The atlas starts cleared and only rows above can contain material.
  -- Keep one full empty texel beyond each occupied cell for bilinear taps.
  local step=2/size
  return data,scale,{(i0-1)*step-1,(j0-1)*step-1,(i1+2)*step-1,(j1+2)*step-1}
end
local function grid(d,cell,dock,passage)
  local rows={}
  local sample={}
  local sections=passage and d.weather=='DRAGONSTORM' and love.image.newImageData(side,side,'rgba8')
  local weights={}
  local liquidCount,iceCount,peakLiquid,peakIce=0,0,0,0
  local n,hi,peak=0,0,0
  local rx,rz=d.precipRadiusX550,d.precipRadiusZ550
  local maturity=Cells.precipMaturity(cell)
  local maxFlux=math.max(.0001,d.amp*d.precipMaturity)
  for j=0,side-1 do
    local az=(((j+.5)/side)*2-1)*extent*rz
    for i=0,side-1 do
      local ax=(((i+.5)/side)*2-1)*extent*rx
      local dx,dz=d.vx*ax-d.vz*az,d.vz*ax+d.vx*az
      local wx,wz=cell.x+dx,cell.z+dz
      Cells.wetFieldInto702(cell,wx,wz,sample,maturity,passage)
      local wet=sample.precip or 0
      if wet>.012 and passage and not sections then
        -- S552 has a single liquid phase. Bake the actual local share into
        -- the existing flux/base texture; no second grid or sampler is needed.
        wet=passage.sampleInto(cell,wx,wz,weights,sample,true)
      end
      local top=wet>.012 and dock(.5+.5*ax/d.rx,.5+.5*az/d.rz)
      if top and top>2 then
        local normalized=clamp(wet/maxFlux,0,1)
        local support=normalized*smooth(.012,.045,normalized)
        -- A free slot is zero in a new ImageData. Refill always uses a fresh
        -- buffer so a shrinking storm leaves no stale wet columns behind.
        local k=n*6
        rows[k+1],rows[k+2],rows[k+3]=i,j,support
        rows[k+4],rows[k+5],rows[k+6]=top,support*(sample.rainFootprint or 0),support*(sample.electricalFootprint or 0)
        if sections then
          local q=passage.sampleInto(cell,wx,wz,weights,sample)
          if q then
            -- Filter mixing ratios in proportion to local condensate. A
            -- neighboring dry texel has no phase to contribute to the mix.
            sections:setPixel(i,j,support*q.liquid,support*q.ice,support*q.wind,support)
            if q.liquid>q.ice then liquidCount=liquidCount+1
            elseif q.ice>q.liquid then iceCount=iceCount+1 end
            peakLiquid=math.max(peakLiquid,wet*q.liquid)
            peakIce=math.max(peakIce,wet*q.ice)
          end
        end
        hi=math.max(hi,top);peak=math.max(peak,wet);n=n+1
      end
    end
  end
  local data,scale,bounds=roofAtlas(side,rows,hi)
  return data,n,hi,peak,scale,sections,liquidCount,iceCount,peakLiquid,peakIce,bounds
end

local function upload(pixels,image)
  -- A failed floating-point upload must not drop precipitation. Re-encode
  -- the SAME premultiplied channels as RGBA8, keeping their measured scale.
  local function put(data,old)
    if old and old:getFormat()==data:getFormat() then old:replacePixels(data);return old end
    local tex=love.graphics.newImage(data,{linear=true,mipmaps=false})
    tex:setFilter('linear','linear')
    if old then old:release() end
    return tex
  end
  local ok,result=pcall(put,pixels,image)
  if not ok and pixels:getFormat()=='rgba16f' then
    floatRoofUnavailable=true
    local w,h=pixels:getDimensions();local fallback=love.image.newImageData(w,h,'rgba8')
    for y=0,h-1 do for x=0,w-1 do fallback:setPixel(x,y,pixels:getPixel(x,y)) end end
    ok,result=pcall(put,fallback,image);fallback:release()
  end
  pixels:release()
  if not ok then error(result,0) end
  return result
end

-- Two endpoint fluxes share a single cloud-docked atlas. R is the source
-- supply at the roof, G its premultiplied height, B the measured wet-ground
-- flux. A remains the premultiplied electrical footprint. Separate cache
-- ownership lets switching optics never reuse the wrong atlas layout.
local function cacheMatches(old,d,passage,bands)
  -- The age window smooths ordinary motion only. A changed density program,
  -- material variant, or phase recipe invalidates its rain roof immediately.
  return old and old.bands==bands and old.seed==d.seed and old.weather==d.weather and old.variant==d.variant
    and old.shaped==(d.structure548==true) and old.towers==(d.coreTowers549==true)
    and old.varied==(d.sourceVariation555~=nil) and old.passage==passage
    and d.age>=old.age and d.age-old.age<2
end
local function footMaterial(d,cell,dock,passage)
  local old=footGrids[cell]
  local bands=Cells.rainbands667(cell)
  if cacheMatches(old,d,passage,bands) then return old end
  local size=41
  local rows={}
  local sample,weights={},{}
  local maxFlux=math.max(.0001,d.amp*d.precipMaturity)
  local maturity=Cells.precipMaturity(cell)
  local n,surface,virga,hi,peak=0,0,0,0,0
  for j=0,size-1 do
    local az=(((j+.5)/size)*2-1)*extent*d.precipRadiusZ550
    for i=0,size-1 do
      local ax=(((i+.5)/size)*2-1)*extent*d.precipRadiusX550
      local x=cell.x+d.vx*ax-d.vz*az
      local z=cell.z+d.vz*ax+d.vx*az
      Cells.wetFieldInto702(cell,x,z,sample,maturity,true)
      -- Neither the liquid share nor the aloft supply can exceed the
      -- storm's precipitation. Never use scratch fields at a dry point.
      local ground=sample.precip>.008 and passage.sampleInto(cell,x,z,weights,sample,true) or 0
      -- Falling water aloft can survive in a column whose surface has
      -- cleared. Require actual cell precipitation, its precipitation
      -- lobe/downdraft, and real condensate over the same location.
      local origin=sample.precip>.008 and sample.precip*math.max(sample.downdraft,sample.rainFootprint)*(1-sample.clearSlot) or 0
      local supply=math.max(ground,origin)
      local roof=supply>.008 and dock(.5+.5*ax/d.rx,.5+.5*az/d.rz)
      if roof and roof>2 then
        local raw=clamp(supply/maxFlux,0,1)
        local contact=ground>.008 and math.min(raw,ground/maxFlux) or 0
        local k=n*6
        rows[k+1],rows[k+2],rows[k+3]=i,j,raw
        rows[k+4],rows[k+5],rows[k+6]=roof,contact,raw*sample.electricalFootprint
        n=n+1;hi=math.max(hi,roof);peak=math.max(peak,ground)
        if contact>0 then surface=surface+1 else virga=virga+1 end
      end
    end
  end
  local pixels,scale,bounds=roofAtlas(size,rows,hi)
  local rec={image=upload(pixels,old and old.image),n=n,hi=hi,peak=peak,scale=scale,bands=bands,bounds=bounds,
    seed=d.seed,weather=d.weather,variant=d.variant,varied=d.sourceVariation555~=nil,
    shaped=d.structure548==true,towers=d.coreTowers549==true,passage=passage,age=d.age,surface=surface,virga=virga}
  footGrids[cell]=rec
  return rec
end

local function material(d,cell,dock,passage)
  local old=grids[cell]
  local shaped=d.structure548==true
  local towers=d.coreTowers549==true
  local bands=Cells.rainbands667(cell)
  if cacheMatches(old,d,passage,bands) then return old end
  local pixels,n,hi,peak,scale,sections,liquid,ice,peakLiquid,peakIce,bounds=grid(d,cell,dock,passage)
  local image=upload(pixels,old and old.image)
  local phaseImage=old and old.phaseImage
  if sections then phaseImage=upload(sections,phaseImage) end
  local rec={image=image,n=n,hi=hi,peak=peak,scale=scale,age=d.age,shaped=shaped,towers=towers,seed=d.seed,bands=bands,bounds=bounds,
    weather=d.weather,variant=d.variant,varied=d.sourceVariation555~=nil,
    passage=passage,phaseImage=phaseImage,liquid=liquid,ice=ice,peakLiquid=peakLiquid,peakIce=peakIce}
  grids[cell]=rec
  return rec
end

local source=[[
#pragma language glsl3
varying vec2 rayUV;
#ifdef VERTEX
vec4 position(mat4 vp,vec4 p) {
    rayUV=.5*p.xy+.5;
    return vec4(p.xy,.999999,1.);
}
#endif
#ifdef PIXEL
uniform Image sourceGrid;
#ifdef DRAGON_PASSAGE
uniform Image sectionGrid;
#endif
uniform vec3 eye,corner00,corner10,corner01,corner11;
uniform vec2 center,heading,radius;
uniform vec4 wetBounds687;
uniform vec4 field; // physical water flux, vertical normalization, maximum roof, profile
uniform vec4 phase; // elapsed time, storm seed phase, rain amount, snow amount
uniform vec4 discharge; // strike XY in storm basis, emission, horizontal wind response
uniform vec3 sunDir,moonDir,sunRGB,moonRGB,skyRGB;
uniform float exposure,visibility;
uniform bool encodeDisplay556;
float square(float x){return x*x;}
float lobes(vec2 p){
    // Several incommensurate spatial scales break a continuous shaft into
    // non-periodic looking sheets. All coordinates are attached to its source.
    return .46*sin(p.x+1.9*sin(.51*p.y))+.29*sin(p.y-.60*p.x+.75*sin(.71*p.x))+
           .16*sin(2.3*p.x+1.52*p.y)+.09*sin(4.1*p.y-3.18*p.x);
}
vec4 effect(vec4 color,Image unused,vec2 uv,vec2 sc){
    vec3 ray=normalize(mix(mix(corner00,corner10,rayUV.x),mix(corner01,corner11,rayUV.x),rayUV.y));
    vec2 diff=eye.xz-center, crossAxis=vec2(-heading.y,heading.x);
    vec3 o=vec3(dot(diff,heading),dot(diff,crossAxis),eye.y);
    vec3 rd=vec3(dot(ray.xz,heading),dot(ray.xz,crossAxis),ray.y);
    vec3 safeDir=mix(vec3(1.e-7),rd,greaterThan(abs(rd),vec3(1.e-7)));
    vec3 a=(vec3(-radius,.7)-o)/safeDir, b=(vec3(radius,field.z+2.)-o)/safeDir;
    vec3 lo=min(a,b),hi=max(a,b);
    float nearT=max(0.,max(max(lo.x,lo.y),lo.z));
    float farT=min(min(hi.x,hi.y),hi.z);
    if(farT<=max(nearT,32.)) discard;
    // Skip complete empty intervals without changing the sample lattice.
    vec2 u=(wetBounds687.xy*radius-o.xy)/safeDir.xy;
    vec2 v=(wetBounds687.zw*radius-o.xy)/safeDir.xy;
    vec2 first=min(u,v),last=max(u,v);
    float startT=max(max(nearT,32.),max(first.x,first.y));
    float endT=min(farT,min(last.x,last.y));
    if(endT<=startT) discard;
    // S687. Distance to the ray's entry face keeps the approaching edge at
    // full detail. Preserve coverage across long chords of the storm atlas.
    // The 41-cell storm grid can carry a much narrower wet/virga boundary.
    float span=farT-nearT;
#ifdef GROUND_SHAFT
    const float halfGrid=20.5;
#else
    const float halfGrid=12.5;
#endif
    vec2 cells=abs(rd.xy)*span*halfGrid/radius;
    float count=mix(32.,max(24.,min(32.,.70*max(cells.x,cells.y))),smoothstep(320.,3100.,nearT));
    float stride=span/count;
    float trans=1.;vec3 scatter=vec3(0.);
    float sunPhase=.45+.65*pow(max(0.,dot(ray,sunDir)),3.);
    float moonPhase=.45+.65*pow(max(0.,dot(ray,moonDir)),3.);
    vec3 direct=sunRGB*sunPhase+moonRGB*moonPhase;
    float kind=field.w;
    // A fractional last interval grows from zero as the shaft approaches.
    float stop=min(count,(endT-nearT)/stride);
    for(int k=int((startT-nearT)/stride);k<32;k++){
      if(float(k)>=stop) break;
      float width=min(1.,count-float(k));
      float depth=width*stride;
      float t=nearT+(float(k)+.5*width)*stride;
      vec3 p=o+rd*t;
      vec2 n=p.xy/radius;
      vec4 packet=Texel(sourceGrid,.5+.5*n);
      if(packet.r<.012) continue;
      float roof=field.y*packet.g/packet.r;
      float h=p.z/max(1.,roof);
      if(h>=1.) continue;
      float below=1.-h;
      float core=clamp(packet.b/packet.r,0.,1.);
      vec2 id=vec2(phase.y*.83,phase.y*1.62);
      // Coarse rolling curtains move with slower ice, narrow rain filaments
      // comb downwind while falling. Movement bends the material WITHIN the
      // measured wet support; it cannot create a second player-weather map.
      vec2 rainPos=n*vec2(8.5,16.8)+id;
      float wind=discharge.w;
#ifdef DRAGON_PASSAGE
      vec4 sectionSample=Texel(sectionGrid,.5+.5*n);
      vec3 section=sectionSample.rgb/max(.004,sectionSample.a);
      wind*=section.b;
#endif
#ifdef GROUND_SHAFT
      // Mean launch velocity and gravity of the physical STORM drops. The
      // descent time, rather than regional radius, sets the downwind lean.
      float drop=max(0.,roof-p.z);
      float initial=138.*(.80+.28*clamp(field.x*packet.r,0.,1.));
      float fallTime=2.*drop/(initial+sqrt(initial*initial+44.*drop));
      rainPos.x-=8.5*17.*wind*fallTime/radius.x;
      rainPos.y+=.44*sin(rainPos.x*.56+phase.y);
#else
      rainPos.x-=wind*below*(.86+.52*core);
      rainPos.y+=.44*sin(rainPos.x*.56+phase.y)+wind*below*.25;
#endif
      float rainsheet=smoothstep(-.49,.56,lobes(rainPos+vec2(.003,-.002)*phase.x*wind));
      float filaments=.55+.45*lobes(rainPos*vec2(1.4,3.7)+vec2(-.015,.011)*phase.x*wind);
      float rain=(.07+.93*rainsheet)*(.55+.45*filaments);
      float liquid=0.,ice=0.;
#ifndef GROUND_SHAFT
      float snow=0.;
      if(phase.w>0.) {
        vec2 snowPos=n*vec2(8.,5.6)+id+wind*vec2(-1.42*below,.91*below*below);
        float gust=lobes(snowPos+vec2(-.014,.009)*phase.x*wind);
        float folds=smoothstep(-.65,.61,gust+.19*sin(5.*h+snowPos.y));
        snow=.14+.86*folds;
      }
#ifdef DRAGON_PASSAGE
      // The liquid corridor has relatively continuous fall through the
      // sub-cloud layer. Slower descending ice folds and bends across it.
      liquid=section.r*(.52+.82*core)*(.42+.68*rain);
      ice=section.g*(.39+.85*snow)*(.70+.30*h);
#else
      if(kind<.5) liquid=(.18+.82*core)*rain;
      else if(kind<1.5) liquid=(.49+.66*core)*(.44+.75*rain);
      else if(kind<2.5) ice=(.40+.60*core)*snow;
      else if(kind>3.5) liquid=(.52+.69*core)*(.56+.62*rain);
      else {
        // Mixed-phase Dragon cores: a dense liquid downdraft surrounded by
        // slower ice streamers with a separate wind response under the anvil.
        liquid=(.20+.93*core)*rain;
        ice=(.14+.65*(1.-core))*snow*(.38+.62*h);
      }
#endif
      liquid*=phase.z;ice*=phase.w;
#else
      // The optical path between supply aloft and remaining rain on the
      // surface follows a falling sheet. Evaporating drops lose squared
      // radius along their fall; for similar drops, volume flux scales
      // with radius cubed. Ground extinction therefore constrains the
      // complete vertical interpolation instead of slicing all thin shafts
      // at one common horizontal level.
      float supply=field.x*packet.r, ground=field.x*packet.b;
      float survival=clamp(ground/max(.0001,supply),0.,1.)*smoothstep(.008,.024,ground);
      float contactArea=pow(survival,2./3.);
      float fall=clamp(1.-h,0.,1.);
      // At a truly dry foot, collapse the lightest streamers before the
      // surface. The shrinkage rate varies with the local source and
      // wind-stretched curtain. A wet column keeps its measured endpoint.
      float dry=1.-smoothstep(0.,.008,ground);
      float depletion=1.-contactArea+dry*(1.-smoothstep(.008,.23,supply)*rain);
      float area=max(0.,1.-fall*depletion);
      // STORM uses two times ordinary fall speed in the physical near pool.
      // A given liquid flux has proportionally fewer drops in flight.
      // Resolve their cross-section along the wind-blown curtains; the
      // same flux spans a weakened sheet and its stronger embedded streaks.
      liquid=phase.z*.5*area*mix(rain,1.,contactArea*rain);
      ice=0.;
#endif
      float water=liquid+ice;
      if(water<.001) continue;
      float edge=smoothstep(0.,.07,below); // taper into the sampled water roof
      // A dry outer filament can evaporate aloft. A mature core has a
      // continuous surface curtain, including its lowest few meters.
#ifdef GROUND_SHAFT
      float evaporation=1.; // endpoint-constrained drop shrinkage above owns evaporation
#else
      float virga=(1.-smoothstep(.025,.23,field.x*packet.r))*.46;
      float evaporation=1.-(1.-smoothstep(virga-.05,virga+.05,h))*smoothstep(.001,.09,virga);
#endif
      float transfer=smoothstep(32.,220.,t); // local drops own the first meters
      float tau=depth*field.x*packet.r*edge*transfer*water*evaporation*.0055;
      float alpha=1.-exp(-tau);
      float crystalline=ice/water;
      // Directional illumination uses the same incident spectrum as the cloud.
      // Dense liquid cores self-shadow; fine suspended ice scatters more sky.
      float shade=exp(-(.75+.78*core)*packet.r*(.36+.64*h));
      vec3 light=skyRGB*mix(.53,1.48,crystalline)*( .61+.39*shade)+
                 direct*mix(.33,.76,crystalline)*shade;
      if(discharge.z>.0001){
        vec2 delta=(p.xy-discharge.xy)/max(vec2(24.),radius*.22);
        float coupling=exp(-dot(delta,delta)-square((1.-h)*1.28));
        vec3 spectrum=kind==3.?vec3(.76,.66,1.):vec3(.81,.87,1.);
        light+=spectrum*(discharge.z*coupling*(.35+crystalline)*packet.a/max(.01,packet.r));
      }
      light=mix(light,skyRGB, .55*(1.-exp(-t/max(1400.,visibility))));
      scatter+=trans*alpha*light;trans*=1.-alpha;
      if(trans<.015) break;
    }
    float alpha=1.-trans;if(alpha<.001) discard;
    vec3 mapped=exposure*scatter/max(.001,alpha);
    float peak=max(mapped.r,max(mapped.g,mapped.b));
    if(peak>.72) mapped*=(.72+.255*(1.-exp(-((peak-.72)/.255))))/peak;
    if(encodeDisplay556) mapped=linearToGammaPrecise(max(mapped,vec3(0.)));
    return vec4(mapped,alpha)*color;
}
#endif
]]
function M.draw(voxel,d,cell,rays,lights,mesh,dock)
  local profile=profiles[d.weather]
  if not profile or d.precipMaturity<=.002 or not Config.visual('precipitation') or not Ownership.enabled('PRECIP') then return end
  local rain=Settings.rainIntensity()
  local snow=Settings.snowIntensity()
  if profile.kind<2 then snow=0 elseif profile.kind==2 then rain=0 end
  if rain+snow<=0 then return end
  d.appearance550=profile.name
  local sh=shader
  local passage
  if profile.kind==3 and Settings.get('stormPassage551')=='on' then
    passageModel=passageModel or V.require('StormPassage551')
    if passageModel.enabledFor(cell) then
      if not sectionShader and not sectionFailure then
        local sectionSource=source:gsub('#pragma language glsl3','#pragma language glsl3\n#define DRAGON_PASSAGE 1',1)
        local ok,result=pcall(love.graphics.newShader,sectionSource)
        if ok then sectionShader=result else sectionFailure=tostring(result) end
      end
      if sectionShader then sh=sectionShader;passage=passageModel
      else d.shaftError551=sectionFailure end
    end
  end
  if profile.kind==0 and Settings.get('stormPassage552')=='on' then
    thunderPassage=thunderPassage or V.require('StormPassage552')
    if thunderPassage.enabledFor(cell) then passage=thunderPassage end
  end
  d.groundShaft553,d.surfaceColumns553,d.cloudColumns553,d.virgaColumns553,d.shaftError553=nil,nil,nil,nil,nil
  local useFoot=profile.kind==0 and passage and Settings.get('s553StormLightFoot')=='on'
  if useFoot then
    if not footShader and not footFailure then
      local code=source:gsub('#pragma language glsl3','#pragma language glsl3\n#define GROUND_SHAFT 1',1)
      local ok,result=pcall(love.graphics.newShader,code)
      if ok then footShader=result else footFailure=tostring(result) end
    end
    if footShader then sh=footShader else useFoot=false;d.shaftError553=footFailure end
  end
  local mat
  if useFoot then
    mat=footMaterial(d,cell,dock,passage)
    d.groundShaft553=true
    d.cloudColumns553,d.surfaceColumns553,d.virgaColumns553=mat.n,mat.surface,mat.virga
  else mat=material(d,cell,dock,passage) end
  d.precipColumns550=mat.n;d.shaftMaxTop550=mat.hi;d.shaftWet550=mat.peak
  d.shaftRoofScale567=mat.scale;d.shaftRoofFormat567=mat.image:getFormat()
  if mat.n==0 then return end
  -- Compile the default shaft only when this draw actually needs it.
  if not sh then
    if failure then d.shaftError550=failure;return end
    if not shader then
      local ok,result=pcall(love.graphics.newShader,source)
      if not ok then failure=tostring(result);d.shaftError550=failure;return end
      shader=result
    end
    sh=shader
  end
  if passage and profile.kind==0 then
    d.shaftSections552=true
    d.liquidColumns552,d.sectionPeakLiquid552=mat.n,mat.peak
  elseif passage then
    sh:send('sectionGrid',mat.phaseImage)
    d.shaftSections551=true
    d.liquidColumns551,d.iceColumns551=mat.liquid,mat.ice
    d.sectionPeakLiquid551,d.sectionPeakIce551=mat.peakLiquid,mat.peakIce
  end
  sh:send('sourceGrid',mat.image);sh:send('eye',voxel.eye)
  sh:send('corner00',rays[1]);sh:send('corner10',rays[2]);sh:send('corner01',rays[3]);sh:send('corner11',rays[4])
  sh:send('center',{d.x,d.z});sh:send('heading',{d.vx,d.vz})
  sh:send('radius',{extent*d.precipRadiusX550,extent*d.precipRadiusZ550})
  sh:send('wetBounds687',mat.bounds)
  sh:send('field',{d.precipMaturity*d.amp,mat.scale,mat.hi,(profile.kind==0 and passage) and 4 or profile.kind})
  sh:send('phase',{d.age,(d.seed%3469)*.017,rain,snow})
  local dx,dz=(d.strikeX or d.x)-d.x,(d.strikeZ or d.z)-d.z
  local ch=Types.get(d.weather).ch
  local shear=clamp(tonumber(cell.sourceShear) or 0,0,1)
  local wind=clamp((.65+.65*shear)*(ch.gust or 0)*Settings.windIntensity(),0,2.5)
  sh:send('discharge',{dx*d.vx+dz*d.vz,-dx*d.vz+dz*d.vx,d.flash or 0,wind})
  sh:send('sunRGB',lights.sunRGB);sh:send('moonRGB',lights.moonRGB);sh:send('skyRGB',lights.sky)
  sh:send('sunDir',lights.sunDir);sh:send('moonDir',lights.moonDir)
  sh:send('visibility',lights.visibility);sh:send('exposure',lights.exposure)
  local g=love.graphics
  -- The shaft and its source cloud share the same incident light and display
  -- transfer. Keep the legacy output when the optional canopy falls back.
  sh:send('encodeDisplay556',d.lightTransport553~=nil and not g.isGammaCorrect())
  g.setColor(1,1,1,1);g.setBlendMode('alpha','alphamultiply')
  g.setDepthMode('lequal',false);g.setMeshCullMode('none');g.setShader(sh);g.draw(mesh)
  d.shaftDraw550=true
end
return M
