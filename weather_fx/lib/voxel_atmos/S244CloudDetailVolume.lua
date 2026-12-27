-- Weather FX S244 PRIVATE research. Artist/source-detail volume is deterministic,
-- reusable for all owners, with actual owner/world positions applied in shader.
-- Not a substitute for missing macro cloud anatomy. OFF by default.
local V=...
local M={stats={loads=0,failures=0,bytes=0}}
local asset='assets/cloud_s244_detail/periodic_perlin_worley_64x64x64.r16f'
function M.get()
  if M._loaded then return M.texture end
  M._loaded=true
  local bytes=V.mod:read(asset)
  if type(bytes)~='string' or #bytes~=64*64*64*2 then
    M.stats.failures=M.stats.failures+1
    print('[WX-S244-DETAIL] missing/invalid standalone R16F 3D asset; remain OFF')
    return nil
  end
  local cat=V.require('FrontVolumeCatalog')
  local tex,err=cat.unpackVolume(bytes,64,64,64)
  if not tex then
    M.stats.failures=M.stats.failures+1
    print('[WX-S244-DETAIL] failed 3D upload: '..tostring(err))
    return nil
  end
  M.texture=tex
  M.stats.loads=1
  M.stats.bytes=#bytes
  print('[WX-S244-DETAIL] immutable periodic 64^3 source-detail volume loaded')
  return tex
end
return M
