-- S490 private source-level QA. Not gameplay imagery or natural-cover validation.
local root=assert(arg and arg[1],'root missing')
local sim={humidity=.70,wind=.38}
local settings={preview='director'}
local registry={
  Settings={
    frontStyleEnabled=function()return true end,
    weatherStyle=function()return 'front3d' end,
    get=function(key) if key=='cloudFamilyPreview' then return settings.preview end end,
  },
  WeatherSimulation={peek=function()return sim end},
  WindEngine={peek=function()return {advectX=0,advectZ=0} end},
}
local V={}
function V.require(n)
  if registry[n] then return registry[n] end
  local f,err=loadfile(root..'/lib/'..n..'.lua');assert(f,err)
  local obj=f(V);registry[n]=obj;return obj
end
local A=V.require('CloudArchitecture')
local planner=V.require('CloudCohortPlan490')
assert(A._S490MixedAmbientCohortsTrial==false)
local regimes,clear,withOne,withTwo=0,0,0,0
local genuses,roles={},{}
for serial=1,2048 do
  local h=(serial%89)/88;local w=(serial%53)/52
  local r=A._S489AmbientRegimeProbe(serial,h,w)
  local p=assert(A._S490AmbientCohortProbe(serial,r.family,r.coverage,h,w))
  local p2=A._S490AmbientCohortProbe(serial,r.family,r.coverage,h,w)
  assert(p.schema==p2.schema and p.count==p2.count and p.count<=2)
  assert(p.authority=='existing-world-ambient-regime-not-a-second-weather-system')
  if p.count==1 then withOne=withOne+1 elseif p.count==2 then withTwo=withTwo+1 end
  if r.coverage==0 then clear=clear+1;assert(p.count==0) end
  if r.coverage<.16 then assert(p.count==0,'sparse weather was artificially filled') end
  local once={}
  for i,q in ipairs(p.layers) do
    assert(q.family~=r.family and A.ambientFamilyAllowed(q.family))
    assert(q.family~='nimbostratus' and q.family~='cumulonimbus')
    assert(q.partialCoverage>0 and q.partialCoverage<=math.min(.21,p.totalCoverage*.23)+1e-7)
    assert(not once[q.role]);once[q.role]=true
    assert(q.level>=1 and q.level<=3 and q.worldOwned and not q.stormOwned)
    local x=p2.layers[i]
    assert(x.role==q.role and x.family==q.family and x.seed==q.seed and x.partialCoverage==q.partialCoverage)
    genuses[q.family]=true;roles[q.role]=true
  end
  regimes=regimes+1
end
assert(clear==378 and withOne>100 and withTwo>10)
for _,role in ipairs({'low','mid','high'}) do assert(roles[role]) end
assert(planner.plan(9,'cumulonimbus',.8,.9,.5).count==0)
assert(planner.plan(9,'nimbostratus',.8,.9,.5).count==0)
assert(planner.plan(9,'cumulus',0,.9,.5).count==0)
local profiles={}
for k,v in pairs(genuses) do profiles[#profiles+1]=k end
table.sort(profiles)
-- Normal default renderer must remain exactly one deck even if the planner is
-- present. The intentional experimental flag alone can allocate the new decks.
A.reset();A.update(.25)
assert(A.peek().layerCount==1)
A._S490MixedAmbientCohortsTrial=true
-- Set a deterministic real regime accepted by the original director probe.
local chosen,selected
for serial=1,2048 do
  local r=A._S489AmbientRegimeProbe(serial,.7,.38)
  local p=planner.plan(serial,r.family,r.coverage,.7,.38)
  if p.count==2 and r.coverage>.30 then chosen=serial;selected=r;break end
end
assert(chosen,'no mixed-regime scenario reached')
local state=A.peek()
state._ambientSerial=chosen;state._naturalAmbientFamily=selected.family
state._ambientFamily=selected.family;state._ambientTarget=selected.coverage
state._ambientCoverage=selected.coverage;state._ambientDuration=selected.duration
state._ambientAge=0;state._morph=nil;state._ambientFamilyU=1
for i=1,600 do A.update(.25) end -- ~150 physical seconds, less than any regime duration
local act=A.peek();local layers,n=A.layers()
assert(n>=2 and n<=3 and act._s490PlanCount==2,
  'mixed regime failed to become a real existing cloud-deck plan')
local seen,valid=0,{}
for i=1,n do
 local layer=layers[i]
 assert(layer.name and layer.baseY and layer.topY and layer.topY>layer.baseY)
 assert(A.ambientFamilyAllowed(layer.name))
 assert(not valid[layer.name],'secondary duplicates primary genus')
 valid[layer.name]=true
 if i>1 then
   assert(layer._s490Cohort and layer.role and layer.coverage>0)
   seen=seen+1
 end
end
assert(seen==2,'expected both real secondary layers after sustained regime')
-- Manual family preview always wins. The optional experiment must not add
-- unintended other genera when the user is explicitly inspecting one.
settings.preview='stratus';A.update(.25)
assert(A.peek().layerCount==1,'manual preview must disable mixed decks')
settings.preview='director';A._S490MixedAmbientCohortsTrial=false
A.update(.25);assert(A.peek().layerCount==1,'switch OFF must restore baseline immediately')
print(string.format('S490_SOURCE_QA_PASS regimes=%d clear=%d one_deck_extra=%d two_deck_extra=%d',regimes,clear,withOne,withTwo))
print('S490_WORLD_OWNED_GENUS_PALETTE '..table.concat(profiles,','))
print('S490_NATIVE_ART_STATUS NOT_TESTED_PROFILES_ONLY')
-- Read-only report: planned layer amount does not imply that the descriptor
-- happened to be visible in this world-streamed camera frustum.
local audit=V.require('CloudIntentAudit489')
local sample={ix=1,iz=2,family='cirrus',subtype='fibratus',spanX=28,
  spanY=8,spanZ=56,fadeAlpha=.15,_s490CohortRole='high'}
local snapshot={_s490Plan={count=1,layers={{role='high',family='cirrus',partialCoverage=.07}}},
  _s490PlanCount=1,_s490Actual={high={coverage=.04}},layerCount=2,
  ambientFamily='cumulus',_naturalAmbientFamily='cumulus',ambientCoverage=.35,
  ambientSerial=37,ambientAge=100,ambientDuration=480}
local report=audit.capture(snapshot,{source='world-gap'}, {_frontAmbient=true}, {sample})
assert(report.cohorts and report.cohorts.planned==1)
assert(report.cohorts.activeDecks==2 and report.cohorts.descriptorByRole.high==1)
assert(report.cohorts.layers[1].runtimeCoverage==.04)
assert(sample.fadeAlpha==.15 and snapshot._s490Plan.layers[1].partialCoverage==.07)
print('S490_READONLY_DIRECTOR_TO_DESCRIPTOR_QA_PASS')
