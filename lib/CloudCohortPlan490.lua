-- Weather FX S490 PRIVATE: deterministic, opt-in ambient multi-layer intent.
-- Inputs are the EXISTING CloudArchitecture world regime. This does not create a
-- clock, storm, camera-local cloud, mesh, GPU resource or new weather authority.
-- Partial layer amounts do NOT sum to total sky cover (WMO / Met Office).
local M={}
local min,max,floor=math.min,math.max,math.floor
local function clamp(v,a,b)
  v=tonumber(v) or 0
  if v<a then return a elseif v>b then return b end
  return v
end
local function hash01(n,salt)
  local v=math.sin((n+13.37)*12.9898+(salt or 0)*78.233)*43758.5453123
  return v-floor(v)
end
local PROFILES={
  cumulus={mid='altocumulus',high='cirrus'},
  stratocumulus={mid='altocumulus',high='cirrostratus'},
  stratus={mid='altostratus',high='cirrostratus'},
  altocumulus={low='cumulus',high='cirrus'},
  altostratus={low='stratocumulus',high='cirrostratus'},
  cirrus={low='cumulus',mid='altocumulus'},
  cirrocumulus={low='cumulus',mid='altocumulus'},
  cirrostratus={low='stratocumulus',mid='altostratus'},
}
M.PROFILES=PROFILES
local ROLE_SALT={low=5191,mid=7937,high=10163}
local ROLE_LEVEL={low=1,mid=2,high=3}
-- The plan is stable for a persistent air-mass regime (serial), not a frame.
-- No screen position, player, map, wall-clock or random generator participates.
function M.plan(serial,primary,totalCoverage,humidity,wind)
  serial=max(1,floor(tonumber(serial) or 1))
  primary=tostring(primary or '')
  totalCoverage=clamp(totalCoverage,0,.84)
  humidity=clamp(humidity,0,1);wind=clamp(wind,0,1)
  local result={schema='wfx-s490-world-ambient-cohorts-v1',serial=serial,
    primary=primary,totalCoverage=totalCoverage,
    authority='existing-world-ambient-regime-not-a-second-weather-system',
    evidence='INTENT_ONLY_NOT_SPAWNED_NOT_VISIBLE_PIXELS',layers={},count=0}
  local choices=PROFILES[primary]
  -- Clear/sparse skies are deliberate outcomes. Do not fill or make all skies
  -- multi-deck because the renderer happens to have spare slots.
  if not choices or totalCoverage<.16 then return result end
  local base=serial*7919+104729
  for _,role in ipairs({'low','mid','high'}) do
    local family=choices[role]
    if family then
      local salt=ROLE_SALT[role]
      local roll=hash01(base,salt)
      local threshold
      if role=='low' then
        threshold=humidity>.52 and (.10+.30*totalCoverage+.12*humidity) or 0
      elseif role=='mid' then
        threshold=humidity>.36 and (.18+.38*totalCoverage+.12*humidity) or 0
      else
        threshold=humidity>.24 and (.14+.28*totalCoverage+.08*wind) or 0
      end
      if roll<threshold then
        -- A fraction of the existing coverage budget, NOT new opaque cloud
        -- demand; physical overlap can make total cover below the sum of layers.
        local portion=.08+.15*hash01(base,salt+127)
        local amount=min(.21,totalCoverage*portion)
        result.layers[#result.layers+1]={role=role,level=ROLE_LEVEL[role],
          family=family,partialCoverage=amount,seed=base+salt,
          worldOwned=true,stormOwned=false}
      end
    end
  end
  result.count=#result.layers
  return result
end
return M
