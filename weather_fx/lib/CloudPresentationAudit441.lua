-- Weather FX S441 PRIVATE, diagnostic only. This is source-to-submission
-- accounting, not inferred pixels, visibility, or visual-art approval.
-- Counts the SAME source descriptors entering the existing 2.5D primary
-- cloud pass and the qualified generated 3D world-owner regions.
-- Does not change clouds, GPU state, density, camera, world IDs or weather.
local M={frame=0, current={}, pending=nil}
local ordinary={'cirrus','cirrostratus','cirrocumulus','altocumulus',
  'altostratus','stratocumulus','stratus','cumulus'}
local ordinarySet={}
for _,f in ipairs(ordinary) do ordinarySet[f]=true end
M.FAMILIES=ordinary
local function row(f)
 return M.current[f]
end
function M.beginFrame()
 M.frame=M.frame+1;M.current={};M.pending=nil
 for _,f in ipairs(ordinary) do
  M.current[f]={family=f,descriptors=0,generatedDraws=0,
   originalPrimaryQuads=0,sourceOwnedSuppressed=0,
   originalPrimaryDescriptors=0,generatedOwners={},
   claimedOwners=0,lastOwner='',sourcePixelProof=false}
 end
end
function M.generatedRegion(region,state,successful,empty)
 if not (type(region)=='table' and ordinarySet[region.family]) then return false end
 if not (successful==true and empty~=true and type(state)=='table' and
    state._S404SourceProfile=='s415:'..region.family and
    state._S418GeneratedUniformAck==true and
    state._S404DensityA~=nil and state._S404DensityB~=nil) then return false end
 local r=row(region.family);if not r then return false end
 r.generatedDraws=r.generatedDraws+1
 r.lastOwner=tostring(region.key or '')
 if type(region.key)=='string' and region.key~='' then
  r.generatedOwners[region.key]=true
 end
 return true
end
function M.beginMember(member,family,q,claimed)
 M.pending=nil
 if type(member)~='table' or not ordinarySet[family] then return end
 M.pending={member=member,family=family,oldQuads=tonumber(q) or 0,
   claimed=claimed==true}
end
function M.endMember(member,q)
 local p=M.pending;M.pending=nil
 if not p or p.member~=member then return false end
 local r=row(p.family);if not r then return false end
 local quads=math.max(0,(tonumber(q) or 0)-p.oldQuads)
 r.descriptors=r.descriptors+1;r.originalPrimaryQuads=r.originalPrimaryQuads+quads
 if quads>0 then r.originalPrimaryDescriptors=r.originalPrimaryDescriptors+1 end
 if p.claimed then
  r.claimedOwners=r.claimedOwners+1
  -- A matched source may hide its OWN 2.5D card, never independent clouds.
  -- Count a true suppression only if this descriptor submitted zero quads.
  if quads==0 then r.sourceOwnedSuppressed=r.sourceOwnedSuppressed+1 end
 end
 return true
end
function M.snapshot()
 local out={frame=M.frame, families={},nativePixelProof=false,artApproved=false}
 for _,f in ipairs(ordinary) do
  local r=row(f);local n=0
  if r then for _ in pairs(r.generatedOwners) do n=n+1 end end
  out.families[f]={descriptors=r and r.descriptors or 0,
   generatedDraws=r and r.generatedDraws or 0,
   uniqueGeneratedOwners=n,
   originalPrimaryQuads=r and r.originalPrimaryQuads or 0,
   originalPrimaryDescriptors=r and r.originalPrimaryDescriptors or 0,
   sourceOwnedSuppressed=r and r.sourceOwnedSuppressed or 0,
   claimedOwners=r and r.claimedOwners or 0,
   lastOwner=r and r.lastOwner or '',
   nativePixelProof=false,artApproved=false}
 end
 return out
end
M.beginFrame()
return M
