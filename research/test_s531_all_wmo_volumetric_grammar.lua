-- S531 PRIVATE/OFF: original Gen1Recomp LuaJIT, pure-source 10-genus tests.
-- This validates 3D density, cache versioning and owner invariants, NOT art.
local root=assert(os.getenv('WFX_S531_SOURCE_ROOT'))
local Grammar=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local Old=assert(loadfile(root..'/lib/CloudAnatomy419.lua'))({})
local New=assert(loadfile(root..'/lib/CloudAnatomy531.lua'))({})
local V={require=function(n)
  if n=='CloudFormationSystem413' then return Grammar end
  if n=='CloudAnatomy419' then return Old end
  if n=='CloudAnatomy531' then return New end
  error('unexpected dependency '..tostring(n))
end}
local Gen=assert(loadfile(root..'/lib/CloudVolumeGenerator414.lua'))(V)
local families={'cirrus','cirrocumulus','cirrostratus','altocumulus',
  'altostratus','cumulus','stratocumulus','stratus','nimbostratus','cumulonimbus'}
local seen={}
local assertions=0
local function chk(v,msg)assert(v,msg);assertions=assertions+1 end
for _,fam in ipairs(families) do
  chk(New.SUPPORTED[fam]==true,'family absent')
  local unique={}
  local massmax=0
  local seedCount=0
  for seed=1,6 do
    local key='S531:original-world:'..fam..':'..seed
    local env={humidity=.48+(seed%4)*.11,shear=.24+(seed%3)*.17,
      convection=.45+(seed%5)*.09}
    Gen._S531AllGenusSourceAnatomyTrial=false
    local original=assert(Gen.recipe(key,fam,env))
    Gen._S531AllGenusSourceAnatomyTrial=true
    local improved=assert(Gen.recipe(key,fam,env))
    chk(improved._s531Prepared==true and improved._s531Anatomy==true,'not prepared')
    chk(original.hash==improved.hash and original.key==improved.key,
      'world owner or immutable formation changed')
    local summed,count,peak,weightY=0,0,0,0
    local after=0
    for i=1,15 do for j=1,13 do for k=1,15 do
      local x=(i-8)/8;local y=(j-7)/7;local z=(k-8)/8
      local v=Gen.sample(improved,x,y,z,0)
      chk(type(v)=='number' and v==v and v>=0 and v<=1,'bad 3D density')
      summed=summed+v;peak=math.max(peak,v)
      if v>.035 then count=count+1;weightY=weightY+y end
      if i==7 and j==5 and k==8 then
        local repeatSample=Gen.sample(improved,x,y,z,0)
        chk(v==repeatSample,'non-deterministic source density')
      end
      if i==9 and j==7 and k==9 then after=Gen.sample(improved,x,y,z,1) end
    end end end
    chk(summed>.02 and peak>.025 and count>2,'source nearly empty: '..fam)
    local sig=string.format('%.2f-%.3f-%d',summed,peak,count)
    unique[sig]=true
    massmax=math.max(massmax,summed)
    seedCount=seedCount+1
    Gen._S531AllGenusSourceAnatomyTrial=false
    local originalAgain=assert(Gen.recipe(key,fam,env))
    for _,co in ipairs({{.2,.3,.1},{0,0,0},{-.4,.3,.1}}) do
      chk(Gen.sample(original,co[1],co[2],co[3],0)==
          Gen.sample(originalAgain,co[1],co[2],co[3],0),
          'legacy source changed after S531 OFF')
    end
  end
  local uniques=0;for _ in pairs(unique) do uniques=uniques+1 end
  chk(uniques>=4,'insufficient formation genome variation '..fam)
  print('WFX_S531_WMO_SOURCE',fam,'seeds',seedCount,
    'distinctSourceSignatures',uniques,'maxMass',string.format('%.3f',massmax))
end
-- Source memory/identity A/B qualification. A ready GPU source pair must
-- never be reused when the morphological generator is switched.
Gen.WIDTH=8;Gen.HEIGHT=8;Gen.DEPTH=8;Gen.MAX_OWNERS=3;Gen.SLICES_PER_FRAME=4
local uploads,releases=0,0
local catalog={unpackVolume=function(raw,w,h,d)
  chk(#raw==w*h*d*2,'bad source R16F byte count');uploads=uploads+1
  return {release=function(self) if not self.dead then self.dead=true;releases=releases+1 end end}
end}
local key='S531:shader-unchanged:source-test'
local function pair(mode)
  Gen._S531AllGenusSourceAnatomyTrial=mode
  for i=1,150 do
    Gen.nextFrame()
    local a,b,_,entry=Gen.getPair(catalog,key,'stratocumulus',{humidity=.7})
    if a then return a,b,entry end
  end
  error('R16F pair build failed')
end
local a,b,old=pair(false)
chk(not old.recipe._s531Anatomy,'legacy source mode unexpectedly active')
local c,d,new=pair(true)
chk(c~=a and d~=b and new.recipe._s531Anatomy,'stale GPU source reuse')
for age=1,40 do
  Gen.nextFrame();local ca,cb=Gen.getPair(catalog,key,'stratocumulus',{humidity=age/40})
  chk(ca==c and cb==d,'world owner R16F texture changed under weather')
end
Gen._S531AllGenusSourceAnatomyTrial=false
local ea,eb=Gen.getPair(catalog,key,'stratocumulus')
chk(ea==a and eb==b,'source mode switch did not restore original')
Gen.releaseAll()
chk(releases==uploads,'GPU pair resource leak')
chk(Gen.stats().maxFrameSlices<=4,'source build exceeded global budget')
print('WFX_S531_ALL_WMO_PRIVATE_SOURCE_ASSERTIONS_PASS',assertions,
      'real-3d-source-generations',60,'gpu-pairs',uploads)
