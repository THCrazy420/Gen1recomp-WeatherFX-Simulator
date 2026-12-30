-- S548 storm-owned structural detail. The parent water, new uplift and dry-air
-- entrainment all participate in the same light, shadow and extinction queries.
local V=...
local M={}
local size=128
local floor,abs,min,max=math.floor,math.abs,math.min,math.max
local function smooth(a,b,x)
  local t=min(1,max(0,(x-a)/(b-a)))
  return t*t*(3-2*t)
end
local raw,texture
function M.material()
  if texture then return texture end
  local bytes=assert(V.mod:read('assets/organized_storms/structure548.rgba'))
  -- The launcher packs .rgba files with zlib. Manual installs keep raw pixels.
  if #bytes~=size*size*4 then
    local ok,decoded=pcall(love.data.decompress,'string','zlib',bytes)
    assert(ok and #decoded==size*size*4,'invalid S548 structure map')
    bytes=decoded
  end
  raw=bytes
  local image=love.image.newImageData(size,size,'rgba8',raw)
  texture=love.graphics.newImage(image,{mipmaps=false,linear=true})
  image:release()
  texture:setFilter('linear','linear')
  texture:setWrap('repeat','repeat')
  return texture
end

-- Preserve map origin invariance. Material coordinates follow the translating
-- owner and the heading. Its phase is tied only to the saved seed and age.
function M.owner(d)
  local seed=d.seed
  local invRepeat=1/(2220+seed%389)
  local t=d.age*(.12+seed%19*.009)*invRepeat
  return {((seed%3001)/3001+t)%1, ((seed%7919)/7919-t*.38)%1,invRepeat,d.fantasy and 1 or 0}
end

local code=[[
uniform Image rollMaterial;
uniform vec4 parcelOwner;
uniform vec2 liftRoot;
struct Parcel {
    float floorLift;
    float buoyancy;
    float dryAir;
    float crest;
};
Parcel stormParcels(vec2 localXZ) {
    vec2 m=localXZ*parcelOwner.z;
    vec4 narrow=Texel(rollMaterial,m+parcelOwner.xy);
    vec4 broad=Texel(rollMaterial,vec2(.473*m.x+.243*m.y,-.243*m.x+.473*m.y)+parcelOwner.yx+vec2(.38,.17));
    Parcel q;
    q.floorLift=.002+.058*smoothstep(.04,.96,.40*narrow.r+.60*broad.r);
    q.buoyancy=.69*broad.g+.31*narrow.g;
    q.dryAir=.50*narrow.b+.50*broad.a;
    q.crest=.21*narrow.g+.53*broad.g+.26*broad.a;
    return q;
}
float feedWater(vec3 u,Parcel q) {
    // A tilted updraft starts inside the shared reservoir. The Dragon branch
    // curves outward higher up, opening a shear gap beside the older tower.
    float h=smoothstep(.10,.88,u.z);
    float fantasy=parcelOwner.w;
    vec2 axis=liftRoot+vec2(-(.085+.085*fantasy)*h*h,
        (.047+.118*fantasy)*h+.027*sin(h*4.3)*fantasy);
    vec2 width=vec2(.101,.078)*(1.-.48*h)*(1.+.27*q.crest);
    float radius=length((u.xy-axis)/width);
    float head=.67+.105*fantasy+.14*q.buoyancy-.11*min(1.,radius*radius);
    float body=(1.-smoothstep(.64,1.14,radius))*(1.-smoothstep(head-.062,head+.042,u.z));
    float core=body*smoothstep(.095,.195,u.z)*(.38+.35*q.buoyancy);
    // The Dragon's second tilted daughter feeds a slender, irregular ice
    // stream. It widens initially before the tip thins into the leeward sky.
    if(fantasy>.5){
        float tail=(liftRoot.x-.16-u.x)/.27;
        if(tail>-.16&&tail<1.){
            float t=clamp(tail,0.,1.);
            float iceY=liftRoot.y+.17+.043*t;
            float iceZ=.765-.090*t+.036*(q.crest-.4);
            float span=.080+.035*sin(t*3.14159)-.032*t;
            float iz=(u.z-iceZ)/(.057-.032*t);
            float iy=(u.y-iceY)/span;
            float lens=1.-smoothstep(.32,1.,iy*iy+iz*iz);
            float taper=smoothstep(-.16,.08,tail)*(1.-smoothstep(.52,1.,tail));
            core=max(core,lens*taper*(.30+.24*q.buoyancy));
        }
    }
    return core;
}
]]
local probe=[[
    // S698. Reject the dry exterior before parcel and volume lookups.
    // The field is in the unwarped moving storm, so displaced ice also
    // recedes before the storage faces. Share it with the emitter below.
    vec2 flank=p.xy/halfSize.xy;
    flank*=flank;
    float inside=1.-flank.x-flank.y+.38*flank.x*flank.y;
    if(inside<=.012) return 0.;
    Parcel q=stormParcels(p.xy);
    float erosion=.305*clamp(.50+2.55*(q.dryAir-q.buoyancy)-.24*u.z,0.,1.);
    float edge=smoothstep(.012,.26,inside-erosion);
    if(edge<=0.) return 0.;
    vec3 materialU=u;
    float crown=smoothstep(.18,.56,materialU.z)*(1.-smoothstep(.78,.97,materialU.z));
    float low=1.-smoothstep(.15,.43,materialU.z);
    // A broad scallop opens between the leeward shelf and downburst flank.
    // This owner-scale wave changes depth without tiling the regional sky.
    vec2 inlet=(materialU.xy-(liftRoot+vec2(-.145,-.045)))/vec2(.24,.14);
    vec2 heel=(materialU.xy-(liftRoot+vec2(.028,.092)))/vec2(.145,.18);
    float fold=.070*exp(-2.*dot(inlet,inlet))-.026*exp(-2.*dot(heel,heel));
    // The same age-advected wet/dry ribbons lift the shelf and
    // modulate the top. Keep the lower reservoir inside its volume.
    if(parcelOwner.w>.5) {
        fold+=.066*(q.dryAir-q.buoyancy);
        fold=max(fold,-.76*q.floorLift);
        u.y+=crown*(.145*(q.buoyancy-q.dryAir)+.19*(materialU.x-liftRoot.x));
    }
    u.z-=low*(q.floorLift+fold)+crown*(q.crest-.39)*(.070+.132*parcelOwner.w);
    // Entrainment hollows narrow channels along the shear. Upward parcel
    // displacement falls away again in the horizontally spreading ice.
    u.x+=crown*(q.dryAir-.5)*.023;
    u.y+=crown*(q.buoyancy-.44)*.020;
    float outflow=smoothstep(.44,.73,materialU.z);
    u.x+=outflow*(.031+.040*parcelOwner.w)*smoothstep(.02,.25,materialU.x);
    u.y=mix(u.y,liftRoot.y,(.10+.095*parcelOwner.w)*outflow*smoothstep(.02,.22,min(materialU.y,1.-materialU.y)));
    float density=0.;
    if(all(greaterThan(u,vec3(0.)))&&all(lessThan(u,vec3(1.)))) {
        float parentWater=Texel(water,u).r;
        float moisture=.91+.17*q.buoyancy-.059*(q.dryAir-.5);
        float raised=feedWater(materialU,q);
        density=max(parentWater*moisture,raised)*life.x*edge;
    }
]]
function M.apply(program)
  local p,n=program:gsub('float rho%(vec3 p%) {',function()return code..'\nfloat rho(vec3 p) {' end,1)
  assert(n==1,'missing storm density entry')
  -- Growth and retirement refer to the original sheared material height,
  -- as in the parent. The displaced coordinates address only the water field.
  p,n=p:gsub('    float density=Texel%(water,u%).r%*life.x;',function()return probe..'    u=materialU;' end,1)
  assert(n==1,'missing parent water lookup')
  return p
end

local function sample(u,v)
  local x,z=u*size-.5,v*size-.5
  local ix,iz=floor(x),floor(z)
  local fx,fz=x-ix,z-iz
  local function pixel(dx,dz) return (((iz+dz)%size)*size+((ix+dx)%size))*4+1 end
  local i0,i1,j0,j1=pixel(0,0),pixel(1,0),pixel(0,1),pixel(1,1)
  local function component(k)
    local a,b,c,d=raw:byte(i0+k),raw:byte(i1+k),raw:byte(j0+k),raw:byte(j1+k)
    return ((a+(b-a)*fx)*(1-fz)+(c+(d-c)*fx)*fz)/255
  end
  return component(0),component(1),component(2),component(3)
end
-- Mirror hardware bilinear addressing, the material remap and source growth
-- at the source precipitation emitter (one horizontal position per draw).
function M.parcels(d,owner,x,z)
  local mx,mz=(x-.5)*2*d.rx*owner[3],(z-.5)*2*d.rz*owner[3]
  local r,g,b=sample(mx+owner[1],mz+owner[2])
  local br,bg,_,ba=sample(.473*mx+.243*mz+owner[2]+.38,-.243*mx+.473*mz+owner[1]+.17)
  return {floorLift=.002+.058*smooth(.04,.96,.40*r+.60*br),
    buoyancy=.69*bg+.31*g,dryAir=.50*b+.50*ba,crest=.21*g+.53*bg+.26*ba}
end
local function fetch(layer,x,z,level)
  local ix,iz=x*144-.5,z*144-.5
  local fx,fz=ix-floor(ix),iz-floor(iz)
  ix,iz=floor(ix),floor(iz)
  local function at(dx,dz)
    local xx=min(143,max(0,ix+dx))
    local zz=min(143,max(0,iz+dz))
    return layer:byte((level*144+zz)*144+xx+1)
  end
  local a,b,c,d=at(0,0),at(1,0),at(0,1),at(1,1)
  return ((a+(b-a)*fx)*(1-fz)+(c+(d-c)*fx)*fz)/255
end
function M.queryLow(rawBase,d,x,z,height,phase,q)
  local fantasy=d.fantasy and 1 or 0
  -- Use the same margin as the density sampled by eye and lighting rays.
  local fx,fz=(2*x-1)^2,(2*z-1)^2
  local inside=1-fx-fz+.38*fx*fz
  local erosion=.305*min(1,max(0,.50+2.55*(q.dryAir-q.buoyancy)-.24*height))
  local edge=smooth(.012,.26,inside-erosion)
  if edge==0 then return 0 end
  x=x+.009*(math.sin(7*z+phase)+.48*math.sin(11*x-4*height+phase*.73))*smooth(.12,.85,height)
  z=z+.007*math.sin(6*height+3*x-phase*.52)
  local crown=smooth(.18,.56,height)*(1-smooth(.78,.97,height))
  local low=1-smooth(.15,.43,height)
  local dx1,dz1=(x-d.liftRoot[1]+.145)/.24,(z-d.liftRoot[2]+.045)/.14
  local dx2,dz2=(x-d.liftRoot[1]-.028)/.145,(z-d.liftRoot[2]-.092)/.18
  local fold=.070*math.exp(-2*(dx1*dx1+dz1*dz1))-.026*math.exp(-2*(dx2*dx2+dz2*dz2))
  if d.fantasy then fold=max(fold+.066*(q.dryAir-q.buoyancy),-.76*q.floorLift) end
  local y=height-low*(q.floorLift+fold)-crown*(q.crest-.39)*(.070+.132*fantasy)
  local u=x+crown*(q.dryAir-.5)*.023
  local v=z
  if d.fantasy then v=v+crown*(.145*(q.buoyancy-q.dryAir)+.19*(x-d.liftRoot[1])) end
  v=v+crown*(q.buoyancy-.44)*.020
  local outflow=smooth(.44,.73,height)
  u=u+outflow*(.031+.040*fantasy)*smooth(.02,.25,x)
  v=v+(d.liftRoot[2]-v)*(.10+.095*fantasy)*outflow*smooth(.02,.22,min(z,1-z))
  if y<=0 or y>=1 or u<=0 or u>=1 or v<=0 or v>=1 then return 0 end
  local water
  if d.sourceVariation555 then
    water=d.sourceModel555.sample(rawBase,d.sourceVariation555,u,v,y)
  else
    local depth=y*80-.5
    local index=floor(depth)
    local frac=depth-index
    local last=floor(#rawBase/(144*144))-1
    local bottom=fetch(rawBase,u,v,min(last,max(0,index)))
    local top=fetch(rawBase,u,v,min(last,max(0,index+1)))
    water=bottom+(top-bottom)*frac
  end
  water=water*(.91+.17*q.buoyancy-.059*(q.dryAir-.5))
  local h=smooth(.10,.88,height)
  local dx=x-(d.liftRoot[1]-(.085+.085*fantasy)*h*h)
  local dz=z-(d.liftRoot[2]+(.047+.118*fantasy)*h+.027*math.sin(h*4.3)*fantasy)
  local width=(1-.48*h)*(1+.27*q.crest)
  local rad=math.sqrt((dx/(.101*width))^2+(dz/(.078*width))^2)
  local head=.67+.105*fantasy+.14*q.buoyancy-.11*min(1,rad*rad)
  local core=(1-smooth(.64,1.14,rad))*(1-smooth(head-.062,head+.042,height))
  core=core*smooth(.095,.195,height)*(.38+.35*q.buoyancy)
  if d.fantasy then
    local tail=(d.liftRoot[1]-.16-x)/.27
    if tail>-.16 and tail<1 then
      local t=min(1,max(0,tail));local span=.080+.035*math.sin(t*3.14159)-.032*t
      local iz=(height-(.765-.090*t+.036*(q.crest-.4)))/(.057-.032*t)
      local iy=(z-(d.liftRoot[2]+.17+.043*t))/span
      local lens=1-smooth(.32,1,iy*iy+iz*iz)
      local taper=smooth(-.16,.08,tail)*(1-smooth(.52,1,tail))
      core=max(core,lens*taper*(.30+.24*q.buoyancy))
    end
  end
  local ceiling=.28+.79*d.build
  local growth=1-smooth(ceiling-.10,ceiling+.10,height)
  local retired=smooth(.70,.98,d.lifeU)*smooth(.26,.65,height)*smooth(.18,.56,x)
  return max(water,core)*d.lifeScale*edge*growth*(1-.83*retired)
end
return M
