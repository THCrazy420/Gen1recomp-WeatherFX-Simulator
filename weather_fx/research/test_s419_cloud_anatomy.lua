-- S419 independent executable pure-source anatomy tests. No rendered screenshots.
local root=assert(os.getenv('WFX_S419_SOURCE'))
local G=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local A=assert(loadfile(root..'/lib/CloudAnatomy419.lua'))({})
local V={require=function(n)
 if n=='CloudFormationSystem413' then return G end
 if n=='CloudAnatomy419' then return A end
 error('unexpected library dependency '..tostring(n))
end}
local Gen=assert(loadfile(root..'/lib/CloudVolumeGenerator414.lua'))(V)
local function close(x,y) return math.abs(x-y)<1e-12 end
local supported={'stratocumulus','cirrocumulus'}
local all={'cirrus','cirrocumulus','cirrostratus','altocumulus','altostratus','cumulus','stratocumulus','stratus','nimbostratus','cumulonimbus'}
-- The original producer must still parse and calculate ALL ten unchanged with
-- S419 OFF and on for eight unaffected families.
for _,family in ipairs(all) do
 local r=assert(Gen.recipe('S419:unchanged:'..family,family,{humidity=.7}))
 local values={}
 for x=0,8 do for y=0,8 do for z=0,8 do
  values[#values+1]=Gen.sample(r,x/4-1,y/4-1,z/4-1,0)
 end end end
 Gen.anatomyTrial=true
 local r2=assert(Gen.recipe('S419:unchanged:'..family,family,{humidity=.7}))
 for x=0,8 do for y=0,8 do for z=0,8 do
  local ind=x*81+y*9+z+1
  local v=Gen.sample(r2,x/4-1,y/4-1,z/4-1,0)
  if not A.SUPPORTED[family] then
   assert(close(v,values[ind]),'legacy changed for unqualified family '..family)
  end
 end end end
 Gen.anatomyTrial=false
end
local counts={}
for _,family in ipairs(supported) do
 local improved,unique=0,0
 local oldId={}
 for seed=1,32 do
  local key='S419:anatomy:world-owner:'..family..':'..seed
  local env={humidity=.42+(seed%6)*.07,shear=.16+(seed%5)*.11}
  local reference=assert(Gen.recipe(key,family,env))
  Gen.anatomyTrial=true
  local r=assert(Gen.recipe(key,family,env))
  Gen.anatomyTrial=false
  assert(r.key==reference.key and r.hash==reference.hash,'world identity changed')
  assert(r._s419Anatomy==true and r._s419Prepared==true)
  local old,new,mass0,mass1=0,0,0,0
  local slices,holes=0,0
  for x=1,19 do for y=1,15 do for z=1,19 do
   local u=(x-10)/10;local v=(y-8)/8;local w=(z-10)/10
   local a=Gen.sample(reference,u,v,w,0)
   local b=Gen.sample(r,u,v,w,0)
   assert(b==b and b>=0 and b<=1,'broken density bound')
   assert(close(b,Gen.sample(r,u,v,w,0)),'non-deterministic stationary cloud')
   mass0=mass0+a;mass1=mass1+b
   if a>.04 then old=old+1 end
   if b>.04 then new=new+1 end
   if v<.25 and v>-.50 and b>.04 then slices=slices+1 end
   if u<.5 and u>-.5 and w<.5 and w>-.5 and b<.015 then holes=holes+1 end
  end end end
  assert(new>0 and mass1>0,'empty generated 3D family '..family)
  assert(slices>0 and holes>0,'new 3D structure lacks support or openings')
  if mass1>mass0*1.12 then improved=improved+1 end
  local sig=string.format('%.2f/%.2f/%d',mass1,mass0,new)
  if not oldId[sig] then unique=unique+1 end;oldId[sig]=true
  if seed==1 then counts[family]={old=old,new=new,mass0=mass0,mass1=mass1,holes=holes} end
 end
 assert(unique>=8,'owners are too repetitive '..family)
 assert(improved>=15,'inadequate 3D silhouette/mass effect '..family..' '..improved)
 print('WFX_S419_FAMILY_MASS',family,'increased-owner-count',improved,
    'varied',unique, 'example',counts[family].old,counts[family].new,
    string.format('%.2f',counts[family].mass0),string.format('%.2f',counts[family].mass1))
end
-- Dynamic source-mode switch NEVER borrows old R16F pairs. One global slice
-- budget and stable life/no-reupload remain unchanged.
Gen.WIDTH=12;Gen.HEIGHT=10;Gen.DEPTH=8;Gen.MAX_OWNERS=3;Gen.SLICES_PER_FRAME=4
local uploads,releases=0,0
local catalog={unpackVolume=function(raw,w,h,d)
 assert(#raw==w*h*d*2)
 uploads=uploads+1
 return {release=function(self) if not self.dead then self.dead=true;releases=releases+1 end end}
end}
local function pair(key)
 for k=1,15 do
  Gen.nextFrame()
  local a,b,_,entry=Gen.getPair(catalog,key,'stratocumulus',{humidity=.6})
  if a then return a,b,entry end
 end
 error('3D pair not ready')
end
Gen.anatomyTrial=false
local a,b,old=pair('S419:stable:owner')
assert(not old.recipe._s419Anatomy)
Gen.anatomyTrial=true
local c,d,active=pair('S419:stable:owner')
assert(c~=a and d~=b and active.recipe._s419Anatomy,'stale R16F source reuse')
local before=uploads
for age=0,100 do
 local ca,cb=Gen.getPair(catalog,'S419:stable:owner','stratocumulus',{humidity=age/100})
 assert(ca==c and cb==d)
end
assert(uploads==before and Gen.stats().maxFrameSlices<=4,'age caused texture rebuild/budget break')
Gen.anatomyTrial=false
local ea,eb=Gen.getPair(catalog,'S419:stable:owner','stratocumulus')
assert(ea==a and eb==b,'rollback borrowed candidate source')
Gen.releaseAll();assert(releases==uploads,'leaked GPU texture')
print('WFX_S419_SOURCE_ANATOMY_PASS',#supported,'genus',32*#supported,'owners',uploads,'atomic uploads','no extra on age change')
