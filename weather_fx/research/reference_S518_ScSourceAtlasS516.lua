-- Weather FX S516, PRIVATE/OFF: original Stratocumulus member source subgrid.
-- One 33x33 WORLD-OWNED lower-structure atlas per S512 region. Samples the
-- existing Sc descriptors without creating cloud, weather, camera or sprite
-- owners; on any invalid source/GPU allocation the shader trial fails CLOSED.
-- The 32x32 intervals cover an original 12*120-world-unit region at 45 units
-- each rather than S515's four intervals at 360 units each.
local M={}
local abs,max,min,sqrt,floor=math.abs,math.max,math.min,math.sqrt,math.floor
local huge=math.huge
local W=33
local cache={}
-- S518 PRIVATE/OFF: reuse a previously uploaded atlas if every stored rgba8
-- red texel differs by <= ONE actual 8-bit code value. This is bounded
-- against the last GPU-uploaded image, not the last requested frame, so
-- approximation error cannot accumulate. 0 = exact historical S516 path.
M._S518BoundedTextureReuseTrial=0
local function finite(x)
  return type(x)=='number' and x==x and x~=huge and x~=-huge
end
local function wipe(regions)
  for _,r in ipairs(type(regions)=='table' and regions or {}) do
    if type(r)=='table' then r._S516ScSourceAtlas=nil end
  end
end
local function member(c,cell)
  if type(c)~='table' or (c.cloudType or c.family)~='stratocumulus' or
     c._frontCloud==true or c._s490CohortRole~=nil or c._s490CohortRegime~=nil then return nil end
  local m={x=tonumber(c.cx),y=tonumber(c.cy),z=tonumber(c.cz),
    sx=tonumber(c.spanX),sy=tonumber(c.spanY),sz=tonumber(c.spanZ),
    ix=tonumber(c.ix),iz=tonumber(c.iz),
    a=max(.02,min(1,tonumber(c.fadeAlpha) or .8))}
  for _,k in ipairs({'x','y','z','sx','sy','sz','ix','iz','a'}) do
    if not finite(m[k]) then return nil end
  end
  if abs(m.ix-floor(m.ix))>1e-7 or abs(m.iz-floor(m.iz))>1e-7 or
     m.sx<8 or m.sy<6 or m.sz<8 or m.sx>1400 or m.sy>350 or m.sz>1400 then return nil end
  m.rx=max(cell*.70,m.sx*.75)
  m.rz=max(cell*.70,m.sz*.75)
  return m
end
-- Exact S515 original-member projection, now evaluated at 1/8 grid pitch.
local function lower(members,x,z,mean)
  local sum,weight,peak=0,0,0
  for i=1,#members do
    local c=members[i]
    local dx=(x-c.x)/c.rx
    local dz=(z-c.z)/c.rz
    local rr=dx*dx+dz*dz
    local support=max(0,1-rr*.42)
    local base=c.y-c.sy*(.35+.37*sqrt(support))
    local v=1+1.7*rr
    local w=c.a/(v*v*v)
    sum=sum+w*base
    weight=weight+w
    peak=max(peak,w)
  end
  if weight<1e-11 then return mean end
  return max(mean-42,min(mean+32,sum/weight-6*max(0,min(1,peak))))
end
local function sourceSignature(members,mean)
  -- All members contribute to EVERY sample, even where their footprint is
  -- dilute. Canonical order ensures changing the array order does not upload
  -- an identical atlas. Quantize to sub-texel world shifts only for caching.
  local parts={string.format('%.2f',mean)}
  for i=1,#members do local m=members[i]
    parts[#parts+1]=table.concat({
      m.ix,m.iz,floor(m.x*2+.5),floor(m.y*2+.5),floor(m.z*2+.5),
      floor(m.sx*2+.5),floor(m.sy*2+.5),floor(m.sz*2+.5),
      floor(m.a*40+.5)},',')
  end
  table.sort(parts)
  return table.concat(parts,';')
end
function M.reset()
  cache={}
