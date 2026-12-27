-- S507 research-only Stratocumulus underface scope guard.
-- Original ambient world owners only. The shader applies this scalar to
-- the existing source density function; no source descriptors are modified.
local M={}
local function finite(v)
  return type(v)=='number' and v==v and v~=math.huge and v~=-math.huge
end
function M.select(r,front,mode,active,physicalOn,trial)
  if trial~=1 and trial~=2 then return 0 end
  if active~=true or physicalOn~=true or front~=false or mode~=5 then return 0 end
  if type(r)~='table' or r.family~='stratocumulus' or r.stormOwned or
     r.frontOwned or r.convective then return 0 end
  if type(r.members)~='table' or #r.members<1 or not finite(r.n) or r.n~=#r.members then return 0 end
  if not finite(r.coverage) or r.coverage<=0 or r.coverage>1 or
     not finite(r.optical) or r.optical<=0 or
     not finite(r.visibility) or r.visibility<=0 then return 0 end
  return trial
end
return M
