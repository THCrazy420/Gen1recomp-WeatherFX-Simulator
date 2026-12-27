-- Weather FX 8.5.5 performance foundation: reusable binary dynamic-mesh stream.
--
-- LÖVE 11.3+ Mesh:setVertices accepts Data directly. When a host environment
-- exposes LuaJIT FFI we can fill persistent ByteData without rebuilding nested
-- per-vertex tables. Gen1Recomp 0.3.20 intentionally denies `ffi` to sandboxed
-- mods, so genuine gameplay uses the exact table fallback; do not misreport the
-- standalone host FFI capability as an in-game Weather FX optimization.
local V = ...
local B={}
local okffi,ffi=pcall(require,"ffi")
if not okffi then ffi=nil end

local TYPE_BYTES={float=4,byte=1,unorm8=1,snorm8=1,unorm16=2,snorm16=2}
local stats={streams=0,reallocs=0,binaryUploads=0,tableUploads=0,binaryBytes=0,fallbacks=0}

local function graphics() return love and love.graphics end
local function dataApi() return love and love.data end
local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end return v end

local function compile(format)
  if type(format)~="table" or #format==0 then return nil,"missing vertex format" end
  local attrs={};local stride=0;local components=0;local allFloat=true
  for i=1,#format do
    local a=format[i];local t=tostring(a and a[2] or "");local n=math.floor(tonumber(a and a[3]) or 0);local bytes=TYPE_BYTES[t]
    if not bytes or n<1 then return nil,"unsupported vertex format" end
    attrs[i]={type=t,count=n,offset=stride,bytes=bytes};stride=stride+bytes*n;components=components+n
    if t~="float" then allFloat=false end
  end
  return {attrs=attrs,stride=stride,components=components,allFloat=allFloat}
end

local function hasBinaryApi()
  local d=dataApi();local g=graphics()
  return ffi~=nil and d and type(d.newByteData)=="function" and g and type(g.newMesh)=="function"
end

local Stream={};Stream.__index=Stream

local function release(o)
  if o and type(o.release)=="function" then pcall(o.release,o) end
end

function Stream:_grow(n)
  n=math.max(1,math.floor(tonumber(n) or 1))
  if self.mesh and self.capacity>=n then return true end
  local cap=math.max(n,self.capacity>0 and math.floor(self.capacity*1.5+.5) or self.chunk)
  cap=math.ceil(cap/self.chunk)*self.chunk
  local g=graphics();if not(g and type(g.newMesh)=="function") then return false,"mesh api unavailable" end
  local okm,m=pcall(g.newMesh,self.format,cap,self.mode,self.usage)
  if not okm or not m then return false,"mesh allocation failed" end
  local data=nil
  if self.binaryCapable then
    local d=dataApi();local okd,b=pcall(d.newByteData,cap*self.layout.stride)
    if okd and b then data=b else self.binaryCapable=false;stats.fallbacks=stats.fallbacks+1 end
  end
  release(self.mesh);release(self.data)
  self.mesh,self.data,self.capacity,self.count=m,data,cap,0
  stats.reallocs=stats.reallocs+1
  return true
end

local function writeComponent(ptr,offset,t,v)
  if t=="float" then ffi.cast("float*",ptr+offset)[0]=tonumber(v) or 0;return end
  if t=="byte" then ffi.cast("uint8_t*",ptr+offset)[0]=math.floor(clamp(v,0,255)+.5);return end
  if t=="unorm8" then ffi.cast("uint8_t*",ptr+offset)[0]=math.floor(clamp(v,0,1)*255+.5);return end
  if t=="snorm8" then ffi.cast("int8_t*",ptr+offset)[0]=math.floor(clamp(v,-1,1)*127+(v>=0 and .5 or -.5));return end
  if t=="unorm16" then ffi.cast("uint16_t*",ptr+offset)[0]=math.floor(clamp(v,0,1)*65535+.5);return end
  if t=="snorm16" then ffi.cast("int16_t*",ptr+offset)[0]=math.floor(clamp(v,-1,1)*32767+(v>=0 and .5 or -.5));return end
