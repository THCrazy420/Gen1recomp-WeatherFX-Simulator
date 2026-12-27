-- S247 PRIVATE, non-promoted 3D connected lobe/valley relief atlas.
local V=...
local M={cache={},stats={loads=0,failures=0,bytes=0}}
local sizes={stratocumulus=true,altocumulus=true}
function M.get(family)
 if not sizes[family] then return nil end
 if M.cache[family] then return M.cache[family] end
 local path='assets/cloud_s247_relief/S247_'..family..'_lobes_valleys_128x72x128.r16f'
 local data=V.mod:read(path)
 if type(data)~='string' or #data~=128*72*128*2 then
  M.stats.failures=M.stats.failures+1
  print('[WX-S247-RELIEF] invalid asset '..path);return nil
 end
 local cat=V.require('FrontVolumeCatalog')
 local tex,err=cat.unpackVolume(data,128,72,128)
 if not tex then
  M.stats.failures=M.stats.failures+1
  print('[WX-S247-RELIEF] GPU upload failed '..tostring(err));return nil
 end
 M.cache[family]=tex;M.stats.loads=M.stats.loads+1;M.stats.bytes=M.stats.bytes+#data
 print('[WX-S247-RELIEF] source loaded family='..family)
 return tex
end
return M
