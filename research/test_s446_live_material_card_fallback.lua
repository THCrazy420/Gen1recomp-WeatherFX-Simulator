-- S446: real 3-D generator material occupancy vs premature cloud-card suppression.
-- SOURCE-ONLY. Native Crystal rectangle remains unqualified until genuine game QA.
local root=assert(os.getenv('WFX_S446_SOURCE'))
local Grammar=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local Gen=assert(loadfile(root..'/lib/CloudVolumeGenerator414.lua'))({
 require=function(name) assert(name=='CloudFormationSystem413');return Grammar end})
assert(Gen._S446MaterialQualificationTrial==false,'material gate may not default ON')
Gen.WIDTH=32;Gen.HEIGHT=24;Gen.DEPTH=12;Gen.SLICES_PER_FRAME=4
Gen.MAX_OWNERS=4
local photos={};local unpacked=0
local Catalog={unpackVolume=function(raw,w,h,d)
 assert(w==32 and h==24 and d==12 and #raw==w*h*d*2)
 unpacked=unpacked+1;photos[unpacked]=raw
 return {release=function() end}
end}
local function build(owner,family,enabled)
 Gen._S446MaterialQualificationTrial=enabled
 local a,b,entry
 for t=1,80 do
  Gen.nextFrame();a,b,_,entry=Gen.getPair(Catalog,owner,family,{humidity=.60,convection=.56,shear=.32})
  if a then break end
 end
 assert(a and b and entry and entry.state=='ready','actual complete R16F source required')
 return entry
end
local cirrus=build('stable:cirrus:2026','cirrus',true)
local cirrusValid,ci=Gen.transferReady(cirrus)
assert(not cirrusValid and ci.reason=='low-material-original-card-fallback',
  'the original S414 cirrus recipe is unexpectedly strong; requalify instead of blanket fallback')
assert(ci.actualVoxelSamples==32*24*12*2 and ci.minimumPeak>0.10 and
  ci.minimumOccupancy<0.004 and ci.nativePixelProof==false)
local originalA,originalB=photos[1],photos[2]
Gen.releaseAll()
local baseline=build('stable:cirrus:2026','cirrus',false)
assert(not Gen.transferReady(baseline),'unmeasured late flag must fail closed')
assert(photos[3]==originalA and photos[4]==originalB,
 'source material qualification modified voxel R16F output')
Gen.releaseAll()
local cumulus=build('stable:cumulus:2026','cumulus',true)
local valid,cu=Gen.transferReady(cumulus)
assert(valid and cu.minimumOccupancy>=0.004 and cu.minimumPeak>.1,
 'healthy actual generated cumulus 3D body rejected')
Gen.releaseAll()
-- Actual renderer wiring must suppress both its low-density draw AND the
-- ownership claim, so original CloudArchitecture cards remain visible.
local src=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
assert(src:find('CinematicAtmos._S446LowMaterialCardFallbackTrial = false',1,true))
assert(src:find('st._S446RejectRealSource=true',1,true))
assert(src:find('elseif st._S446RejectRealSource then',1,true))
assert(src:find('if drawOk then\n        if not s182Empty then',1,true))
assert(src:find('for i=1,#r.members do if r.members[i] then s137Owners[r.members[i]]=true end end',1,true))
assert(src:find('not CinematicAtmos._S442CloudLayerIsolationMode',1,true)==nil)
for _,name in ipairs({'nimbostratus','cumulonimbus'}) do
 assert(src:find('if not front and st.nativeCatalog',1,true),
   'regional storm route must be independent of S446 ambient-only guard')
end
print('WFX_S446_REAL_MATERIAL_FALLBACK_SOURCE_QA_PASS',
 'cirrus_occupancy',string.format('%.6f',ci.minimumOccupancy),
 'cumulus_occupancy',string.format('%.6f',cu.minimumOccupancy),
 'R16F_BYTE_PARITY','PASS', 'nativePixelProof=false')
