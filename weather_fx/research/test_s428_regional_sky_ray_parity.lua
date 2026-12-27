-- S428 source-qualified sky BACKGROUND volume. Numerical geometry and code
-- contract; no claim of actual native visuals/128+ GPU ray performance.
local root=assert(os.getenv('WFX_S428_SOURCE'))
local N=assert(loadfile(root..'/lib/RegionalSkyRay428.lua'))({})
local sky=assert(io.open(root..'/lib/SmoothSky.lua')):read('*a')
local phys=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
local manifest=assert(io.open(root..'/manifest.json')):read('*a')
assert(manifest:find('8.5.7%-dev%.303'),'S428 manifest version mismatch')
assert(sky:find('SmoothSky._S428RegionalSkyRayParityTrial=false',1,true),'must ship OFF')
assert(sky:find('uniform float ns428SkyRayParity;',1,true))
assert(sky:find('ns428SkyRayParity>.5 ?',1,true))
assert(sky:find('wxS428NsRaySupport(ray)',1,true))
assert(sky:find('float stepT=(hit.y-hit.x)/12.0;',1,true))
assert(sky:find('for (int i=0;i<12;i++)',1,true))
assert(sky:find('float disc=b*b-a*c;',1,true))
assert(sky:find('float c=dot(origin,origin)-1.09*1.09;',1,true))
assert(sky:find('vec2 invSize=1.0/max(ns422Region.zw,vec2(1.0));',1,true))
assert(sky:find('"ns428SkyRayParity",enabled428 and 1 or 0',1,true),'must send per draw')
assert(sky:find("pcall(V.require,'RegionalSkyRay428')",1,true))
assert(sky:find('enabled428=ok and Ray and Ray.qualified',1,true))
assert(not phys:find('frontS428SkyRay',1,true),'should not change source-owned S108 ray')
local legacy=assert(sky:match('(vec3 wxS422RegionalCloud%(vec2 horizontal,vec2 screenPoint,vec3 underSky%) %b{})'))
assert(legacy:find('if (angle<=.012) return underSky;',1,true),'old path must be byte-preserved')
assert(legacy:find('float farT=min(9500.0,',1,true),'old OFF path must be byte-preserved')
assert(legacy:find('for (int i=0;i<6;i++)',1,true),'old OFF path six samples')
local parentDensity=assert(sky:match('(float wxS422Density%(vec3 p%) %b{})'))
 :gsub('wxS422Density','wxS424PhysicalNsDensity')
 :gsub('ns422Region','frontS424NsRegion')
 :gsub('ns422Material','frontS424NsMaterial')
assert(phys:find(parentDensity,1,true),'must keep sky/physical density exact')
local base={regime='regional-canopy',worldOwned=true,sourceKey='front:OLIVINE:12',
  x=9000,z=6500,relativeX=9000,relativeZ=6500,rx=11000,rz=7000,coverage=.7,seed=.28}
local area={9000,6500,11000,7000}
local mat={.7,.28,225,485}
assert(N.qualified(base,area,mat,20,500))
local function copy(t) local out={} for k,v in pairs(t) do out[k]=v end return out end
local checks=0
for i=1,1000 do
 local p=copy(base);p.sourceKey='front:OLIVINE:'..i
 assert(N.qualified(p,area,mat,20,500))
 p.worldOwned=false;assert(not N.qualified(p,area,mat,20,500));p.worldOwned=true
 p.sourceKey='';assert(not N.qualified(p,area,mat,20,500));p.sourceKey=base.sourceKey
 p.relativeX=p.relativeX+2;assert(not N.qualified(p,area,mat,20,500));p.relativeX=base.relativeX
 p.seed=p.seed+.03;assert(not N.qualified(p,area,mat,20,500));p.seed=base.seed
 p.rx=0;assert(not N.qualified(p,area,mat,20,500));p.rx=base.rx
 p.regime='embedded-cell';assert(not N.qualified(p,area,mat,20,500));p.regime=base.regime
 assert(not N.qualified(p,area,{.7,.28,485,225},20,500))
 assert(not N.qualified(p,area,mat,0/0,500))
 assert(not N.qualified(p,area,mat,20,0))
 checks=checks+1
