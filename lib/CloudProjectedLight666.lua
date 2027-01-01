-- S666. Sample the projected optical field at the scattering point, shared
-- across every receiving volume. No scene buffer, owner cap or camera input.
local M={uploads=0,binds=0,failures=0}
local floor,sqrt,max,min,exp=math.floor,math.sqrt,math.max,math.min,math.exp
local N=280
local buffer,packed,scratch
local clearRow=string.rep(string.char(0),N*4)
local texture,current,generation,neutral683
local zero683={0,0,0,0}
local reference=168
-- The world chart covers 20 cells. Its centre may move by whole texels only.
-- The same point in the overlap always uses the same four world samples.
-- Absorptance, not alpha blending. RG = Sun mid/high, BA = Moon mid/high.
local function raster(field,r,b,channel)
  local pitch=field.pitch
  local cx=(r.x-b.x*(r.y-field.y)-field.x)/pitch
  local cz=(r.z-b.z*(r.y-field.y)-field.z)/pitch
  -- Project the tapered ellipsoid onto a horizontal reference plane. The
  -- Schur complement below is the squared perpendicular ray distance in
  -- normalized ellipsoid coordinates. This is S662's analytic chord, batched.
  local hx=sqrt(1/r.rx+b.x*b.x/r.ry)/pitch
  local hz=sqrt(1/r.rz+b.z*b.z/r.ry)/pitch
  if cx+hx<0 or cz+hz<0 or cx-hx>N-1 or cz-hz>N-1 then return end
  local a=b.x*b.x*r.rx+b.z*b.z*r.rz+r.ry
  local k=(4/3)*r.beta*b.path/sqrt(a)
  local xx=pitch*pitch*r.rx*(1-b.x*b.x*r.rx/a)
  local zz=pitch*pitch*r.rz*(1-b.z*b.z*r.rz/a)
  local xz=2*pitch*pitch*b.x*b.z*r.rx*r.rz/a
  local left,right=max(0,floor(cx-hx)),min(N-1,floor(cx+hx))
  for j=max(0,floor(cz-hz)),min(N-1,floor(cz+hz)) do
    local dz=j-cz
    local top,cross=1-zz*dz*dz,xz*dz
    local line=buffer[j+1]
    if not line then
      line={}
      buffer[j+1]=line
    end
    local plane=line[channel]
    if not plane then
      -- Allocate exactly N zero entries at once instead of growing a sparse Lua table.
      plane={depth={clearRow:byte(1,N)}}
      line[channel]=plane
    end
    plane.left=min(plane.left or N,left)
    plane.right=max(plane.right or -1,right)
    local values=plane.depth
    local row=left+1
    for i=left,right do
      local dx=i-cx
      local peak=top+dx*(cross-xx*dx)
      if peak>0 then values[row]=values[row]+k*peak*sqrt(peak) end
      row=row+1
    end
  end
end

function M.field(paths,x,z,cell)
  if not paths.map or type(paths.toWorld)~='function' then return end
  local ox,oz=paths.toWorld(0,0)
  if not (tonumber(ox) and tonumber(oz)) then return end
  generation=generation or {}
  local pitch=cell/14
  return {generation=generation,rows=paths.rows,sun=paths.sun,moon=paths.moon,toWorld=paths.toWorld,
    pitch=pitch,y=reference*paths.height,
    x=(floor(x/pitch)-N/2)*pitch,z=(floor(z/pitch)-N/2)*pitch}
end

-- Reuse the scratch planes. Deposit all optical depths before exponentiating
-- and quantizing each channel once. The input can never alter view opacity.
function M.pack(f)
  buffer,packed=buffer or {},packed or {}
  -- The field can cover mostly clear air. Track a conservative interval
  -- on each affected scanline. Untouched pixels have exactly zero optical
  -- depth in all four channels and always pack to transparent black.
  for _,r in ipairs(f.rows) do
    if f.sun.visible then raster(f,r,f.sun,r.layer-1) end
    if f.moon.visible then raster(f,r,f.moon,r.layer+1) end
  end
  if not scratch then
    scratch={}
    for j=1,N*4 do scratch[j]=0 end
  end
  local row=scratch
  for z=1,N do
    local line=buffer[z]
    local first,last=N*4+1,0
    if line then
      for c=1,4 do
        local plane=line[c]
        if plane and plane.left then
          local values=plane.depth
          local offset=plane.left*4+c
          first=min(first,offset)
          last=max(last,plane.right*4+c)
          for i=plane.left+1,plane.right+1 do
            local depth=values[i]
            row[offset]=floor(255.5-255*exp(-depth))
            values[i]=0
            offset=offset+4
          end
          plane.left,plane.right=nil,nil
        end
      end
    end
    if last>0 then
      -- Split the unpack to stay below the Lua stack limit. Prefix and
      -- suffix are always cleared, even when an old shadow moves away.
      local mid=min(last,first+N*2-1)
      local data=string.char(unpack(row,first,mid))
      if mid<last then data=data..string.char(unpack(row,mid+1,last)) end
      packed[z]=clearRow:sub(1,first-1)..data..clearRow:sub(last+1)
      for j=first,last do row[j]=0 end
    else
      packed[z]=clearRow
    end
  end
  return table.concat(packed),N
end

function M.release()
  if neutral683 then pcall(neutral683.release,neutral683);neutral683=nil end
  if texture then pcall(texture.release,texture) end
  buffer,packed,scratch,texture,current,generation=nil,nil,nil,nil,nil,nil
  M.error=nil
end

function M.reject(why)
  M.release()
  M.failures=M.failures+1
  M.error=tostring(why)
end

