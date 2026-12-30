-- Two chronological half-floats at the same voxel, with identical filtering.
-- Retain the exact R16F CPU bytes for simulation and fallback. The GPU
-- byte budget is unchanged. Only the ordinary Sc receiver can read this pair.
local V=...
local M={}

-- Called after resident program selection, before any GPU admission. A
-- direct or failed receiver cannot remap a short texture or a packed pair.
function M.configure(cin,shader)
  local g=cin._s414VolumeGenerator
  if not g then return end
  local programs=cin._residentPrograms555
  local r=programs and programs.watched[shader]
  local eligible=r and r.order675 and (r.bindingOnly or r.compact674) and
    not r.failed671 and r.empty690==V.require('CloudRange687').compile691 and
    cin._S487GeneratedAmbientFastPathTrial~=true and cin._S539FixedRayTrial~=true
  g.skipCrop692=not eligible
  -- S646 snapshots the original CPU pair. Its S654 transfer program
  -- uses separate staged textures, never the GPU parent texture.
  -- A format switch from R16F to RG16F can cause a second driver
  -- specialization even with the same linked shader. At ordinary ray
  -- counts, keep both ages in the layer format. The total voxel bytes,
  -- chronological interpolation and trilinear filters are identical.
  -- High ray counts and dual lighting retain the single-fetch path.
  local shared=false
  if eligible and r.edgeControl688 and not r.fixed and not r.split674 and
      cin._S632DualCelestialTrial==false and cin._S642ScIncidentTrial==false then
    local rays=cin._S236AllCloudRayStepsManual
    if rays==nil then
      local settings=V.peek and V.peek('Settings')
      if settings and settings.get then rays=settings.get('allCloudRaySamplesResearch') end
    end
    local count=tonumber(rays)
    shared=count==12 or count==24
  end
  if r then r.sharedAges717=shared end
  g.pair692=eligible and not shared and not r.noPair692 and M or nil
end

-- S693. A compact Sc row has three 16-voxel blocks. Keep each half
-- value in its original byte order. Do not retain the last plane, or any
-- stale volumetric data, once this admission ends.
local compactFormat=string.rep('c64',48*36/16)
local expand=table.unpack or unpack
local function plane(a,b,first,stride,blocks)
  local n=1
  for p=first,first+stride-32,32 do
    local a1,a2,a3,a4,a5,a6,a7,a8,a9,a10,a11,a12,a13,a14,a15,a16,
          a17,a18,a19,a20,a21,a22,a23,a24,a25,a26,a27,a28,a29,a30,a31,a32=a:byte(p,p+31)
    local b1,b2,b3,b4,b5,b6,b7,b8,b9,b10,b11,b12,b13,b14,b15,b16,
          b17,b18,b19,b20,b21,b22,b23,b24,b25,b26,b27,b28,b29,b30,b31,b32=b:byte(p,p+31)
    blocks[n]=string.char(a1,a2,b1,b2,a3,a4,b3,b4,a5,a6,b5,b6,a7,a8,b7,b8,
      a9,a10,b9,b10,a11,a12,b11,b12,a13,a14,b13,b14,a15,a16,b15,b16,
      a17,a18,b17,b18,a19,a20,b19,b20,a21,a22,b21,b22,a23,a24,b23,b24,
      a25,a26,b25,b26,a27,a28,b27,b28,a29,a30,b29,b30,a31,a32,b31,b32)
    n=n+1
  end
  -- Preserve the previous 8-voxel alignment contract for other dimensions.
  if stride%32~=0 then
    local p=first+stride-16
    local a1,a2,a3,a4,a5,a6,a7,a8,a9,a10,a11,a12,a13,a14,a15,a16=a:byte(p,p+15)
    local b1,b2,b3,b4,b5,b6,b7,b8,b9,b10,b11,b12,b13,b14,b15,b16=b:byte(p,p+15)
    blocks[n]=string.char(a1,a2,b1,b2,a3,a4,b3,b4,a5,a6,b5,b6,a7,a8,b7,b8,
      a9,a10,b9,b10,a11,a12,b11,b12,a13,a14,b13,b14,a15,a16,b15,b16)
  end
end
local function packPlane(blocks)
  return love.data.pack('data',compactFormat,expand(blocks))
end
local function allocate(images,a,b,w,h,d)
  local g=love.graphics
  if not g.getImageFormats().rg16f or not g.getTextureTypes().volume then return end
  local stride=w*h*2
  if stride%16~=0 or #a~=d*stride or #b~=#a then return end
  local blocks={}
  local native=stride==48*36*2 and expand and love.data and love.data.pack
  for i=1,d do
    plane(a,b,1+(i-1)*stride,stride,blocks)
    if native then
      -- Avoid interning another 6,912-byte string per slice. ImageData
      -- copies the bytes, so release ByteData even when creation fails.
      local packed,bytes=pcall(packPlane,blocks)
      if packed and type(bytes)=='userdata' and bytes.release then
        local ok,img=pcall(love.image.newImageData,w,h,'rg16f',bytes)
        bytes:release()
        if ok then images[i]=img end
      end
      if not images[i] then native=false end
    end
    if not images[i] then
      images[i]=assert(love.image.newImageData(w,h,'rg16f',table.concat(blocks)))
    end
  end
  return g.newVolumeImage(images,{mipmaps=false,linear=true})
end
local function validate(image,w,h,d)
  assert(image:getFormat()=='rg16f' and image:getWidth()==w and image:getHeight()==h and image:getDepth()==d)
  image:setFilter('linear','linear')
  local min,mag=image:getFilter()
  assert(min=='linear' and mag=='linear')
end
function M.upload(a,b,w,h,d)
  local images={}
  local ok,texture=pcall(allocate,images,a,b,w,h,d)
  for _,p in ipairs(images) do pcall(p.release,p) end
  if not ok or not texture then return end
  if pcall(validate,texture,w,h,d) then return texture end
  pcall(texture.release,texture)
end

-- Apply only to the single surviving generated fetch in a verified,
-- post-pruning Sc material. The view and every incident-light tap use this
-- same function, including live edge deformation and S417 erosion.
local fetch=[[float genuine=mix(Texel(frontNativeCbA,vec3(sourceUv.x,sourceUv.z,sourceUv.y)).r,
                        Texel(frontNativeCbB,vec3(sourceUv.x,sourceUv.z,sourceUv.y)).r,frontNativeCbMix);]]
local packed=[[vec2 ages692=Texel(frontNativeCbA,vec3(sourceUv.x,sourceUv.z,sourceUv.y)).rg;
      float genuine=mix(ages692.r,ages692.g,frontNativeCbMix);]]
function M.compile(source,c)
  if c.volumeMode~=5 or c.frontVolume~=0 or c.s415AmbientGeneratedValid~=1 or
     c.frontS100ProbeMode~=0 or c.s533OpticalProbe~=0 or c.s535PhysicalRayAuditMode~=0 or
     c.frontNativeDetachedOnly~=0 or source:find('ages692',1,true) then return source end
  local i,j=source:find(fetch,1,true)
  if not i then return source end
  for _,name in ipairs({'frontNativeCbA','frontNativeCbB'}) do
    local _,decl=source:find('uniform VolumeImage '..name..';',1,true)
    if not decl or decl>=i or source:find(name,1,true)~=decl-#name or
       source:find(name,decl+1,true)<i or source:find(name,j+1,true) then return source end
  end
  return source:sub(1,i-1)..packed..source:sub(j+1)
end
return M
