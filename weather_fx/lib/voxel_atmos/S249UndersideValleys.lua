-- S249 PRIVATE unapproved 3D undercut and lower-lobe dry-air valleys.
-- These volumes are SUBTRACTIVE within the existing protected S244 cloud.
local V=...
local M={cache={},stats={loads=0,failures=0,bytes=0}}
local families={stratocumulus=true,altocumulus=true}
function M.get(family)
  if not families[family] then return nil end
  if M.cache[family] then return M.cache[family] end
  local name='assets/cloud_s249_undercut/S249_'..family..'_undercut_128x72x128.r16f'
  local bytes=V.mod:read(name)
  if type(bytes)~='string' or #bytes~=128*72*128*2 then
    M.stats.failures=M.stats.failures+1
    print('[WX-S249-UNDERCUT] missing/invalid '..name)
    return nil
  end
  local vol,err=V.require('FrontVolumeCatalog').unpackVolume(bytes,128,72,128)
  if not vol then M.stats.failures=M.stats.failures+1;print('[WX-S249-UNDERCUT] upload failed '..tostring(err));return nil end
  M.cache[family]=vol
  M.stats.loads=M.stats.loads+1
  M.stats.bytes=M.stats.bytes+#bytes
  print('[WX-S249-UNDERCUT] loaded family='..family)
  return vol
end
return M