local function replace(data)
  if texture then
    texture:replacePixels(data)
  else
    texture=love.graphics.newImage(data,{linear=true,mipmaps=false})
    texture:setFilter('linear','linear')
    texture:setWrap('clampzero','clampzero')
  end
end

local function upload(f)
  local bytes=M.pack(f)
  local data=love.image.newImageData(N,N,'rgba8',bytes)
  local ok,why=pcall(replace,data)
  data:release()
  if not ok then error(why) end
  current=f
  M.uploads=M.uploads+1
end

-- The first actual projected receiver after a world-light update pays one
-- upload. A disabled renderer never allocates a texture. Failed activation
-- stays on the old centre sample until the trial is re-enabled.
function M.ready(packet)
  local q=packet and packet._s666
  if not q or M.error or not generation or q.field.generation~=generation then return false end
  if current==q.field then return true end
  local ok,why=pcall(upload,q.field)
  if not ok then
    M.reject(why)
  end
  return ok
end

-- An unprojected high layer can share an already resident lower-layer
-- program. Keep its sampler live and select unit transmittance. A real
-- receiver always replaces the entire chart with positive texel spacing.
function M.canBypass674()
  return not M.error and texture and current and generation and current.generation==generation
end
function M.bypass674(shader)
  assert(M.canBypass674(),'S674 inactive light field')
  shader:send('s666Absorption',texture)
  shader:send('s666Chart',{0,0,0,0})
end
-- Fully transparent RGBA means zero absorption in both light paths.
-- Never bind the previous field to an unprojected stratocumulus draw.
-- Use the real sampler format and filtering, including on GL drivers
-- which specialize their programs by sampler state at first submission.
local function makeNeutral683(data)
  local img=assert(love.graphics.newImage(data,{linear=true,mipmaps=false}))
  neutral683=img
  img:setFilter('linear','linear')
  img:setWrap('clampzero','clampzero')
end
function M.bypass683(shader)
  if not neutral683 then
    -- Like the live 280 × 280 field, use a non-power-of-two texture.
    -- A 1 × 1 or 8 × 8 substitute made llvmpipe specialize again on
    -- the first draw despite reusing exactly the same program.
    local data=love.image.newImageData(3,3,'rgba8',string.rep(string.char(0),36))
    local ok,why=pcall(makeNeutral683,data)
    data:release()
    if not ok then
      if neutral683 then pcall(neutral683.release,neutral683);neutral683=nil end
      error(why)
    end
  end
  shader:send('s666Absorption',neutral683)
  shader:send('s666Chart',zero683)
  shader:send('s666Slope',zero683)
  shader:send('s666Low',false)
end
function M.bind(shader,packet)
  local q=packet._s666
  local f=q.field
  assert(current==f and texture,'S666 stale light field')
  local ox,oz=f.toWorld(0,0)
  local step=1/(N*f.pitch)
  shader:send('s666Absorption',texture)
  shader:send('s666Chart',{ox-f.x+.5*f.pitch,oz-f.z+.5*f.pitch,step,f.y})
  shader:send('s666Slope',{f.sun.x,f.sun.z,f.moon.x,f.moon.z})
  shader:send('s666Low',q.low)
  M.binds=M.binds+1
end

local functions=[[
uniform Image s666Absorption;
uniform vec4 s666Chart,s666Slope;
uniform bool s666Low;
vec2 wx666Transfer(vec3 p){
  vec2 base=p.xz+s666Chart.xy;
  float rise=s666Chart.w-p.y;
  vec2 s=Texel(s666Absorption,(base+s666Slope.xy*rise)*s666Chart.z).rg;
  vec2 m=Texel(s666Absorption,(base+s666Slope.zw*rise)*s666Chart.z).ba;
  vec2 upper=vec2(1.0)-vec2(s.y,m.y);
  return s666Low ? upper*(vec2(1.0)-vec2(s.x,m.x)) : upper;
}
]]
local function once(s,a,b)
  local i,j=s:find(a,1,true)
  if not i or s:find(a,j+1,true) then error('S666 ambiguous light anchor '..a) end
  return s:sub(1,i-1)..b..s:sub(j+1)
end
-- Transform the existing verified light equation after the receiver-specific
-- transport edits. The parent and the S654 handoff share the identical call.
function M.compile(s,kind,shareLayer)
  local master=kind=='ambient' or kind=='wet'
  local marker=master and 'uniform vec3 s632SunDir;' or 'uniform vec3 sunDir,moonDir,directRGB,moonRGB,diffuseRGB;'
  s=once(s,marker,functions..marker)
  if shareLayer or kind=='ambient' then
    local entry='vec2 wx666Transfer(vec3 p){'
    s=once(s,entry,entry..' if(s666Chart.z==0.) return vec2(1.);')
  end
  if kind=='wet' then
    s=once(s,'vec3 lightC598=vec3(0.0);','vec2 trans666=wx666Transfer(p598); vec3 lightC598=vec3(0.0);')
    local rgb='vec3 rgb632=body632==0?s632SunRGB:(body632==1?s632MoonRGB:s533DiffuseRGB);'
    return once(s,rgb,rgb..' if(body632<2) rgb632*=trans666[body632];')
  elseif kind=='ambient' or kind=='transfer' then
    s=once(s,'vec3 direct632=vec3(0.0);','vec2 trans666=wx666Transfer(wp); vec3 direct632=vec3(0.0);')
    return once(s,'direct632+=rgb632*','direct632+=trans666[body632]*rgb632*')
  elseif kind=='contact' or kind=='fragment' then
    s=once(s,'vec3 S=directRGB*','vec2 trans666=wx666Transfer(p); vec3 S=trans666.x*directRGB*')
    return once(s,'+moonRGB*','+trans666.y*moonRGB*')
  end
  error('S666 unsupported receiver')
end
return M
