-- S441 OFF-by-default source-to-submission ledger test. This test does NOT
-- interpret successful draws as visual pixels; native A/B is mandatory.
local root=assert(os.getenv('WFX_S441_SOURCE') or os.getenv('WFX_SOURCE'))
local src=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua','rb')):read('*a')
local manifest=assert(io.open(root..'/manifest.json','rb')):read('*a')
assert(manifest:find('8.5.7%-dev%.316'))
for _,needle in ipairs({
 'CinematicAtmos._S441CloudPresentationAuditTrial = false',
 'CinematicAtmos._S441CloudPresentationReport()',
 "V.require('CloudPresentationAudit441')",
 'CinematicAtmos._s441CloudPresentation.generatedRegion(r,st,drawOk,s182Empty)',
 'CinematicAtmos._s441CloudPresentation.beginMember(c,family,q,',
 'CinematicAtmos._s441CloudPresentation.endMember(c,q)',
 'CinematicAtmos._S418GeneratedVolumePresentationTrial = false',
 'CinematicAtmos._s418Presentation.owns(c)',
}) do assert(src:find(needle,1,true),'missing source integration '..needle) end
local M=assert(loadfile(root..'/lib/CloudPresentationAudit441.lua'))()
local physical={_S404DensityA={},_S404DensityB={},_S418GeneratedUniformAck=true}
local families={'cirrus','cirrostratus','cirrocumulus','altocumulus',
  'altostratus','stratocumulus','stratus','cumulus'}
for _,f in ipairs(families) do
 M.beginFrame()
 physical._S404SourceProfile='s415:'..f
 local member={family=f,id=271}
 local region={key='world:'..f..':source',family=f,front=false,members={member}}
 assert(M.generatedRegion(region,physical,true,false),'real generated draw not counted '..f)
 M.beginMember(member,f,14,false); assert(M.endMember(member,21))
 local r=M.snapshot().families[f]
 assert(r.generatedDraws==1 and r.uniqueGeneratedOwners==1 and r.originalPrimaryQuads==7)
 assert(r.originalPrimaryDescriptors==1 and r.sourceOwnedSuppressed==0)
 -- Test an acknowledged S418 winning family: actual generated geometry is
 -- already drawn; ONLY its own descriptor's card submission is absent.
 M.beginMember(member,f,15,true);assert(M.endMember(member,15))
 r=M.snapshot().families[f]
 assert(r.sourceOwnedSuppressed==1 and r.claimedOwners==1 and r.originalPrimaryQuads==7)
 -- An unrelated original descriptor must still be counted as present.
 local other={family=f,id=272};M.beginMember(other,f,21,false);M.endMember(other,23)
 r=M.snapshot().families[f];assert(r.originalPrimaryQuads==9 and r.descriptors==3)
 assert(r.nativePixelProof==false and r.artApproved==false)
 -- Partial uniform, missing texture, failed draw, or empty conservative
 -- volume cannot take ownership of a valid original 2.5D presentation.
 for _,bad in ipairs({
  {_S404SourceProfile='s415:'..f,_S404DensityA={},_S404DensityB={},_S418GeneratedUniformAck=false},
  {_S404SourceProfile='s415:'..f,_S404DensityA={},_S418GeneratedUniformAck=true},
  {_S404SourceProfile='s415:wrong',_S404DensityA={},_S404DensityB={},_S418GeneratedUniformAck=true},
 }) do assert(not M.generatedRegion(region,bad,true,false)) end
 assert(not M.generatedRegion(region,physical,false,false))
 assert(not M.generatedRegion(region,physical,true,true))
end
M.beginFrame()
for _,f in ipairs({'nimbostratus','cumulonimbus'}) do
 local r={family=f,key='front:OLIVINE:12',front=true}
 physical._S404SourceProfile='s415:'..f
 assert(not M.generatedRegion(r,physical,true,false),'storm contamination')
 M.beginMember({family=f},f,3,false)
 assert(not M.endMember({family=f},4),'storm descriptor ledger contamination')
end
local stats=M.snapshot();assert(stats.nativePixelProof==false and stats.artApproved==false)
for _,f in ipairs(families) do assert(stats.families[f].generatedDraws==0 and stats.families[f].originalPrimaryQuads==0) end
print('S441_ORIGINAL_VS_GENERATED_LAYER_AUDIT_PASS',#families,'ordinary genera, source owner/partial-draw/fail-closed/storm exclusions; no pixel claim')