end
function M.sampleHeight(clouds,cell,x,z,mean)
  local members={}
  if type(clouds)~='table' or not finite(x) or not finite(z) or not finite(mean) then return nil end
  for _,c in ipairs(clouds) do
    if type(c)=='table' and (c.cloudType or c.family)=='stratocumulus'
       and c._frontCloud~=true and c._s490CohortRole==nil and c._s490CohortRegime==nil then
      local m=member(c,cell)
      if not m then return nil end
      members[#members+1]=m
    end
  end
  if #members<2 then return nil end
  return lower(members,x,z,mean)
end
function M.prepare(clouds,regions,cell,parent,shape)
  wipe(regions)
  if type(clouds)~='table' or type(regions)~='table' or
     type(parent)~='table' or type(shape)~='table' or
     parent.accepted~=true or shape.accepted~=true or
     parent.regions<2 or parent.regions>12 or
     not finite(shape.mean) or not finite(parent.originX) or
     not finite(parent.originZ) or not finite(cell) or cell<48 or cell>240 then
    return {accepted=false,reason='invalid-source-preflight'}
  end
  local li,lg=love and love.image,love and love.graphics
  if not(li and lg and type(li.newImageData)=='function' and
       type(lg.newImage)=='function') then
    return {accepted=false,reason='no-supported-original-image-upload'}
  end
  local members={}
  for _,c in ipairs(clouds) do
    if type(c)=='table' and (c.cloudType or c.family)=='stratocumulus'
       and c._frontCloud~=true and c._s490CohortRole==nil and c._s490CohortRegime==nil then
      local m=member(c,cell)
      if not m then return {accepted=false,reason='malformed-source-member'} end
      members[#members+1]=m
    end
  end
  if #members~=shape.members or #regions~=shape.regions then
    return {accepted=false,reason='source-member-count-drift'}
  end
  local sig=sourceSignature(members,shape.mean)
  local built,accepted,cached,minimum,maximum=0,0,0,huge,-huge
  local staged,active={},{ }
  local savedBounded,largestReusedTexelStep=0,0
  for _,r in ipairs(regions) do
    local f=r._S515ScMemberShapeField
    if not(r._S512ScSourceWorldRegion==true and r.mode==5 and
           r.family=='stratocumulus' and r.front~=true and type(f)=='table' and
           type(f.bounds)=='table' and #f.bounds==4 and finite(f.mean)) then
      return {accepted=false,reason='invalid-physical-region'}
    end
    local bounds=f.bounds
    if not(bounds[2]>bounds[1] and bounds[4]>bounds[3]) then
      return {accepted=false,reason='invalid-world-bounds'}
    end
    local key=tostring(r.key or (r.rx..':'..r.rz))
    local signature=key..'|'..sig..'|'..table.concat(bounds,',')
    local entry=cache[key]
    if entry and entry.signature==signature and entry.image then
      cached=cached+1
    else
      local ok,imgData=pcall(li.newImageData,W,W)
      if not(ok and imgData and type(imgData.setPixel)=='function') then
        return {accepted=false,reason='atlas-image-allocation-failed'}
      end
      local vmin,vmax=huge,-huge
      local tolerant=tonumber(M._S518BoundedTextureReuseTrial)==1 and
        type(imgData.getPixel)=='function' and
        (type(imgData.getFormat)~='function' or imgData:getFormat()=='rgba8')
      local redCodes={}
      -- Each shared edge knot samples the SAME world coordinates for both
      -- regions. Clamp encoded values to the field's validated physical range.
      for z=0,W-1 do
        local wz=parent.originZ+(r.rz*12+z*12/(W-1))*cell
        for x=0,W-1 do
          local wx=parent.originX+(r.rx*12+x*12/(W-1))*cell
          local h=lower(members,wx,wz,shape.mean)
          vmin=min(vmin,h);vmax=max(vmax,h)
          local q=max(0,min(1,.5+(h-shape.mean)/96))
          local sok=pcall(imgData.setPixel,imgData,x,z,q,0,0,1)
          if not sok then return {accepted=false,reason='atlas-pixel-write-failed'} end
          if tolerant then
            -- Read back the ACTUAL 8-bit texel after writing; do not infer
            -- quantization from pre-upload floating point source values.
            local rok,red=pcall(imgData.getPixel,imgData,x,z)
            if not(rok and finite(red) and red>=0 and red<=1) then
              tolerant=false;redCodes={}
            else
              redCodes[#redCodes+1]=string.char(floor(red*255+.5))
            end
          end
        end
      end
      local redBytes=tolerant and table.concat(redCodes) or nil
      local reuse=false;local worst=0
      if redBytes and #redBytes==W*W and entry and entry.image and
          type(entry._s518UploadedRedCodes)=='string' and
          #entry._s518UploadedRedCodes==#redBytes then
        local old=entry._s518UploadedRedCodes
        reuse=true
        for i=1,#redBytes do
          local d=abs(redBytes:byte(i)-old:byte(i))
          worst=max(worst,d)
          if d>1 then reuse=false;break end
        end
      end
      local image
      if reuse then
        image=entry.image
        redBytes=entry._s518UploadedRedCodes -- reference last uploaded GPU content
        savedBounded=savedBounded+1
        largestReusedTexelStep=max(largestReusedTexelStep,worst)
      else
        local iok,uploaded=pcall(lg.newImage,imgData)
        if not(iok and uploaded) then return {accepted=false,reason='atlas-upload-failed'} end
        image=uploaded
        if type(image.setFilter)=='function' then pcall(image.setFilter,image,'linear','linear') end
        if type(image.setWrap)=='function' then pcall(image.setWrap,image,'clamp','clamp') end
        built=built+1
      end
      entry={signature=signature,image=image,minHeight=vmin,maxHeight=vmax,
        _s518UploadedRedCodes=redBytes}
      staged[key]=entry
    end
    active[key]=true
    minimum=min(minimum,entry.minHeight)
    maximum=max(maximum,entry.maxHeight)
    staged[#staged+1]={r,entry}
    accepted=accepted+1
  end
  if accepted~=parent.regions then return {accepted=false,reason='partial-region-atlas'} end
  -- Commit only after ALL GPU texture uploads have succeeded. Any failed
  -- frame leaves no shader-visible stale atlas on the current regions.
  for key,entry in pairs(staged) do
    if type(key)=='string' then cache[key]=entry end
  end
  for key in pairs(cache) do if not active[key] then cache[key]=nil end end
  for _,p in ipairs(staged) do p[1]._S516ScSourceAtlas=p[2].image end
  return {accepted=true,reason='authentic-source-subgrid',members=#members,
    regions=accepted,grid=W,intervals=W-1,pitch=(12*cell)/(W-1),
    built=built,cached=cached,savedBounded=savedBounded,
    maxReusedTexelDelta8bit=largestReusedTexelStep,minimum=minimum,maximum=maximum,
    amplitude=maximum-minimum,mean=shape.mean}
end
function M.mode(r,front,mode,s137,physical,regions,trial,legacy)
  if trial~=1 and trial~=2 then return 0 end
  if type(r)~='table' or not r._S516ScSourceAtlas then return 0 end
  if legacy.mode(r,front,mode,s137,physical,regions,1)~=3 then return 0 end
  return trial+4 -- Shader mode 5=gentle, 6=strong; never reuse old S515 trial modes.
end
return M
