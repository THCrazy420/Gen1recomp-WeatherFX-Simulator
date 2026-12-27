-- ROM-free actual S504 CinematicAtmos integration: fail if old region merge returns.
local root=assert(arg[1]);local src=assert(io.open(root..'/s504_source.lua','r')):read('*a')
local moduleFile=root..'/s504_module.lua'
local M=assert(loadfile(moduleFile))()
local count,passed=0,0
local function ck(tag,ok)
  count=count+1;assert(ok,'S504 assertion '..count..' '..tag)
end
for _,v in ipairs({'cirrus','cirrostratus','cirrocumulus','altocumulus','altostratus',
  'stratocumulus','stratus','cumulus'}) do
 for _,role in ipairs({'low','mid','high'}) do
  local salt=role=='low' and 2 or (role=='mid' and 3 or 4)
  local c={cloudType=v,_s491IndependentWorldCell=true,_s490WeatherIntent='ambient-world-deck-not-a-front',
    _s490CohortRole=role,_s490CohortRegime=120,ix=salt*701-1,iz=-salt*503+5,
    cx=300,cy=400,cz=500,cloudID=1039}
  local before={ix=c.ix,iz=c.iz,cx=c.cx,cy=c.cy,cz=c.cz,cloudID=c.cloudID}
  local k,x,z=M.key(c,v)
  ck('valid local world key',k==v..':s504:'..role..':120:-1:0' and x==-1 and z==0)
  for key,value in pairs(before) do ck('no mutation '..key,c[key]==value) end
  ck('same genus but distinct regime',M.key(c,v)~=v..':s504:'..role..':121:-1:0')
  c._s490CohortRegime=121
  ck('regime separation',M.key(c,v)==v..':s504:'..role..':121:-1:0')
  c._s490CohortRole=nil;ck('missing role excluded',M.key(c,v)==nil)
  c._s490CohortRole=role;c._frontCloud=true;ck('front excluded',M.key(c,v)==nil)
 end
end
local function make(genus,role,regime,ix,iz,cy)
  local salt=role=='low' and 2 or(role=='mid' and 3 or 4)
  return {cloudType=genus,family=genus,cloudID=genus..role..regime..ix..':'..iz,
    ix=ix+salt*701,iz=iz-salt*503,cx=ix*100,cy=cy or 400,cz=iz*100,
    spanX=45,spanY=20,spanZ=48,fadeAlpha=.8,opticalDepth=.4,phase=.16,
    _s491IndependentWorldCell=true,_s490WeatherIntent='ambient-world-deck-not-a-front',
    _s490CohortRole=role,_s490CohortRegime=regime,_ambientCoverage=.16}
end
local beginning=assert(src:find('-- S504 PRIVATE / OFF DEFAULT: one cloud genus',1,true))
local ending=assert(src:find('-- V10R162 visual-audit closure',beginning,true))
local section=src:sub(beginning,ending-1)
CinematicAtmos={_S137AllCloudVolumesTrial=true,_S415AmbientGeneratedVdbTrial=false,
  _S499RegionalVolumeTrial=false,_S403StrictCloudRoutesTrial=false}
local floor,abs,min,max,sqrt=math.floor,math.abs,math.min,math.max,math.sqrt
_G.floor,_G.abs,_G.min,_G.max,_G.sqrt=floor,abs,min,max,sqrt
_G.hash2=function(ix,iz,s) return .5 end
local function hash2(ix,iz,s) return .5 end
function cachedRequire(n)
 if n=='CohortRegionS504' then return M end
 if n=='CloudRegionPartitionS499' then return assert(loadfile(root..'/src/lib/CloudRegionPartitionS499.lua'))() end
 error('unexpected module '..tostring(n))
end
assert((loadstring or load)(section))()
ck('S504 default OFF',CinematicAtmos._S504CohortLocalWorldRegionsTrial==false)
local c1=make('altocumulus','mid',71,0,0,420)
local c2=make('altocumulus','high',71,0,0,850)
local c3=make('altocumulus','mid',71,5,5,425)
local c4=make('altocumulus','mid',71,6,6,430)
local c5=make('altocumulus','mid',72,0,0,440)
local primary={cloudType='altocumulus',family='altocumulus',cx=0,cy=510,cz=0,ix=0,iz=0,
 spanX=45,spanY=30,spanZ=50,fadeAlpha=1,opticalDepth=.5,_ambientCoverage=.6}
