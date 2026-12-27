-- S506 PRIVATE: guarded Stratocumulus physical Beer-alpha route.
-- The resident shader already integrates physically scaled transmittance.
-- Use its established S258 alpha-only path for authenticated original
-- world-resident, ambient Stratocumulus, without changing source IDs,
-- camera ownership, boundaries, VDBs, storm routes or other families.
-- This selector performs no state mutation, RNG or shader allocation.
local M={}
local huge=math.huge
local function positive(v)
  local n=tonumber(v)
  return n~=nil and n==n and n~=huge and n~=-huge and n>0
end
function M.eligible(region,front,mode,volumeActive)
  return volumeActive==true and front==false and mode==5 and
    type(region)=='table' and region.family=='stratocumulus' and
    type(region.members)=='table' and #region.members>0 and
    positive(region.n) and region.n==#region.members and
    positive(region.coverage) and positive(region.optical) and
    positive(region.visibility) and not region.stormOwned and
    not region.frontOwned and not region.convective
end
function M.select(region,front,mode,volumeActive,trial,manual)
  local m=tonumber(manual) or 0
  if m~=m or m==huge or m==-huge then m=0 end
  m=math.max(0,math.min(3,m))
  if not volumeActive then return 0 end
  if m>0 then return m end -- preserve explicit source QA overrides
  if trial==true and M.eligible(region,front,mode,volumeActive) then
    return 1 -- S258 existing alpha-only, NOT the dark RGB override
  end
  return 0
end
return M
