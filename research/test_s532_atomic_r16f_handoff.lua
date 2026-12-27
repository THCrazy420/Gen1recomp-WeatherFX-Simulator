-- S532 private OFF by default; only original LuaJIT source cache transitions.
-- Fake GPU exercises EXACT R16F upload sizes and handle lifetimes; no native
-- pixels, shader bindings, weather/front continuity or artwork asserted.
local root=assert(os.getenv('WFX_S531_SOURCE_ROOT'))
local grammar=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local a419=assert(loadfile(root..'/lib/CloudAnatomy419.lua'))({})
local a531=assert(loadfile(root..'/lib/CloudAnatomy531.lua'))({})
local deps={CloudFormationSystem413=grammar,CloudAnatomy419=a419,CloudAnatomy531=a531}
local V={require=function(name) return assert(deps[name],name) end}
local G=assert(loadfile(root..'/lib/CloudVolumeGenerator414.lua'))(V)
G.WIDTH=8;G.HEIGHT=8;G.DEPTH=8;G.SLICES_PER_FRAME=4
G.MAX_OWNERS=1;G.S532_EXTRA_STAGING=1
local uploads,releases,n=0,0,0
local catalog={unpackVolume=function(raw,w,h,d)
 assert(#raw==w*h*d*2,'bad actual R16F GPU bytes');uploads=uploads+1
 n=n+1
 return {serial=n,release=function(self) assert(not self.released,'GPU double release');self.released=true;releases=releases+1 end}
end}
local key='S532:world-owned:stratocumulus:same-original-id'
local count=0
local function chk(p,s) count=count+1;assert(p,s or ('assertion '..count)) end
local function pair()return G.getPair(catalog,key,'stratocumulus',{humidity=.70,shear=.32,convection=.7}) end
local function frame() G.nextFrame();local a,b,dim,e=pair();chk(G.stats().entries<=2,'resident pair budget exceeded');chk(G.stats().maxFrameSlices<=4,'four slice frame cap exceeded');return a,b,dim,e end
chk(G._S532AtomicRevisionHandoffTrial==false,'new behavior MUST default OFF')
G._S531AllGenusSourceAnatomyTrial=false
for _=1,100 do local a=frame();if a then break end end
local oldA,oldB,_,oldEntry=pair()
chk(oldA and oldB and oldEntry.state=='ready','legacy original source unavailable')
chk(oldEntry.owner==key,'world owner changed')
G._S532AtomicRevisionHandoffTrial=true
G._S531AllGenusSourceAnatomyTrial=true
local fallback=0
for _=1,140 do
 local a,b,dim,e=frame()
 chk(a~=nil and b~=nil,'ready old volume disappeared while S531 revision builds')
 chk(e.owner==key,'world ownership mismatch')
 chk(dim[1]==8 and dim[2]==8 and dim[3]==8,'dimension order changed')
 if a==oldA then
  fallback=fallback+1;chk(b==oldB,'mixed generations A/B')
 else
  chk(a~=oldA and b~=oldB,'mixed generations on promotion')
  chk(e.recipe._s531Anatomy==true,'new source not promoted')
  break
 end
end
chk(fallback>1 and fallback<120,'old ready pair did not bridge replacement')
chk(G.stats().s532Promotions>=1,'promotion not recorded')
for _=1,5 do frame() end
chk(oldA.released and oldB.released,'original pair not retired two frames after replacement')
chk(G.stats().entries==1 and G.stats().s532Retired>=1,'retirement did not reclaim GPU pair')
local newA,newB=pair()
-- Reverse source revision. No 2D hole while original rebuilds.
G._S531AllGenusSourceAnatomyTrial=false
local returned=false
for _=1,140 do
 local a,b,_,e=frame()
 chk(a and b,'reverse generation showed blank screen')
 if a==newA then chk(b==newB,'reverse bridge mismatched');else
  chk(e.recipe._s531Anatomy~=true,'reverse failed to restore legacy source')
  returned=true;break
 end
end
chk(returned,'reverse source transition never became ready')
for _=1,6 do frame() end
chk(newA.released and newB.released,'new revision not retired after reverse promotion')
chk(G.stats().entries==1,'resident source exceeds quota after reversal')
-- Staging disabled when flag OFF: new ready old-style source still preserved
-- as test fixture; the source itself must not introduce visible replacement.
local before=G.stats()
chk(before.s532Fallbacks>=fallback,'source bridge statistics missing')
G.releaseAll()
chk(G.stats().entries==0,'releaseAll left stale entries')
chk(releases==uploads,'GPU pair handles leaked after releaseAll')
print('WFX_S532_ATOMIC_SOURCE_ONLY_PASS','assertions',count,'uploads',uploads,
 'releases',releases,'fallbackFrames',fallback,'promotions',before.s532Promotions,
 'retired',before.s532Retired,'nativeVisualProof',false)
