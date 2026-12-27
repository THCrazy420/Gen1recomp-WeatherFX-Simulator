-- Weather FX S193B PRIVATE / per-cloud 3D geometry cache invalidation.
-- OFF by default. Existing persistent descriptors are the ONLY cloud authority.
-- Each brick rasterizes distinct real descriptors, not a region-wide noise wallpaper.
-- No camera location/heading/pitch is read here. The 2D Weather mode is unaffected.
local V=...
local floor,max,min,abs,sqrt,sin,cos,pi=math.floor,math.max,math.min,math.abs,math.sqrt,math.sin,math.cos,math.pi
local M={cache={}, stats={groups=0,clouds=0,unique=0,uploads=0,failures=0,overBudget=0,
        cacheHits=0,byteBudget=0,activeVoxels=0,activeTotal=0,
        materialOnlyCacheHits=0,geometryInvalidations=0,
        zeroBricks=0,cloudsWithNoVoxels=0,auditFailures=0,emptyCacheHits=0}, maxGroups=16,grid=600,
        nx=48,ny=24,nz=48}
local function clamp(x,a,b) return max(a,min(b,x)) end
-- S197A: source-space detail tier only when manually enabled. No camera
-- resolution dependencies, no change to earlier experimental rollbacks.
-- 48x24x48 = 55,296 R16F cells, 64x32x64 = 131,072 (~2.37x).
local function syncDensityResolution()
  if M._S197FineVolumeTrial==true then
    M.nx,M.ny,M.nz=64,32,64
  else
    M.nx,M.ny,M.nz=48,24,48
  end
end

local function stableHash(x)
  x=tostring(x or '')
  local h=314159
  for i=1,#x do h=(h*131+x:byte(i))%2147483647 end
  return h
end
local function hashUnit(x,salt) return (stableHash(tostring(x)..':'..tostring(salt))%100000)/100000 end
local function cloudKey(c)
  return tostring(c.cloudID or c.id or c._persistentKey or
    ('lattice:'..tostring(c.ix or '')..':'..tostring(c.iz or '')..':'..tostring(c.subtype or '')))
end
M.cloudKey=cloudKey
local function q(v,step) return floor((tonumber(v) or 0)/step+0.5) end
local function byteHalf(v)
  v=clamp(v,0,1)
  if v<=0 then return 0,0 end
  -- Positive IEEE-754 half, no 5.3 string.pack dependency (host is LuaJIT).
  local mant,expo=math.frexp(v)
  local e=expo+14
  local bits
  if e<=0 then bits=floor(v*16777216+.5)
  else
    local fraction=floor((mant*2-1)*1024+.5)
    if fraction>=1024 then fraction=0;e=e+1 end
    bits=min(0x3c00,e*1024+fraction)
  end
  return bits%256,floor(bits/256)
end
M.byteHalf=byteHalf
local function finalizeGroup(g)
  local members=g.members
  table.sort(members,function(a,b) return cloudKey(a)<cloudKey(b) end)
  -- Geometry owns its own stable centroid. Fade/optical depth may vary every
  -- frame without shifting the voxel coordinate transform or the cache key.
  local geomW,gx,gy,gz=0,0,0,0
  local lowX,highX,lowY,highY,lowZ,highZ=1e30,-1e30,1e30,-1e30,1e30,-1e30
  local matW,optical,vis,coverage,phase=0,0,0,0,0
  for _,c in ipairs(members) do
    local cx,cy,cz=tonumber(c.cx) or 0,tonumber(c.cy) or 0,tonumber(c.cz) or 0
    local sx,sy,sz=max(18,tonumber(c.spanX) or 70),max(8,tonumber(c.spanY) or 24),max(18,tonumber(c.spanZ) or 45)
    geomW=geomW+1;gx=gx+cx;gy=gy+cy;gz=gz+cz
    lowX=min(lowX,cx-sx*.65);highX=max(highX,cx+sx*.65)
    lowY=min(lowY,cy-sy*.70);highY=max(highY,cy+sy*.70)
    lowZ=min(lowZ,cz-sz*.65);highZ=max(highZ,cz+sz*.65)
    -- Optical visibility is still independently updated from the live owner.
    local a=clamp(tonumber(c.fadeAlpha) or 1,.02,1)
    local depth=clamp(tonumber(c.opticalDepth) or .30,.08,1.2)
    local ww=a*(.5+.5*min(1,depth))
    matW=matW+ww;optical=optical+ww*depth;vis=vis+ww*a
    coverage=coverage+ww*clamp(tonumber(c._ambientCoverage) or .5,0,1)
    phase=phase+ww*(tonumber(c.phase) or 0)
  end
  if geomW<=0 or matW<=0 then return nil end
  local cx,cy,cz=gx/geomW,gy/geomW,gz/geomW
  local hx=clamp(max(cx-lowX,highX-cx)*1.07,82,1180)
  local hz=clamp(max(cz-lowZ,highZ-cz)*1.07,66,920)
  local hy=clamp((highY-lowY)*.56,14,54)
  g.n=#members;g.cx=cx;g.cy=cy;g.cz=cz;g.halfX=hx;g.halfZ=hz
  g.minY=cy-hy/(2*.56);g.maxY=cy+hy/(2*.56)
  g._s182Hy=hy
  g.w=matW;g.phase=phase;g.optical=optical/matW;g.visibility=vis/matW;g.coverage=coverage/matW
  g.rx,g.rz=g.gx,g.gz;g.salt=7817
  return g
