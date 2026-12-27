-- S489 private source-level tests. Loads actual shipping source modules under
-- native Gen1Recomp-provided LuaJIT. ALL constructed clouds here are synthetic
-- fixtures: results are not native scene screenshots or director acceptance.
local root=assert(arg and arg[1], 'root path missing')
local function mod(name)
  local f,e=loadfile(root..'/lib/'..name..'.lua');assert(f,e)
  return assert(f({require=function(n) error('unexpected require '..tostring(n)) end}))
end
local A=mod('CloudArchitecture')
local Audit=mod('CloudIntentAudit489')
local Genome=mod('CloudShapeGenome')
local Grammar=mod('CloudFormationSystem413')
local seenFamilies,covered,empty,durationMin,durationMax={},0,0,1e9,0
local minCoverage,maxCoverage=1,0
local planned={}
for serial=1,2048 do
  local humidity=(serial%89)/88
  local wind=(serial%53)/52
  local q=A._S489AmbientRegimeProbe(serial,humidity,wind)
  local q2=A._S489AmbientRegimeProbe(serial,humidity,wind)
  assert(q.coverage==q2.coverage and q.family==q2.family and q.duration==q2.duration)
  assert(A.ambientFamilyAllowed(q.family),'natural regime selected prohibited Ns/Cb: '..tostring(q.family))
  assert(q.coverage>=0 and q.coverage<=.84)
  assert(q.duration>=260 and q.duration<=780)
  seenFamilies[q.family]=(seenFamilies[q.family] or 0)+1
  if q.coverage<.001 then empty=empty+1 else covered=covered+1 end
  minCoverage=math.min(minCoverage,q.coverage);maxCoverage=math.max(maxCoverage,q.coverage)
  durationMin=math.min(durationMin,q.duration);durationMax=math.max(durationMax,q.duration)
  planned[#planned+1]=q
end
assert(empty>100 and covered>500 and minCoverage==0 and maxCoverage>.70)
local ambientGenusCount=0
for _ in pairs(seenFamilies) do ambientGenusCount=ambientGenusCount+1 end
assert(ambientGenusCount>=6, 'natural cloud regimes insufficiently diverse')
-- Opt-in only: formerly unreachable ambient cirrostratus can be selected,
-- while all world owner and forecast authority remains unchanged.
assert(not seenFamilies.cirrostratus,'default reference must remain unchanged')
A._S489NaturalCirrostratusRegimeTrial=true
local previewSelection,trialFams=0,{}
for serial=1,2048 do
  local humidity=(serial%89)/88
  local wind=(serial%53)/52
  local q=A._S489AmbientRegimeProbe(serial,humidity,wind)
  assert(A.ambientFamilyAllowed(q.family))
  trialFams[q.family]=true
  if q.family=='cirrostratus' then previewSelection=previewSelection+1 end
end
assert(previewSelection>0 and previewSelection<120,'rare high veil trial should be rare')
A._S489NaturalCirrostratusRegimeTrial=false
local optFamilies=0;for _ in pairs(trialFams) do optFamilies=optFamilies+1 end
assert(optFamilies==8,'all ordinary ambient genera should be possible under opt-in')

local footprintShapes,grammarFamilies={},{}
local nGenomes,minW,maxW,minH,maxH=0,1e9,0,1e9,0
for ix=-14,14 do for iz=-14,14 do
  local g=assert(Genome.derive(ix,iz,5))
  assert(g.width>0 and g.height>0 and g.depth>0)
  footprintShapes[string.format('%.4f:%.4f:%.4f',g.width,g.height,g.depth)]=true
  minW=math.min(minW,g.width);maxW=math.max(maxW,g.width)
  minH=math.min(minH,g.height);maxH=math.max(maxH,g.height)
  nGenomes=nGenomes+1
end end
assert(nGenomes==841 and maxW-minW>.25 and maxH-minH>.25)
local distinct=0;for _ in pairs(footprintShapes) do distinct=distinct+1 end
assert(distinct>600,'cloud genome collapsed into repeated fixed silhouette')
for _,family in ipairs(Grammar.FAMILIES) do
  local keys,styles={},{},0
  for ix=1,24 do
    local owner={ix=ix,iz=-ix,genomeFormationSeed=13,visualHumidity=.5}
    local recipe=assert(Grammar.derive(owner,family,nil))
    assert(recipe.family==family and recipe.key and recipe.mode)
    keys[recipe.key]=true
    styles[recipe.mode]=true
  end
  local n=0;for _ in pairs(keys) do n=n+1 end
  assert(n==24,'not distinct world-owned cloud recipes: '..family)
  grammarFamilies[family]=n
end
-- Verify the explicit population auditor never changes input data or reports
-- descriptor candidates as native visible pixels. These cloud rows are tests.
local sample={
  {ix=1,iz=2,cx=10,cy=90,cz=20,spanX=20,spanY=15,spanZ=22,
    family='cumulus',subtype='humilis',fadeAlpha=.7,genomeFormationSeed=4},
  {ix=2,iz=3,cx=20,cy=95,cz=30,spanX=52,spanY=30,spanZ=60,
    family='cumulus',subtype='congestus',fadeAlpha=.9,genomeFormationSeed=4},
  {ix=4,iz=5,cx=120,cy=105,cz=180,spanX=130,spanY=140,spanZ=112,
    family='cumulonimbus',subtype='capillatus',fadeAlpha=.8,
    _frontVolumeOwnerKey='storm:8:seed2026',_frontDeckRole='tower',genomeFormationSeed=8}
}
local c0=sample[1].spanX
local arch={ambientCoverage=.42,ambientTarget=.65,ambientSerial=12,
  ambientAge=45,ambientDuration=400,ambientFamily='cumulus',
  _naturalAmbientFamily='cumulus',ambientFamilyTransition=false}
local director={active=true,source='world-gap',localPrecip=0,spatialCloud=0}
local weather={_frontAmbient=true,coverage=.42}
local r=Audit.capture(arch,director,weather,sample)
assert(r.evidence=='DESCRIPTOR_CANDIDATES_ONLY_NOT_VISIBLE_FRAMEBUFFER_PIXELS')
assert(r.candidates.total==3 and r.candidates.ambient==2 and r.candidates.storm==1)
assert(r.candidates.byFamily.cumulus==2 and r.candidates.byFamily.cumulonimbus==1)
assert(r.candidates.distinctGeometry==3 and r.candidates.distinctWorldIdentity==3)
assert(r.candidates.width.min==20 and r.candidates.width.max==130)
assert(#r.warnings==0)
assert(sample[1].spanX==c0 and arch.ambientCoverage==.42,'audit mutated source')
arch._naturalAmbientFamily='altocumulus'
local forced=Audit.capture(arch,director,weather,sample)
assert(forced.intent.authority=='manual-family-preview' and forced.intent.forcedPreview)
local clear=Audit.capture({ambientCoverage=0,ambientFamily='cirrus'},director,
  {_frontAmbient=true,coverage=0},{})
assert(clear.candidates.total==0 and #clear.warnings==0)
local unexpected=Audit.capture({ambientCoverage=0,ambientFamily='cirrus'},director,
  {_frontAmbient=true,coverage=0},sample)
assert(#unexpected.warnings>=1)
local stormOnly=Audit.capture({ambientCoverage=0,ambientFamily='cirrus'},director,
  {_frontAmbient=true,coverage=0},{sample[3]})
assert(stormOnly.candidates.ambient==0 and #stormOnly.warnings==0)
local sorted={sample[3],sample[1],sample[2]}
local r2=Audit.capture({ambientCoverage=.42,ambientFamily='cumulus'},director,
  {_frontAmbient=true,coverage=.42},sorted)
assert(r2.candidates.total==3 and r2.candidates.distinctGeometry==3)
assert(r2.candidates.byFamily.cumulus==2 and r2.candidates.byFamily.cumulonimbus==1)

print('S489_SOURCE_QA_PASS')
print('natural_regimes='..#planned..' clear_regimes='..empty..' nonclear='..covered)
print(string.format('coverage_min=%.4f coverage_max=%.4f duration_min=%.1f duration_max=%.1f',minCoverage,maxCoverage,durationMin,durationMax))
print('natural_ambient_families='..ambientGenusCount..' opt_in_ambient_families='..optFamilies..' rare_cirrostratus_plans='..previewSelection)
for _,family in ipairs(A.FAMILIES) do
  if seenFamilies[family] then print('natural_family_'..family..'='..seenFamilies[family]) end
end
print('world_genome_samples='..nGenomes..' distinct_structural_scales='..distinct)
print(string.format('genome_width_range=%.4f..%.4f height_range=%.4f..%.4f',minW,maxW,minH,maxH))
print('grammar_families='..#Grammar.FAMILIES..' unique_identities_per_family=24')
print('audit_fixture_tests=12 input_mutation=none')
-- Regression policy: no unverified native pixel tests are bundled as assertions.
