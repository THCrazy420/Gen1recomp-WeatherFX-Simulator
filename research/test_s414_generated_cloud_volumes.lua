-- S414 source-only executable regressions, independent of Gen1Recomp runtime.
-- Production native 3D binding is separately verified in Yellow and Crystal.
local prefix=assert(os.getenv('WFX_S414_SOURCE'),'set WFX_S414_SOURCE')
local grammar=assert(loadfile(prefix..'/lib/CloudFormationSystem413.lua'))({})
local M=assert(loadfile(prefix..'/lib/CloudVolumeGenerator414.lua'))({require=function(name)
  assert(name=='CloudFormationSystem413');return grammar
end})
local function near(a,b) return math.abs(a-b)<1e-10 end
local total,distinct,nonzero,layerVar=0,0,0,0
local bounds={}
for _,family in ipairs(grammar.FAMILIES) do
  local signatures={};local occupied=0
  for n=1,12 do
    local identity='physical:'..family..':identity:'..n
    local a=assert(M.recipe(identity,family,{humidity=.37+(n%4)*.14,convection=.41+(n%6)*.08,shear=.2+(n%7)*.1}))
    local b=assert(M.recipe(identity,family,{humidity=.77,convection=.11}))
    local sig=family..':'..a.hash..':'..a.lobes[1].phase
    assert(not signatures[sig],'duplicated per-owner formation seed')
    signatures[sig]=true;distinct=distinct+1
    assert(a.key==b.key,'ambient weather reseeded persistent owner')
    assert(a.family==family and a.count>=2 and a.count<=8)
    local mass=0;local peak=0;local moments={}
    for y=1,12 do
      local m=0
      for z=1,10 do for x=1,14 do
        local v=M.sample(a,(x-7.5)/7,(y-6.5)/6,(z-5.5)/5,0)
        assert(v==v and v>=0 and v<=1,'negative/NaN/out-of-bounds volume')
        local v2=M.sample(a,(x-7.5)/7,(y-6.5)/6,(z-5.5)/5,0)
        assert(near(v,v2),'non-deterministic same phase')
        mass=mass+v;m=m+v;if v>peak then peak=v end
        total=total+1
      end end
      moments[y]=m
    end
    if mass>.02 then occupied=occupied+1;nonzero=nonzero+1 end
    local varied=false
    for j=2,12 do if math.abs(moments[j]-moments[j-1])>.025 then varied=true;break end end
    if varied then layerVar=layerVar+1 end
    if n==1 then bounds[family]={mass=mass,peak=peak} end
  end
  assert(occupied>0,'cloud family produces no positive 3D density: '..family)
end
assert(total==10*12*12*10*14 and distinct==120)
assert(nonzero>=112,'too many empty generated clouds')
assert(layerVar>=112,'too many unvaried vertical clouds')
-- Buffer format, incremental budget, atomic pairing, same-owner cache reuse,
-- bounded eviction and genuine release behaviour.
M.WIDTH=32;M.HEIGHT=24;M.DEPTH=12;M.SLICES_PER_FRAME=3;M.MAX_OWNERS=2
local releases=0
local rawKeys={};local calls=0
local cat={unpackVolume=function(raw,w,h,d)
  assert(type(raw)=='string' and #raw==w*h*d*2,'invalid R16F packed byte count')
  assert(w==32 and h==24 and d==12)
  calls=calls+1;rawKeys[calls]=raw
  return {release=function(self) assert(not self.released);self.released=true;releases=releases+1 end}
end}
local function awaitPair(key,family)
  for i=1,25 do
    M.nextFrame()
    local a,b,dimensions,e=M.getPair(cat,key,family,{humidity=.7})
    if a then assert(b and e.owner==key and e.state=='ready');return a,b end
  end
  error('bounded owner generator never completed')
end
local a,b=awaitPair('storm:100:8','cumulonimbus')
assert(M.stats().resident==1 and M.stats().loads==2 and M.stats().completed==1)
M.nextFrame()
local a2,b2=M.getPair(cat,'storm:100:8','cumulonimbus')
assert(a2==a and b2==b and calls==2,'same owner re-uploaded')
local c,d=awaitPair('storm:200:8','cumulonimbus')
assert(rawKeys[1]~=rawKeys[3],'different physical clouds share identical density')
local e,f=awaitPair('storm:300:8','cumulonimbus')
assert(M.stats().entries==2 and M.stats().evictions>=1 and releases>=2,
  'LRU did not bound residency and release exact old texture pair')
assert(not M.getPair(cat,'','cumulonimbus'))
assert(not M.getPair(cat,'storm:x','unknown-family'))
M.releaseAll()
assert(M.stats().entries==0 and releases==6,'source OFF failed to release both resident pairs')
print('WFX_S414_GENERATION_REGRESSION_PASS',total,'voxels',distinct,'owners',
  nonzero,'nonempty',layerVar,'varying',calls,'source texture uploads',releases,'releases')
for _,family in ipairs(grammar.FAMILIES) do
  print('WFX_S414_GENUS_SAMPLE',family,string.format('mass=%.4f peak=%.4f',bounds[family].mass,bounds[family].peak))
end
