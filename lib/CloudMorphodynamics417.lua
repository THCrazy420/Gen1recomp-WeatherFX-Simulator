-- Weather FX S417 PRIVATE / OFF by default.
-- Derived exclusively from the SAME source-owned S413 immutable cloud recipe
-- and S416's authoritative world lifecycle. No texture mutations, new weather
-- clock, seeded per-frame noise, extra image uploads or camera-dependent state.
local M={}
local min,max=math.min,math.max
local pi=math.pi
local function clamp(v,a,b)
  if type(v)~='number' or v~=v or v==math.huge or v==-math.huge then return a end
  return max(a,min(b,v))
end
local function smooth(t) t=clamp(t,0,1);return t*t*(3-2*t) end
-- Family signatures tune the *same* world-volume controller, not sample VDBs:
-- [initial lateral scale, initial vertical scale, lifetime shear, late breakup].
local family={
 cirrus={.31,.53,.92,.90},cirrocumulus={.24,.39,.57,.91},
 cirrostratus={.48,.77,.69,.56},altocumulus={.30,.38,.52,.85},
 altostratus={.51,.66,.35,.60},cumulus={.28,.25,.45,.86},
 stratocumulus={.34,.35,.65,.86},stratus={.54,.69,.45,.65},
}
M.FAMILIES=family
-- `life` is already verified against `recipe.key` by S416. Fail CLOSED
-- again rather than letting a different cloud's age affect this owner.
function M.controls(recipe,life)
  if type(recipe)~='table' or type(life)~='table' or
     life.sourceOwner~=recipe.key or type(recipe.hash)~='number' then
    return nil,'source-owner-mismatch'
  end
  local f=family[recipe.family]
  if not f then return nil,'physical-or-unqualified-genus' end
  local age=tonumber(life.age)
  if not age or age~=age or age<0 or age>1 then return nil,'invalid-world-age' end
  local birth=smooth(age/.38)
  local vertical=smooth(age/.42)
  local late=smooth((age-.73)/.27)
  if life.growth~=nil then birth=clamp(life.growth,0,1);vertical=birth end
  if life.dissolution~=nil then late=clamp(life.dissolution,0,1) end
  local flow=smooth((age-.18)/.72)
  -- Expansion is a true 3D change in occupied source-space bounds, not alpha.
  -- Original world AABB and source UV transform remain fixed, so no map seam
  -- jump, camera motion, or floating new cloud draws are introduced.
  local lateral=f[1]+(1-f[1])*birth
  local height=f[2]+(1-f[2])*vertical
  local sx=clamp(tonumber(recipe.leanX) or 0,-1,1)*f[3]*flow*.24
  local sz=clamp(tonumber(recipe.leanZ) or 0,-1,1)*f[3]*flow*.24
  local breakup=late*f[4]
  local gap=clamp(tonumber(recipe.gap) or .5,0,1)
  local phase=(recipe.hash%1024)/1024*(2*pi)
  return {age=age,sourceOwner=recipe.key,
    shape={lateral,height,sx,sz},
    dissolve={breakup,gap,phase,0}},'source-owned-3d-growth-dissipation'
end
return M
