-- S132 PRIVATE Field8 offline condensate source. Not a live weather simulation.
local V=...
local M={tex=nil,failed=false,loads=0}
function M.get()
  if M.tex then return M.tex end
  if M.failed then return nil end
  local c=V.require('FrontVolumeCatalog')
  if not(c and c.supports and c.supports()) then M.failed=true; return nil end
  local ok,raw=pcall(function()
    return V.mod:read('assets/front_ns_s132_private/field8_condensate_root_96x96x64.r16f')
  end)
  if not(ok and type(raw)=='string' and #raw==96*96*64*2) then
    M.failed=true;print('[WX-S132-CONDENSATE] missing or invalid private volume');return nil
  end
  local texture,err=c.unpackVolume(raw,96,96,64)
  if not texture then
    M.failed=true;print('[WX-S132-CONDENSATE] upload failed: '..tostring(err));return nil
  end
  M.tex=texture;M.loads=M.loads+1
  print('[WX-S132-CONDENSATE] uploaded 96x96x64 front-space moisture volume once, research only')
  return texture
end
return M
