-- Weather FX S442 PRIVATE source-to-submission cloud-layer isolation.
-- OFF by default. Actual native pixels, world ownership, and art acceptance
-- cannot be inferred from these counters. Never modifies a region or shader.
local M={frame=0,mode='off',families={}}
local ordinary={'cirrus','cirrostratus','cirrocumulus','altocumulus',
 'altostratus','stratocumulus','stratus','cumulus'}
local ordinarySet={}
for _,family in ipairs(ordinary) do ordinarySet[family]=true end
local allowedModes={['off']=true,['observe']=true,
 ['hide-generated']=true,['hide-procedural']=true,
 ['hide-ordinary']=true}
M.MODES=allowedModes
M.FAMILIES=ordinary
local function counts()
 return {attempted=0,submitted=0,ablation=0,failed=0,empty=0}
end
function M.normalize(mode)
 return allowedModes[mode] and mode or 'off'
end
function M.beginFrame(mode)
 M.mode=M.normalize(mode);M.frame=M.frame+1;M.families={}
 M.categories={generated=counts(),procedural=counts(),storm=counts(),other=counts()}
 for _,family in ipairs(ordinary) do M.families[family]={generated=counts(),procedural=counts()} end
end
function M.classify(region,state)
 if type(region)~='table' then return 'other' end
 -- The independent severe storm medium and detached wisps are NEVER eligible
 -- for ambient-layer isolation, even if their metadata uses a WMO family.
 if region.front==true then return 'storm' end
 local family=region.family
 if not ordinarySet[family] then return 'other' end
 -- The three source acknowledgements must belong to this exact genus.
 -- _S404SourceProfile/density references are cleared on EACH native draw.
 if type(state)=='table' and state._S404SourceProfile=='s415:'..family
   and state._S418GeneratedUniformAck==true
   and state._S404DensityA~=nil and state._S404DensityB~=nil then
   return 'generated'
 end
 return 'procedural'
end
function M.allow(region,state)
 local group=M.classify(region,state)
 return not ((M.mode=='hide-generated' and group=='generated')
   or (M.mode=='hide-procedural' and group=='procedural')
   or (M.mode=='hide-ordinary' and (group=='generated' or group=='procedural')))
end
function M.record(region,state,drawOk,empty)
 local group=M.classify(region,state)
 local family=type(region)=='table' and region.family or nil
 local function add(c)
  c.attempted=c.attempted+1
  if empty==true then c.empty=c.empty+1
  elseif not M.allow(region,state) then c.ablation=c.ablation+1
  elseif drawOk==true then c.submitted=c.submitted+1
  else c.failed=c.failed+1 end
 end
 add(M.categories[group])
 local row=M.families[family]
 if row and row[group] then add(row[group]) end
end
local function copyCounts(c)
 return {attempted=c.attempted,submitted=c.submitted,
  ablation=c.ablation,failed=c.failed,empty=c.empty}
end
function M.snapshot()
 local result={frame=M.frame,mode=M.mode,counts={},families={},
  sourceDrawSubmissionOnly=true,nativePixelProof=false,artApproved=false}
 for _,group in ipairs({'generated','procedural','storm','other'}) do
  result.counts[group]=copyCounts(M.categories[group])
 end
 for _,family in ipairs(ordinary) do
  local row=M.families[family]
  result.families[family]={generated=copyCounts(row.generated),
   procedural=copyCounts(row.procedural)}
 end
 return result
end
M.beginFrame('off')
return M
