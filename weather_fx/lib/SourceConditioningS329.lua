-- Weather FX S329 — PRIVATE source-conditioned volume. OFF by default.
-- This does not modify original VDB or replace the StormCell owner/lifetime.
local V=...
local M={cache={},failed={},stamp=0,maxResident=4,loads=0,errors=0}
local function unpack(catalog,raw)
  return catalog.unpackVolume(raw,256,192,32)
end
function M.get(catalog,field,frame)
  local key=tostring(field)..':'..tostring(frame)
  M.stamp=M.stamp+1
  if M.failed[key] then return nil end
  local hit=M.cache[key]
  if hit and hit.tex then hit.stamp=M.stamp;return hit.tex end
  if field~=8 then return nil end
  local path='assets/front_cb_s329_private/field_'..field..'/frame_'..string.format('%03d',frame)..'.r16f'
  local ok,raw=pcall(function() return V.mod:read(path) end)
  if not ok or type(raw)~='string' or #raw~=256*192*32*2 then
    M.errors=M.errors+1
    M.failed[key]=true
    return nil
  end
  local tex,err=unpack(catalog,raw)
  if not tex then
    M.errors=M.errors+1
    M.failed[key]=true
    print('[WX-S329-VOLUME] failed '..key..' '..tostring(err))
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
  print('[WX-S329-VOLUME] source-conditioned R16F 3D frame='..key..' source original untouched')
  return tex
end
-- S319 memory lifecycle: one experimental bank at a time.  A released
-- atlas is re-read only on the next deliberate trial activation; completed
-- draws retain their ordinary fixed source frames and original interpolation.
function M.releaseAll()
  local released=0
  M.failed={}
  for key,entry in pairs(M.cache) do
    M.cache[key]=nil
    if entry and entry.tex and entry.tex.release then
      if pcall(entry.tex.release,entry.tex) then released=released+1 end
    end
  end
  return released
end
function M.residentStats()
  local count=0
  for _ in pairs(M.cache) do count=count+1 end
  return {resident=count,maxResident=M.maxResident,bytesPerFrame=256*192*32*2,loads=M.loads,errors=M.errors}
end
return M
