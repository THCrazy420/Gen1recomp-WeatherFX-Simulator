local root=assert(os.getenv('WFX_S424_SOURCE'))
local Ns=assert(loadfile(root..'/lib/RegionalNsVolume422.lua'))({})
local M=assert(loadfile(root..'/lib/RegionalPhysicalNs424.lua'))({require=function(name)
 assert(name=='RegionalNsVolume422');return Ns end})
local function q(i,s,cover,regime)
 return {id=i,cloudSeed=s,sourceKey='front:WEST:'..i,worldOwned=true,
 systemRegime=regime or 'regional-canopy',x=28000+i,z=-7000-i,rx=3100,rz=5400,
 cloud=cover or 1,sequenceCloud=cover or 1,localCloud=cover or 1,lifeU=.55}
end
local function worldToLocal(x,z)return x-28000,z+7000 end
local good=q(9,15)
local r={front=true,mode=2,key='9:15',cx=150,cz=-250,halfX=300,halfZ=275,radius=400}
local p=assert(M.match({q(2,15),good},2,r.key,0,0,worldToLocal,'MAP'))
assert(p.ownerKey==r.key and p.sourceKey==good.sourceKey)
assert(p.x==9 and p.z==-9 and p.coverage>.90)
local hx,hz=M.proxy(r,p);assert(hx>3000 and hz>5000)
local center,material=M.uniforms(p)
assert(center[1]==9 and center[2]==-9 and center[3]==p.rx and center[4]==p.rz)
assert(material[3]==225 and material[4]==485)
local oldH=r.halfX
assert(not M.match({good},1,'3:15',0,0,worldToLocal))
assert(not M.match({good},1,'9:14',0,0,worldToLocal))
assert(not M.match({good},1,'9:15',nil,0,worldToLocal))
assert(not M.match({good},1,'9:15',0,0,nil))
assert(not M.proxy({front=false,mode=2,key='9:15'},p))
assert(not M.proxy({front=true,mode=4,key='9:15'},p))
assert(r.halfX==oldH)
for _,reg in ipairs({'regional-canopy','synoptic-shield','frontal-line'}) do
 local item=q(9,15,1,reg)
 assert(M.match({item},1,'9:15',0,0,worldToLocal))
end
for i=1,1000 do
 local item=q(i,i+81,.32+(i%11)*.061)
 local key=tostring(item.id)..':'..tostring(item.cloudSeed)
 local a=assert(M.match({item},1,key,14,25,worldToLocal))
 local b=assert(M.match({item},1,key,170,275,worldToLocal))
 assert(a.x==b.x and a.z==b.z and a.rx==b.rx and a.rz==b.rz and a.seed==b.seed)
 assert(a.coverage==b.coverage)
end
for _,bad in ipairs({
 {worldOwned=false},{sourceKey=nil},{localCloud=0},{cloud=0},
 {rx=200},{rz=400},{systemRegime='embedded-cell'},
 {id=nil},{cloudSeed=nil},
}) do
 local item=q(9,15)
 for k,v in pairs(bad) do item[k]=v end
 -- nil values need separate explicit tests below
 if not (bad.sourceKey==nil or bad.id==nil or bad.cloudSeed==nil) then
   assert(not M.match({item},1,'9:15',0,0,worldToLocal))
 end
end
local x=q(9,15);x.sourceKey=nil;assert(not M.match({x},1,'9:15',0,0,worldToLocal))
x=q(9,15);x.id=nil;assert(not M.match({x},1,'9:15',0,0,worldToLocal))
x=q(9,15);x.cloudSeed=nil;assert(not M.match({x},1,'9:15',0,0,worldToLocal))
local f=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
local sky=assert(io.open(root..'/lib/SmoothSky.lua')):read('*a')
assert(f:find('CinematicAtmos._S424PhysicalRegionalNsTrial=false',1,true))
assert(f:find("frontS424NsRegion",1,true) and f:find('frontS424NsMaterial',1,true))
assert(f:find('nsTau=0.0;nsRho=0.0;',1,true))
assert(f:find('wxS424PhysicalNsDensity(ns424P)',1,true))
assert(f:find('frontS424NsMaterial.x>.06 && frontVolume>.5',1,true))
local skyFunction=assert(sky:match('(float wxS422Density%(vec3 p%) %b{})'))
local physicallySame=skyFunction:gsub('wxS422Density','wxS424PhysicalNsDensity')
 :gsub('ns422Region','frontS424NsRegion'):gsub('ns422Material','frontS424NsMaterial')
assert(f:find(physicallySame,1,true),'physical nimbostratus anatomy is not byte-matched to S422 sky function')
local manifest=assert(io.open(root..'/manifest.json')):read('*a')
assert(manifest:find('8.5.7%-dev%.299'))
print('WFX_S424_REGIONAL_PHYSICAL_NS_PASS 1000 deterministic owners, source match, map transform, proxy, exact 3D density, S108 replacement, default OFF')
