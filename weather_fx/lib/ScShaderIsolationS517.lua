-- Weather FX S517 PRIVATE diagnostic: source-exact atlas shader isolation.
-- Do not add new shader owners or change any world/cloud density. Variant 1
-- deletes only S516's one sampler and one branch, returning S515 GLSL
-- byte-for-byte. Variant 2 retains original S516 GLSL. Fail closed on
-- unexpected source changes; never compile an unverified partial shader.
local M={}
local sampler="  uniform Image s516ScSourceAtlas; // S516 PRIVATE per-original-member 33x33 source subgrid\n"
local beginAtlas="      if (s514ScFineMode>4.5) {\n"
local resumeLegacy="      } else if (s514ScFineMode>2.5) {\n"
local legacy="      if (s514ScFineMode>2.5) {\n"
local function once(s,token)
  local a,b=s:find(token,1,true)
  if not a or s:find(token,b+1,true) then return nil,nil end
  return a,b
end
function M.compileSource(source,mode)
  if type(source)~='string' then return nil,'invalid-source' end
  if mode==0 or mode==2 then return source,'S516-unchanged' end
  if mode~=1 then return nil,'invalid-isolation-mode' end
  local a,b=once(source,sampler)
  if not a then return nil,'sampler-anchor-missing-or-ambiguous' end
  local withoutSampler=source:sub(1,a-1)..source:sub(b+1)
  local x,y=once(withoutSampler,beginAtlas)
  if not x then return nil,'atlas-branch-start-missing-or-ambiguous' end
  local z,q=once(withoutSampler,resumeLegacy)
  if not z or z<=y then return nil,'atlas-branch-end-missing-or-ambiguous' end
  local out=withoutSampler:sub(1,x-1)..legacy..withoutSampler:sub(q+1)
  if out:find('s516ScSourceAtlas',1,true) or out:find('s514ScFineMode>4.5',1,true) then
    return nil,'atlas-removal-incomplete'
  end
  if #source-#out~=915 then return nil,'atlas-diff-not-915-bytes' end
  return out,'S515-GLSL-exact'
end
return M
