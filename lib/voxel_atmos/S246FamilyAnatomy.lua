-- Weather FX S246 PRIVATE / genuinely genus-owned connected 3D source atlas.
-- Original S244 sources unchanged; no atlas is loaded with setting OFF.
local V=...
local M={cache={},stats={loads=0,failures=0,bytes=0}}
local sizes={stratocumulus={96,48,96},altocumulus={96,48,96}}
function M.get(family)
  local d=sizes[family]
  if not d then return nil end
  if M.cache[family] then return M.cache[family] end
  local path='assets/cloud_s246_family/S246_'..family..'_connected_96x48x96.r16f'
  local data=V.mod:read(path)
  if type(data)~='string' or #data~=d[1]*d[2]*d[3]*2 then
    M.stats.failures=M.stats.failures+1
    print('[WX-S246-CELLS] invalid atlas '..path)
    return nil
  end
  local cat=V.require('FrontVolumeCatalog')
  local tex,err=cat.unpackVolume(data,d[1],d[2],d[3])
  if not tex then
    M.stats.failures=M.stats.failures+1
    print('[WX-S246-CELLS] upload failure '..tostring(err))
    return nil
  end
  M.cache[family]=tex
  M.stats.loads=M.stats.loads+1
  M.stats.bytes=M.stats.bytes+#data
  print('[WX-S246-CELLS] true connected 3D source loaded family='..family)
  return tex
end
return M
