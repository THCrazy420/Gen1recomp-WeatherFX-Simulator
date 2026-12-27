-- S416 controlled ENGINEERING tests; not a replacement for native game captures.
local root=assert(os.getenv('WFX_S416_SOURCE'))
local G=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local mods={CloudFormationSystem413=G}
local V={require=function(n) return assert(mods[n],n) end}
local E=assert(loadfile(root..'/lib/CloudPopulationEvolution416.lua'))(V)
local Gen=assert(loadfile(root..'/lib/CloudVolumeGenerator414.lua'))(V)
local ordinary={'cirrus','cirrocumulus','cirrostratus','altocumulus','altostratus',
 'cumulus','stratocumulus','stratus'}
local checked=0
for _,family in ipairs(ordinary) do
 for i=1,100 do
  local recipe=assert(Gen.recipe('WORLD:'..family..':'..i,family,
   {humidity=.35+(i%10)*.04,convection=.40+(i%6)*.08}))
  local cloudA={lifecycleU=.25+(i%7)*.05,fadeAlpha=.75}
  local cloudB={lifecycleU=.35+(i%4)*.08,fadeAlpha=.9}
  local r={family=family,members={cloudA,cloudB},_S415StableOwner=true,key='WORLD:'..i}
  local a=assert(E.controls(r,recipe))
  r.members={cloudB,cloudA}
  local b=assert(E.controls(r,recipe))
  assert(math.abs(a.age-b.age)<1e-12 and math.abs(a.mix-b.mix)<1e-12,'member order altered real world age')
  assert(a.sourceOwner==recipe.key and a.mix>=0 and a.mix<=1 and a.opacity>=0 and a.opacity<=1)
  r.cameraYaw=i*.17;r.offscreen=true
  local c=assert(E.controls(r,recipe))
  assert(c.mix==b.mix,'camera/cull incorrectly advanced or changed cloud')
  checked=checked+1
 end
end
assert(checked==800)
local rec=assert(Gen.recipe('PERSISTENT-TEST-CLOUD','cumulus',{humidity=.7}))
local region={_S136CuOwner={lifecycleU=.55,fadeAlpha=1},key='test',family='cumulus'}
local saved={}
for _,age in ipairs({0,.1,.25,.55,.72,.8,.92,1}) do
 region._S136CuOwner.lifecycleU=age
 local c=assert(E.controls(region,rec))
 saved[#saved+1]=c
 assert(c.age==age and c.opacity>=0 and c.opacity<=1 and c.erosion>=0)
end
for i=2,#saved do assert(saved[i].mix>=saved[i-1].mix,'A/B age control reversed') end
assert(saved[1].opacity<saved[4].opacity,'formation should condense')
assert(saved[#saved].opacity<saved[4].opacity,'late clearing should fade')
assert(saved[#saved].erosion>saved[4].erosion,'entrainment only appears late')
local absent={_S136CuOwner={fadeAlpha=1},family='cumulus'}
assert(E.controls(absent,rec)==nil,'missing authoritative owner time must fail closed')
assert(E.controls(region,{family='bad'})==nil)
region._S136CuOwner.lifecycleU=0/0
assert(E.controls(region,rec)==nil)
-- Three-dimensional textures remain OWNED and unchanged during passage of time.
Gen.WIDTH=8;Gen.HEIGHT=6;Gen.DEPTH=4;Gen.SLICES_PER_FRAME=4;Gen.MAX_OWNERS=3
local uploads,releases=0,0
local cat={unpackVolume=function(bytes,w,h,d)
 assert(#bytes==w*h*d*2);uploads=uploads+1
 return {release=function(self) if not self.dead then releases=releases+1;self.dead=true end end}
end}
assert(not Gen.getPair(cat,'test-persistent','cumulus',{humidity=.7}))
for _=1,5 do Gen.nextFrame() end
local a,b,_,e=Gen.getPair(cat,'test-persistent','cumulus',{humidity=.7})
assert(a and b and e.state=='ready' and uploads==2)
for i=1,100 do
 local age=i/100
 local x=assert(E.controls({_S136CuOwner={lifecycleU=age,fadeAlpha=1}},e.recipe))
 assert(x.mix>=0 and x.mix<=1)
 local aa,bb=Gen.getPair(cat,'test-persistent','cumulus',{humidity=.1})
 assert(aa==a and bb==b and uploads==2,'created/reseeded cloud on life transition')
end
Gen.releaseAll();assert(releases==2 and Gen.stats().entries==0)
print('WFX_S416_POPULATION_LIFECYCLE_PASS',checked,'owner variants',100,'time states','no reuploads')
