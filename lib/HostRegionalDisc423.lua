local V = ...
-- S423 PRIVATE/UNAPPROVED: fail-closed Weather FX-owned host baked sun/moon
-- suppression ONLY under an independently source-qualified dense 3D Ns canopy.
-- Gen1Recomp Battle Art's Voxel3D.beginScene calls local drawWorldDisc(),
-- which directly obtains Sky.discImage() and bypasses the Weather FX celestial
-- ray/alpha engine.  Wrap precisely that host texture seam IN MEMORY, without
-- touching Battle Art files, DayNight body/lighting, sky bands or screenshots.
local M={_S423HostRegionalDiscTrial=false, _suppressed=0,_forwarded=0,
  _lastReason='disabled',_lastSource=nil,_lastCoverage=0}
local function required(name)
  if not (V and type(V.require)=='function') then return nil end
  local ok,m=pcall(V.require,name)
  if ok and type(m)=='table' then return m end
end
local function qualified()
  if M._S423HostRegionalDiscTrial~=true then return nil,'trial-off' end
  local Storm=required('StormCells')
  local Sky=required('SmoothSky')
  local Atmos=required('DramalessAtmos')
  if not (Storm and Storm._S420RegionalStormTrial==true
       and Sky and Sky._S422RegionalNsVolumeTrial==true
       and Atmos and Atmos._cin and Atmos._cin._S421RegionalOvercastTrial==true) then
    return nil,'parent-off'
  end
  local D=required('DistantWeather')
  local Ns=required('RegionalNsVolume422')
  if not (D and type(D.items)=='function' and type(D.observerWorld)=='function'
          and Ns and type(Ns.choose)=='function') then return nil,'source-unavailable' end
  local ok,x,z=pcall(D.observerWorld)
  if not ok or type(x)~='number' or type(z)~='number' then return nil,'observer-unavailable' end
  local got,items,n=pcall(D.items)
  if not got then return nil,'items-unavailable' end
  local chosen,owner=pcall(Ns.choose,items,n,x,z)
  if not chosen or type(owner)~='table' then return nil,'owner-unqualified' end
  if owner.worldOwned~=true or type(owner.sourceKey)~='string' or owner.sourceKey==''
      or type(owner.coverage)~='number' or owner.coverage<0.78 then
    return nil,'not-dense'
  end
  return owner,'qualified-world-volume'
end
function M.sample()
  local owner,reason=qualified()
  M._lastReason=reason
  M._lastSource=owner and owner.sourceKey or nil
  M._lastCoverage=owner and owner.coverage or 0
  return owner,reason
end
function M.install(hostLib)
  if not (hostLib and type(hostLib.require)=='function') then return false,'no-host-lib' end
  local ok,hostSky=pcall(hostLib.require,'Sky')
  if not (ok and type(hostSky)=='table' and type(hostSky.discImage)=='function') then
    return false,'no-host-disc-image'
  end
  if hostSky._weatherFxS423HostDiscWrapped then
    hostSky._weatherFxS423Owner=M -- safe hot reload, no stacking
    M._hostSky=hostSky
    return true,'already-wrapped'
  end
  local original=hostSky.discImage
  hostSky._weatherFxS423OriginalDiscImage=original
  hostSky._weatherFxS423Owner=M
  hostSky.discImage=function(...)
    local state=hostSky._weatherFxS423Owner or M
    local owner=state.sample()
    if owner then
      state._suppressed=state._suppressed+1
      return nil -- host skips its unattenuated solid world-space disc
    end
    state._forwarded=state._forwarded+1
    return original(...)
  end
  hostSky._weatherFxS423HostDiscWrapped=true
  M._hostSky=hostSky
  return true,'wrapped'
end
function M.status()
  return {trial=M._S423HostRegionalDiscTrial==true,
    source=M._lastSource,coverage=M._lastCoverage,
    reason=M._lastReason,suppressed=M._suppressed,forwarded=M._forwarded,
    installed=M._hostSky~=nil or false}
end
return M
