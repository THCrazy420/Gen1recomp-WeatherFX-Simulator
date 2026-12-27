-- S337 PRIVATE. Exact source-owned vertical optical column, no camera basis.
-- Assets from all 71 original VDB source frames and selected private child frames.
-- Four-texture LRU, negative I/O cache, atomic two-frame lookup and cleanup.
-- OFF by default. A missing texture must leave the S322 sunlight path intact.
local V=...
local M={cache={},failed={},tick=0,maxResident=4,loads=0,errors=0,bytesResident=0}
local profiles={
  original={w=64,h=48,d=24},
  s316={w=128,h=96,d=32},
  s326={w=128,h=96,d=32},
  s329={w=128,h=96,d=32},
  s318={w=64,h=48,d=24},
  s411={w=64,h=48,d=24}, -- S411 exact source-paired Field8 3D atlas
  s411b={w=64,h=48,d=24}, -- S411 deep rooted relief exact 3D pair
  s405b={w=64,h=48,d=24} -- S408 exact upper-sky column from S405b source
}
local function release(e)
  if e and e.texture and type(e.texture.release)=='function' then
    pcall(e.texture.release,e.texture)
  end
end
local function upload(data,dims)
  if not (love and love.image and love.image.newImageData and
      love.graphics and love.graphics.newVolumeImage) then
    return nil,'3D R16F image upload unavailable'
  end
  local slices,bytes={},dims.w*dims.h*2
  for i=1,dims.d do
    local chunk=data:sub((i-1)*bytes+1,i*bytes)
    local ok,img=pcall(love.image.newImageData,dims.w,dims.h,'r16f',chunk)
    if not ok or not img then return nil,'R16F slice allocation failed' end
    slices[i]=img
  end
  local ok,texture=pcall(love.graphics.newVolumeImage,slices,{linear=true,mipmaps=false})
  if not ok or not texture then return nil,'R16F volume upload failed' end
  if type(texture.setFilter)=='function' then
    pcall(texture.setFilter,texture,'linear','linear')
  end
  return texture
end
function M.get(field,frame,profile)
  local dims=profiles[profile]
  if not dims or type(field)~='number' or type(frame)~='number' then return nil end
  local key=profile..':'..tostring(field)..':'..tostring(frame)
  M.tick=M.tick+1
  if M.failed[key] then return nil end
  local cached=M.cache[key]
  if cached then cached.tick=M.tick;return cached.texture end
  local rel=('assets/front_s337_zenith_private/%s/field_%d/frame_%03d.r16f'):format(profile,field,frame)
  local ok,bytes=pcall(function() return V.mod:read(rel) end)
  if not ok or type(bytes)~='string' or #bytes~=dims.w*dims.h*dims.d*2 then
    M.errors=M.errors+1;M.failed[key]=true;return nil
  end
  local texture,reason=upload(bytes,dims)
  if not texture then
    M.errors=M.errors+1;M.failed[key]=true
    if M.errors<=4 then print('[WX-S337] zenith unavailable, unchanged S322 fallback: '..tostring(reason)) end
    return nil
  end
  local count,oldest,oldTick=0,nil,nil
  for k,e in pairs(M.cache) do
    count=count+1
    if not oldTick or e.tick<oldTick then oldest,oldTick=k,e.tick end
  end
  if count>=M.maxResident and oldest then
    local e=M.cache[oldest];M.cache[oldest]=nil
    M.bytesResident=math.max(0,M.bytesResident-(e.bytes or 0))
    release(e)
  end
  M.cache[key]={texture=texture,bytes=#bytes,tick=M.tick}
  M.bytesResident=M.bytesResident+#bytes
  M.loads=M.loads+1
  return texture
end
function M.getPair(field,a,b,profile)
  if type(a)~='number' or type(b)~='number' then return nil,nil end
  local first=M.get(field,a,profile)
  if not first then return nil,nil end
  local second=(a==b) and first or M.get(field,b,profile)
  if not second then return nil,nil end
  return first,second
end
function M.releaseAll()
  local count=0
  for key,e in pairs(M.cache) do M.cache[key]=nil;release(e);count=count+1 end
  M.bytesResident=0;M.failed={}
  return count
end
function M.stats()
  local count,failed=0,0
  for _ in pairs(M.cache) do count=count+1 end
  for _ in pairs(M.failed) do failed=failed+1 end
  return {resident=count,bytes=M.bytesResident,capacity=M.maxResident,
    loads=M.loads,errors=M.errors,failed=failed}
end
return M
