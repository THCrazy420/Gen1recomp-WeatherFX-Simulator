-- HostCelestialOwnership
--
-- Weather FX is the celestial authority while its celestial engine is enabled.
-- Current Battle Art Voxel Fork (1.10.9) also paints a generated night-star
-- field from lib/SkyLayer.lua.  Drawing both produces duplicate stars and makes
-- Weather FX constellations/brightness controls impossible to read correctly.
--
-- Do not edit the host mod.  The Battle Art public module namespace exposes
-- SkyLayer and Voxel3D in memory.  Its 1.10.9 star block is uniquely bracketed
-- by Voxel3D.lighting(false) + Voxel3D.blend("add"); clouds and the remaining
-- sky layers do not use that pair.  We therefore suppress only Voxel3D.draw
-- calls made inside SkyLayer while that exact state is active.  When Weather FX
-- relinquishes celestial authority, the wrapper becomes transparent and the
-- host stars draw normally again.

local V = ...
local safe = (V and V.safeBind and V.safeBind("HostCelestialOwnership")) or pcall

local M = {
  installed = false,
  hostId = nil,
  hostVersion = nil,
  reason = "not-installed",
  suppressedDraws = 0,
  lastSuppressed = false,
}

local function defaultOwnsStars()
  local enabled = true
  safe(function()
    local C = V.require("Config")
    local cfg = C and C.get and C.get() or nil
    if cfg and cfg.celestial and cfg.celestial.enabled == false then enabled = false end
  end)
  if not enabled then return false end

  -- DEBUG CELESTIAL is an intentional layer-isolation switch.  If the user or
  -- audit turns our celestial layer off, do not leave the host's stars hidden.
  safe(function()
    local S = V.require("Settings")
    if S and S.get and S.get("diagCelestial") == "off" then enabled = false end
  end)
  return enabled
end

local function unpackCall(ok, a, b, c, d, e)
  if not ok then error(a, 0) end
  return a, b, c, d, e
end

function M.install(hostId, hostLib, Voxel3D, host, ownsStarsFn)
  if tostring(hostId or "") ~= "BATTLE_ART_VOXEL_FORK" then
    M.reason = "host-not-battle-art"
    return false, M.reason
  end
  if not (hostLib and type(hostLib.require) == "function") then
    M.reason = "host-lib-unavailable"
    return false, M.reason
  end
  if not (Voxel3D and type(Voxel3D.draw) == "function"
          and type(Voxel3D.blend) == "function"
          and type(Voxel3D.lighting) == "function") then
    M.reason = "voxel-star-state-unavailable"
    return false, M.reason
  end

  local okSky, SkyLayer = pcall(hostLib.require, "SkyLayer")
  if not (okSky and type(SkyLayer) == "table" and type(SkyLayer.draw) == "function") then
    M.reason = "host-skylayer-unavailable"
    return false, M.reason
  end

  M.hostId = tostring(hostId)
  M.hostVersion = tostring(host and host.exports and host.exports.version or "unknown")
  M._ownsStars = type(ownsStarsFn) == "function" and ownsStarsFn or defaultOwnsStars

  -- One state object is shared by the wrappers.  Keeping it on Voxel3D makes a
  -- later Weather FX reload able to update the predicate without stacking a
  -- second draw wrapper around the same host table.
  local state = Voxel3D._weatherFxHostStarState
  if type(state) ~= "table" then
    state = { depth = 0, blend = nil, lighting = nil, suppressed = 0 }
    Voxel3D._weatherFxHostStarState = state
  end
  state.owner = M

  if not Voxel3D._weatherFxHostStarWrapped then
    local origDraw = Voxel3D.draw
    local origBlend = Voxel3D.blend
    local origLighting = Voxel3D.lighting
    Voxel3D._weatherFxHostStarOrigDraw = origDraw
    Voxel3D._weatherFxHostStarOrigBlend = origBlend
    Voxel3D._weatherFxHostStarOrigLighting = origLighting

    function Voxel3D.lighting(on, ...)
      local st = Voxel3D._weatherFxHostStarState
      if st and (st.depth or 0) > 0 then st.lighting = on end
      return origLighting(on, ...)
    end

    function Voxel3D.blend(mode, ...)
      local st = Voxel3D._weatherFxHostStarState
      if st and (st.depth or 0) > 0 then st.blend = mode end
      return origBlend(mode, ...)
    end

    function Voxel3D.draw(...)
      local st = Voxel3D._weatherFxHostStarState
      local owner = st and st.owner or nil
      local owns = false
      if owner and type(owner._ownsStars) == "function" then
        local ok, value = pcall(owner._ownsStars)
        owns = ok and value == true
      end
      if owns and (st.depth or 0) > 0 and st.lighting == false and st.blend == "add" then
        st.suppressed = (st.suppressed or 0) + 1
        owner.suppressedDraws = (owner.suppressedDraws or 0) + 1
        owner.lastSuppressed = true
        return nil
      end
      return origDraw(...)
    end
    Voxel3D._weatherFxHostStarWrapped = true
  end

  -- SkyLayer can be hot-swapped by Battle Art.  Attach to the current table and
  -- leave a marker on that table, while the Voxel3D wrappers above remain one-
  -- time.  Calling install/ensure again after a hot swap simply wraps the new
  -- SkyLayer.draw function.
  if not SkyLayer._weatherFxHostStarWrapped then
    local origSkyDraw = SkyLayer.draw
    SkyLayer._weatherFxHostStarOrigDraw = origSkyDraw
    function SkyLayer.draw(...)
      local st = Voxel3D._weatherFxHostStarState
      if st then
        st.depth = (st.depth or 0) + 1
        st.blend, st.lighting = nil, nil
        local owner = st.owner
        if owner then owner.lastSuppressed = false end
      end
      local ok, a, b, c, d, e = pcall(origSkyDraw, ...)
      if st then
        st.depth = math.max(0, (st.depth or 1) - 1)
        st.blend, st.lighting = nil, nil
      end
      return unpackCall(ok, a, b, c, d, e)
    end
    SkyLayer._weatherFxHostStarWrapped = true
  end

  M._hostLib = hostLib
  M._Voxel3D = Voxel3D
  M._SkyLayer = SkyLayer
  M.installed = true
  M.reason = "battle-art-skylayer-star-pass"
  return true, M.reason
end

function M.ensure(hostId, hostLib, Voxel3D, host, ownsStarsFn)
  -- Refresh the predicate on every ensure.  This also lets a newly hot-swapped
  -- Battle Art SkyLayer table be wrapped without stacking Voxel3D wrappers.
  M._ownsStars = type(ownsStarsFn) == "function" and ownsStarsFn or M._ownsStars or defaultOwnsStars
  local ok, sky = hostLib and pcall(hostLib.require, "SkyLayer")
  if M.installed and ok and sky == M._SkyLayer and sky._weatherFxHostStarWrapped then
    return true, M.reason
  end
  return M.install(hostId, hostLib, Voxel3D, host, M._ownsStars)
end

function M.status()
  local owns = false
  if type(M._ownsStars) == "function" then
    local ok, value = pcall(M._ownsStars)
    owns = ok and value == true
  end
  return {
    installed = M.installed == true,
    active = M.installed == true and owns,
    host = M.hostId,
    version = M.hostVersion,
    reason = M.reason,
    suppressedDraws = tonumber(M.suppressedDraws) or 0,
    lastSuppressed = M.lastSuppressed == true,
  }
end

return M