end

function M.partition(r)
  if not (r and type(r.members)=='table') then return nil,'no source members' end
  local groups,map={},{}
  for _,c in ipairs(r.members) do
    if c and c._frontCloud~=true and tostring(c.cloudType or c.family or '')=='cirrus' then
      local gx=floor((tonumber(c.cx) or 0)/M.grid)
      local gz=floor((tonumber(c.cz) or 0)/M.grid)
      local key=tostring(gx)..':'..tostring(gz)
      local g=map[key]
      if not g then
        g={key='s182cirrus:'..key,gx=gx,gz=gz,front=false,mode=8,family='cirrus',members={}}
        map[key]=g;groups[#groups+1]=g
      end
      g.members[#g.members+1]=c
    end
  end
  if #groups<1 then return nil,'no cirrus' end
  if #groups>M.maxGroups then M.stats.overBudget=M.stats.overBudget+1;return nil,'more than '..tostring(M.maxGroups)..' spatial bricks' end
  table.sort(groups,function(a,b) if a.gx~=b.gx then return a.gx<b.gx end return a.gz<b.gz end)
  local ids,count={},0
  for _,g in ipairs(groups) do
    finalizeGroup(g)
    for _,c in ipairs(g.members) do ids[cloudKey(c)]=true;count=count+1 end
  end
  local unique=0;for _ in pairs(ids) do unique=unique+1 end
  M.stats.groups=#groups;M.stats.clouds=count;M.stats.unique=unique
  if unique~=count then return nil,'nonunique persistent cloud IDs in draw set' end
  return groups
end
local function signature(r)
  -- Deliberately excludes camera and screen state; includes source changes only.
  local parts={r.key, q(r.cx,4),q(r.cy,4),q(r.cz,4),q(r.halfX,4),q(r.halfZ,4),q(r._s182Hy,2)}
  if M._S197MorphologyTrial==true then parts[#parts+1]='S197-SPECIES-DETAIL-TRIAL-1'
  elseif M._S196MorphologyTrial==true then parts[#parts+1]='S196-3D-ANATOMY-TRIAL-1'
  elseif M._S195MorphologyRecoveryTrial==true then parts[#parts+1]='S195-RECONSTRUCTION-1' end
  if M._S197FineVolumeTrial==true then parts[#parts+1]='S197-VOLUME-64-32-64' end
  if M._S199ColumnOpticsTrial==true then parts[#parts+1]='S199-WORLD-COLUMN-v1' end
  for _,c in ipairs(r.members) do
    parts[#parts+1]=cloudKey(c)
    parts[#parts+1]=q(c.cx,4);parts[#parts+1]=q(c.cy,3);parts[#parts+1]=q(c.cz,4)
    parts[#parts+1]=q(c.spanX,4);parts[#parts+1]=q(c.spanY,2);parts[#parts+1]=q(c.spanZ,4)
    -- Source orientation changes the 3D mass. Lifecycle fade and optical
    -- values do not and must never trigger a density texture upload.
    parts[#parts+1]=q(c.angle,.01);parts[#parts+1]=tostring(c.subtype or '')
  end
  return table.concat(parts,':')
end
-- S193A: precompute immutable world-space morphology once per source descriptor.
-- This avoids repeating salted seed hashes in every density voxel. The
-- arithmetic at each voxel is unchanged from S184B (byte-exact regression).
local function precomputeCloud(c)
  local seed=cloudKey(c)
  local cx,cy,cz=tonumber(c.cx) or 0,tonumber(c.cy) or 0,tonumber(c.cz) or 0
  local spanX,spanY,spanZ=max(18,tonumber(c.spanX) or 70),max(8,tonumber(c.spanY) or 24),max(18,tonumber(c.spanZ) or 45)
  local subtype=tostring(c.subtype or 'fibratus')
  -- Stable world-owned descriptor orientation; never camera yaw/pitch.
  local a=2*pi*hashUnit(seed,1)+(tonumber(c.angle) or 0)
  local thick=(subtype=='spissatus' and .68) or (subtype=='floccus' and .61) or
    (subtype=='castellanus' and .53) or (subtype=='uncinus' and .44) or .36
  local nStrands=(subtype=='spissatus' and 4) or (subtype=='floccus' and 3) or 2
  local b={cx=cx,cy=cy,cz=cz,co=cos(a),si=sin(a),
    dx=max(14,spanX*.52),dz=max(7,spanZ*.46),dy=max(3,spanY*.42),
    curvature=(hashUnit(seed,2)*2-1)*.34,
    curvePhase=hashUnit(seed,4)*6.28,
    yBend=(hashUnit(seed,5)*2-1),
    airPeriod=3.4+hashUnit(seed,101)*5.3,
    airPhase=hashUnit(seed,102)*6.28,
    subtype=subtype,strands={}}
  for k=1,nStrands do
    b.strands[k]={
      hOff=(hashUnit(seed,12+k)-.5)*.83,
      cOff=(hashUnit(seed,20+k)-.5)*1.04,
      length=(.54+.42*hashUnit(seed,32+k)),
      period=3.1+hashUnit(seed,44+k)*2.5,
      uOffset=(hashUnit(seed,50+k)-.5)*.34,
      wavPhase=hashUnit(seed,60+k)*6.28,
      radius=(.42+.30*hashUnit(seed,70+k))*(thick/.5),
      taperDenom=(.18+.12*hashUnit(seed,80+k)),
      strength=(.72+.28*hashUnit(seed,92+k))}
  end
  return b
end
local function densityForPrepared(b,wx,wy,wz)
  local dx,dz=wx-b.cx,wz-b.cz
  local along=(dx*b.co+dz*b.si)/b.dx
  local cross=(-dx*b.si+dz*b.co)/b.dz
  local height=(wy-b.cy)/b.dy
  if abs(along)>1.5 or abs(cross)>2.2 or abs(height)>2.0 then return 0 end
  local curve=b.curvature*(along*along-.24)+.18*sin(along*2.0+b.curvePhase)
  local yBend=.22*(along+.25)*b.yBend
  local body=0
  for k=1,#b.strands do
    local s=b.strands[k]
    local u=along+s.uOffset
    local vx=cross-curve-s.cOff-.12*sin(u*s.period+s.wavPhase)
    local vy=height-yBend-s.hOff
    local radius=s.radius
    local taper=clamp((s.length-abs(u))/s.taperDenom,0,1)
    local d=sqrt((vx/radius)^2+(vy/max(.20,radius*.72))^2)
    local strand=clamp((1.18-d)*1.7,0,1)*taper
    if b.subtype=='uncinus' and k==1 then
      local hook=clamp(1-abs(u+.48)*2.5,0,1)
      strand=max(strand,clamp(1-sqrt(((vx-.42*hook)/(.30+radius*.4))^2+((vy-.27*hook)/(.28+radius*.4))^2),0,1)*hook)
    end
    body=max(body,strand*s.strength)
  end
  local air=sin(along*b.airPeriod+b.airPhase)
  local gap=clamp((air+.43)*1.8,0,1)
  -- The density volume stores geometry only. The live cloud shader applies
  -- material/lifecycle visibility once, allowing cheap frame-to-frame fading.
  return clamp(body*(.63+.37*gap),0,1)
end

function M.makeRaw(r)
  syncDensityResolution()
  local nx,ny,nz=M.nx,M.ny,M.nz
  local total=nx*ny*nz
  local pixels={}
  local audit=M._S184OccupancyAuditTrial==true and {} or nil
  local cx,cy,cz=r.cx,r.cy,r.cz
  local hx,hy,hz=r.halfX,r._s182Hy,r.halfZ
  local s197 = M._S197MorphologyTrial==true and V.require('CirrusMorphologyS197') or nil
  local s196 = not s197 and M._S196MorphologyTrial==true and V.require('CirrusMorphologyS196') or nil
  local s195 = not s197 and not s196 and M._S195MorphologyRecoveryTrial==true and V.require('CirrusMorphologyS195') or nil
  -- Scatter each distinct persistent descriptor into a bounded voxel box;
  -- neither N_cloud×N_ray_step nor a whole-bank periodic filler is executed.
  for _,c in ipairs(r.members) do
    local contributed=0
    local prepared=precomputeCloud(c)
    if s197 then prepared=s197.prepare(c,prepared,hashUnit,cloudKey)
    elseif s196 then prepared=s196.prepare(c,prepared,hashUnit,cloudKey)
    elseif s195 then prepared=s195.prepare(c,prepared,hashUnit,cloudKey) end
    local x,y,z=tonumber(c.cx) or 0,tonumber(c.cy) or 0,tonumber(c.cz) or 0
    local sx,sy,sz=max(18,tonumber(c.spanX) or 70),max(8,tonumber(c.spanY) or 24),max(18,tonumber(c.spanZ) or 45)
    local rad=max(sx,sz)*.98+8
    local loX=clamp(floor(((x-rad-cx)/hx*.5+.5)*nx)-1,0,nx-1)
    local hiX=clamp(floor(((x+rad-cx)/hx*.5+.5)*nx)+1,0,nx-1)
    local loY=clamp(floor(((y-sy*.93-cy)/hy*.5+.5)*ny)-1,0,ny-1)
    local hiY=clamp(floor(((y+sy*.93-cy)/hy*.5+.5)*ny)+1,0,ny-1)
    local loZ=clamp(floor(((z-rad-cz)/hz*.5+.5)*nz)-1,0,nz-1)
    local hiZ=clamp(floor(((z+rad-cz)/hz*.5+.5)*nz)+1,0,nz-1)
    for iz=loZ,hiZ do local wz=cz+((iz+.5)/nz*2-1)*hz
      for iy=loY,hiY do local wy=cy+((iy+.5)/ny*2-1)*hy
        for ix=loX,hiX do local wx=cx+((ix+.5)/nx*2-1)*hx
          local d=s197 and s197.density(prepared,wx,wy,wz) or
            (s196 and s196.density(prepared,wx,wy,wz) or
            (s195 and s195.density(prepared,wx,wy,wz) or densityForPrepared(prepared,wx,wy,wz)))
          if d>.015 then
            local idx=((iz*ny+iy)*nx+ix)+1
            pixels[idx]=max(pixels[idx] or 0,d)
            contributed=contributed+1
          end
        end
      end
    end
    if audit then audit[cloudKey(c)]=contributed end
  end
  -- S199: the cloud OWNED 3D source determines its own reference integral.
  -- Convert each axial voxel column to world-space density*length, then use
  -- the 80th percentile positive column (no empty sky dilution). Averaging
  -- X/Y/Z references defines one stable geometry-owned extinction scale,
  -- rather than re-normalizing visibility each time a player turns the camera.
  -- This is computed only in the isolated column-optics trial.
  local columnsX,columnsY,columnsZ=nil,nil,nil
  if M._S199ColumnOpticsTrial==true then
    columnsX,columnsY,columnsZ={},{},{}
  end
  local dxWorld,dyWorld,dzWorld=(2*hx)/nx,(2*hy)/ny,(2*hz)/nz
  local rows={}
  local active=0
  for i=1,total do
    local d=pixels[i] or 0
    if d>.08 then active=active+1 end
    if columnsX and d>0.015 then
      local offset=i-1
      local ix=offset%nx
      local iy=floor(offset/nx)%ny
      local iz=floor(offset/(nx*ny))
      local xKey=iz*ny+iy+1
      local yKey=iz*nx+ix+1
      local zKey=iy*nx+ix+1
      columnsX[xKey]=(columnsX[xKey] or 0)+d*dxWorld
      columnsY[yKey]=(columnsY[yKey] or 0)+d*dyWorld
      columnsZ[zKey]=(columnsZ[zKey] or 0)+d*dzWorld
    end
    local a,b=byteHalf(d)
    rows[i]=string.char(a,b)
  end
  local columnReference=nil
  if columnsX then
    local function positiveP80(values)
      local v={}
      for _,c in pairs(values) do if c>0.001 then v[#v+1]=c end end
      if #v==0 then return 0 end
      table.sort(v)
      return v[min(#v,max(1,floor(#v*.80+0.5)))]
    end
    columnReference=(positiveP80(columnsX)+positiveP80(columnsY)+positiveP80(columnsZ))/3
  end
  return table.concat(rows),active,audit,columnReference
end
function M.texture(r,now)
  syncDensityResolution()
  local sig=signature(r)
  local prior=M.cache[r.key]
  if prior and prior.signature==sig then
    prior.lastFrame=now or 0
    local materialSignature=table.concat({q(r.visibility,.01),q(r.optical,.01),q(r.coverage,.01),q(r.phase,.01)},':')
    if prior.materialSignature and materialSignature~=prior.materialSignature then
      M.stats.materialOnlyCacheHits=M.stats.materialOnlyCacheHits+1
    end
    prior.materialSignature=materialSignature
    if prior.empty then
      -- S184 negative cache stops repeated generation of invisible source
      -- on every native frame. Re-evaluate when a descriptor changes.
      M.stats.emptyCacheHits=M.stats.emptyCacheHits+1
      return nil,'cached empty source-conditioned cloud brick: '..tostring(r.key)
    end
    if prior.image then M.stats.cacheHits=M.stats.cacheHits+1;return prior.image end
  end
  if prior and prior.signature~=sig then M.stats.geometryInvalidations=M.stats.geometryInvalidations+1 end
  local cat=V.require('FrontVolumeCatalog')
  if not(cat and cat.supports and cat.supports()) then return nil,'no volume texture support' end
  local raw,active,audit,columnReference=M.makeRaw(r)
  if audit then
    local missing=0
    for _,n in pairs(audit) do if n==0 then missing=missing+1 end end
    M.stats.cloudsWithNoVoxels=M.stats.cloudsWithNoVoxels+missing
  end
  -- Empty GPU region veto is not conditional on the QA audit switch.
  if active==0 then
    M.stats.zeroBricks=M.stats.zeroBricks+1
    if audit then M.stats.auditFailures=M.stats.auditFailures+1 end
    M.cache[r.key]={empty=true,signature=sig,lastFrame=now or 0,active=0,ids={},
      materialSignature=table.concat({q(r.visibility,.01),q(r.optical,.01),q(r.coverage,.01),q(r.phase,.01)},':')}
    for _,c in ipairs(r.members) do M.cache[r.key].ids[#M.cache[r.key].ids+1]=cloudKey(c) end
    return nil,'empty source-conditioned cloud brick: '..tostring(r.key)
  end
  if #raw~=M.nx*M.ny*M.nz*2 then return nil,'wrong density payload size' end
  local img,err=cat.unpackVolume(raw,M.nx,M.ny,M.nz)
  if not img then M.stats.failures=M.stats.failures+1;return nil,err or 'GPU volume upload failed' end
  M.cache[r.key]={image=img,signature=sig,lastFrame=now or 0,active=active,
    columnReference=columnReference,
    audit=audit,ids={},
    materialSignature=table.concat({q(r.visibility,.01),q(r.optical,.01),q(r.coverage,.01),q(r.phase,.01)},':')}
  for _,c in ipairs(r.members) do M.cache[r.key].ids[#M.cache[r.key].ids+1]=cloudKey(c) end
  M.stats.uploads=M.stats.uploads+1;M.stats.activeVoxels=active
  local activeTotal=0
  for _,entry in pairs(M.cache) do activeTotal=activeTotal+(entry.active or 0) end
  M.stats.activeTotal=activeTotal
  M.stats.byteBudget=M.nx*M.ny*M.nz*2*M.maxGroups
  return img
end
function M.trim(live)
  for key in pairs(M.cache) do if not live[key] then M.cache[key]=nil end end
  if M._S184OccupancyAuditTrial then
    local total=0
    for _,entry in pairs(M.cache) do total=total+(entry.active or 0) end
    M.stats.activeTotal=total
  end
end
return M
