-- Weather FX 8.5.7 SHADOW-S16 PRIVATE / experimental, NOT FOR PUBLIC REDISTRIBUTION.
-- Ten real 3-D Houdini fog-density source shapes, 71 native animation frames.
-- Director/StormCell owns weather, map coordinates, density scaling, motion.
-- This module only assigns persistent unique assets and uploads raw r16f textures.
-- V.mod:read REQUIRED: love.filesystem is sandbox-blocked in the native host.
local V=...
local M={}
M.sourceFields=V.require('UserCbFieldData')
M.evolution=V.require('FrontCloudEvolution')
M.fieldIds={2,3,4,5,6,8,9,10,11,12}
M.ownerRecords={}
M.fieldUsage={}
M.cache={}
M.lastFrame=0
M.loadSuccess=0
M.loadErrors=0
M.s122Hi48Loads=0 -- private diagnostics only
M.maxResident=12
M.assetPrefix='assets/front_cb_vdb/'

function M.hash(s)
  s=tostring(s or 'front')
  local n=5381
  for i=1,#s do n=(n*131+s:byte(i))%2147483647 end
  return n
end
function M.getOwnerRecord(key, now)
  key=tostring(key or 'front')
  local old=M.ownerRecords[key]
  if old then old.lastSeen=tonumber(now) or 0;return old end
  local h=M.hash(key)
  -- S21: field identity is a pure function of the persistent StormCell key.
  -- Least-used allocation changed seven of 25 test identities when storm
  -- discovery order reversed. All ten field IDs remain reachable without
  -- order-sensitive counters or camera/player/map inputs.
  local best=M.fieldIds[1+(h%#M.fieldIds)]
  M.fieldUsage[best]=(M.fieldUsage[best] or 0)+1 -- statistics only
  old={field=best,initialTime=tonumber(now) or 0,lastSeen=tonumber(now) or 0,
       yaw=((h%720)/720)*6.28318530718,
       scale=0.87+((h%97)/96)*0.26,
       animOffset=(h%31)/31}
  M.ownerRecords[key]=old
  print('[WX-S16-PRIVATE-CB] persistent front='..key..' selected real VDB field='..tostring(best))
  return old
end
function M.fieldFrames(key,now)
  local s=M.getOwnerRecord(key,now)
  local info=M.sourceFields[s.field]
  if not info then return nil,nil,nil,nil end
  local n=#(info.frames or {})
  if n<1 then return nil,nil,nil,nil end
  if n==1 then return info.frames[1],info.frames[1],0,s end
  -- S27: world-owned evolution has an independent simulation clock. During
  -- capped catch-up the draw clock may be ahead of the last processed step;
  -- never let the VDB animation jump over unprocessed cloud history.
  local age=(s.worldOwned and s.evolution)
    and math.max(0,tonumber(s.evolution.age) or 0)
    or math.max(0,(tonumber(now) or 0)-(s.initialTime or 0))
  -- S17: actual source frames progress once through formation/evolution and
  -- never reverse into an artificial ping-pong loop. The persistent deformation
  -- field and surviving entrained fragments continue after the final VDB frame.
  local stepped=math.min(n-1,(age/110.0+0.035*s.animOffset)*(n-1))
  local i=math.floor(stepped)+1
  local fraction=stepped-math.floor(stepped)
  if i>=n then i=n-1;fraction=1 end
  return info.frames[i],info.frames[i+1],fraction,s
end
function M.supports()
  if not (love and love.graphics and love.image) then return false end
  local ok,caps=pcall(love.graphics.getTextureTypes)
  return ok and type(caps)=='table' and caps.volume==true
end
-- S691. The verified ambient renderer can remap padded compact layers.
M.crop691=true
local function positiveInt(n)return type(n)=='number' and n>0 and n<math.huge and n==math.floor(n) end
local function unpack(raw, width, height, depth, window691, layers)
  if not M.supports() then return nil,'graphics API does not support volumes' end
  if not positiveInt(width) or not positiveInt(height) or not positiveInt(depth) then
    return nil,'wrong raw byte length or dimensions'
  end
  local bytesPer=width*height*2
  if layers then
    if type(raw)~='table' or #raw~=depth then return nil,'wrong volume layer count' end
    for k=1,depth do
      if type(raw[k])~='string' or #raw[k]~=bytesPer then return nil,'invalid volume layer' end
    end
  elseif type(raw)~='string' or #raw~=bytesPer*depth then return nil,'wrong raw byte length or dimensions' end
  -- Subset the loop, not the input string. The paired CPU backup stays
  -- in original coordinates and no intermediate cropped blob is required.
  local offset=0
  if window691 then
    if type(window691)~='table' or not positiveInt(window691.depth) or
        not (window691.offset==0 or positiveInt(window691.offset)) or
        window691.offset+window691.depth>depth then return nil,'invalid volume slice window' end
    offset,depth=window691.offset,window691.depth
  end
  local inset=layers and window691 and window691.inset699 or 0
  if inset~=0 and (inset~=1 or width~=128) then return nil,'invalid layer inset' end
  local images={}
  local function releaseImages()
    for i=#images,1,-1 do local img=images[i];if img.release then pcall(img.release,img) end;images[i]=nil end
  end
  for k=1,depth do
    local a=(offset+k-1)*bytesPer+1
    local bytes=layers and raw[offset+k] or raw:sub(a,a+bytesPer-1)
    local ok,img=pcall(love.image.newImageData,width,height,'r16f',bytes)
    if not (ok and img) then releaseImages();return nil,'r16f layer allocation failed' end
    if inset==1 then
      local made,cut=pcall(love.image.newImageData,width-2,height,'r16f')
      local copied=made and cut and pcall(cut.paste,cut,img,0,0,1,0,width-2,height)
      img:release()
      if not copied then
        if made and cut then cut:release() end
        releaseImages();return nil,'volume inset copy failed'
      end
      img=cut
    end
    images[k]=img
  end
  -- The image constructor has consumed the CPU slices; release Lua's references
  -- deterministically instead of accumulating them until an eventual GC cycle.
  local ok,volume=pcall(love.graphics.newVolumeImage,images,{mipmaps=false,linear=true})
  releaseImages()
  if not (ok and volume) then return nil,'3D volume upload failed' end
  local filtered=pcall(volume.setFilter,volume,'linear','linear')
  if not filtered then if volume.release then pcall(volume.release,volume) end;return nil,'3D volume filter failed' end
  return volume
end
function M.unpackVolume(raw,w,h,d,window)
  return unpack(raw,w,h,d,window,false)
end
-- S699. Full generated sources already own a complete array of slices.
-- The caller retains those immutable strings until both ages succeed.
function M.unpackLayers699(layers,w,h,d,window)
  return unpack(layers,w,h,d,window,true)
end
M.unpackWindow691=M.unpackVolume
function M.empty()
  if M.dummy then return M.dummy end
  local zeros=string.rep(string.char(0),4*4*4*2)
  local vol=M.unpackVolume(zeros,4,4,4)
  M.dummy=vol
  return vol
end
-- S122 PRIVATE SOURCE-FIDELITY TRIAL. Original 128x96x24 conversion is
-- unchanged. Only Field8 can opt into additional user-VDB 128x96x48 data.
-- Cache keys include quality; no stale 24/48 layer mix across a QA switch.
-- On any missing high file, return nil so get() falls back to *both* 24-layer
-- frames; never mix two different resolutions across the temporal blend.
function M.getTexture(field, frame, hi48)
  hi48=(hi48==true and field==8)
  local key=tostring(field)..':'..tostring(frame)..(hi48 and ':hi48' or ':std24')
  local cached=M.cache[key]
  if cached and cached.image then cached.lastFrame=M.lastFrame;return cached.image end
  local root=hi48 and 'assets/front_cb_vdb_hi48/' or M.assetPrefix
  local dir=root..'field_'..tostring(field)..'/frame_'..string.format('%03d',frame)..'.r16f'
  local expectedDepth=hi48 and 48 or 24
  local ok,bytes=pcall(function() return V.mod:read(dir) end)
  if not ok or type(bytes)~='string' or #bytes~=128*96*expectedDepth*2 then
    M.loadErrors=M.loadErrors+1
    if hi48 then print('[WX-S122-PRIVATE] high-resolution Field8 missing/invalid frame='..tostring(frame)..'; reverting entire blend to 24 layers') end
    return nil
  end
  local vol,err=M.unpackVolume(bytes,128,96,expectedDepth)
  if not vol then
    M.loadErrors=M.loadErrors+1
    print('[WX-S122-PRIVATE] volume upload failed '..tostring(err));return nil
  end
  M.loadSuccess=M.loadSuccess+1
  if hi48 then M.s122Hi48Loads=M.s122Hi48Loads+1 end
  M.cache[key]={image=vol,lastFrame=M.lastFrame}
  print('[WX-S122-PRIVATE] loaded ORIGINAL VDB frame='..tostring(field)..':'..tostring(frame)..' layers='..tostring(expectedDepth)..' bytes='..#bytes)
  return vol
end
function M.get(key,now,env,s122PreferHigh)
  local a,b,frac,owner=M.fieldFrames(key,now)
  -- S27 render path never advances world-owned evolution.
  if owner and env and not owner.worldOwned then M.evolution.update(owner,now,env) end
  if not a or not owner then return nil end
  local f=owner.field
  local hi=s122PreferHigh==true and f==8
  local texA=M.getTexture(f,a,hi)
  local texB=M.getTexture(f,b,hi)
  if hi and (not texA or not texB) then
    hi=false
    texA=M.getTexture(f,a,false)
    texB=M.getTexture(f,b,false)
  end
  if not texA or not texB then return nil end
  return texA,texB,frac,M.sourceFields[f].dims,owner,owner.evolution
end
-- S23 private: StormCells is the world clock/owner. Advance actual storm
-- records before they are rendered, including off-camera fronts and restored
-- storms. The renderer is now a consumer, not the creator of cloud history.
function M.worldTick(cells,now,wind)
  now=tonumber(now) or 0
  local visited={}
  for _,cell in ipairs(cells or {}) do
    if cell.id and cell.cloudSeed then
      local key=tostring(cell.id)..':'..tostring(cell.cloudSeed)
      visited[key]=true
      local owner=M.getOwnerRecord(key,now)
      owner.worldOwned=true
      local age=math.max(0,tonumber(cell.age) or 0)
      if not owner.evolution then
        owner.initialTime=now-age
        owner.evolution=M.evolution.new(owner,owner.initialTime)
      end
      local historical=owner._lastEnv or {}
      local env={windX=tonumber(wind and wind.x) or tonumber(cell.vx) or 1,
        windZ=tonumber(wind and wind.z) or tonumber(cell.vz) or 0,
        strength=tonumber(wind and wind.strength) or .45,
        humidity=tonumber(historical.humidity) or .65,
        convective=tonumber(historical.convective) or .75,
        crossHalf=math.max(20,tonumber(historical.crossHalf) or tonumber(cell.rz) or 300),
        alongHalf=math.max(20,tonumber(historical.alongHalf) or tonumber(cell.rx) or 300),
        cx=tonumber(cell.x) or 0,cz=tonumber(cell.z) or 0,
        lowTop=tonumber(historical.lowTop) or 210,
        stormTop=tonumber(historical.stormTop) or 790}
      owner._lastEnv=env
      owner.lastWorldSeen=now
      M.evolution.update(owner,now,env)
    end
  end
  -- The StormCell may have ended. Its already-separated wisps retain an
  -- independent world-owned lifespan; stop new emissions without terminating
  -- existing fragments or resetting their last known wind/height.
  for key,owner in pairs(M.ownerRecords) do
    if owner.worldOwned and not visited[key] then
      local e=owner.evolution
      if e and #e.fragments>0 then
        local last=owner._lastEnv or {}
        local env={}
        for k,v in pairs(last) do env[k]=v end
        env.emit=false
        M.evolution.update(owner,now,env)
      end
      if (not e or #e.fragments==0)
          and now-(tonumber(owner.lastWorldSeen) or now)>90 then
        M.ownerRecords[key]=nil
      end
    end
  end
end

-- Persistent source ages are relative to the weather world clock: game boots
-- may begin at t=0 again. Preserve all state required to resume old fragments.
local savedEvolutionKeys={'age','seed','baseWindX','baseWindZ','upperWindX',
  'upperWindZ','shearX','shearZ','phase','erosion','entrainment','humidity',
  'windX','windZ','nextEmission','emissions'}
-- S28: the last weather environment belongs to the world owner. Without
-- persisting it, an orphan resumes with default northward wind on cold reload.
local savedEnvKeys={'windX','windZ','strength','humidity','convective',
  'crossHalf','alongHalf','cx','cz','lowTop','stormTop'}
function M.persist()
  if not (V.mod and V.mod.save and V.mod.save.set) then return end
  local rows={}
  local keys={}
  for key,owner in pairs(M.ownerRecords) do
    if owner.worldOwned and owner.evolution then keys[#keys+1]=key end
  end
  table.sort(keys)
  for _,key in ipairs(keys) do
    local o=M.ownerRecords[key]
    local e=o.evolution
    local seenAgo=math.max(0,(tonumber(e.lastTime) or 0)-(tonumber(o.lastWorldSeen) or 0))
    local sourceAge=math.max(0,(tonumber(e.lastTime) or 0)-(tonumber(o.initialTime) or 0))
    local parts={key,o.field,o.yaw,o.scale,o.animOffset,sourceAge,seenAgo}
    for _,name in ipairs(savedEvolutionKeys) do parts[#parts+1]=tonumber(e[name]) or 0 end
    for _,f in ipairs(e.fragments or {}) do
      parts[#parts+1]=table.concat({f.x,f.y,f.z,f.age,f.life,f.size,f.serial,f.ice and 1 or 0},':')
    end
    -- S26: when a very long absence exceeds the bounded 8192-step catch-up,
    -- preserve the pending time explicitly. This extra tagged column is
    -- ignored by old S23 readers; new readers still accept old saves.
    parts[#parts+1]='@pending='..tostring(math.max(0,tonumber(e.catchupRemaining) or 0))
    local oldEnv=o._lastEnv
    if oldEnv then
      local savedEnv={}
      for _,name in ipairs(savedEnvKeys) do savedEnv[#savedEnv+1]=tostring(tonumber(oldEnv[name]) or 0) end
      parts[#parts+1]='@env='..table.concat(savedEnv,',')
    end
    rows[#rows+1]=table.concat(parts,'|')
  end
  V.mod.save:set('frontCbEvolutionS23',table.concat(rows,';'))
end
function M.restore(now)
  if not (V.mod and V.mod.save and V.mod.save.get) then return end
  now=tonumber(now) or 0
  local saved=V.mod.save:get('frontCbEvolutionS23',nil)
  -- S29: clearing an old playthrough's world-owned storms is mandatory when
  -- a new saved world is adopted in the SAME native process. This is only the
  -- private Fronts catalogue, never the ordinary 2D/3D weather state.
  for key,o in pairs(M.ownerRecords) do
    if o.worldOwned then M.ownerRecords[key]=nil end
  end
  if type(saved)~='string' or saved=='' then return end
  for row in saved:gmatch('[^;]+') do
    local parts={};for part in (row..'|'):gmatch('(.-)|') do parts[#parts+1]=part end
    local key=parts[1]
    if key and key:match('^%d+:%d+$') and #parts>=7+#savedEvolutionKeys then
      local o=M.getOwnerRecord(key,now)
      o.field=tonumber(parts[2]) or o.field
      o.yaw=tonumber(parts[3]) or o.yaw
      o.scale=tonumber(parts[4]) or o.scale
      o.animOffset=tonumber(parts[5]) or o.animOffset
      o.initialTime=now-(tonumber(parts[6]) or 0)
      o.lastWorldSeen=now-(tonumber(parts[7]) or 0)
      o.worldOwned=true
      local e=M.evolution.new(o,now)
      for i,name in ipairs(savedEvolutionKeys) do
        e[name]=tonumber(parts[7+i]) or e[name]
      end
      -- S26: retain unprocessed age through a save/reload instead of
      -- falsely marking the time as simulated. S23 rows without a pending
      -- marker are loaded with zero backlog (backward compatible).
      local pending=0
      for i=8+#savedEvolutionKeys,#parts do
        local n=parts[i] and parts[i]:match('^@pending=([%d%.eE%+%-]+)$')
        if n then pending=math.max(0,math.min(86400*365,tonumber(n) or 0)) end
      end
      e.catchupRemaining=pending
      e.lastTime=now-pending
      e.birthTime=e.lastTime-(tonumber(e.age) or 0)
      o.initialTime=o.initialTime-pending
      -- Old S23/S26 rows do not have @env. Preserve the restored wind
      -- direction from evolution rather than restarting every orphan north.
      local env={windX=tonumber(e.windX) or 0,windZ=tonumber(e.windZ) or 1,
        strength=.45,humidity=tonumber(e.humidity) or .65,convective=.7,
        crossHalf=300,alongHalf=300,cx=0,cz=0,lowTop=210,stormTop=790}
      for i=8+#savedEvolutionKeys,#parts do
        local raw=parts[i] and parts[i]:match('^@env=([%d%.,eE%+%-]+)$')
        if raw then
          local nums={}
          for v in raw:gmatch('[^,]+') do nums[#nums+1]=tonumber(v) end
          if #nums==#savedEnvKeys then
            local valid=true
            for j=1,#nums do if not nums[j] or nums[j]~=nums[j] or
              math.abs(nums[j])>100000000 then valid=false;break end end
            if valid then
              for j,name in ipairs(savedEnvKeys) do env[name]=nums[j] end
            end
          end
        end
      end
      o._lastEnv=env
      e.fragments={}
      for i=8+#savedEvolutionKeys,#parts do
        local values={};for v in (parts[i]..':'):gmatch('(.-):') do values[#values+1]=v end
        if #values==8 and #e.fragments<3 then
          e.fragments[#e.fragments+1]={x=tonumber(values[1]) or 0,
            y=tonumber(values[2]) or 0,z=tonumber(values[3]) or 0,
            age=tonumber(values[4]) or 0,life=tonumber(values[5]) or 1,
            size=tonumber(values[6]) or 0,serial=tonumber(values[7]) or 0,
            ice=tonumber(values[8])==1}
        end
      end
      o.evolution=e
    end
  end
end

function M.nextFrame()
  M.lastFrame=M.lastFrame+1
end
function M.trim()
  local n=0;local candidates={}
  for key,rec in pairs(M.cache) do
    n=n+1
    if rec.lastFrame<M.lastFrame then
      candidates[#candidates+1]={key=key,lastFrame=rec.lastFrame}
    end
  end
  if n<=M.maxResident then return 0 end
  table.sort(candidates,function(a,b) return a.lastFrame<b.lastFrame end)
  local nDelete=0
  for i=1,#candidates do
    if n<=M.maxResident then break end
    local key=candidates[i].key
    local c=M.cache[key]
    if c and c.image and c.image.release then pcall(c.image.release,c.image) end
    M.cache[key]=nil;n=n-1;nDelete=nDelete+1
  end
  return nDelete
end
return M
