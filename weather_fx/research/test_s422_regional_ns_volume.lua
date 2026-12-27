-- Deterministic world-owned storm ceiling qualification, no optical preview approved.
local root=assert(os.getenv('WFX_S422_SOURCE'))
local M=assert(loadfile(root..'/lib/RegionalNsVolume422.lua'))({})
local function q(k,x,z,lc,cloud,kind)
 return {sourceKey=k,worldOwned=true,systemRegime=kind or 'regional-canopy',
   x=x,z=z,rx=3900,rz=5900,localCloud=lc,sequenceCloud=cloud,
   cloud=cloud,lifeU=.55}
end
local n=0
for i=1,1000 do
 local key='front:EXACT:'..i
 local a=q(key,15250+i*.3,-4900+i*.24,.40+(i%9)/15,.75+(i%5)/22)
 local x=assert(M.choose({a},1,15000, -5000))
 local y=assert(M.choose({a},1,15000, -5000))
 assert(x.seed==y.seed and x.x==y.x and x.rx==y.rx and x.relativeX==y.relativeX)
 assert(math.abs(x.relativeX-(a.x-15000))<1e-6)
 local moved=assert(M.choose({a},1,15300, -4750))
 assert(moved.x==x.x and moved.z==x.z and moved.seed==x.seed,
   'camera movement changed cloud identity')
 assert(math.abs(moved.relativeX-x.relativeX+300)<1e-6)
 local area,mat=M.uniforms(x)
 assert(area[3]>a.rx and area[4]>a.rz and mat[3]==225 and mat[4]==485)
 assert(mat[1]>0 and mat[1]<=1 and mat[2]==x.seed)
 n=n+1
end
local ok=q('front:TEST',200,250,1,1)
assert(not M.choose({q('a',100,200,0,1)},1,0,0))
assert(not M.choose({q('b',100,200,1,0)},1,0,0))
local c=q('c',100,200,1,1);c.worldOwned=false;assert(not M.choose({c},1,0,0))
c=q('d',100,200,1,1);c.sourceKey=nil;assert(not M.choose({c},1,0,0))
c=q('e',100,200,1,1);c.rx=700;assert(not M.choose({c},1,0,0))
c=q('f',100,200,1,1,'embedded-cell');assert(not M.choose({c},1,0,0))
assert(not M.choose({ok},1,nil,0) and not M.choose({ok},1,0/0,0))
local a=q('front:a',1000,1500,.5,.7)
local b=q('front:b',1300,1800,.9,.95)
local s1=assert(M.choose({a,b},2,0,0))
local s2=assert(M.choose({b,a},2,0,0))
assert(s1.sourceKey==s2.sourceKey,'owner order modified chosen sky')
for _,kind in ipairs({'regional-canopy','frontal-line','synoptic-shield'}) do
 local c=q(kind,100,200,1,1,kind)
 assert(M.choose({c},1,0,0),'qualified physical storm regime missing')
end
local sky=assert(io.open(root..'/lib/SmoothSky.lua')):read('*a')
local main=assert(io.open(root..'/main.lua')):read('*a')
local dist=assert(io.open(root..'/lib/DistantWeather.lua')):read('*a')
assert(sky:find('SmoothSky._S422RegionalNsVolumeTrial=false',1,true),'trial must ship OFF')
assert(sky:find('S._S420RegionalStormTrial==true',1,true),'missing parent gate')
assert(sky:find('C._S421RegionalOvercastTrial==true',1,true),'missing overcast gate')
assert(sky:find("pcall(V.require,'DramalessAtmos')",1,true),'native renderer bridge namespace not used')
assert(not sky:find("pcall(V.require,'CinematicAtmos')",1,true),'broken root namespace for live S421 renderer')
assert(sky:find('wxS422RegionalCloud(ray,sc,rgb)',1,true),'3D ray integral disconnected')
assert(sky:find('if (ns422Material.x<=.06)',1,true),'zero-source no-op missing')
assert(main:find('eyeY=HostVoxel3D and HostVoxel3D.eye',1,true),'camera-world Y not supplied')
assert(dist:find('function D.observerWorld()',1,true),'canonical storm observer missing')
local manifest=assert(io.open(root..'/manifest.json')):read('*a')
assert(manifest:find('8.5.7%-dev%.297'))
print('WFX_S422_WORLD_OWNED_NS_SOURCE_PASS',n,'owner variants','source exact','map/observer stability','remote/clearing/fallback','6-step 3D ray shader connected','OFF default')
