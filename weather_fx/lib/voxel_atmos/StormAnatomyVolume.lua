-- S103 PRIVATE: author-vetted CC0 original JangaFX 3D source anatomy experiment. NOT RELEASE.
-- Preserve original 71 private VDB frames, original S94 atlas and all protected builds.
local V=...
local M={tex=nil,failed=false,loadCount=0}
function M.get()
  if M.tex then return M.tex end
  if M.failed then return nil end
  local c=V.require('FrontVolumeCatalog')
  if not (c and c.supports and c.supports()) then M.failed=true;return nil end
  local ok,raw=pcall(function() return V.mod:read('assets/front_cc0_cloudpack_s113/field8_cc0_reauthored_wmo_cb_connected.r16f') end)
  if not (ok and type(raw)=='string' and #raw==3010560) then
    print('[WX-S113-REAUTHORED] cannot read expected sourced CC0 volume');M.failed=true;return nil
  end
  local v,err=c.unpackVolume(raw,112,112,120)
  if not v then print('[WX-S113-REAUTHORED] volume upload FAILED '..tostring(err));M.failed=true;return nil end
  M.tex=v;M.loadCount=M.loadCount+1
  print('[WX-S113-REAUTHORED] uploaded PRIVATE WMO-informed 3D storm anatomy, original CC0 01+03+09 data preserved; NOT CFD OR ART APPROVED')
  return v
end
return M
