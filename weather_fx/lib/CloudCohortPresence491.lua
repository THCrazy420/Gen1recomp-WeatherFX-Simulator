-- Weather FX S491 PRIVATE. A world-owned, role-specific cloud presence gate.
-- No camera/player/map, weather clock, GPU draw or new manager.
-- Meteorological partial amount is occupancy; opacity belongs to the source.
local M={}
local floor,sin,max,min=math.floor,math.sin,math.max,math.min
local SALT={low=41033,mid=51787,high=61211}
local function fract(v)return v-floor(v) end
local function clamp(v,a,b) v=tonumber(v) or 0;return max(a,min(b,v)) end
local function hash(ix,iz,salt,seed)
  -- Cell and regime-seed-specific; no frame/rand or view data.
  return fract(sin((ix+seed*.031)*127.1+(iz-seed*.021)*311.7+salt*74.7)*43758.5453123)
end
function M.weight(ix,iz,role,seed,partialCoverage)
  local salt=SALT[role]
  local amount=clamp(partialCoverage,0,.21)
  if not salt or amount<=0 then return 0 end
  ix=floor(tonumber(ix) or 0);iz=floor(tonumber(iz) or 0)
  seed=floor(tonumber(seed) or 0)
  -- A bounded subset of independent world cells becomes a real deck.
  -- More requested cloud => more occupied cells; clear => no cells.
  -- The soft 2%-wide gate prevents sudden birth/death at the amount boundary.
  local threshold=.44*(amount/.21)
  local sample=hash(ix,iz,salt,seed)
  local t=clamp((threshold-sample+.012)/.024,0,1)
  return t*t*(3-2*t)
end
function M.worldIdentity(ix,iz,role,seed)
  if SALT[role]==nil then return nil end
  return tostring(role)..':'..tostring(floor(tonumber(seed) or 0))..':'
    ..tostring(floor(tonumber(ix) or 0))..':'..tostring(floor(tonumber(iz) or 0))
end
return M
