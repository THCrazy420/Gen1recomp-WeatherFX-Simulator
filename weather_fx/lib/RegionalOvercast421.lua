local V = ...
-- S421: only SOURCE-QUALIFIED regional overcast. This is the atmospheric
-- transmission handoff, not a second cloud/weather owner or a sky-wide
-- weather-ID colour toggle.  The same regional StormCell already provides
-- the rain/cloud/convective timeline, world footprint and stable source key.
local M={}
local function clamp(x) return math.max(0,math.min(1,tonumber(x) or 0)) end
local function smooth(a,b,x)
  local u=clamp((x-a)/math.max(1e-6,b-a))
  return u*u*(3-2*u)
end
-- Rendering is optional. Only physically present, region-born storms can
-- provide the overcast optical grade. The observer's actual world location
-- was sampled upstream by StormCells, not inferred from the viewing camera.
function M.sample(items,n)
  if type(items)~='table' then return nil end
  local best=nil
  for i=1,math.min(#items,tonumber(n) or #items,4) do
    local q=items[i]
    local reg=q and q.systemRegime
    if q and q.worldOwned==true and type(q.sourceKey)=='string'
      and q.sourceKey~='' and
      (reg=='regional-canopy' or reg=='synoptic-shield' or reg=='frontal-line') then
      local at=clamp(q.localCloud)
      local cloud=clamp(q.sequenceCloud or q.cloud)
      local volume=clamp(q.cloud)
      local storm=clamp(math.max(tonumber(q.localPrecip) or 0,tonumber(q.lightning) or 0))
      -- A cloud deck precedes rain; meteorological maturity creates thickness
      -- without a late bolt suddenly tinting an otherwise clear blue sky.
      -- Extended fronts have a somewhat weaker local grade at their edges.
      local support=smooth(.16,.70,at)*smooth(.06,.48,cloud)
      local thickness=support*(.69+.31*smooth(.16,.76,volume))
      local electrical=clamp(q.sequenceLightning)
      local overcast=clamp(thickness*(.80+.14*storm+.06*electrical))
      if overcast>.01 and (not best or overcast>best.coverage) then
        best={coverage=overcast,sourceKey=q.sourceKey,regime=reg,
          lifeU=clamp(q.lifeU),localCloud=at,cloud=cloud,storm=storm,
          electrical=electrical,worldOwned=true}
      end
    end
  end
  return best
end
-- Match the already-eased physical sky illumination. Material is grey rain
-- cloud *airlight*, not a constant opaque sky texture or a lightning flash.
-- No saturated blue backdrop at full verified overhead cover; naturally
-- clear outer margins keep the original blue sky.
function M.skyStyle(sample,lightState,darknessScale)
  if not sample or not sample.worldOwned then return nil end
  local b=clamp(sample.coverage)
  if b<.025 then return nil end
  local c=lightState and (lightState.skyAmbientColor or lightState.horizonColor or lightState.fogColor)
  local r,g,bl=.56,.62,.74
  if type(c)=='table' then
    r=clamp(c[1] or r);g=clamp(c[2] or g);bl=clamp(c[3] or bl)
  end
  local daylight=.2126*r+.7152*g+.0722*bl
  local stormWeight=smooth(.22,.90,b)
  -- Radiance remains daylight-dependent. The densely wet underdeck is darker
  -- than a bright thin overcast, but sky does not become permanently black.
  local grey=math.max(.10,math.min(.68,daylight*(.79-.30*stormWeight)))
  local dark=math.max(.55,math.min(1.30,tonumber(darknessScale) or 1))
  grey=grey/(.88+.12*dark)
  local blend=math.max(0,math.min(.94,smooth(.035,.90,b)*(.66+.27*stormWeight)*dark))
  return {color={grey*.96,grey*1.00,grey*1.045},blend=blend,
    key='s421:world:'..sample.sourceKey,flash=0,sourceCoverage=b,
    sourceRegime=sample.regime}
end
return M
