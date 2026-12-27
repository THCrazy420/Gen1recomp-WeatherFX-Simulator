local root=assert(os.getenv('WFX_S438_SOURCE'))
local route=assert(loadfile(root..'/lib/CloudRouteContractS403.lua'))()
local Evidence=assert(loadfile(root..'/lib/CloudFamilyEvidence438.lua'))({require=function(n)
 assert(n=='CloudRouteContractS403');return route
end})
local n=0
local descriptors={}
for _,family in ipairs(Evidence.FAMILIES) do
 local f=route.families[family]
 assert(f and f.mode>=0 and f.mode<=9)
 descriptors[#descriptors+1]={cloudType=family,cloudID='original:'..family,ix=22,iz=31}
 n=n+1
end
assert(n==10)
Evidence.beginFrame(descriptors)
for _,family in ipairs(Evidence.FAMILIES) do
 local f=route.families[family]
 local region={family=family,mode=f.mode,key='original-world-owner:'..family,n=1}
 assert(Evidence.region(region))
 local state={_S404DensityA='a',_S404DensityB='b',_S404SourceProfile='s415:'..family,
  _S418GeneratedUniformAck=false}
 -- A purported source pair without a complete GPU lease is NOT proof.
 assert(Evidence.draw(region,state,true,false))
 local r=Evidence.snapshot().families[family]
 assert(r.regions==1 and r.draws==1 and r.shaderSourceReady==1)
 assert(r.generatedReady==0 and r.pixelProof==false and r.descriptors==1)
 state._S418GeneratedUniformAck=true
 assert(Evidence.draw(region,state,true,false))
 r=Evidence.snapshot().families[family]
 assert(r.generatedReady==1,'three-uniform ack not counted')
 -- Failed GPU draw must not advance a source receipt.
 assert(not Evidence.draw(region,state,false,false))
 r=Evidence.snapshot().families[family]
 assert(r.failedDraws==1 and r.draws==2)
 -- Procedural fallback is not falsely labelled generated source texture.
 assert(Evidence.draw(region,{},true,false))
 r=Evidence.snapshot().families[family]
 assert(r.draws==3 and r.generatedReady==1)
end
local snap=Evidence.snapshot()
assert(snap.nativePixelProof==false and snap.artApproved==false)
Evidence.beginFrame({{family='cirrus'}, {family='unknown-bad'}})
local nextShot=Evidence.snapshot()
assert(nextShot.unknownDescriptors==1 and nextShot.families.cirrus.descriptors==1)
assert(nextShot.families.cumulus.draws==0 and nextShot.families.cumulus.regions==0)
assert(nextShot.families.cumulonimbus.descriptors==0)
-- The private census is not a substitute for optical-mass/pixel A/B evidence.
local src=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
local function contains(t)assert(src:find(t,1,true),'missing actual integration: '..t)end
contains('CinematicAtmos._S438TenGenusEvidenceTrial = false')
contains("CinematicAtmos._s438GenusEvidence=V.require('CloudFamilyEvidence438')")
contains('CinematicAtmos._s438GenusEvidence.beginFrame(clouds)')
contains('for i=1,#regions do proof.region(regions[i]) end')
contains('CinematicAtmos._s438GenusEvidence.draw(r,st,drawOk,s182Empty)')
contains('local s415PairAck=st._S418GeneratedUniformAck==true')
contains("V.safeCall(sh.send,sh,'s415AmbientGeneratedValid',s415PairAck and 1 or 0)")
contains('if st._S418GeneratedUniformAck then')
contains("V.safeCall(sh.send,sh,'s415AmbientGeneratedValid',0)")
local manifest=assert(io.open(root..'/manifest.json')):read('*a')
assert(manifest:find('8.5.7%-dev%.313'))
print('S438_10_GENUS_DRAW_AUDIT_PASS',n,'genera, off-default, GPU-ack and missing-family negative controls')
