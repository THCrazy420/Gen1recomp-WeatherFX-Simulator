-- Weather FX S492 PRIVATE / OFF by default.
-- Bounded, spatially stratified cloud-cell selection on the EXISTING world
-- lattice. Each 3x3 macro-cell has exactly one potential independent owner.
-- Which cell wins depends only on integer world coordinates, the stable
-- Director cohort seed and role, NOT the current cloud amount, player, map,
-- camera, frustum, clock, or how many OTHER cells are occupied.
-- The S491 independent presence weight makes admitted owners appear gradually
-- as partial cloud amount grows; no top-K eviction can make an old one vanish.
-- Cohorts still require the S490/S491 Director + material flags separately.
local M={}
local floor,sin,max,ceil=math.floor,math.sin,math.max,math.ceil
local SALTS={low=10091,mid=21019,high=31847}
local function fract(x)return x-floor(x) end
local function normalizedSeed(seed)
  -- Bounded seed component avoids invalid arithmetic for bad external probes.
  seed=tonumber(seed) or 0
  if seed~=seed or seed==math.huge or seed==-math.huge then seed=0 end
  return floor(seed)%104729
end
local function sample(x,z,salt,seed)
  return fract(sin((x+seed*.017)*127.1+(z-seed*.011)*311.7+salt*74.7)*43758.5453123)
end
function M.admit(ix,iz,role,seed)
  local salt=SALTS[role]
  if not salt then return false end
  ix=floor(tonumber(ix) or 0);iz=floor(tonumber(iz) or 0)
  local mx,mz=floor(ix/3),floor(iz/3)
  -- Choose exactly one of nine possible *world* cells in this macro-region.
  -- This stratifies work independently of the amount decision in S491.
  local slot=math.min(8,floor(sample(mx,mz,salt,normalizedSeed(seed))*9))
  return ix==mx*3+(slot%3) and iz==mz*3+floor(slot/3)
end
function M.maximumForRadius(side,depth)
  side=max(0,math.min(16,floor(tonumber(side) or 0)))
  depth=max(0,math.min(16,floor(tonumber(depth) or 0)))
  -- Closed interval of width 2r+1 intersects at most ceil((2r+3)/3)
  -- macro-cells, independent of origin alignment (including negative cells).
  local w=ceil((2*side+3)/3)
  local h=ceil((2*depth+3)/3)
  return w*h
end
return M
