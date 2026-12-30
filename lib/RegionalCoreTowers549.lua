-- RegionalStormSystems420 publishes physical core centers in the StormCell's
-- along-flow/cross-flow basis. This module converts those same centers into
-- rendered coordinates and gives each persistent source a coherent rising plume.
local V=...
local M={}
local size=80
local raw,volume
local clamp=function(v,a,b)return math.min(b,math.max(a,v)) end
local function smooth(a,b,v)
  local t=clamp((v-a)/(b-a),0,1)
  return t*t*(3-2*t)
end

function M.material()
  if volume then return volume end
  raw=assert(V.mod:read('assets/organized_storms/tower549.r8'))
  assert(#raw==size^3,'invalid S549 regional water volume')
  local layers={}
  for i=1,size do
    layers[i]=love.image.newImageData(size,size,'r8',raw:sub((i-1)*size*size+1,i*size*size))
  end
  local image=love.graphics.newVolumeImage(layers,{mipmaps=false,linear=true})
  for _,layer in ipairs(layers) do layer:release() end
  image:setFilter('linear','linear')
  volume=image
  return image
end

function M.describe(c,sim,d)
  local regime=c._s420Regime
  if not sim.systemRegime or not regime or not regime.cores then return end
  local n=#regime.cores
  if n<3 or n>5 then return end
  local parentHeight=d.top-d.base
  local potential=math.sqrt(sim.rx*sim.rz)*(d.fantasy and .83 or .68)
  local ratio=clamp(potential/(d.fantasy and 1738.8 or 1380),1.48,3.14)
  local geometry={root={},state={},world={},stages={}}
  -- Only the moving S667 feeder array has a physical lift and rain pulse.
  -- Keep the same normalized frame as the S552 bowed outflow front.
  if regime.cores[1].lift then
    local life=smooth(.06,.25,d.lifeU)*(1-smooth(.72,.99,d.lifeU))
    d.evolution667={shelf={2*d.rx/sim.rx,2*d.rz/sim.rz,
      (d.seed%521)*.019+d.age*.016,life},ice={}}
  end
  for i,core in ipairs(regime.cores) do
    local ax,az=core.x*sim.rx,core.z*sim.rz
    local rx,rz=core.rx*sim.rx,core.rz*sim.rz
    geometry.root[i]={.5+.5*ax/d.rx,.5+.5*az/d.rz,.5*rx/d.rx,.5*rz/d.rz}
    geometry.world[i]={c.x+d.vx*ax-d.vz*az,c.z+d.vz*ax+d.vx*az}
    -- Source-locked cycles overlap. Spent cores keep their ice while their
    -- feeder weakens; another actual regional updraft can already be growing.
    local period=440+420*core.v+150*core.u
    local phase=2*math.pi*((c.age or 0)/period+(i-1)/n+.69*core.u+.17*core.v)
    local pulse=.5-.5*math.cos(phase)
    local reach=.39+.49*pulse+.075*core.u
    local lifeFade=1-.72*smooth(.72,1,d.lifeU)
    local strength=(.62+.38*pulse)*lifeFade
    local turn=(core.u-.5)*2.5+(i%2)*math.pi
    -- S715. Stagger the lift of successive Dragon cells and roll their
    -- condensate about the persistent simulated roots. Rotation follows
    -- owner time, never frame count. Cap the top below the upper fade.
    if d.fantasy then
      local roll=(d.seed%89)*.07+.61*phase+.63*i
      reach=math.min(.944-.115/ratio,.30+.60*pulse+.048*core.u)
      turn=turn+.68*math.sin(roll)
      strength=strength*(.88+.21*pulse)
    end
    geometry.state[i]={reach,strength,math.cos(turn),math.sin(turn)}
    geometry.stages[i]={pulse=pulse,rise=math.sin(phase),period=period}
    if d.evolution667 then
      -- Lofting peaks before the outflow fans into ice. Retain the lagged
      -- ice during weakening and shorten it under weak source shear.
      local past=.5-.5*math.cos(phase-.73)
      local shear=clamp(tonumber(c.sourceShear) or core.v,0,1)
      local level=math.min(.87,.115/ratio+.68*reach+.09*past)
      -- The widest fan reaches .38 - 2 * span root radii upstream.
      -- Finish its taper inside this owner's volume, before the box edge.
      local root=geometry.root[i]
      local span=1.10+(.75+1.35*shear)*past
      if d.fantasy then
        span=span*(1.35+.55*past)
        level=math.min(.81,level+.047*past)
      end
      span=math.min(span,.19+.5*(root[1]-.046)/root[3])
      d.evolution667.ice[i]={level,math.max(.25,span),
        (.07+(d.fantasy and .43 or .32)*past)*lifeFade*core.lift,phase+.23*i}
    end
  end
  d.parentTop549=d.top
  d.top=d.base+parentHeight*ratio
  d.parentFraction549=1/ratio
  d.coreCount549=n
  d.corePackets549=geometry
  d.coreTowers549=true
end

local coreCode=[[
uniform VolumeImage plume549;
uniform vec4 coreRoot549[5];
uniform vec4 coreState549[5];
uniform int coreCount549;
uniform float parentFraction549;
float regionalWater549(vec3 u) {
    float rootZ=.115*parentFraction549;
    if(u.z<=rootZ || u.z>=.988) return 0.;
    // S698. Outside the moving storm the same compact edge profile
    // rejects ice before evaluating individual cores, ribbons and fans.
    vec2 flank=2.*u.xy-1.;
    flank*=flank;
    float inside=1.-flank.x-flank.y+.38*flank.x*flank.y;
    if(inside<=.012) return 0.;
    float boundary=smoothstep(.012,.19,inside)*(1.-smoothstep(.952,.988,u.z));
    float water=0.;
    // Carry each neighbour forward after integrating its ice link. Towers,
    // fans and links combine by max, so evaluation order is immaterial.
    // Test the final index before fetching another pair of uniforms.
    vec4 r=coreRoot549[0],s=coreState549[0];
    for(int i=0;i<5;i++) {
        float h=(u.z-rootZ)/s.x;
        if(h>0. && h<1.) {
            vec2 pos=(u.xy-r.xy)/r.zw;
            float spread=smoothstep(.48,.79,h);
            // Rising columns lean with the common storm flow, then vent into the
            // upper leeward canopy. Nonuniform spreading widens the ice shoulder.
            pos.x=(pos.x+(.08+.20*parcelOwner.w)*h*h+.13*spread)/(1.28+.92*smoothstep(.12,.57,h)+.10*spread);
            pos.y=(pos.y-.10*s.w*h*h)/(1.25+.85*smoothstep(.12,.57,h));
            // Wind shear bends the upper third of each Dragon plume.
            // The dry notch between twisting roots opens into a flared cap.
            if(parcelOwner.w>.5){
                pos.x+=.53*spread*h;
                pos.y+=s.z*h*(.94-1.72*h);
                pos*=vec2(1.19-.67*spread,1.17-.40*spread);
            }
            vec2 point=vec2(s.z*pos.x+s.w*pos.y,-s.w*pos.x+s.z*pos.y);
            if(all(lessThan(abs(point),vec2(1.)))) {
                float moist=Texel(plume549,vec3(.5+.5*point,h)).r;
                water=max(water,moist*s.y);
            }
        }
        // Ice leaves the neighboring convective roots at a common level. The
        // leeward ribbon follows their actual separation instead of flattening
        // or stretching each ascending turret into the anvil itself.
        if(i+1>=coreCount549) break;
        vec4 nextRoot=coreRoot549[i+1],nextState=coreState549[i+1];
        if(u.z<.66 && u.z>.19) {
            vec2 span=(r.zw+nextRoot.zw)*vec2(.71,.49);
            vec2 chord=(nextRoot.xy-r.xy)/span;
            vec2 q=(u.xy-r.xy)/span+vec2(.32+.54*s.x+.11*parcelOwner.w,.18*s.w);
            float t=clamp(dot(q,chord)/max(.0001,dot(chord,chord)),0.,1.);
            float dist=length(q-chord*t);
            float center=.095+.18*parentFraction549+.25*mix(s.x,nextState.x,t);
            // A nonzero link requires rim < 1.04. The two sine weights
            // sum to one, so its half-height is at most .017+sqrt(1.04)*.046.
            if(dist<1.021 && abs(u.z-center)<.065) {
                float sw=.58*sin(dot(u.xy,vec2(79.,43.))+s.w)+.42*sin(dot(u.xy,vec2(-51.,87.))-s.z);
                float z=center+.017*sw;
                float cap=(u.z-z)/(.037+.009*sw);
                float rim=dist*dist+cap*cap;
                float ice=(1.-smoothstep(.27,1.04,rim))*(.145+.055*sw)*mix(s.y,nextState.y,t);
                water=max(water,ice);
            }
        }
        r=nextRoot;
        s=nextState;
    }
    return water*boundary*life.x;
}
float rho(vec3 p) {
    vec3 u=p/(2.*halfSize)+.5;
    if(any(lessThanEqual(u,vec3(0.)))||any(greaterThanEqual(u,vec3(1.)))) return 0.;
    float extra=regionalWater549(u);
    if(u.z>=parentFraction549) return extra;
    return max(extra,parentWater549(p));
}
]]
local function replace(s,find,new)
  local a,b=s:find(find,1,true)
  assert(a and not s:find(find,b+1,true),'unexpected S549 storm shader layout')
  return s:sub(1,a-1)..new..s:sub(b+1)
end
-- The low shelf rolls along the gust edge. The ice fan follows an individual
-- rising column and spreads leeward, with a short rising dome over its root.
-- Both enter rho() itself so directional light and ground receivers see the
-- same shape. The CPU column query below mirrors the full material.
local evolutionCode=[[
uniform vec4 shelf667;
uniform vec4 ice667[5];
float arcus667(vec3 u) {
    if(u.z>.40*parentFraction549) return 0.;
    vec2 r=(u.xy-.5)*shelf667.xy;
    float z=r.y-.08;
    if(abs(z)>.84) return 0.;
    float arc=r.x-(.70-.48*z*z);
    // q*q+h*h < 1 requires |arc+.045| < .135+.023.
    if(abs(arc+.045)>.159) return 0.;
    float wave=.64*sin(18.*z+shelf667.z)+.36*sin(37.*z-.69*shelf667.z);
    float q=(arc+.045-.023*wave)/.135;
    float h=(u.z/parentFraction549-.205-.042*wave+.046*q)/.080;
    float edge=1.-smoothstep(.48,.84,abs(z));
    return .28*shelf667.w*edge*(1.-smoothstep(.20,1.,q*q+h*h));
}
float iceFan667(vec3 u,vec4 r,vec4 a) {
    float dh=u.z-a.x;
    // Fan height <= .021+.027+.058, dome spans .042 +/- .101.
    // The dome is narrower than the maximum fan radius 1.12+.29+.23.
    if(dh<-.107 || dh>.144) return 0.;
    vec2 p=(u.xy-r.xy)/r.zw;
    float q=(p.x+a.y-.38)/a.y;
    if(abs(q)>1.1 || abs(p.y)>1.65) return 0.;
    float wave=.61*sin(4.4*p.y+3.*q+a.w)+.39*sin(9.2*q-3.8*p.y-.7*a.w);
    float lateral=(p.y+.23*wave)/(1.12-.29*q);
    float h=(dh-.021*wave+.027*q)/(.048+.010*wave);
    float fan=1.-smoothstep(.32,1.,q*q+lateral*lateral+h*h);
    vec3 dome=vec3((p.x+.23)*1.9,p.y*1.7,(dh-.042)/.101);
    return a.z*max(fan,1.18*(1.-smoothstep(.04,1.,dot(dome,dome))));
}
]]
function M.apply(program,evolving)
  local water='float rho(vec3 p) {\n    vec3 u=p/(2.*halfSize)+.5;'
  -- Keep the S548 height, water and extinction below its original ceiling.
  -- The increased upper bound is the maximum support of the new towers only.
  program=replace(program,water,[[uniform float parentFraction549;
float parentWater549(vec3 p) {
    vec3 u=p/(2.*halfSize)+.5;
    u.z/=parentFraction549;]])
  -- Keep the parent storm's physical near-field illumination and flash radius.
  for _,factor in ipairs({'.052','.16','.055','.62'}) do
    program=replace(program,'halfSize.z*'..factor,'halfSize.z*parentFraction549*'..factor)
  end
  local section=coreCode:gsub('uniform float parentFraction549;\n','')
  if evolving then
    section=evolutionCode..replace(section,'    float water=0.;','    float water=arcus667(u);')
    local at='    for(int i=0;i<5;i++) {'
    section=replace(section,at,at..'\n        water=max(water,iceFan667(u,r,ice667[i]));')
  end
  return replace(program,'float extinction() { return 15.0/max(65.,halfSize.z*2.); }',
    section..'\nfloat extinction() { return 15.0/max(65.,halfSize.z*2.*parentFraction549); }')
end
function M.send(sh,d)
  local p=d.corePackets549
  -- Send exactly the defined uniforms, including unused slots. This prevents
  -- a shorter-lived owner from inheriting abandoned towers of its predecessor.
  local roots,states={},{}
  for i=1,5 do roots[i]=p.root[i] or {0,0,1,1};states[i]=p.state[i] or {1,0,1,0} end
  sh:send('plume549',M.material());sh:send('coreCount549',d.coreCount549)
  sh:send('parentFraction549',d.parentFraction549)
  sh:send('coreRoot549',unpack(roots));sh:send('coreState549',unpack(states))
  if d.evolution667 then
    local ice=d.evolution667.ice
    for i=d.coreCount549+1,5 do ice[i]={0,1,0,0} end
    sh:send('shelf667',d.evolution667.shelf);sh:send('ice667',unpack(ice))
  end
end
local function sample(x,y,h)
  local X,Y,Z=x*size-.5,y*size-.5,h*size-.5
  local ix,iy,iz=math.floor(X),math.floor(Y),math.floor(Z)
  local fx,fy,fz=X-ix,Y-iy,Z-iz
  local value=0
  for k=0,1 do
    for j=0,1 do
      local row=(clamp(iz+k,0,size-1)*size+clamp(iy+j,0,size-1))*size
      local a=raw:byte(row+clamp(ix,0,size-1)+1)
      local b=raw:byte(row+clamp(ix+1,0,size-1)+1)
      value=value+(a+(b-a)*fx)*(j==0 and 1-fy or fy)*(k==0 and 1-fz or fz)
    end
  end
  return value/255
end
local function arcus(d,x,y,h)
  local f=d.evolution667.shelf
  h=h/d.parentFraction549
  if h>.40 then return 0 end
  local z=(y-.5)*f[2]-.08
  if math.abs(z)>.84 then return 0 end
  local a=(x-.5)*f[1]-(.70-.48*z*z)
  if math.abs(a)>.23 then return 0 end
  local wave=.64*math.sin(18*z+f[3])+.36*math.sin(37*z-.69*f[3])
  local q=(a+.045-.023*wave)/.135
  local v=(h-.205-.042*wave+.046*q)/.080
  return .28*f[4]*(1-smooth(.48,.84,math.abs(z)))*(1-smooth(.20,1,q*q+v*v))
end
local function fan(r,a,x,y,h)
  local dh=h-a[1]
  if dh<-.14 or dh>.16 then return 0 end
  local px,py=(x-r[1])/r[3],(y-r[2])/r[4]
  local q=(px+a[2]-.38)/a[2]
  if math.abs(q)>1.1 or math.abs(py)>1.9 then return 0 end
  local wave=.61*math.sin(4.4*py+3*q+a[4])+.39*math.sin(9.2*q-3.8*py-.7*a[4])
  local z=(py+.23*wave)/(1.12-.29*q)
  local v=(dh-.021*wave+.027*q)/(.048+.010*wave)
  local dome=((px+.23)*1.9)^2+(py*1.7)^2+((dh-.042)/.101)^2
  return a[3]*math.max(1-smooth(.32,1,q*q+z*z+v*v),1.18*(1-smooth(.04,1,dome)))
end
function M.water(d,x,y,height)
  local rootZ=.115*d.parentFraction549
  if height<=rootZ or height>=.988 then return 0 end
  local value=d.evolution667 and arcus(d,x,y,height) or 0
  for i,r in ipairs(d.corePackets549.root) do
    local s=d.corePackets549.state[i]
    if d.evolution667 then value=math.max(value,fan(r,d.evolution667.ice[i],x,y,height)) end
    local nextRoot=d.corePackets549.root[i+1]
    if nextRoot and height<.66 and height>.19 then
      local nextState=d.corePackets549.state[i+1]
      local sx,sz=(r[3]+nextRoot[3])*.71,(r[4]+nextRoot[4])*.49
      local ax,az=(nextRoot[1]-r[1])/sx,(nextRoot[2]-r[2])/sz
      local qx,qz=(x-r[1])/sx+.32+.54*s[1]+(d.fantasy and .11 or 0),(y-r[2])/sz+.18*s[4]
      local t=clamp((qx*ax+qz*az)/math.max(.0001,ax*ax+az*az),0,1)
      local dist=(qx-ax*t)^2+(qz-az*t)^2
      if dist<1.12^2 then
        local sw=.58*math.sin(79*x+43*y+s[4])+.42*math.sin(-51*x+87*y-s[3])
        local z=.095+.18*d.parentFraction549+.25*(s[1]+t*(nextState[1]-s[1]))+.017*sw
        local cap=(height-z)/(.037+.009*sw)
        local ice=(1-smooth(.27,1.04,dist+cap*cap))*(.145+.055*sw)*(s[2]+t*(nextState[2]-s[2]))
        value=math.max(value,ice)
      end
    end
    local h=(height-rootZ)/s[1]
    if h>0 and h<1 then
      local spread=smooth(.48,.79,h)
      local px=((x-r[1])/r[3]+(.08+(d.fantasy and .20 or 0))*h*h+.13*spread)/(1.28+.92*smooth(.12,.57,h)+.10*spread)
      local py=((y-r[2])/r[4]-.10*s[4]*h*h)/(1.25+.85*smooth(.12,.57,h))
      if d.fantasy then
        px=(px+.53*spread*h)*(1.19-.67*spread)
        py=(py+s[3]*h*(.94-1.72*h))*(1.17-.40*spread)
      end
      local a,b=s[3]*px+s[4]*py,-s[4]*px+s[3]*py
      if math.abs(a)<1 and math.abs(b)<1 then value=math.max(value,sample(.5+.5*a,.5+.5*b,h)*s[2]) end
    end
  end
  local fx,fz=(2*x-1)^2,(2*y-1)^2
  local boundary=smooth(.012,.19,1-fx-fz+.38*fx*fz)*(1-smooth(.952,.988,height))
  return value*d.lifeScale*boundary
end
return M
