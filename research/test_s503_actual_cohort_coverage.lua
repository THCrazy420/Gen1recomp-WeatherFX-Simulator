-- Weather FX S503 ROM-free true-source coverage handoff, NOT native art proof.
-- Execute the exact helper code from the actual CinematicAtmos source.
local root=assert(arg and arg[1], 'source root needed')
local path=root..'/lib/voxel_atmos/CinematicAtmos.lua'
local fh=assert(io.open(path,'rb'))
local source=fh:read('*a');fh:close()
local first=assert(source:find('CinematicAtmos._S503CohortPhysicalCoverageTrial=false',1,true))
local last=assert(source:find('function CinematicAtmos._S491CohortWorldReceiptPeek()',first,true))
local section=source:sub(first,last-1)
CinematicAtmos={}
assert((loadstring or load)(section))()
local n,applied,skipped=0,0,0
local function check(tag,v) n=n+1; assert(v,'S503 '..tag) end
local function run(layer,arch,flags)
 local c={cloudType=layer.name, family=layer.name, _ambientCoverage=nil,
          _frontCloud=flags and flags.front or nil, ix=-19,iz=82,cloudID=104001,
          cx=128, cy=640, cz=-440, _s490CohortRole=layer.role}
 local old={ix=c.ix,iz=c.iz,cloudID=c.cloudID,cx=c.cx,cy=c.cy,cz=c.cz}
 local result=CinematicAtmos._S503ApplyCohortPhysicalCoverage(c,layer,arch)
 for k,v in pairs(old) do check('world-owned '..k,c[k]==v) end
 if result then applied=applied+1 else skipped=skipped+1 end
 return c,result
end
local base={humidity=.41,wind=.63,ambientCoverage=.83}
local layer={_s490Cohort=true,name='altocumulus',role='mid',coverage=.11}
local c,ok=run(layer,base)
check('OFF no mutation',not ok and c._ambientCoverage==nil)
CinematicAtmos._S503CohortPhysicalCoverageTrial=true
c,ok=run(layer,base)
check('on copies exact author coverage',ok and c._ambientCoverage==.11 and c._S503CoverageFromDirector==.11)
check('primary separate',c._ambientCoverage~=base.ambientCoverage)
check('meteorological environmental context',c._ambientHumidity==.41 and c._ambientWindStrength==.63)
-- Floor regression: old shader uses max(0.06,nil); new scalar must preserve
-- an evolving deck 0.001..0.06 without silently promoting it to an opaque sky.
for _,amount in ipairs({.0011,.002,.004,.015,.024,.039,.058,.07,.125,.21}) do
 layer.coverage=amount
 c,ok=run(layer,base)
 check('director amount '..tostring(amount),ok and c._ambientCoverage==amount)
end
for _,name in ipairs({'cirrus','cirrostratus','cirrocumulus','altocumulus',
  'altostratus','cumulus','stratocumulus','stratus'}) do
 for _,role in ipairs({'low','mid','high'}) do
  layer={_s490Cohort=true,name=name,role=role,coverage=.13}
  c,ok=run(layer,base)
  check('accepted genus '..name..'/'..role,ok and c._ambientCoverage==.13)
 end
end
for _,name in ipairs({'nimbostratus','cumulonimbus','scud','garbage'}) do
 layer={_s490Cohort=true,name=name,role='high',coverage=.2}
 c,ok=run(layer,base)
 check('no storm/invalid genus '..name,not ok and c._ambientCoverage==nil)
end
for _,role in ipairs({'storm','other','','none'}) do
 layer={_s490Cohort=true,name='cirrus',role=role,coverage=.15}
 c,ok=run(layer,base)
 check('invalid role '..role,not ok and c._ambientCoverage==nil)
end
for _,amount in ipairs({-1,0,1.01,0/0,math.huge,-math.huge}) do
 layer={_s490Cohort=true,name='cirrus',role='high',coverage=amount}
 c,ok=run(layer,base)
 check('invalid amount',not ok and c._ambientCoverage==nil)
end
layer={_s490Cohort=false,name='altostratus',role='mid',coverage=.1}
c,ok=run(layer,base);check('legacy secondary isolated',not ok and c._ambientCoverage==nil)
layer={_s490Cohort=true,name='altostratus',role='mid',coverage=.1}
c,ok=run(layer,base,{front=true});check('storm front isolated',not ok and c._ambientCoverage==nil)
-- Verify exact call site is secondary-only and primary scalar remains unchanged.
check('secondary invocation present',source:find('CinematicAtmos._S503ApplyCohortPhysicalCoverage(c,layer,arch)',1,true)~=nil)
check('strict opt-in in real draw path',source:find('if CinematicAtmos._S503CohortPhysicalCoverageTrial==true then',1,true)~=nil)
check('no auto activation',source:find('CinematicAtmos._S503CohortPhysicalCoverageTrial=true',1,true)==nil)
print('S503_REAL_SOURCE_COVERAGE_PASS assertions='..n..' applied='..applied..' rejected='..skipped)
print('S503_NO_ART_APPROVAL source-only test no pixels, 2/3 programs native pending')
