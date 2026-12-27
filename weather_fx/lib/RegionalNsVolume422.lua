local V = ...
-- S422 PRIVATE: a world-registered regional 3D stratiform ceiling descriptor.
-- Read-only observer-relative coordinates do NOT make the cloud camera-owned:
-- moving the observer simply re-expresses the same immutable world X/Z.
-- A *single* registered S420 owner controls all radii, lifetime, identity,
-- density support and light response. No weather simulation or sprites.
local M={}
-- S436 private source-owned distant Ns selection. OFF on every install.
-- Observer-local cloud drives *rain over the player*, never existence of a
-- world-owned cloud visible beyond the player’s own weather footprint.
M._S436SourceOwnedExteriorNsTrial=false
local function finite(x) return type(x)=="number" and x==x and x>-math.huge and x<math.huge end
local function clamp(x) return math.max(0,math.min(1,tonumber(x) or 0)) end
local function hash(s)
  local h=14621
  for i=1,#s do h=(h*131+s:byte(i))%2147483629 end
  return (h%32749)/32749
end
function M.choose(items,n,eyeX,eyeZ)
  if not(finite(eyeX) and finite(eyeZ) and type(items)=="table") then return nil end
  local best=nil
  for i=1,math.min(tonumber(n) or #items,#items,4) do
    local q=items[i]
    if q and q.worldOwned==true and type(q.sourceKey)=="string" and #q.sourceKey>0
       and (q.systemRegime=="regional-canopy" or q.systemRegime=="synoptic-shield" or q.systemRegime=="frontal-line")
       and finite(q.x) and finite(q.z) and finite(q.rx) and finite(q.rz)
       and q.rx>=1400 and q.rz>=1700 then
      -- Previous S422 multiplied by q.localCloud: a remote advancing front
      -- disappeared precisely when the player stood outside its footprint.
      -- With S436 enabled, use the original source-owned storm lifecycle
      -- envelope instead. q.sequenceCloud is derived from the same persistent
      -- StormCell (build/mature/clear), never from camera or observer weather.
      local localCloud=clamp(q.localCloud)
      local sourceCloud=clamp(q.sequenceCloud or q.cloud)
      local cloud=M._S436SourceOwnedExteriorNsTrial==true and sourceCloud
        or localCloud*sourceCloud
      local overhang=(q.systemRegime=="synoptic-shield") and 1.32 or
          ((q.systemRegime=="regional-canopy") and 1.20 or 1.09)
      local coverage=clamp(cloud * (0.76 + .24*clamp(q.cloud)))
      if coverage>.06 and (not best or coverage>best.coverage) then
        best={sourceKey=q.sourceKey,regime=q.systemRegime,worldOwned=true,
          x=q.x,z=q.z,rx=q.rx*overhang,rz=q.rz*overhang,
          coverage=coverage,lifeU=clamp(q.lifeU),seed=hash(q.sourceKey)}
      end
    end
  end
  if not best then return nil end
  best.relativeX,best.relativeZ=best.x-eyeX,best.z-eyeZ
  return best
end
function M.uniforms(candidate)
  if not (candidate and candidate.worldOwned and candidate.coverage>.06) then return nil end
  -- Existing front-family cloud decks occupy this stable world-height band;
  -- it is NOT based on camera/player height. The shader intersects true 3D
  -- world rays with this source-owned stratiform slab (not a 2D sky mask).
  return {candidate.relativeX,candidate.relativeZ,candidate.rx,candidate.rz},
         {candidate.coverage,candidate.seed,225,485}
end
return M
