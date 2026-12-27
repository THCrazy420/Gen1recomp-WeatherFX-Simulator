-- Weather FX S298 — PRIVATE source-conditioned volume. OFF by default.
-- This does not modify original VDB or replace the StormCell owner/lifetime.
local V=...
local M={cache={},stamp=0,maxResident=8,loads=0,errors=0}
local function unpack(catalog,raw)
  return catalog.unpackVolume(raw,128,96,24)
end
function M.get(catalog,field,frame)
  local key=tostring(field)..':'..tostring(frame)
  M.stamp=M.stamp+1
  local hit=M.cache[key]
  if hit and hit.tex then hit.stamp=M.stamp;return hit.tex end
  if field~=2 and field~=6 and field~=8 then return nil end
  local path='assets/front_cb_s298_private/field_'..field..'/frame_'..string.format('%03d',frame)..'.r16f'
  local ok,raw=pcall(function() return V.mod:read(path) end)
  if not ok or type(raw)~='string' or #raw~=128*96*24*2 then
    M.errors=M.errors+1
    return nil
  end
  local tex,err=unpack(catalog,raw)
  if not tex then
    M.errors=M.errors+1
    print('[WX-S298-VOLUME] failed '..key..' '..tostring(err))
    return nil
  end
  -- Bounded LRU, never create new texture every render frame.
  local count=0;local oldest,oldStamp
  for k,v in pairs(M.cache) do
    count=count+1
    if not oldest or v.stamp<oldStamp then oldest=k;oldStamp=v.stamp end
  end
  if count>=M.maxResident and oldest then
    local gone=M.cache[oldest]
    M.cache[oldest]=nil
    if gone and gone.tex and gone.tex.release then pcall(gone.tex.release,gone.tex) end
  end
  M.cache[key]={tex=tex,stamp=M.stamp}
  M.loads=M.loads+1
  print('[WX-S298-VOLUME] source-conditioned R16F 3D frame='..key..' source original untouched')
  return tex
end
return M
