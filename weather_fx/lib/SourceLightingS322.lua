-- S322 — source-space four-direction optical-column atlas (private QA).
-- 71 original VDB frames, eight S316-rooted Field8, seven S318 Field6.
-- No source replacement, camera attachment, weather-owner change, or per-frame
-- texture rebuild. RGBA16F 3-D texture is an offline approximation of sun
-- transmittance, not a runtime simulated radiance or extra volumetric pass.
local V=...
local M={cache={},failed={},tick=0,maxResident=4,loads=0,errors=0,bytesResident=0}
local profiles={
  original={w=64,h=48,d=24},
  s316={w=128,h=96,d=32},
  s326={w=128,h=96,d=32},
  s329={w=128,h=96,d=32},
  s318={w=64,h=48,d=24},
  s395={w=64,h=48,d=24},
  s397={w=64,h=48,d=24},
  s397b={w=64,h=48,d=24},
  s397p={w=64,h=48,d=24},
  s398={w=64,h=48,d=24},
  s399={w=64,h=48,d=24},
  s400={w=64,h=48,d=24},
  s411={w=64,h=48,d=24}, -- S411 exact source-paired Field8 3D atlas
  s411b={w=64,h=48,d=24}, -- S411 deep rooted relief exact 3D pair
  s405b={w=64,h=48,d=24}, -- S407 only: 8 exact S405b Field-8 source frames
}
local function dispose(e)
  if e and e.texture and type(e.texture.release)=='function' then
    pcall(e.texture.release,e.texture)
  end
end
local function upload(raw,profile)
  local dims=profiles[profile]
  if not dims or type(raw)~='string' or #raw~=dims.w*dims.h*dims.d*8 then
    return nil,'bad RGBA16F data length or profile'
  end
  if not (love and love.image and love.image.newImageData
      and love.graphics and love.graphics.newVolumeImage) then
    return nil,'3D image upload unavailable'
  end
  local stride=dims.w*dims.h*8
  local images={}
  for i=1,dims.d do
    local rawSlice=raw:sub((i-1)*stride+1,i*stride)
    local ok,img=pcall(love.image.newImageData,dims.w,dims.h,'rgba16f',rawSlice)
    if not ok or not img then return nil,'RGBA16F image allocation failed' end
    images[i]=img
  end
  local ok,texture=pcall(love.graphics.newVolumeImage,images,{linear=true,mipmaps=false})
  if not ok or not texture then return nil,'RGBA16F 3D image upload failed' end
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
  -- Permanently missing/unsupported source for this trial lifecycle cannot
  -- trigger the same disk read and 3-D allocation every render frame.
  if M.failed[key] then return nil end
  if M.cache[key] then
    M.cache[key].tick=M.tick
    return M.cache[key].texture
  end
  local rel=('assets/front_s322_light_private/%s/field_%d/frame_%03d.rgba16f'):format(profile,field,frame)
  local ok,raw=pcall(function()return V.mod:read(rel)end)
  if not ok or type(raw)~='string' or #raw~=dims.w*dims.h*dims.d*8 then
    M.errors=M.errors+1
    M.failed[key]=true
    return nil
  end
  local texture,err=upload(raw,profile)
  if not texture then
    M.failed[key]=true
    M.errors=M.errors+1
    if M.errors<=6 then print('[WX-S322] source light unavailable, legacy solar fallback: '..tostring(err)) end
    return nil
  end
  local count=0;local oldest,oldtick=nil,nil
  for k,e in pairs(M.cache) do
    count=count+1
    if oldtick==nil or e.tick<oldtick then oldest,oldtick=k,e.tick end
  end
  if count>=M.maxResident and oldest then
    local e=M.cache[oldest]
    M.cache[oldest]=nil
    M.bytesResident=math.max(0,M.bytesResident-(e.bytes or 0))
    dispose(e)
  end
  M.cache[key]={texture=texture,bytes=#raw,tick=M.tick}
  M.bytesResident=M.bytesResident+#raw
  M.loads=M.loads+1
  return texture
end
-- S336: the camera-density A/B and sunlight A/B must succeed TOGETHER.
-- Failed or single-frame sources may not create a half-updated shader binding.
-- Keep the existing bounded LRU and negative-cache intact: no extra resident
-- GPU allocation, per-frame reload, or source lookup if a == b.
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
  for key,e in pairs(M.cache) do
    M.cache[key]=nil
    dispose(e)
    count=count+1
  end
  M.bytesResident=0
  M.failed={}
  return count
end
function M.stats()
  local count=0
  for _ in pairs(M.cache) do count=count+1 end
  local missing=0
  for _ in pairs(M.failed) do missing=missing+1 end
  return {resident=count,bytes=M.bytesResident,capacity=M.maxResident,loads=M.loads,errors=M.errors,failed=missing}
end
return M
