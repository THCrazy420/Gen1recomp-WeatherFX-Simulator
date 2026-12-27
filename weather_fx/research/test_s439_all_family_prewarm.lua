-- S439 source-only and native-call contract QA; never substituted for screenshots.
local root=assert(os.getenv('WFX_S439_SOURCE'))
local Grammar=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local Route=assert(loadfile(root..'/lib/CloudRouteContractS403.lua'))()
local Anatomy={SUPPORTED={}}
local modules={CloudFormationSystem413=Grammar,CloudRouteContractS403=Route,
  CloudAnatomy419=Anatomy}
local stub={require=function(name)return assert(modules[name],'unknown module '..name) end}
local Generator=assert(loadfile(root..'/lib/CloudVolumeGenerator414.lua'))(stub)
local Binding=assert(loadfile(root..'/lib/CloudVolumeBinding415.lua'))(stub)
local Queue=assert(loadfile(root..'/lib/CloudResidencyScheduler439.lua'))()
-- Keep the real 3-D source recipe and two-age volume structure, but use a
-- small resolution for source/owner/scheduling tests; shipping stays 128x96x24.
Generator.WIDTH=8;Generator.HEIGHT=6;Generator.DEPTH=6
Generator.MAX_OWNERS=12;Generator.SLICES_PER_FRAME=4
Queue.MAX_UPLOAD_PAIRS=1
local families={'cirrus','cirrostratus','cirrocumulus','altocumulus',
 'altostratus','stratocumulus','stratus','cumulus'}
local r={}
for i,f in ipairs(families) do
 local mode=assert(Route.families[f]).mode
 r[#r+1]={family=f,mode=mode,front=false,
  key=f..':s415:5:7:2026',_S415StableOwner=true,
  n=1,cx=i*70,cz=350,coverage=.65,drift=.32,optical=.53}
end
-- A fully populated Cu neighborhood cannot starve a genus which has only
-- one available owner. These additional valid Cu items are world owned.
for i=1,14 do
 r[#r+1]={family='cumulus',mode=4,front=false,key='cumulus:s415:20:'..i..':2026',
  _S415StableOwner=true,n=1,cx=i*6,cz=50,coverage=.72}
end
r[#r+1]={family='nimbostratus',mode=2,front=true,key='front:OLIVINE:12',
 _S415StableOwner=true,cx=1,cz=2}
r[#r+1]={family='cumulonimbus',mode=9,front=true,key='front:OLIVINE:12',
 _S415StableOwner=true,cx=1,cz=2}
r[#r+1]={family='cirrus',mode=8,front=false,key='bad-family-aggregate',cx=1,cz=2}
local selected=Queue.select(r,{0,12,0},Binding,true,12)
assert(#selected==12, 'expected bounded 12 source-owned candidates')
local unique,seen={},{}
for _,item in ipairs(selected) do
 assert(not unique[item.key], 'duplicate owner in queue')
 assert(not item.key:find('front:OLIVINE',1,true))
 unique[item.key]=true;seen[item.family]=true
end
for _,f in ipairs(families) do assert(seen[f],'starved genus '..f) end
assert(not Queue.select({},nil,Binding,true)[1]);assert(#Queue.select(r,nil,Binding,true,0)==0)
assert(#Queue.select(r,nil,Binding,true,999)<=12)
-- Native target uses one generated pair per family. Avoid prioritizing 4 more
-- Cu neighbors so a complete residency proof has exact bound 8*12 slices.
local eight=Queue.select({unpack(r,1,8)},{0,12,0},Binding,true,12)
local fakeUploads,fakeReleases=0,0
local cat={unpackVolume=function(bytes,w,h,d)
 assert(#bytes==w*h*d*2)
 fakeUploads=fakeUploads+1
 return {release=function()fakeReleases=fakeReleases+1 end}
end}
Generator._s439UploadBudgetActive=true
local firstReady=nil;local residentByFrame={}
for frame=1,170 do
 Generator.nextFrame()
 Queue.register(Generator,eight)
 local made=Queue.upload(Generator,cat,eight)
 assert(made<=1 and Generator.stats().s439UploadsFrame<=1,'GPU pair burst')
 assert(Generator.stats().frameSlices<=4,'slice spike')
 local counts=Generator.stats()
 if counts.resident>=1 and not firstReady then firstReady=frame end
 residentByFrame[frame]=counts.resident
 -- Renderer can simultaneously request textures, but under the same cap.
 for _,item in ipairs(eight) do Generator.getPair(cat,item.key,item.family,item.env) end
 assert(Generator.stats().s439UploadsFrame<=1,'draw path bypassed GPU cap')
end
assert(firstReady and firstReady>23,'false immediate R16F residency')
local stat=Generator.stats()
assert(stat.resident==8 and stat.completed==8 and stat.loads==16,
  'eight generated texture pairs not resident')
assert(stat.evictions==0 and stat.maxFrameSlices<=4)
assert(fakeUploads==16 and stat.slices==8*2*6,
 'double textures or true 3D voxels missing')
local stable=Queue.select({unpack(r,1,8)},{1000,12,-300},Binding,true,12)
local old={};for _,item in ipairs(eight) do old[item.key]=true end
for _,item in ipairs(stable) do assert(old[item.key],'camera changed cloud owner') end
assert(not Binding.qualify({family='cirrus',mode=8,front=false,key='cam:global'},true))
Generator.releaseAll()
assert(Generator.stats().entries==0 and fakeReleases==16,
 'source texture leak after disabling experiment')
local src=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
for _,needle in ipairs({
 'CinematicAtmos._S439CloudPrewarmTrial = false',
 "or V.require('CloudResidencyScheduler439')",
 'CinematicAtmos._s439ResidencyScheduler.register(',
 'CinematicAtmos._s439ResidencyScheduler.upload(',
 'CinematicAtmos._s414VolumeGenerator._s439UploadBudgetActive=(',
}) do assert(src:find(needle,1,true),'missing game integration '..needle) end
print('S439_EIGHT_GENUS_PREWARM_QA_PASS',firstReady,
 stat.slices,'3D slices',fakeUploads,'GPU textures',stat.maxFrameSlices,'global budget')
