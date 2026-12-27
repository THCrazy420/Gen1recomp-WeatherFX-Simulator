-- Weather FX S172 PRIVATE / no public redistribution, no approved art.
-- 3D Field8 source-anchored true 3D morphology derives from the separate
-- wet and ice S171 source anatomy. All 71 original frames remain immutable.
-- Lazy upload through *existing* volume API; only explicit QA enable uses it.
local V=...
local M={tex=nil,failed=false,loads=0}
function M.get()
  if M.tex then return M.tex end
  if M.failed then return nil end
  local c=V.require('FrontVolumeCatalog')
  if not (c and c.supports and c.supports()) then M.failed=true;return nil end
  local ok,raw=pcall(function()
    return V.mod:read('assets/front_cb_s172_private/field8_ice_phase_56x56x60.r16f')
  end)
  if not (ok and type(raw)=='string' and #raw==56*56*60*2) then
    print('[WX-S172] Field8 material-phase field unreadable or invalid; retain S170 control or inherited S168 fallback')
    M.failed=true;return nil
  end
  local vol,err=c.unpackVolume(raw,56,56,60)
  if not vol then
    print('[WX-S172] 3D upload failed; fallback S171 '..tostring(err))
    M.failed=true;return nil
  end
  M.tex=vol;M.loads=M.loads+1
  print('[WX-S172] uploaded Field8 ice-fraction material volume: private/unapproved')
  return vol
end
return M
