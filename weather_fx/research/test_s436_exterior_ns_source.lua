-- Source-owned observer-independent storm selection, OFF reversion, and
-- invalid storm qualifiers. Execute in host LuaJIT 5.1 with WFX_S436_SOURCE.
local root=assert(os.getenv('WFX_S436_SOURCE'))
local M=assert(loadfile(root..'/lib/RegionalNsVolume422.lua'))({})
assert(M._S436SourceOwnedExteriorNsTrial==false)
local orig={id=6,cloudSeed=8,sourceKey='front:OLIVINE:12',worldOwned=true,
  systemRegime='regional-canopy',x=6200,z=-2000,rx=3200,rz=4900,
  localCloud=0,sequenceCloud=.86,cloud=.82,lifeU=.52}
local function copy(v)local t={}for k,x in pairs(v)do t[k]=x end return t end
local outer=copy(orig);outer.localCloud=0
local inside=copy(orig);inside.localCloud=.98
local old=M.choose({outer},1,0,0)
assert(old==nil,'OFF exterior must retain original S422 legacy behavior')
M._S436SourceOwnedExteriorNsTrial=true
local far=assert(M.choose({outer},1,0,0))
local near=assert(M.choose({inside},1,0,0))
assert(far.sourceKey==near.sourceKey and far.coverage==near.coverage)
assert(far.x==outer.x and far.z==outer.z)
assert(far.coverage>0.5 and far.coverage<1)
local a,b=M.uniforms(far)
assert(a[3]==outer.rx*1.20 and a[4]==outer.rz*1.20)
assert(b[3]==225 and b[4]==485 and b[1]==far.coverage)
for i=1,500 do
  local q=copy(orig);q.sourceKey='front:SOURCE:'..i;q.localCloud=0;
  q.sequenceCloud=(i%99)/100;q.cloud=.8
  local c=M.choose({q},1,0,0)
  assert((c~=nil)==(q.sequenceCloud>.065))
end
for _,k in ipairs({'worldOwned','sourceKey','systemRegime'}) do
 local q=copy(orig)
 if k=='worldOwned' then q[k]=false elseif k=='sourceKey' then q[k]='' else q[k]='none' end
 assert(M.choose({q},1,0,0)==nil)
end
local q=copy(orig);q.sequenceCloud=0;assert(M.choose({q},1,0,0)==nil)
M._S436SourceOwnedExteriorNsTrial=false
assert(M.choose({outer},1,0,0)==nil)
print('S436_SOURCE_OWNED_EXTERIOR_NS_PASS 500 fixture cases + same-owner/coordinate/reversion')
