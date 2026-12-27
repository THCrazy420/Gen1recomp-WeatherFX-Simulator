local root=assert(arg and arg[1])
local V={}
function V.require(name)
 local f,err=loadfile(root..'/lib/'..name..'.lua');assert(f,err);return f(V)
end
local audit=V.require('CloudIntentAudit489')
local snap={ambientCoverage=.55,ambientTarget=.60,_naturalAmbientFamily='cumulus',ambientFamily='cumulus',
 _s490Plan={count=2,layers={{role='high',family='cirrus',partialCoverage=.07},
 {role='mid',family='altocumulus',partialCoverage=.05}}},_s490PlanCount=2,
 _s490Actual={high={coverage=.045},mid={coverage=.031}},layerCount=3,ambientSerial=14}
local donor={ix=18,iz=-14,family='cirrus',subtype='fibratus',spanX=82,spanY=12,spanZ=91,
 fadeAlpha=.30,_s490CohortRole='high',_s491IndependentWorldCell=true,_s491DonorWasPrimary=false}
local receipt={schema='wfx-s491-independent-world-cohort-v1',active=true,plannedLayers=2,
 worldCellsChecked=225,latentDonors=38,primarySources=27,emittedFromLatent=2,emittedFromPrimary=4,
 emittedByRole={high=3,mid=3}}
local original=donor.fadeAlpha
local r=audit.capture(snap,{source='shared-ambient-regime'}, {_frontAmbient=true}, {donor},receipt)
assert(r.cohortWorld and r.cohortWorld.active and r.cohortWorld.plannedLayers==2)
assert(r.cohortWorld.emittedFromLatent==2 and r.cohortWorld.emittedByRole.high==3)
assert(r.cohorts.planned==2 and r.cohorts.descriptorByRole.high==1)
assert(donor.fadeAlpha==original and snap.ambientSerial==14 and receipt.emittedFromLatent==2)
assert(r.evidence=='DESCRIPTOR_CANDIDATES_ONLY_NOT_VISIBLE_FRAMEBUFFER_PIXELS')
local empty=audit.capture(snap,{}, {}, {}, nil)
assert(empty.cohortWorld==nil)
print('S491_READONLY_DIRECTOR_TO_WORLD_TO_DESCRIPTORS_PASS')
