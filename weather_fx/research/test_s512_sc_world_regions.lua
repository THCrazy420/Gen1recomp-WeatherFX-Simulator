-- S512 native-source-only real-owner regional partition guard.
local root=assert(os.getenv('WFX_TEST_STAGE'))
local R=assert(loadfile(root..'/lib/ScWorldRegionsS512.lua'))()
local names={'stratocumulus','stratus','altocumulus','cirrocumulus','cirrus','cirrostratus','altostratus','nimbostratus','cumulus','cumulonimbus'}
local assertions=0
local function eq(a,b) assertions=assertions+1;assert(a==b,tostring(a)..' should equal '..tostring(b)) end
for seed=1,1700 do
 local members={}
 for i=1,90 do
  local ix,iz=math.floor((i-44)*.77),math.floor((i-45)*.41)
  members[i]={cloudType='stratocumulus',id='persistent:'..seed..':'..i,
   ix=ix,iz=iz,cx=ix*120+seed*.001,cy=140+(i%5),cz=iz*120-seed*.001,
   spanX=60,spanY=22,spanZ=80,fadeAlpha=.8}
 end
 local plan=R.plan(members,12)
 eq(plan.accepted,true)
 local ids={};local distinct=0
 for i=1,#members do
  local c=members[i]
  local k,x,z=R.ownerKey(c,'stratocumulus')
  eq(type(k),'string')
  eq(x,math.floor(c.ix/12));eq(z,math.floor(c.iz/12))
  if not ids[k] then ids[k]=true;distinct=distinct+1 end
  c.cx=c.cx+seed*2.3; c.cz=c.cz-seed*.9 -- actual owner may advect: key must not follow player
  eq(R.ownerKey(c,'stratocumulus'),k)
  for _,family in ipairs(names) do
   if family~='stratocumulus' then eq(R.ownerKey(c,family),nil) end
  end
 end
 eq(distinct,plan.regions)
 local front=members[1];front._frontCloud=true
 eq(R.ownerKey(front,'stratocumulus'),nil)
 front._frontCloud=false
 eq(R.ownerKey(front,'stratocumulus')~=nil,true)
 local old=members[1].id;members[1].id=nil
 eq(R.plan(members,12).accepted,true) -- ix/iz are original stable source IDs
 members[1].id=old
 local oldX=members[1].ix;members[1].ix=nil
 eq(R.plan(members,12).accepted,false)
 members[1].ix=oldX
 eq(R.plan(members,2).accepted,false)
 local copy=members[1];copy._s490CohortRole='secondary'
 eq(R.ownerKey(copy,'stratocumulus'),nil)
 copy._s490CohortRole=nil
end
local source=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua','rb')):read('*a')
assert(source:find('CinematicAtmos._S512ScSourceWorldRegionsTrial=false',1,true))
assert(source:find("cachedRequire('ScWorldRegionsS512').plan(clouds,12)",1,true))
assert(source:find("cachedRequire('ScWorldRegionsS512').ownerKey(c,family)",1,true))
assert(source:find('if s512Key then key=s512Key end',1,true))
assert(source:find('r.key=key;r._S512ScSourceWorldRegion=true',1,true))
print('S512_SC_WORLD_SOURCE_REGION_TEST_PASS',assertions,'seeds',1700,'unchanged_foreign_families',9)
