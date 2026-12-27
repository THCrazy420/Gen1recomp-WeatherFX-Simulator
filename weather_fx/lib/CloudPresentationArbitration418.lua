-- Weather FX S418 PRIVATE / OFF: generated-3D volume vs legacy cloud presentation.
-- This does not create weather, density, lights, card images or cloud owners.
-- A descriptor may be hidden ONLY when that SAME source-owned generated volume
-- was truly submitted on the current frame with all 3 texture/uniform sends.
-- Frame-local table keys are the original persistent CloudArchitecture objects.
local M={owners={},claims=0,rejects=0,frame=0}
local ambient={cirrus=true,cirrocumulus=true,cirrostratus=true,altocumulus=true,
 altostratus=true,cumulus=true,stratocumulus=true,stratus=true}
function M.beginFrame()
 for owner in pairs(M.owners) do M.owners[owner]=nil end
 M.claims=0;M.rejects=0;M.frame=M.frame+1
end
function M.claim(region,state)
 if type(region)~='table' or type(state)~='table' or
    region.front==true or region._detachedWispOnly==true or
    region._S209CuBank==true or not ambient[region.family] or
    type(region.key)~='string' or region.key=='' or
    state._S404SourceProfile~='s415:'..region.family or
    state._S418GeneratedUniformAck~=true or
    state._S404DensityA==nil or state._S404DensityB==nil then
   M.rejects=M.rejects+1
   return false,'not-real-source-owned-generated-volume'
 end
 local count=0
 if region._S136CuOwner~=nil then
   local c=region._S136CuOwner
   if type(c)=='table' then
     M.owners[c]=true;count=1
   end
 elseif type(region.members)=='table' then
   for i=1,#region.members do
     local c=region.members[i]
     if type(c)=='table' then M.owners[c]=true;count=count+1 end
   end
 end
 if count==0 then M.rejects=M.rejects+1;return false,'missing-original-cloud-descriptor' end
 M.claims=M.claims+count
 return true,'original-cloud-owned-by-real-generated-3d'
end
function M.owns(member)
 return type(member)=='table' and M.owners[member]==true or false
end
function M.stats() return {frame=M.frame,claims=M.claims,rejects=M.rejects} end
return M
