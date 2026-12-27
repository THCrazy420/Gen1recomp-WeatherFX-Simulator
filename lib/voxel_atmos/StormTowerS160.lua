-- Weather FX S160 PRIVATE / no public redistribution, no approved art.
-- 3D Field8 source-conditioned morphology is derived offline from the existing
-- S113 3D anatomy. The original S113 and 71 VDB frames remain unmodified.
-- Lazy upload through *existing* volume API; only explicit QA enable uses it.
local V=...
local M={tex=nil,failed=false,loads=0}
function M.get()
  if M.tex then return M.tex end
  if M.failed then return nil end
  local c=V.require('FrontVolumeCatalog')
  if not (c and c.supports and c.supports()) then M.failed=true;return nil end
  local ok,raw=pcall(function()
    return V.mod:read('assets/front_cb_s160_private/field8_source_conditioned_towers.r16f')
  end)
  if not (ok and type(raw)=='string' and #raw==112*112*120*2) then
    print('[WX-S160] 3D source-conditioned volume unreadable or invalid; fallback S159 unchanged')
    M.failed=true;return nil
  end
  local vol,err=c.unpackVolume(raw,112,112,120)
  if not vol then
    print('[WX-S160] 3D upload failed; fallback S159 '..tostring(err))
    M.failed=true;return nil
  end
  M.tex=vol;M.loads=M.loads+1
  print('[WX-S160] uploaded source-conditioned Field8 tower volume: private/unapproved')
  return vol
end
return M