end
-- For every source-ellipse interior point on a ray, the clipped interval must
-- include it, plus reject all strict exterior visits when no valid interval.
math.randomseed(4282026)
local geometry=0
for i=1,5000 do
 local rx,rz=math.random(1400,9000),math.random(1700,13000)
 local cx,cz=math.random(-12000,12000),math.random(-12000,12000)
 local eyeY=math.random(-100,650)
 local phi=math.random()*math.pi*2
 local elevation=(math.random()-.5)*1.8
 local dx,dy,dz=math.cos(phi)*math.cos(elevation),math.sin(elevation),math.sin(phi)*math.cos(elevation)
 if i%29==0 then dx,dy,dz=0,1,0 end
 local lo,hi=N.intersect(dx,dy,dz,eyeY,cx,cz,rx,rz,225,485,200000)
 assert((lo==nil)==(hi==nil))
 if lo then assert(lo>=0 and hi<=200000 and hi>lo) end
 for j=0,12 do
  local t=j*1000
  local rr=math.sqrt(((dx*t-cx)/rx)^2+((dz*t-cz)/rz)^2)
  local y=eyeY+dy*t
  if rr<1.09-1e-5 and y>225+1e-5 and y<485-1e-5 then
   assert(lo and t>=lo-1e-3 and t<=hi+1e-3,'missed true XYZ density support')
  end
  geometry=geometry+1
 end
end
-- Horizon-veto regression. Real cloud at >9500, below old angle cutoff,
-- reachable at 0.010 rad from eyeY=100, source centered at t~14500.
local elev=.010
local dx,dy=math.cos(elev),math.sin(elev)
local lo,hi=N.intersect(dx,dy,0,100,15200,0,7700,8000,225,485,200000)
assert(lo and hi and lo>9500 and hi>lo+1000,'old hard horizon would have hidden valid cloud')
-- Translate observer and source in WORLD by exactly the same amount: the
-- observer-relative ellipse must be unchanged; no camera-attached clouds.
for i=1,100 do
 local shiftX,shiftZ=math.random(-100000,100000),math.random(-100000,100000)
 local movedX=base.x+shiftX-shiftX
 local movedZ=base.z+shiftZ-shiftZ
 local a,b=N.intersect(.9,.13,.4,42,base.relativeX,base.relativeZ,base.rx,base.rz,225,485,200000)
 local c,d=N.intersect(.9,.13,.4,42,movedX,movedZ,base.rx,base.rz,225,485,200000)
 assert(a==c and b==d)
end
-- Twelve samples in a low-angle long segment should outperform six for the
-- smooth, multi-scale density spectrum. This is NOT a real GPU benchmark.
local e6,e12=0,0
for i=1,800 do
 local length=1600+8500*math.random()
 local phase=math.random()*2*math.pi
 local freq=450+850*math.random()
 local function rho(t)
  return .4+.14*math.sin(t/freq*2*math.pi+phase)+.09*math.sin(t/freq*1.6+phase*.47)
 end
 local truth=N.integrate(rho,0,length,.8,96)
 local six=N.integrate(rho,0,length,.8,6)
 local twelve=N.integrate(rho,0,length,.8,12)
 e6=e6+(six-truth)^2;e12=e12+(twelve-truth)^2
end
local rmse6=math.sqrt(e6/800);local rmse12=math.sqrt(e12/800)
assert(rmse12<rmse6*.9,'higher-density sky integration should reduce aliasing in test spectrum')
print(('WFX_S428_SKY_RAY_SOURCE_PASS owners=%d physical_points=%d horizon_cliff=REMOVED world_rebase=PASS S422_OFF_EXACT=PASS density_match=PASS six_RMSE=%.6f twelve_RMSE=%.6f'):format(checks,geometry,rmse6,rmse12))
