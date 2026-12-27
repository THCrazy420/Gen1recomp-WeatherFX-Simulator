-- Exact source tests. These are NOT native game pixels.
local root=assert(os.getenv('WFX_S457_SOURCE'))
local base=assert(os.getenv('WFX_S458_SOURCE'))
local Grammar=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local function generator(path)
  return assert(loadfile(path))({require=function(x) assert(x=='CloudFormationSystem413'); return Grammar end})
end
local old=generator(root..'/lib/CloudVolumeGenerator414.lua')
local new=generator(base..'/lib/CloudVolumeGenerator414.lua')
assert(new._S458ConnectedCirrusVeilTrial==false,'S458 must be OFF default')
assert(new._S457CirrusHorizontalCoverageTrial==false,'S457 gate must remain OFF default')
assert(new._S456ConnectedCirrusFiberTrial==false,'S456 parent must remain OFF default')
local fam={'cirrus','cirrocumulus','cirrostratus','altocumulus','altostratus','cumulus','stratocumulus','stratus','nimbostratus','cumulonimbus'}
for _,family in ipairs(fam) do
 for i=1,3 do
  local r=assert(old.recipe('S458-off-parity:'..family..i,family,{humidity=.68,shear=.4,convection=.63}))
  local q=assert(new.recipe('S458-off-parity:'..family..i,family,{humidity=.68,shear=.4,convection=.63}))
  assert(r.hash==q.hash)
  old._S456ConnectedCirrusFiberTrial=family=='cirrus';new._S456ConnectedCirrusFiberTrial=family=='cirrus'
  old._S457CirrusHorizontalCoverageTrial=true;new._S457CirrusHorizontalCoverageTrial=true
  new._S458ConnectedCirrusVeilTrial=false
  for age=0,1 do for zi=1,7 do for xi=1,7 do for yi=1,5 do
   local x=-1+2*(xi-.5)/7;local y=-1+2*(yi-.5)/5;local z=-1+2*(zi-.5)/7
   assert(old.sample(r,x,y,z,age)==new.sample(q,x,y,z,age),'OFF changed actual source '..family)
  end end end end
  new._S458ConnectedCirrusVeilTrial=true
  if family~='cirrus' then
   for zi=1,5 do for xi=1,5 do for yi=1,5 do
    local x=-1+2*(xi-.5)/5;local y=-1+2*(yi-.5)/5;local z=-1+2*(zi-.5)/5
    assert(old.sample(r,x,y,z,.6)==new.sample(q,x,y,z,.6),'S458 affected different genus '..family)
   end end end
  end
 end
end
print('S458_OFF_ALL_TEN_SOURCE_PARITY_PASS')
print('S458_ON_NINE_UNRELATED_FAMILY_SOURCE_PARITY_PASS')
local cat={unpackVolume=function(raw,w,h,d)
 assert(w==128 and h==96 and d==24 and #raw==128*96*24*2)
 return {release=function()end}
end}
new.WIDTH=128;new.HEIGHT=96;new.DEPTH=24;new.SLICES_PER_FRAME=4
new._S456ConnectedCirrusFiberTrial=true
new._S457CirrusHorizontalCoverageTrial=true
new._S446MaterialQualificationTrial=true
new._S458ConnectedCirrusVeilTrial=true
for i=1,4 do
 local owner='QA:prod:cirrus:world-fixed:'..i
 new.releaseAll()
 local a,b,e
 for frame=1,100 do
  new.nextFrame()
  a,b,_,e=new.getPair(cat,owner,'cirrus',{humidity=.73,shear=.42,convection=.67})
  if a then break end
 end
 assert(a and b and e and e.state=='ready','no production pair '..i)
 local valid,p=new.transferReady(e)
 assert(p.actualVoxelSamples==2*128*96*24 and p.nativePixelProof==false)
 assert(p.minimumHorizontalColumnCoverage>=.12 and p.minimumHorizontalColumnCoverage<.55,
 'connected 3D material too sparse or implausibly saturating entire source')
 assert(p.minimumMean>.002 and p.minimumMean<.045,'source mass implausible')
 assert(valid==true,'S457 physical source guard unexpectedly rejects S458 trial')
 print('S458_ACTUAL_128X96X24_TWO_AGES','owner',i,'transferSourceQualified',tostring(valid),
 'occupied',string.format('%.6f',p.minimumOccupancy),
 'horizontal',string.format('%.6f',p.minimumHorizontalColumnCoverage),
 'meanDensity',string.format('%.6f',p.minimumMean), 'peak',string.format('%.6f',p.minimumPeak))
end
new.releaseAll()
new._S458ConnectedCirrusVeilTrial=false
local before=assert(new.register('s458:revision:owner','cirrus',{}))
new._S458ConnectedCirrusVeilTrial=true
local after=assert(new.register('s458:revision:owner','cirrus',{}))
assert(before~=after and before.key~=after.key and before.owner==after.owner,
 'source cache version must separate without changing world owner')
print('S458_WORLD_OWNER_IDENTICAL_SOURCE_CACHE_REVISION_ISOLATED_PASS')
local c=assert(io.open(base..'/lib/voxel_atmos/CinematicAtmos.lua','rb')):read('*a')
assert(c:find('CinematicAtmos._S458ConnectedCirrusVeilTrial = false',1,true))
assert(c:find('CinematicAtmos._S456ConnectedCirrusFiberTrial==true and',1,true))
assert(c:find('CinematicAtmos._S457CirrusHorizontalCoverageTrial==true and',1,true))
assert(c:find('CinematicAtmos._S415AmbientGeneratedVdbTrial==true)',1,true))
print('S458_RENDERER_TRIPLE_OPTIN_GUARD_CONTRACT_PASS')
print('S458_SOURCE_QA_PASS_NATIVE_PIXEL_QA_NOT_RUN')
