-- Weather FX S178 PRIVATE OFF-by-default sky accessibility carrier.
-- This is NOT directional sun visibility, nor a runtime-updated weather model.
-- Matched density/phase pair S175 is REQUIRED in the caller before selection;
-- when loading fails the renderer continues with exact S176 behavior.
local V=...
local M={image=nil,failed=false,loads=0}
local asset='assets/front_cb_s178_private/field8_sky_access_56x56x60.r16f'
function M.get()
  if M.image then return M.image end
  if M.failed then return nil end
  local catalog=V.require('FrontVolumeCatalog')
  if not (catalog and catalog.supports and catalog.supports()) then
    M.failed=true;return nil
  end
  local ok,raw=pcall(function() return V.mod:read(asset) end)
  if not (ok and type(raw)=='string' and #raw==56*56*60*2) then
    M.failed=true;print('[WX-S178] sky carrier unavailable, reverting to exact S176')
    return nil
  end
  local success,img=pcall(function() return catalog.unpackVolume(raw,56,56,60) end)
  if not (success and img) then
    M.failed=true;print('[WX-S178] sky carrier upload failed, reverting to exact S176')
    return nil
  end
  M.image=img;M.loads=M.loads+1
  print('[WX-S178] offline source-matched 3D sky accessibility cache loaded; PRIVATE experimental ART VETO')
  return M.image
end
return M
