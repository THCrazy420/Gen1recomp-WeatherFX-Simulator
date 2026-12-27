-- S415 PRIVATE: one source-qualified route for the existing 3D families.
-- No new weather manager. Requires a stable region owner, never the old
-- camera-dependent family-global aggregate, a detached wisp, or mode10 bank.
local V=...
local Route=V.require('CloudRouteContractS403')
local M={}
local byMode={
 [0]='stratus',[1]='altostratus',[2]='nimbostratus',[3]='cirrostratus',
 [4]='cumulus',[5]='stratocumulus',[6]='altocumulus',
 [7]='cirrocumulus',[8]='cirrus',[9]='cumulonimbus'
}
function M.qualify(region,frontTierActive)
  if type(region)~='table' then return nil,'missing-region' end
  if region.front==true or region._detachedWispOnly then return nil,'front-or-detached-not-ambient' end
  if region._S209CuBank==true or tonumber(region.mode)==10 then return nil,'far-bank-not-individual' end
  local family=byMode[tonumber(region.mode)]
  if not family or family~=region.family then return nil,'family-mode-mismatch' end
  local ok,why=Route.ambientEligible(family,false,frontTierActive,true)
  if not ok then return nil,why end
  if region._S415StableOwner~=true and region._S136CuOwner==nil then
    return nil,'unstable-family-aggregate'
  end
  local name=region.key
  if (name==nil or name=='') and region._S136CuOwner then
    name=region._S136CuOwner.cloudID or region._S136CuOwner.id
  end
  if type(name)~='string' and type(name)~='number' then return nil,'no-stable-owner-id' end
  name=tostring(name)
  if name=='' or #name>175 then return nil,'invalid-owner-id' end
  -- Both weather genus and one immutable lattice/front identity participate.
  return {key='ambient:'..family..':'..name,family=family,mode=region.mode},'qualified'
end
return M
