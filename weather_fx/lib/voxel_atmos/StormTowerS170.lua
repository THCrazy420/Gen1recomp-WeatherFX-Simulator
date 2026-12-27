-- Weather FX S170 PRIVATE / no public redistribution, no approved art.
-- 3D Field8 source-anchored true 3D morphology derives from the original
-- eight live VDB frames. All 71 original frames remain immutable.
-- Lazy upload through *existing* volume API; only explicit QA enable uses it.
local V=...
local M={tex=nil,failed=false,loads=0}
function M.get()
  if M.tex then return M.tex end
  if M.failed then return nil end
  local c=V.require('FrontVolumeCatalog')
  if not (c and c.supports and c.supports()) then M.failed=true;return nil end
  local ok,raw=pcall(function()
    return V.mod:read('assets/front_cb_s170_private/field8_mesoscale_envelope.r16f')
  end)
  if not (ok and type(raw)=='string' and #raw==112*112*120*2) then
    print('[WX-S170] Field8 mesoscale connected 3D envelope unreadable or invalid; fallback S168 unchanged')
    M.failed=true;return nil
  end
  local vol,err=c.unpackVolume(raw,112,112,120)
  if not vol then
    print('[WX-S170] 3D upload failed; fallback S159 '..tostring(err))
    M.failed=true;return nil
  end
  M.tex=vol;M.loads=M.loads+1
  print('[WX-S170] uploaded Field8 connected mesoscale source envelope: private/unapproved')
  return vol
end
return M
