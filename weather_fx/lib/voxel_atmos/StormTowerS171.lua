-- Weather FX S171 PRIVATE / no public redistribution, no approved art.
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
    return V.mod:read('assets/front_cb_s171_private/field8_towers_sheared_ice_anvil.r16f')
  end)
  if not (ok and type(raw)=='string' and #raw==112*112*120*2) then
    print('[WX-S171] Field8 lobed towers and directionally sheared ice anvil unreadable or invalid; retain S170 control or inherited S168 fallback')
    M.failed=true;return nil
  end
  local vol,err=c.unpackVolume(raw,112,112,120)
  if not vol then
    print('[WX-S171] 3D upload failed; fallback S170 '..tostring(err))
    M.failed=true;return nil
  end
  M.tex=vol;M.loads=M.loads+1
  print('[WX-S171] uploaded Field8 tower-and-sheared-ice carrier: private/unapproved')
  return vol
end
return M
