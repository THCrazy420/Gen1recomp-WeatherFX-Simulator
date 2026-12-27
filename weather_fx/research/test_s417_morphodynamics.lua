-- Weather FX S417 independent deterministic source/3D topology regression.
-- Lua 5.1 compatible. Native Yellow/Crystal and GLSL validation are separate.
local root=assert(os.getenv('WFX_S417_SOURCE'))
local Grammar=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local modules={CloudFormationSystem413=Grammar}
local V={require=function(n) return assert(modules[n],n) end}
local Gen=assert(loadfile(root..'/lib/CloudVolumeGenerator414.lua'))(V)
local Age=assert(loadfile(root..'/lib/CloudPopulationEvolution416.lua'))(V)
local Morph=assert(loadfile(root..'/lib/CloudMorphodynamics417.lua'))(V)
local ordinary={'cirrus','cirrocumulus','cirrostratus','altocumulus','altostratus',
 'cumulus','stratocumulus','stratus'}
local n=0
local function approx(a,b,t) return math.abs(a-b)<(t or 1e-12) end
for _,family in ipairs(ordinary) do
 for i=1,100 do
  local key='S417:WORLD:'..family..':'..i
  local r=assert(Gen.recipe(key,family,{humidity=.35+(i%9)*.06,
    convection=.38+(i%6)*.08,shear=.22+(i%5)*.1}))
  local c1={lifecycleU=.08,fadeAlpha=1}
  local c2={lifecycleU=.08,fadeAlpha=.8}
  local region={members={c1,c2},key=key,_S415StableOwner=true}
  local states={}
  for _,age in ipairs({.08,.20,.40,.55,.73,.88,.95,.99}) do
   c1.lifecycleU=age;c2.lifecycleU=age
   local base=assert(Age.controls(region,r))
   local m=assert(Morph.controls(r,base))
   assert(m.sourceOwner==r.key and m.age==age)
   assert(m.shape[1]>.20 and m.shape[1]<=1 and m.shape[2]>.20 and m.shape[2]<=1)
   assert(math.abs(m.shape[3])<=.24 and math.abs(m.shape[4])<=.24)
   assert(m.dissolve[1]>=0 and m.dissolve[1]<=1 and m.dissolve[2]>=0 and m.dissolve[2]<=1)
   states[#states+1]=m
   region.members={c2,c1};region.offscreen=true;region.cameraYaw=i*.43
   local second=assert(Morph.controls(r,assert(Age.controls(region,r))))
   for j=1,4 do assert(approx(m.shape[j],second.shape[j]),'ordered/culled changed shapes') end
   for j=1,4 do assert(approx(m.dissolve[j],second.dissolve[j]),'ordered/culled changed erosion') end
   region.members={c1,c2};region.offscreen=nil;region.cameraYaw=nil
   n=n+1
  end
  assert(states[1].shape[1]<states[4].shape[1], 'birth must occupy narrower 3D bounds')
  assert(states[1].shape[2]<states[4].shape[2], 'birth must occupy shorter 3D bounds')
  assert(approx(states[4].shape[1],1) and approx(states[4].shape[2],1), 'mature anatomy must be full-sized')
  assert(states[4].dissolve[1]==0 and states[8].dissolve[1]>0,'late shape must open gaps')
 end
end
assert(n==6400)
local r=assert(Gen.recipe('STABLE','cumulus',{humidity=.7}))
local good=assert(Age.controls({_S136CuOwner={lifecycleU=.55,fadeAlpha=1}},r))
local base=assert(Morph.controls(r,good))
assert(Morph.controls({key='another',family='cumulus',hash=r.hash},good)==nil)
assert(Morph.controls({key=r.key,family='cumulonimbus',hash=r.hash},good)==nil)
assert(Morph.controls({key=r.key,family='nimbostratus',hash=r.hash},good)==nil)
assert(Morph.controls(r,{sourceOwner=r.key,age=0/0})==nil)
assert(Morph.controls(r,{sourceOwner=r.key,age=-.01})==nil)
assert(Morph.controls(r,{sourceOwner=r.key,age=1.01})==nil)
-- Inspect actual continuous generated 3D field, not just scalar controls.
-- CPU mirrors EXACT S417 shader remap and disintegration; no fictitious 2D alpha.
local function field(r,age,x,y,z)
 local life=assert(Age.controls({_S136CuOwner={lifecycleU=age,fadeAlpha=1}},r))
 local m=assert(Morph.controls(r,life))
 local u,v,w=(x+1)/2,(y+1)/2,(z+1)/2
 local top=(v-.22)/(.86-.22)
 top=math.max(0,math.min(1,top));top=top*top*(3-2*top)
 local su=.5+(u-.5)/m.shape[1]-m.shape[3]*top
 local sv=.37+(v-.37)/m.shape[2]
 local sw=.5+(w-.5)/m.shape[1]-m.shape[4]*top
 if su<0 or su>1 or sv<0 or sv>1 or sw<0 or sw>1 then return 0 end
 local ax,ay,az=su*2-1,sv*2-1,sw*2-1
 local g0=Gen.sample(r,ax,ay,az,0)
 local g1=Gen.sample(r,ax,ay,az,1)
 local genuine=g0+(g1-g0)*life.mix
 if m.dissolve[1]>0 then
  local n=math.sin(su*15.1+sv*9.3+sw*12.7+m.dissolve[3])*
    math.sin(su*-7.9+sv*16.3+sw*11.1-m.dissolve[3]*.63)
  local t=math.max(0,math.min(1,(n+.24)/(.62+.24)));t=t*t*(3-2*t)
  local carve=m.dissolve[1]*(.028+.12*t*(.40+.60*m.dissolve[2]))
  genuine=math.max(0,genuine-carve)
 end
 return math.max(0,genuine-life.erosion)*life.opacity
end
local morphCount=0
for _,family in ipairs(ordinary) do
 local r=assert(Gen.recipe('S417:VOLUME-TOPO:'..family,family,{humidity=.8,convection=.7}))
 local active={}
 local sz=22
 for _,age in ipairs({.12,.55,.95}) do
  local occupied,weighted=0,0
  for x=0,sz do for y=0,sz do for z=0,sz do
   local density=field(r,age,-1+2*x/sz,-1+2*y/sz,-1+2*z/sz)
   if density>.04 then occupied=occupied+1 end
   weighted=weighted+density
  end end end
  active[#active+1]={occupied,weighted}
 end
 assert(active[2][1]>0,'mature volume empty '..family)
 assert(active[1][1]<active[2][1],'3D footprint failed to grow '..family)
 assert(active[3][1]<active[2][1],'3D late-life gaps failed '..family)
 print('WFX_S417_3D_DENSITY',family,'forming/mature/clearing',
  active[1][1],active[2][1],active[3][1])
 morphCount=morphCount+1
end
-- No generated VDB upload on lifecycle transitions.
Gen.WIDTH=8;Gen.HEIGHT=6;Gen.DEPTH=4;Gen.MAX_OWNERS=3;Gen.SLICES_PER_FRAME=4
local uploads,release=0,0
local cat={unpackVolume=function(bytes,w,h,d)
 assert(#bytes==w*h*d*2);uploads=uploads+1
 return {release=function(self) if not self.dead then self.dead=true;release=release+1 end end}
end}
assert(not Gen.getPair(cat,'PERSISTENT','stratocumulus',{humidity=.7}))
for _=1,8 do Gen.nextFrame() end
local a,b,_,entry=Gen.getPair(cat,'PERSISTENT','stratocumulus',{humidity=.7})
assert(a and b and uploads==2)
for i=0,100 do
 local age=i/100
 local c=assert(Age.controls({_S136CuOwner={lifecycleU=age,fadeAlpha=1}},entry.recipe))
 assert(Morph.controls(entry.recipe,c))
 local ca,cb=Gen.getPair(cat,'PERSISTENT','stratocumulus',{humidity=.12})
 assert(ca==a and cb==b and uploads==2)
end
Gen.releaseAll();assert(release==2)
print('WFX_S417_MORPHODYNAMICS_PASS',n,'owner-age checks',morphCount,'3D family occupancy checks','zero regeneration')