local all={c1,c2,c3,c4,c5,primary}
local checkIdentity={}
for i,c in ipairs(all) do checkIdentity[i]={id=c.cloudID,ix=c.ix,iz=c.iz,cx=c.cx,cy=c.cy,cz=c.cz} end
local reg,member=CinematicAtmos._ambientStratiformRegions(all)
ck('S503 old global genus merge OFF',#reg==1 and reg[1].n==6)
CinematicAtmos._S504CohortLocalWorldRegionsTrial=true
reg,member=CinematicAtmos._ambientStratiformRegions(all)
ck('new physical source partitions',#reg==5)
local rByKey={};for _,r in ipairs(reg) do rByKey[r.key or r.family]=r end
ck('two same-tile members belong to one mid deck',rByKey['altocumulus:s504:mid:71:0:0'].n==2)
ck('high altitude separate',rByKey['altocumulus:s504:high:71:0:0'].n==1)
ck('next source tile separate',rByKey['altocumulus:s504:mid:71:1:1'].n==1)
ck('next regime separate',rByKey['altocumulus:s504:mid:72:0:0'].n==1)
ck('primary original population unmodified',rByKey['altocumulus'].n==1)
ck('world membership maps all descriptors',#member==#all)
for i,c in ipairs(all) do
 local v=checkIdentity[i]
 for _,k in ipairs({'ix','iz','cx','cy','cz','id'}) do
  if k~='id' then ck('source owner unchanged '..k,c[k]==v[k])
  else ck('original source identity unchanged',c.cloudID==v.id) end
 end
end
-- Reversing transient input order cannot change set of world-region keys, counts or sorting.
local ordered={};for _,r in ipairs(reg) do ordered[#ordered+1]=(r.key or r.family)..':'..r.n end
local rev={};for i=#all,1,-1 do rev[#rev+1]=all[i] end
local rr=CinematicAtmos._ambientStratiformRegions(rev)
local ordered2={};for _,r in ipairs(rr) do ordered2[#ordered2+1]=(r.key or r.family)..':'..r.n end
ck('world key and region sorting independent of input list',table.concat(ordered,'|')==table.concat(ordered2,'|'))
-- No S504 override of S415 source VDB per-cloud partitions.
CinematicAtmos._S415AmbientGeneratedVdbTrial=true
local safe=CinematicAtmos._S504RegionKey(c1,'altocumulus')
ck('S415 source authority preserved',safe==nil)
CinematicAtmos._S415AmbientGeneratedVdbTrial=false
-- Ineligible extra clouds never get a new key and old primary path remains.
local bad=make('cumulonimbus','mid',71,0,0)
ck('storm genus forbidden',CinematicAtmos._S504RegionKey(bad,'cumulonimbus')==nil)
bad=make('altocumulus','mid',71,0,0);bad._frontCloud=true
ck('front owners forbidden',CinematicAtmos._S504RegionKey(bad,'altocumulus')==nil)
-- Sweep positive/negative world coordinates, 8 families, 3 altitude roles, multi-regimes.
for _,name in ipairs({'cirrus','cirrostratus','cirrocumulus','altocumulus','altostratus','stratocumulus','stratus','cumulus'}) do
 for _,role in ipairs({'low','mid','high'}) do
  for x=-30,30 do
   for z=-30,30 do
    local c=make(name,role,99,x,z)
    local a,gx,gz=M.key(c,name)
    ck('integer tiling '..name..role,a~=nil and gx==floor(x/6) and gz==floor(z/6))
   end
  end
 end
end
print('S504_SOURCE_INTEGRATION_PASS assertions='..count..' input_members='..#all..' emitted_regions='..#ordered)
print('S504_SCOPE source logic only; real native cloud pixels NOT established')
