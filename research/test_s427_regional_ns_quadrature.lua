-- Weather FX S427: reproducible CPU geometry/numerical contract & source audit.
-- Does NOT substitute for Gen1Recomp native shaders or real hardware profiling.
local root=assert(os.getenv('WFX_S427_SOURCE'))
local N=assert(loadfile(root..'/lib/RegionalNsTransport427.lua'))({})
local code=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
local sky=assert(io.open(root..'/lib/SmoothSky.lua')):read('*a')
local manifest=assert(io.open(root..'/manifest.json')):read('*a')
assert(manifest:find('8.5.7%-dev%.302'))
assert(code:find('CinematicAtmos._S427RegionalNsQuadratureTrial=false',1,true))
assert(code:find('uniform float frontS427NsIntegrate;',1,true))
assert(code:find('wxS427NsFootprintClip(ray,layerLo,layerHi)',1,true))
assert(code:find('vec3 nsA=cameraPos+ray*mix(layerLo,layerHi,.1127016654);',1,true))
assert(code:find('vec3 nsB=cameraPos+ray*mix(layerLo,layerHi,.8872983346);',1,true))
assert(code:find('nsRho=(5.0*rhoA+8.0*nsRho+5.0*rhoB)/18.0;',1,true))
assert(code:find('s427Coverage=frontS427NsIntegrate>.5 ?',1,true))
assert(code:find('frontS106ExtinctionGain*.70*s427Coverage/max(22.0,meanFreePath)',1,true))
assert(code:find("frontS427NsIntegrate',s427Enabled and 1 or 0",1,true))
assert(code:find('CinematicAtmos._S424PhysicalRegionalNsTrial==true and\n            Ns427.qualified',1,true))
assert(code:find('rhoA*=1.0-smoothstep(.04,.17,wxS122NativeRho(nsA))',1,true))
assert(code:find('rhoB*=1.0-smoothstep(.04,.17,wxS122NativeRho(nsB))',1,true))
assert(not sky:find('S427RegionalNsQuadratureTrial',1,true),'S427 must not edit sky ownership')
local identicalSky=assert(sky:match('(float wxS422Density%(vec3 p%) %b{})'))
:gsub('wxS422Density','wxS424PhysicalNsDensity')
:gsub('ns422Region','frontS424NsRegion'):gsub('ns422Material','frontS424NsMaterial')
assert(code:find(identicalSky,1,true),'S424/S422 original density must remain matched')
local yes=0
for i=1,1200 do
 local key='front:OLIVINE:'..i
 local front={front=true,mode=2,key=key}
 local field={worldOwned=true,sourceKey=key,ownerKey=key,x=i,z=-i,rx=4550,rz=6300,low=225,high=485,coverage=.75}
 assert(N.qualified(field,front,{field=8},true,true))
 assert(not N.qualified(field,front,{field=2},true,true))
 assert(not N.qualified(field,front,{field=8},false,true))
 assert(not N.qualified(field,front,{field=8},true,false))
 assert(not N.qualified(field,{front=true,mode=2,key=key..'x'},{field=8},true,true))
 assert(not N.qualified(field,{front=true,mode=4,key=key},{field=8},true,true))
 assert(not N.qualified(field,{front=true,mode=2,key=key,_detachedWispOnly=true},{field=8},true,true))
 local f2={worldOwned=true,sourceKey=field.sourceKey,ownerKey=key,x=i,z=-i,rx=4550,rz=6300,low=225,high=485,coverage=.03}
 assert(not N.qualified(f2,front,{field=8},true,true))
 f2.coverage=.75;f2.x=math.huge
 assert(not N.qualified(f2,front,{field=8},true,true))
 f2.x=i;f2.worldOwned=false
 assert(not N.qualified(f2,front,{field=8},true,true))
 yes=yes+1
end
-- Geometry: exact analytic elliptic cylinder intersection. For any checked
-- world-ray sample strictly INSIDE the source cloud support, the clipped ray
-- must include it. No 'screen-height' or camera attachment in this model.
math.randomseed(4272026)
local checks=0
for i=1,5000 do
 local cx,cz=math.random(-5000,5000),math.random(-5000,5000)
 local rx,rz=math.random(1400,7600),math.random(1700,12000)
 local px,pz=cx+(math.random()*4-2)*rx,cz+(math.random()*4-2)*rz
 local a=math.random()*math.pi*2
 local dx,dz=math.cos(a),math.sin(a)
 if i%13==0 then dx,dz=0,0 end
 local lo,hi=0,8000
 local q,r=N.clipFootprint(px,pz,dx,dz,cx,cz,rx,rz,lo,hi)
 assert((q==nil)==(r==nil))
 if q then assert(q>=lo-1e-7 and r<=hi+1e-7 and r>q) end
 for j=0,14 do
  local t=hi*j/14
  local xx=(px+dx*t-cx)/rx
  local zz=(pz+dz*t-cz)/rz
  if xx*xx+zz*zz < 1.09^2-1e-7 then
   assert(q and q<=t+1e-5 and r>=t-1e-5,'physical Ns support was incorrectly clipped')
  end
  checks=checks+1
 end
end
-- Exact degree-5 Gauss-Legendre moments over [0,1] and source coverage.
for degree=0,5 do
 for _,coverage in ipairs({.07,.25,.51,.87,1}) do
  local got=N.integrateDensity(function(t) return t^degree end,0,1,coverage)
  local expected=coverage/(degree+1)
  assert(math.abs(got-expected)<1e-9,('Gauss3 polynomial moment %d (%g vs %g)'):format(degree,got,expected))
 end
end
local eps=0.0
local midpoint=0.0
local gauss=0.0
for i=1,1800 do
 local length=100+1500*math.random()
 local phase=math.random()*2*math.pi
 local wave=850+950*math.random()
 local function rho(t)
  return .42+.20*math.sin(t*2*math.pi/wave+phase)+.05*math.sin(t*2*math.pi/(wave*.48)+.37*phase)
 end
 local exact=0
 for j=0,511 do exact=exact+rho(length*(j+.5)/512)*length/512 end
 local center=rho(length*.5)*length
 local tri=N.integrateDensity(rho,0,length,1)
 midpoint=midpoint+(center-exact)^2
 gauss=gauss+(tri-exact)^2
 eps=eps+(tri-center)^2
end
midpoint=math.sqrt(midpoint/1800)
gauss=math.sqrt(gauss/1800)
assert(gauss<midpoint*.35,'Gauss3 not improving smooth synthetic Ns transport')
assert(eps>0)
print(('WFX_S427_SOURCE_NUMERIC_PASS owners=%d footprint_samples=%d degree5=PASS midpoint_RMSE=%.6f gauss3_RMSE=%.6f optical_error_reduction=%.1f%%'):format(
 yes,checks,midpoint,gauss,100*(1-gauss/midpoint)))
