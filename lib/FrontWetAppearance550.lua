-- Midground hydrometeors for non-electrical front families. Both resolved
-- particles and the unresolved extinction sample the same world-owned source.
local V=...
local Cells=V.require('StormCells')
local Distant=V.require('DistantWeather')
local World=V.require('WeatherWorldSpace')
local Rays=V.require('FarStormBounds320')
local Types=V.require('Types')
local Settings=V.require('Settings')
local Ownership=V.require('RendererOwnership')
local Config=V.require('Config')
local State=V.require('WeatherLightingState')
local Incident=V.require('CloudIllumination533')
local Sky=V.require('CloudIllumination536')
local Seeds=V.require('InstanceSeedBuffer')
local M={last={draws=0,owners={},claimed={}}}
local styles={
  RAIN_LIGHT={0,'steady-rain'},RAIN_HEAVY={1,'downpour'},GALE={2,'swept-rain'},
  VERDANT_RAIN={3,'garden-shower'},SNOW_LIGHT={4,'open-snow'},BLIZZARD={5,'blowing-snow'},
  HAIL={6,'pellet-core'},SLEET={7,'mixed-sleet'},FREEZING_RAIN={8,'supercooled-rain'},
}
local size=40
local extent=1.16
local fields=setmetatable({},{__mode='k'})
local function clamp(n,a,b)return math.max(a,math.min(n,b)) end
-- S574: estimate the wet column's roof from the current matching drawn
-- low-deck envelope, not from the observer or a new weather sample. This is
-- a descriptor-envelope approximation, not an inversion of shader density.
-- Prepare the same exact member bounds once per 40 x 40 field rebuild.
-- Scratch rows contain only numbers and never retain a cloud or a region.
local members={}
local function prepareRoof(region)
  if not region or not region.members then return 0 end
  local base,top=region.lowBase,region.lowTop
  if not (base and top and top>base and base>2) then return 0 end
  local n=0
  for _,m in ipairs(region.members) do
    n=n+1
    local row=members[n]
    if not row then row={};members[n]=row end
    local rx,rz=math.max(30,m.spanX*.65),math.max(30,m.spanZ*.65)
    row.ra=math.max(math.abs(region.fx or 0)*rx+math.abs(region.fz or 1)*rz,(region.alongHalf or 0)*.85,30)
    row.rc=math.max(math.abs(region.crx or -1)*rx+math.abs(region.crz or 0)*rz,30)
    local mb,mt=m._frontDeckBase or base,m._frontDeckTop or top
    row.lo,row.hi,row.opacity=mb,mt,clamp(m.fadeAlpha or 1,0,1)
    row.cx,row.cz,row.cy=m.cx,m.cz,m.cy or (mb+mt)*.5
    row.half=math.max(1,math.min((mt-mb)*.48,(m.spanY or (mt-mb))*.5))
    row.offset=math.max(1,row.half*.25)
  end
  return n
end
local function sampleRoof(region,x,z,fallback,n)
  local sum,weight=0,0
  for i=1,n do
    local m=members[i]
    local dx,dz=x-m.cx,z-m.cz
    local along=dx*(region.fx or 0)+dz*(region.fz or 1)
    local cross=dx*(region.crx or -1)+dz*(region.crz or 0)
    local q=(along/m.ra)^2+(cross/m.rc)^2
    if q<1 then
      local w=(1-q)^2*m.opacity
      local h=clamp(m.cy-m.half*math.sqrt(1-q)+m.offset,m.lo,m.hi)
      sum=sum+w*h;weight=weight+w
    end
  end
  if weight<.00001 then return fallback,0 end
  -- Feather unsupported columns back to the established scalar rather than
  -- inventing holes in the physical precipitation footprint.
  local t=clamp(weight/.10,0,1);t=t*t*(3-2*t)
  return fallback+(sum/weight-fallback)*t,t
end
function M.columnRoof574(region,x,z,fallback)
  return sampleRoof(region,x,z,fallback,prepareRoof(region))
end
local function cachedField(cell,a,x0,z0,roof,region)
  local entry=fields[cell]
  local owned=region~=nil
  -- S592/593: do not reuse a stale scalar/drawn roof across a source-frame
  -- change. Relative coordinates preserve cache coherence during translation.
  local f=region and region._s592Frame
  local signature=f and string.format('%s:%.5f:%.5f:%.5f:%.5f',f.key,
    region.cx-x0,region.cz-z0,region.alongHalf,region.crossHalf) or nil
  if entry and entry.signature592==signature and entry.seed==a.cloudSeed and entry.owned==owned and math.abs(entry.baseRoof-roof)<.5 and cell.age>=entry.age and cell.age-entry.age<1.5 then return entry end
  return nil,signature,entry
