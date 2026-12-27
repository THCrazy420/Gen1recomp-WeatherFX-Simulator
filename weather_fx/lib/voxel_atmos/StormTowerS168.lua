-- Weather FX S168 PRIVATE / no public redistribution, no approved art.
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
    return V.mod:read('assets/front_cb_s168_private/field8_source_rooted_cumulonimbus.r16f')
  end)
  if not (ok and type(raw)=='string' and #raw==112*112*120*2) then
    print('[WX-S168] VDB-rooted 3D source volume unreadable or invalid; fallback S159 unchanged')
    M.failed=true;return nil
  end
  local vol,err=c.unpackVolume(raw,112,112,120)
  if not vol then
    print('[WX-S168] 3D upload failed; fallback S159 '..tostring(err))
    M.failed=true;return nil
  end
  M.tex=vol;M.loads=M.loads+1
  print('[WX-S168] uploaded original-VDB-rooted 3D Field8 tower volume: private/unapproved')
  return vol
end
return M
