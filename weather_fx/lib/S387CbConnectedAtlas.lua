-- Weather FX S387, research-only connected cumulonimbus/anvil volume.
-- 3D source belongs to the same physical StormCell; no camera relative cloud.
-- User-supplied original VDB is never rewritten. Failure falls back to original.
local V=...
local M={cache={},tick=0,maxResident=4,loads=0,errors=0}
function M.get(catalog,field,frame,variant)
  if field~=8 then return nil end
  local variantName=(variant=='s411b' and 's411b') or (variant=='s411' and 's411') or (variant=='s405b' and 's405b') or (variant=='s405' and 's405') or (variant=='s400' and 's400') or (variant=='s399' and 's399') or (variant=='s398' and 's398') or (variant=='s397p' and 's397p') or (variant=='s397b' and 's397b') or (variant=='s397' and 's397') or (variant=='s395' and 's395') or (variant=='s390' and 's390') or 's387'
  local key=variantName..':'..tostring(field)..':'..tostring(frame)
  M.tick=M.tick+1
  local cached=M.cache[key]
  if cached and cached.texture then cached.tick=M.tick;return cached.texture end
  local prefix=(variantName=='s411b' and 'assets/front_cb_s411_rooted_relief_deep')
    or (variantName=='s411' and 'assets/front_cb_s411_rooted_relief')
    or (variantName=='s405b' and 'assets/front_cb_s405b_fuller_towers')
    or (variantName=='s405' and 'assets/front_cb_s405_natural_storm')
    or (variantName=='s400' and 'assets/front_cb_s400_billowed')
    or (variantName=='s399' and 'assets/front_cb_s399_billowed')
    or (variantName=='s398' and 'assets/front_cb_s398_connected_turrets')
    or (variantName=='s397p' and 'assets/front_cb_s397_geometry_proof')
    or (variantName=='s397b' and 'assets/front_cb_s397b_deep_carved')
    or (variantName=='s397' and 'assets/front_cb_s397_multiturret')
    or (variantName=='s395' and 'assets/front_cb_s395_wide_towers')
    or (variantName=='s390' and 'assets/front_cb_s390_rooted_lobes')
    or 'assets/front_cb_s387_connected_anvil'
  local path=prefix..'/field_'..tostring(field)
    ..'/frame_'..string.format('%03d',frame)..'.r16f'
  local ok,bytes=pcall(function() return V.mod:read(path) end)
  if not ok or type(bytes)~='string' or #bytes~=128*96*24*2 then
    M.errors=M.errors+1
    print('[WX-S387] source atlas missing/invalid '..key..'; original unchanged')
    return nil
  end
  local texture,err=catalog.unpackVolume(bytes,128,96,24)
  if not texture then
    M.errors=M.errors+1
    print('[WX-S387] upload error '..key..' '..tostring(err))
    return nil
  end
  local n,oldest,oldTick=0,nil,nil
  for k,v in pairs(M.cache) do
    n=n+1
    if not oldest or v.tick<oldTick then oldest,oldTick=k,v.tick end
  end
  if n>=M.maxResident and oldest then
    local gone=M.cache[oldest]
    M.cache[oldest]=nil
    if gone and gone.texture and gone.texture.release then
      pcall(gone.texture.release,gone.texture)
    end
  end
  M.cache[key]={texture=texture,tick=M.tick}
  M.loads=M.loads+1
  print('[WX-S387] source-registered connected storm 3D atlas '..key..' bytes='..#bytes)
  return texture
end
return M
