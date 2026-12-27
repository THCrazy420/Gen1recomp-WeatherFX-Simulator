-- S250 private, genuinely 3D dry-air channels within protected macro clouds.
local V=...
local M={cache={},stats={loads=0,failures=0,bytes=0}}
local owned={stratocumulus=true,altocumulus=true}
function M.get(fam)
  if not owned[fam] then return nil end
  if M.cache[fam] then return M.cache[fam] end
  local name='assets/cloud_s250_channels/S250_'..fam..'_open_channels_128x72x128.r16f'
  local bytes=V.mod:read(name)
  if type(bytes)~='string' or #bytes~=128*72*128*2 then
    M.stats.failures=M.stats.failures+1;print('[WX-S250-CHANNELS] source invalid '..name);return nil end
  local volume,err=V.require('FrontVolumeCatalog').unpackVolume(bytes,128,72,128)
  if not volume then M.stats.failures=M.stats.failures+1;print('[WX-S250-CHANNELS] GPU upload '..tostring(err));return nil end
  M.cache[fam]=volume;M.stats.loads=M.stats.loads+1;M.stats.bytes=M.stats.bytes+#bytes
  print('[WX-S250-CHANNELS] loaded genus='..fam);return volume
end
return M
