local root=assert(os.getenv('WFX_S425_SOURCE'))
local M=assert(loadfile(root..'/lib/RegionalConvectiveCells425.lua'))({})
local function make(i)
 local key='front:OLIVINE:'..i
 local field={sourceKey=key,ownerKey=tostring(i)..':8',worldOwned=true,
   x=200+i*10,z=300-i*6,rx=5000,rz=6700,low=225,high=485,coverage=.92}
 local front={front=true,mode=2,key=field.ownerKey,convective=.9,cx=150,cz=120}
 return field,front
end
local found=0
for i=1,1000 do
 local f,r=make(i)
 local a=assert(M.build(f,r))
 local b=assert(M.build(f,r))
 assert(a.sourceKey==f.sourceKey and a.ownerKey==r.key)
 assert(a.band[1]==f.low+18 and a.band[2]>f.high and a.band[4]>0)
 for j=0,2 do
   local name='cell'..j
   local x,y,z,s=unpack(a[name]);local x2,y2,z2,s2=unpack(b[name])
   assert(x==x2 and y==y2 and z==z2 and s==s2)
   assert(s>0 and z>0 and math.abs(x-f.x)<f.rx and math.abs(y-f.z)<f.rz)
 end
 assert(M.hasValidOriginalSource(a,r,{field=8},true,true))
 assert(not M.hasValidOriginalSource(a,r,{field=2},true,true))
 assert(not M.hasValidOriginalSource(a,r,{field=8},false,true))
 assert(not M.hasValidOriginalSource(a,r,{field=8},true,false))
 found=found+1
end
local f,r=make(9)
assert(not M.build(f,{front=true,mode=4,key=r.key,convective=1}))
assert(not M.build(f,{front=true,mode=2,key='wrong',convective=1}))
assert(not M.build(f,{front=true,mode=2,key=r.key,convective=0}))
assert(not M.build(f,{front=true,mode=2,key=r.key,convective=.001}))
local bad=make(9);bad.worldOwned=false;assert(not M.build(bad,r))
bad=make(9);bad.coverage=.1;assert(not M.build(bad,r))
bad=make(9);bad.sourceKey=nil;assert(not M.build(bad,r))
bad=make(9);bad.rx=250;assert(not M.build(bad,r))
local a,b,c,d=M.shaderUniforms(nil);assert(a[4]==0 and b[4]==0 and c[4]==0 and d[4]==0)
local str=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
assert(str:find('CinematicAtmos._S425RegionalConvectiveCellsTrial=false',1,true))
assert(str:find('wxS425OneCell',1,true) and str:find('wxS425CellSegment',1,true))
assert(str:find("Cells.hasValidOriginalSource(f425,r,owner,valid>0",1,true))
assert(str:find('coreTau=winner.x;',1,true))
assert(str:find('nsTau*=1.0-smoothstep',1,true))
local manifest=assert(io.open(root..'/manifest.json')):read('*a')
assert(manifest:find('8.5.7%-dev%.300'))
print('WFX_S425_SOURCE_PASS 1000 exact parent cell-owner fixtures + fallback + S108 per-draw/sampler gating')