end

function Stream:_packRows(rows,n)
  if not(self.binaryCapable and self.data and ffi) then return false end
  local okp,p=pcall(self.data.getPointer,self.data);if not okp or not p then return false end
  local ptr=ffi.cast("uint8_t*",p);local stride=self.layout.stride;local attrs=self.layout.attrs
  for i=1,n do
    local row=rows[i];local component=1;local base=(i-1)*stride
    for ai=1,#attrs do
      local a=attrs[ai]
      for j=0,a.count-1 do writeComponent(ptr,base+a.offset+j*a.bytes,a.type,row and row[component] or 0);component=component+1 end
    end
  end
  return true
end

-- LÖVE mesh setters normally return nothing. Some wrappers signal rejection
-- with false instead of raising. Commit only after both operations succeed.
local function setRange(mesh,n)
  if not mesh.setDrawRange then return true end
  local ok,result=pcall(mesh.setDrawRange,mesh,1,n)
  return ok and result~=false
end

function Stream:upload(rows,n)
  self.count=0
  if type(rows)~="table" then return nil,"vertices must be a table" end
  n=math.floor(tonumber(n) or #rows)
  if not (n>=1 and n<=#rows) then return nil,"invalid vertex count" end
  local ok,err=self:_grow(n);if not ok then return nil,err end
  if self:_packRows(rows,n) then
    local okset,result=pcall(self.mesh.setVertices,self.mesh,self.data,1,n)
    if okset and result~=false then
      if not setRange(self.mesh,n) then return nil,"draw range failed" end
      stats.binaryUploads=stats.binaryUploads+1;stats.binaryBytes=stats.binaryBytes+n*self.layout.stride
      self.count=n;return self.mesh,"binary"
    end
    self.binaryCapable=false;stats.fallbacks=stats.fallbacks+1
  end
  local okset,result=pcall(self.mesh.setVertices,self.mesh,rows,1,n)
  if not okset or result==false then return nil,"table upload failed" end
  if not setRange(self.mesh,n) then return nil,"draw range failed" end
  stats.tableUploads=stats.tableUploads+1;self.count=n
  return self.mesh,"table"
end

function Stream:meshObject() return self.mesh end
function Stream:ensureCapacity(n)
  local old=self.mesh;local ok,err=self:_grow(n);if not ok then return nil,false,err end
  return self.mesh,self.mesh~=old
end
function Stream:binaryEnabled() return self.binaryCapable end
function Stream:release() release(self.mesh);release(self.data);self.mesh=nil;self.data=nil;self.capacity=0;self.count=0 end

function B.new(format,opts)
  opts=opts or {};local layout,err=compile(format);if not layout then return nil,err end
  local o=setmetatable({format=format,layout=layout,mode=opts.mode or "triangles",usage=opts.usage or "stream",
    chunk=math.max(64,math.floor(tonumber(opts.chunk) or 256)),capacity=0,count=0,mesh=nil,data=nil,
    -- Initial production foundation intentionally enables the FFI fast path
    -- only for all-float formats. Mixed packed formats stay on LÖVE's table
    -- path until native byte-layout parity is independently qualified.
    binaryCapable=hasBinaryApi() and layout.allFloat},Stream)
  stats.streams=stats.streams+1
  if tonumber(opts.capacity) and opts.capacity>0 then local ok,e=o:_grow(opts.capacity);if not ok then return nil,e end end
  return o
end

function B.compileLayout(format) return compile(format) end
function B.binarySupported() return hasBinaryApi() end
function B.stats() local o={};for k,v in pairs(stats) do o[k]=v end;return o end
function B.resetStats() for k in pairs(stats) do stats[k]=0 end end
return B