end
local function buildField(cell,a,x0,z0,roof,region,maturity,signature,entry)
  local owned=region~=nil
  local data=love.image.newImageData(size,size,'rgba8')
  local tmp={}
  local sample=Cells.wetFieldInto702 or Cells.influenceInto
  local count,peak=0,0
  local n=prepareRoof(region)
  local heights=owned and {};local minRoof,maxRoof,supported=math.huge,roof,0
  for j=0,size-1 do
    local z=(2*(j+.5)/size-1)*extent*a.rz
    for i=0,size-1 do
      local x=(2*(i+.5)/size-1)*extent*a.rx
      sample(cell,cell.x+a.vx*x-a.vz*z,cell.z+a.vz*x+a.vx*z,tmp,maturity)
      local wet=tmp.precip
      -- A scalar roof never uploads heights. Skip the 1,600 redundant
      -- coordinates and the temporary height array in that path.
      local h,w=roof,0
      if owned then
        h,w=sampleRoof(region,x0+a.vx*x-a.vz*z,z0+a.vz*x+a.vx*z,roof,n)
        heights[#heights+1]=h;maxRoof=math.max(maxRoof,h)
      end
      if wet>.008 then minRoof=math.min(minRoof,h);if w>.01 then supported=supported+1 end end
      if wet>.008 then
        data:setPixel(i,j,wet,wet*tmp.rainFootprint,wet*tmp.hailFootprint,wet*tmp.outflowFootprint)
        count=count+1;peak=math.max(wet,peak)
      end
    end
  end
  local image=entry and entry.image
  if image then image:replacePixels(data)
  else image=love.graphics.newImage(data,{linear=true,mipmaps=false});image:setFilter('linear','linear') end
  data:release()
  local roofImage,roofFormat=entry and entry.roofImage,entry and entry.roofFormat
  if owned then
    local function upload(fmt)
      local data2=love.image.newImageData(size,size,fmt)
      for j=0,size-1 do for i=0,size-1 do
        data2:setPixel(i,j,heights[j*size+i+1]/maxRoof,0,0,1)
      end end
      local ok,new=pcall(function()
        if roofImage and roofFormat==fmt then roofImage:replacePixels(data2);return roofImage end
        local im=love.graphics.newImage(data2,{linear=true,mipmaps=false});im:setFilter('linear','linear');return im
      end)
      data2:release();if not ok then error(new,0) end;return new
    end
    local ok,im=pcall(upload,'rgba16f')
    if ok then roofImage,roofFormat=im,'rgba16f'
    else
      ok,im=pcall(upload,'rgba8')
      if ok then roofImage,roofFormat=im,'rgba8' else roofImage,roofFormat=nil,nil end
    end
  end
  entry={image=image,count=count,peak=peak,seed=a.cloudSeed,age=cell.age,owned=owned,baseRoof=roof,signature592=signature,
    roofImage=roofImage,roofFormat=roofFormat,maxRoof=maxRoof,minRoof=minRoof,supported=supported}
  fields[cell]=entry
  return entry
end
local optical=[[
#pragma language glsl3
varying vec2 coord;
#ifdef VERTEX
vec4 position(mat4 unused,vec4 p){coord=.5*p.xy+.5;return vec4(p.xy,.999999,1.);}
#endif
#ifdef PIXEL
uniform Image fieldMap,roofMap574;
uniform bool useRoof574;
uniform vec3 eye,bl,br,tl,tr;
uniform vec2 center,heading,axes;
uniform vec4 life; // deck top, time, persistent seed, profile
uniform vec4 water; // rain, snow, hail, source wind response
uniform vec4 sun,moon;
uniform vec3 sunRGB,moonRGB,skyRGB;
uniform float exposure;
uniform bool encodeDisplay572;
#ifdef WET_DEPTH573
uniform Image sceneDepth573;
uniform vec2 depthSize573;
uniform vec4 clipZ573,clipW573;
float visibleRayEnd573(vec3 direction,vec2 screen,float limit){
  // Depth belongs to the already rendered native scene. Invert z/w along
  // this same camera ray. Background depth 1 is deliberately unbounded.
  float depth=Texel(sceneDepth573,screen/depthSize573).r;
  if(depth>=.9999999) return limit;
  float ndc=2.*depth-1.;
  vec4 origin=vec4(eye,1.),rd=vec4(direction,0.);
  float denom=dot(clipZ573-ndc*clipW573,rd);
  if(abs(denom)<.0000001) return 0.;
  return min(limit,max(0.,dot(ndc*clipW573-clipZ573,origin)/denom));
}
#endif
float waves(vec2 p) {
  return .46*sin(p.x+.9*sin(.73*p.y))+.31*sin(p.y-.64*p.x+.51*sin(p.y*.74))+
    .15*sin(1.63*p.x+1.97*p.y)+.08*sin(3.1*p.y-4.2*p.x);
}
vec4 effect(vec4 color,Image unused,vec2 uv,vec2 sc){
  vec3 ray=normalize(mix(mix(bl,br,coord.x),mix(tl,tr,coord.x),coord.y));
  vec2 axis=vec2(-heading.y,heading.x),delta=eye.xz-center;
  vec3 o=vec3(dot(delta,heading),dot(delta,axis),eye.y);
  vec3 r=vec3(dot(ray.xz,heading),dot(ray.xz,axis),ray.y);
  vec3 inv=1./mix(vec3(.0000001),r,greaterThan(abs(r),vec3(.0000001)));
  vec3 p0=(vec3(-axes,.8)-o)*inv,p1=(vec3(axes,life.x)-o)*inv;
  vec3 lo=min(p0,p1),hi=max(p0,p1);
  float t0=max(0.,max(lo.x,max(lo.y,lo.z))),t1=min(hi.x,min(hi.y,hi.z));
#ifdef WET_DEPTH573
  t1=visibleRayEnd573(ray,sc,t1);
#endif
  if(t1<=max(t0,27.)) discard;
  // S687. Budget the distance to the first visible slice along this ray.
  // A nearby side of a large bank keeps all 40 samples. Long diagonals keep
  // additional samples to resolve the 40 x 40 field even on the horizon.
  float span=t1-t0;
  vec2 cells=abs(r.xy)*span*20./axes;
  float count=mix(40.,max(16.,min(40.,.68*max(cells.x,cells.y))),smoothstep(320.,3100.,t0));
  float stride=span/count;
  vec3 acc=vec3(0.);float T=1.;
  int kind=int(life.w+.1);
  vec3 sunLight=sunRGB*(.44+.75*pow(max(0.,dot(sun.xyz,ray)),4.));
  vec3 moonLight=moonRGB*(.45+.60*pow(max(0.,dot(moon.xyz,ray)),3.));
  vec2 seedId=vec2(life.z*.67,life.z*1.31);
  // Keep the entry face anchored and integrate a fractional tail. A new
  // sample enters at zero optical thickness instead of shifting every point
  // by a discrete step. Transfer to the local particle field is zero to 27.
  for(int k=int(max(0.,27.-t0)/stride);k<40;k++){
    float width=min(1.,count-float(k));
    if(width<=0.) break;
    float dt=width*stride;
    float t=t0+(float(k)+.5*width)*stride;
    vec3 p=o+r*t;vec2 n=p.xy/axes;
    float roof=useRoof574?max(2.,life.x*Texel(roofMap574,.5+.5*n).r):life.x;
    if(p.z>roof)continue;
    float h=clamp(p.z/roof,0.,1.);
    vec4 f=Texel(fieldMap,.5+.5*n);
    if(f.r<.012) continue;
    f.gba=clamp(f.gba/max(.012,f.r),0.,1.);
    float fall=1.-h;
    vec2 loc=n*vec2(6.7,10.7)+seedId;
    float drift=water.w*fall;
    if(kind==2)loc.x-=4.4*drift;else if(kind==5)loc.x-=3.4*drift;else if(kind==4)loc.x-=1.6*drift;else loc.x-=.82*drift;
    // Kind is constant for the whole draw. Snow needs no rain lanes, and
    // the pure liquid and hail profiles need no snow or mist plumes.
    float lanes=0.,plumes=0.;
    if(kind!=4 && kind!=5)
      lanes=smoothstep(-.50,.59,waves(loc+vec2(-.006,.003)*life.y*water.w));
    if(kind==3 || kind==4 || kind==5 || kind>=7)
      plumes=smoothstep(-.62,.59,waves(.78*loc+vec2(-2.95*drift,fall*fall)+vec2(-.012,.006)*life.y*water.w));
    float drizzle=.13+.47*lanes,rain=0.,snow=0.,hail=0.,mist=0.;
    if(kind==0) rain=.64*drizzle;
    else if(kind==1) rain=(.37+.80*lanes)*(.48+.85*f.g);
    else if(kind==2) rain=(.035+.87*lanes*lanes)*(.50+.50*f.g);
    else if(kind==3){rain=.38*drizzle;mist=.035*(1.-h)*plumes;}
    else if(kind==4) snow=(.11+.63*plumes)*(.75+.25*h);
    else if(kind==5) snow=.28+.93*plumes+1.08*fall*fall*(.38+.62*f.a);
    else if(kind==6) hail=(.033+1.44*f.b)*(.54+.63*lanes);
    else if(kind==7){rain=.48*drizzle;snow=.38*(.34+.66*plumes);hail=.35*f.b;}
    else {rain=.58*(.26+.46*lanes);mist=.094*fall*fall*(.26+.74*plumes);}
    rain*=water.x;snow*=water.y;hail*=water.z;mist*=min(water.x,1.)*moon.w;
    float total=rain+snow+hail+mist;if(total<.002)continue;
    float nearTransfer=smoothstep(27.,155.,t);
    float top=(1.-smoothstep(.90,1.,h));
    // At the dry edge of the physical footprint weak streaks end in the air.
    float bottom=.36*(1.-smoothstep(.018,.16,f.r));
    // Field R is ground-reaching flux, not virga probability. A weak but
    // nonzero ground flux must remain connected to the surface.
    float damp=useRoof574?1.:1.-(1.-smoothstep(bottom-.05,bottom+.05,h))*smoothstep(.002,.08,bottom);
    float alpha=1.-exp(-dt*.0042*total*f.r*top*damp*nearTransfer);
    float crystal=(snow+.80*hail)/total;
    float cloudShadow=exp(-f.r*(.49+.72*f.g)*(.48+.52*h));
    vec3 light=skyRGB*mix(.63,1.53,crystal)*(.62+.38*cloudShadow)+
      (sunLight+moonLight)*mix(.30,.77,crystal)*cloudShadow;
    light=mix(light,skyRGB,.48*(1.-exp(-t/max(1500.,sun.w))));
    acc+=T*alpha*light;T*=1.-alpha;if(T<.012)break;
  }
  float a=1.-T;if(a<.001)discard;
  vec3 c=acc/a*exposure;float peak=max(c.r,max(c.g,c.b));
  if(peak>.72)c*=(.72+.255*(1.-exp(-((peak-.72)/.255))))/peak;
  if(encodeDisplay572)c=linearToGammaPrecise(max(c,vec3(0.)));
  return vec4(c,a)*color;
}
#endif
]]
local resolved=[[
#pragma language glsl3
varying vec2 localUV;
varying float alpha,material,glint;
varying vec3 illumination;
#ifdef VERTEX
attribute float InstanceSeed;
uniform mat4 vp;
uniform Image fieldMap,roofMap574;
uniform bool useRoof574;
uniform vec2 center,heading,axes;
uniform vec3 eye,curve;
uniform vec4 life,water;
uniform vec4 motion; // catalogue rain angle, rain speed, snow drift, snow speed
uniform vec3 directRGB,skyRGB;
uniform float particleRange;
uniform vec2 fieldPage;
uniform float exposure;
uniform bool encodeDisplay572;
float hash1(float n){return fract(sin(n)*43758.5453);}
vec4 position(mat4 unused,vec4 corner){
  float lane=InstanceSeed*fieldPage.x+corner.z;
  if(lane>=fieldPage.y) return vec4(8.,0.,2.,1.);
  float id=lane+1.,key=id*7.139+life.z;
  float a=hash1(key*.83+.31),b=hash1(key*1.31+3.2),c=hash1(key*.527+4.);
  vec2 seedLocal=vec2(a,b)*2.-1.;
  vec4 f=Texel(fieldMap,.5+.5*seedLocal);
  // The final alpha contains min(f.r,wet.r). An empty source texel
  // therefore contributes nothing, regardless of wind or fall phase.
  if(f.r<=0.) return vec4(2.,0.,0.,1.);
  float total=max(.001,water.x+water.y+water.z);
  float which=hash1(key*1.518+7.17)*total;
  material=which<water.x?0.:(which<(water.x+water.y)?1.:2.);
  float speed=material<.5 ? (42.+29.*c)*motion.y :
     (material<1.5 ? (5.+6.*c)*motion.w : (42.+25.*c));
  float roof=useRoof574?max(2.,life.x*Texel(roofMap574,.5+.5*seedLocal).r):life.x;
  float seedTime=hash1(key*.693)*roof;
  float drop=mod(life.y*speed+seedTime,max(roof-1.,1.));
  float cy=roof-drop;
  vec2 crossAxis=vec2(-heading.y,heading.x);
  vec2 pos=center+heading*seedLocal.x*axes.x+crossAxis*seedLocal.y*axes.y;
  float phase=life.y*(.65+.7*c)+a*49.;
  float drift=material<.5 ? motion.x : (material<1.5 ? motion.z*1.29 : .09);
  // Seed the landing point in the authoritative ground flux. Fall towards
  // that point instead of advecting the ground footprint downwind again.
  pos+=heading*((useRoof574?-cy:drop)*drift*water.w);
  // Use the same tumble for lateral drift and the projected flake face.
  float flutter=0.;
  if(material>.5&&material<1.5) {
    flutter=sin(phase);
    pos+=crossAxis*(1.2+.6*b)*flutter*water.w;
  }
  vec2 toEye=pos-eye.xz;float distance=length(toEye);
  if(distance<=24. || distance>=particleRange) return vec4(2.,0.,0.,1.);
  vec2 side=vec2(-toEye.y,toEye.x)/max(1.,distance);
  // Subpixel droplets smoothly hand their extinction to the optical material.
  float distanceGain=smoothstep(24.,95.,distance)*(1.-smoothstep(.34*particleRange,particleRange,distance));
  vec2 normPos=vec2(dot(pos-center,heading),dot(pos-center,crossAxis))/axes;
  vec4 wet=Texel(fieldMap,clamp(.5+.5*normPos,0.,1.));
  // Never extend the boundary texel along a drift trajectory. Fade through
  // the final source cell, so wind cannot carry a resolved particle beyond
  // the finite optical field or turn a dry exterior into local snowfall.
  float inside=1.-smoothstep(.95,1.,max(abs(normPos.x),abs(normPos.y)));
  float localRoof=useRoof574?max(2.,life.x*Texel(roofMap574,clamp(.5+.5*normPos,0.,1.)).r):life.x;
  float cap=useRoof574?(1.-smoothstep(.96,1.,cy/localRoof)):1.;
  float keep=min(f.r,wet.r)*inside*smoothstep(0.,.13,cy/roof)*cap;
  if(keep==0.) return vec4(8.,0.,2.,1.);
  if(material>1.5)keep*=.10+.9*clamp(f.b/max(.012,f.r),0.,1.);
  vec2 size;
  if(material<.5)size=vec2(.14+.16*c,.73+motion.y*(.71+1.46*c));
  else if(material<1.5)size=vec2(.34+.41*c,(.28+.35*c)*(.86+.38*flutter));
  else size=vec2(.24+.20*c,.2+.23*c);
  vec2 tilt=heading*(material<.5 ? motion.x*size.y : drift*size.y*.23)*water.w;
  vec3 p=vec3(pos.x,cy,pos.y);
  p.xz+=side*corner.x*size.x-tilt*corner.y;
  p.y+=corner.y*size.y;
  if(curve.z>0.){vec2 q=p.xz-curve.xy;p.y-=dot(q,q)*curve.z;}
  glint=hash1(key*1.7);localUV=corner.xy;
  alpha=keep*distanceGain*(material<.5?.60:(material<1.5?.78:.91))*min(1.5,total);
  illumination=exposure*(skyRGB*(material<.5?.85:1.31)+directRGB*(.40+.27*glint));
  if(encodeDisplay572) illumination=linearToGammaPrecise(max(illumination,vec3(0.)));
  return vp*vec4(p,1.);
}
#endif
#ifdef PIXEL
vec4 effect(vec4 color,Image unused,vec2 uv,vec2 sc){
  vec2 q=localUV;float shape;
  if(material<.5)shape=(1.-smoothstep(.25,1.,abs(q.x)))*(1.-smoothstep(.65,1.,abs(q.y)));
  else if(material<1.5){
    vec2 facet=abs(q);
    shape=1.-smoothstep(.12,1.,max(facet.x,.50*facet.x+.866*facet.y));
  }
  else shape=1.-smoothstep(.72,1.,max(abs(q.x)*.82+abs(q.y)*.68,abs(q.y)));
  float facet=material>1.5?(1.+.28*glint*step(q.x+.41*q.y,-.17)):1.;
  return vec4(min(vec3(.98),illumination*facet),alpha*shape)*color;
}
#endif
]]

-- Native depth is sampled only while detached from the colour target.
-- The fallback preserves the former sky-only pass, never an unoccluded veil.
local function depthTarget(g)
  local bound=g.getCanvas()
  if type(bound)~='table' then return nil end
  local canvas=bound[1] or bound.color
  local depth=bound.depthstencil or bound.depth
  if type(canvas)=='table' then canvas=canvas[1] end
  if type(depth)=='table' then depth=depth[1] end
  if not (type(canvas)=='userdata' and type(depth)=='userdata' and depth.getFormat and depth:getFormat():sub(1,5)=='depth' and depth.isReadable and depth:isReadable()) then return nil end
  if depth:getMSAA()~=0 or canvas:getMSAA()~=0 then return nil end
  if canvas:getWidth()~=depth:getWidth() or canvas:getHeight()~=depth:getHeight() then return nil end
  if depth.getDepthSampleMode and depth:getDepthSampleMode() then return nil end
  return bound,canvas,depth
end
-- Compile only the receiver and particle batch that will actually draw.
-- A missing depth variant falls back to the original sky-only receiver.
-- Keep independent rejection records so one bad path cannot poison the rest.
local gfx={}
local attrs={{'VertexPosition','float',3}}
local verts={{-1,-1,0},{1,-1,0},{1,1,0},{-1,1,0}}
local indices={1,2,3,1,3,4}
local function makeQuad()
  local quad=love.graphics.newMesh(attrs,verts,'triangles','static')
  quad:setVertexMap(indices)
  return quad
end
local function makeDepth()
  local source=optical:gsub('#pragma language glsl3','#pragma language glsl3\n#define WET_DEPTH573',1)
  return love.graphics.newShader(source)
end
local function makeParticles()
  local p=love.graphics.newShader(resolved)
  local drops,page=Seeds.cardPage(verts,indices)
  if not drops then drops=makeQuad() end
  -- The shader already expands each instance into a page of 64 cards.
  -- Match the immutable seed allocation to the actual instance count.
  local seeds,cap
  if Seeds.pageSeeds then seeds,cap=Seeds.pageSeeds(page) end
  if not seeds then seeds,cap=Seeds.get() end
  assert(seeds and tonumber(cap),'front particle instancing unavailable')
  drops:attachAttribute('InstanceSeed',seeds,'perinstance')
  gfx.resolved,gfx.page,gfx.cap=p,page,cap
  return drops
end
local function ensure(key,build,...)
  if gfx[key]==nil then
    local ok,value=pcall(build,...)
    if not ok then gfx[key..'Error']=tostring(value) end
    gfx[key]=ok and value or false
  end
  if not gfx[key] then error(gfx[key..'Error'] or 'wet resource unavailable',0) end
end
local function resources(depth,particles)
  local o
  if depth and gfx.opticalDepth==nil then
    local ok,shader=pcall(makeDepth)
    gfx.opticalDepth=ok and shader or false
  end
  if depth then o=gfx.opticalDepth end
  if not o then ensure('optical',love.graphics.newShader,optical) end
  ensure('quad',makeQuad)
  if particles then ensure('drops',makeParticles) end
  return gfx,o or gfx.optical,o and true or false
end
local function light()
  local s=State.peek()
  if not s then return end
  local sun,moon=Incident.resolve(s,'sun'),Incident.resolve(s,'moon')
  local sky=sun and Sky.correct(s,sun)
  if not (sun and moon and sky) then return end
  local direct={}
  for i=1,3 do direct[i]=sun.directRGB[i]+moon.directRGB[i] end
  return {sun=s.sunDirection,moon=s.moonDirection,sunRGB=sun.directRGB,moonRGB=moon.directRGB,sky=sky.diffuseRGB,
    direct=direct,exposure=clamp(s.skyExposure or 1,.35,1.6),visibility=12000*clamp(s.atmosphericVisibility or 1,.3,1)}
end
local function drawOne(voxel,mapId,roofFor,curve,rays,lamp,a,c,entry,quota)
  local style=styles[a.weather]
  local cfg=Types.get(a.weather).ch
  local strength=Settings.intensity()
  local rain=(cfg.rain or 0)*Settings.rainIntensity()*strength
  local snow=(cfg.snow or 0)/3.6*Settings.snowIntensity()*strength
  local hail=(cfg.hail or 0)*strength
  entry.rain,entry.snow,entry.hail=rain,snow,hail
  if rain+snow+hail<=0 or not Config.visual('precipitation') or not Ownership.enabled('PRECIP') then
    entry.suppressed=true;return true
  end
  local maturity=Cells.precipMaturity(c)
  if maturity<=.002 or (a.sequencePrecip or 0)<=.002 then return false end
  local x,z=World.toLocal(c.x,c.z,mapId)
  local roof,region=roofFor(a)
  if not(x and z and roof and roof>2) then return false end
  if M.qaLegacyRoof574 then region=nil end
  local axes={extent*a.rx,extent*a.rz}
  local g=love.graphics
  local target=g.getCanvas()
  if type(target)=='table' then target=target[1] or target.color end
  if type(target)=='table' then target=target[1] end
  local w,h
  if target and target.getDimensions then w,h=target:getDimensions()
  elseif not target then w,h=g.getDimensions() end
  local center,heading={x,z},{a.vx,a.vz}
  -- Reject guaranteed misses before any field rebuild or texture upload.
  -- Use the exact scissor on cache hits. On rebuild, the highest deck
  -- encloses all columns. A near-plane ambiguity always allows the draw.
  local field,signature,prior=cachedField(c,a,x,z,roof,region)
  local boundTop=roof
  if region then
    if field then
      if field.roofImage and field.supported>0 then boundTop=field.maxRoof end
    else boundTop=math.max(roof,region.lowTop or 0) end
  end
  local box=w and h and Rays.screenBounds(voxel.eye,rays,{center=center,forward=heading,cross={-a.vz,a.vx},
    radii=axes,height={.8,boundTop}},w,h)
  if box and (box[3]<=0 or box[4]<=0) then return false end
  if not field then field=buildField(c,a,x,z,roof,region,maturity,signature,prior) end
  local useRoof=region~=nil and field.roofImage~=nil and field.supported>0
  if useRoof then roof=field.maxRoof end
  entry.columns=field.count;entry.peak=field.peak;entry.roof=roof
  entry.roofMode574=useRoof and 'drawn-envelope' or 'scalar-fallback'
  entry.roofMin574=useRoof and field.minRoof or roof
  entry.roofSupported574=useRoof and field.supported or 0
  entry.roofFormat574=useRoof and field.roofFormat or 'none' 
  if field.count==0 then return false end
  local wind=clamp((.15+(cfg.gust or .12)*.85)*(1+.4*(tonumber(c.sourceShear) or 0))*Settings.windIntensity(),0,2.6)
  local life={roof,c.age,(a.cloudSeed%4493)*.017,style[1]}
  local water={rain,snow,hail,wind}
  local vis=clamp((a.sequencePrecip or 0)/math.max(.0001,maturity),0,1)
  for i=1,3 do water[i]=water[i]*vis end
  local bound,colour,depth=depthTarget(g)
  -- The existing particle shader zeros the final (wind-displaced) center
  -- outside this oriented rectangle or beyond particleRange. Test both
  -- together before submitting thousands of zero-alpha instances. Keep a
  -- small rounding margin and never withhold the optical pass or its claim.
  local particleRange=math.min(1900,math.max(140,voxel.far or 900)*Settings.weatherRenderDistanceScale())
  local dx,dz=voxel.eye[1]-x,voxel.eye[3]-z
  local along=math.max(0,math.abs(dx*a.vx+dz*a.vz)-axes[1])
  local across=math.max(0,math.abs(dz*a.vx-dx*a.vz)-axes[2])
  local outside=along*along+across*across>(particleRange+2)^2
  local particles=not outside and not M.qaOmitParticles573
  if outside then entry.particles=0 end
  local res,o,depthMode=resources(bound and not M.qaLegacyDepth573,particles)
  local p=res.resolved
  entry.depthMode573=depthMode and 'native-depth-bounded' or 'legacy-sky-only'
  if depthMode then
    o:send('sceneDepth573',depth);o:send('depthSize573',{depth:getDimensions()})
    local m=voxel.vp
    o:send('clipZ573',{m[9],m[10],m[11],m[12]});o:send('clipW573',{m[13],m[14],m[15],m[16]})
  end
  local encode=not g.isGammaCorrect()
  for i=1,particles and 2 or 1 do
    local sh=i==1 and o or p
    sh:send('fieldMap',field.image);sh:send('roofMap574',useRoof and field.roofImage or field.image);sh:send('useRoof574',useRoof);sh:send('eye',voxel.eye);sh:send('center',center)
    sh:send('heading',heading);sh:send('axes',axes);sh:send('life',life);sh:send('water',water)
    sh:send('skyRGB',lamp.sky);sh:send('exposure',lamp.exposure)
    sh:send('encodeDisplay572',encode)
  end
  o:send('bl',rays[1]);o:send('br',rays[2]);o:send('tl',rays[3]);o:send('tr',rays[4])
  o:send('sun',{lamp.sun[1],lamp.sun[2],lamp.sun[3],lamp.visibility})
  o:send('moon',{lamp.moon[1],lamp.moon[2],lamp.moon[3],Settings.fogIntensity()})
  o:send('sunRGB',lamp.sunRGB);o:send('moonRGB',lamp.moonRGB)
  local count=particles and math.min(res.cap,quota) or 0
  if particles then
    res.page[2]=count
    p:send('fieldPage',res.page)
    p:send('vp','row',voxel.vp);p:send('curve',curve or {0,0,0})
    p:send('motion',{cfg.rainAngle or 0,cfg.rainSpeed or 1,cfg.snowDrift or .35,cfg.snowSpeed or 1})
    p:send('particleRange',particleRange)
    p:send('directRGB',lamp.direct)
  end
  g.setColor(1,1,1,1);g.setBlendMode('alpha','alphamultiply');g.setMeshCullMode('none');g.setDepthMode('lequal',false)
  -- Scope the conservative sky receiver, then remove its scissor before the
  -- true-depth particles (the highest wind-blown pellets can project outside).
  -- Diagnostic omissions are frame-local and leave source ownership intact.
  if not M.qaOmitOptical573 then
    g.push('all')
    local done,why=pcall(function()
      if depthMode then
        g.setCanvas(colour);g.setDepthMode()
      end
      g.setShader(o)
      if box then g.intersectScissor(unpack(box)) end
      g.draw(res.quad)
    end)
    g.pop()
    if depthMode then g.setCanvas(bound) end
    if not done then error(why,0) end
    entry.optical=true
  end
  if particles then
    g.setShader(p)
    g.drawInstanced(res.drops,math.ceil(count/res.page[1]))
    entry.particles=count
  end
  return true
end
function M.draw(voxel,frame,map,roofFor,curve)
  local result={claimed={},owners={},draws=0}
  M.last=result
  if not voxel or not voxel.vp or not voxel.eye or not roofFor then return result end
  local items,count=Distant.items()
  if not items or not count or count<1 then return result end
  local sources={}
  for _,c in ipairs(Cells.cells()) do if c.worldOwned==true and c.sourceKey and styles[c.weather] then sources[c.sourceKey]=c end end
  if not next(sources) then return result end
  local mapping=type(map)=='table' and map.id or map
  local rays=Rays.rays(voxel.vp,voxel.eye)
  local lamp=light()
  if not(rays and lamp) then return result end
  local quality=V.require('Quality').budget()
  local budget=math.floor(1800+5300*clamp(quality and quality.worldPrecip or 1,.28,1))
  local n=0
  for i=1,math.min(4,count) do if items[i] and sources[items[i].sourceKey] then n=n+1 end end
  local quota=math.floor(budget/math.max(n,1))
  for i=math.min(4,count),1,-1 do
    local a=items[i]
    local c=a and sources[a.sourceKey]
    if c and a.worldOwned==true and c.id==a.id and c.weather==a.weather and Cells.cloudSeed(c)==a.cloudSeed then
      local entry={sourceKey=c.sourceKey,id=c.id,weather=c.weather,profile=styles[c.weather][2]}
      result.owners[#result.owners+1]=entry
      local g=love.graphics
      g.push('all')
      local ok,accepted=pcall(drawOne,voxel,mapping,roofFor,curve,rays,lamp,a,c,entry,quota)
      g.pop()
      if not ok then entry.error=tostring(accepted) end
      -- All shader compilation, mesh creation and uniform sends precede either
      -- draw. If a driver fails only after successfully submitting the optical
      -- pass, suppress the old veil for this frame; retain old discrete drops.
      if ok and accepted then result.claimed[c.sourceKey]=true
      elseif entry.optical then result.opticalOnly=result.opticalOnly or {};result.opticalOnly[c.sourceKey]=true end
      if entry.optical then result.draws=result.draws+1 end
    end
  end
  return result
end
return M
