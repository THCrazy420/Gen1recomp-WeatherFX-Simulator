-- S230 PRIVATE MORPHOLOGY TRIAL (separate S216 art preserved): explicit 3D bank anatomy and bounded optical ownership from REAL persistent world cloud descriptors.
-- Zero camera/orbit dependency. Not a global family AABB or independently alpha shaded tiles.
-- Shapes build a continuous R16F 3D material. Inactive unless QA explicit manual gate.
local V=...
local D=V.require('WorldCloudDensityS206R')
local abs,ceil,floor,max,min,sqrt=math.abs,math.ceil,math.floor,math.max,math.min,math.sqrt
local M={nx=64,ny=48,nz=64,entries={},frame=0,limit=10,
  stats={uploads=0,cacheHits=0,failures=0,evictions=0,active=0,empty=0}}
local function clamp(v,a,b)return max(a,min(b,v)) end
local function smooth(a,b,x)local t=clamp((x-a)/max(.00001,b-a),0,1);return t*t*(3-2*t) end
local function byteHalf(v)
  v=clamp(v,0,1)
  if v<=0 then return 0,0 end
  local m,e=math.frexp(v);e=e+14
  local bits
  if e<=0 then bits=floor(v*16777216+.5)
  else local f=floor((m*2-1)*1024+.5);if f>=1024 then f=0;e=e+1 end
    bits=min(15360,e*1024+f)
  end
  return bits%256,floor(bits/256)
end
local function hash(s)
  local h=5381
  for i=1,#s do h=(h*33+s:byte(i))%2147483647 end
  return h
end
local function unit(seed,salt)
  return ((seed*1103515245+salt*12345)%2147483647)/2147483647
end
local function prepare(r)
  local id=tostring(r.key or 'unidentified')
  local seed=hash(id)
  local members={}
  for i,c in ipairs(r.members or {}) do
    local cid=hash(tostring(c.ix or 0)..':'..tostring(c.iz or 0)..':'..tostring(c._persistentKey or ''))
    members[#members+1]={
      x=(tonumber(c.cx) or 0)-(tonumber(r.cx) or 0),
      y=(tonumber(c.cy) or 0)-(tonumber(r.cy) or 0),
      z=(tonumber(c.cz) or 0)-(tonumber(r.cz) or 0),
      rx=65+(tonumber(c.spanX) or 70)*.39,
      rz=62+(tonumber(c.spanZ) or 45)*.50,
      ry=52+(tonumber(c.spanY) or 50)*.43,
      seed=cid,
      shoulder=unit(cid,31),tower=unit(cid,32),tilt=unit(cid,33),
    }
  end
  -- Caller supplies the same world-lattice residents independent of view direction.
  table.sort(members,function(a,b)
    if a.x~=b.x then return a.x<b.x end
    return a.z<b.z
  end)
  -- S230: each physical owner grows a family of SEVEN deliberately non-uniform
  -- attached cauliflower lobes, all registered to its persistent lattice ID.
  -- The lobe grammar is a 3D field, not a chain of scene quads or decals.
  local billows={}
  for _,c in ipairs(members) do
    for k=1,7 do
      local seed=c.seed; local salt=480+k*29
      local around=(k*.997+unit(seed,salt)*.9)*2.39996323
      local ring=.22+.41*unit(seed,salt+1)
      local yFrac=.30+.64*unit(seed,salt+2)
      local radius=.16+.11*unit(seed,salt+3)
      -- Attached to broad owner root/towers, not arbitrarily placed floating spheres.
      billows[#billows+1]={
        x=c.x+math.cos(around)*c.rx*ring,
        y=c.y-c.ry*.55+c.ry*yFrac,
        z=c.z+math.sin(around)*c.rz*ring,
        rx=c.rx*(radius+.025),
        ry=c.ry*(.17+.17*unit(seed,salt+4)),
        rz=c.rz*(radius+.020),
        weight=.81+.16*unit(seed,salt+5),
        seed=seed+salt,
      }
    end
  end
  local links={}
  for i=1,#members do for j=i+1,#members do
    local a,b=members[i],members[j]
    local dist=sqrt((a.x-b.x)^2+(a.z-b.z)^2)
    if dist<290 then links[#links+1]={a=a,b=b,extent=dist,seed=seed+i*51+j*17} end
  end end
  return {key=id,seed=seed,members=members,billows=billows,links=links}
end
-- wp coordinates are LOCAL world units; each source cloud contributes asymmetric
-- billows to one connected mass. Bridges lie between EXISTING neighboring owners,
-- and never create a giant global bank spanning unrelated distant weather cells.
-- S216 RESEARCH: non-card cloud *source anatomy*, not an opacity/noise retune.
-- Each world owner contributes a real deep basal root, asymmetrical growing
-- turrets, and attached meso lobes.  Only actual near neighbours connect.
-- Texture-aligned columns are sculpted with continuous 3-D material, and
-- all six physical bounds reach zero before the box faces.
function M.density(g,x,y,z,hx,hy,hz)
  if abs(x)>hx or abs(y)>hy or abs(z)>hz then return 0 end
  local noise=D.noise3
  local s=g.seed*.000037
  local wide=noise(x/101+s,y/79,z/97-s,s+9)
  local meso=noise(x/29-s,y/24,z/31+s,s+19)
  local edge=noise(x/11+s,y/11,z/12-s,s+43)
  -- Domain warp is an advected, world-tied sculpt, never a screen card.
  local xw=x+(wide-.5)*21+(meso-.5)*9
  local yw=y+(wide-.5)*10+(meso-.5)*7
  local zw=z+(wide-.5)*19+(edge-.5)*3
  local body=0
  for _,c in ipairs(g.members) do
    local dx=xw-c.x;local dz=zw-c.z
    local basalY=c.y-c.ry*.65
    local h=(yw-basalY)/max(1,c.ry)
    local radius=sqrt((dx/c.rx)^2+(dz/c.rz)^2)
    local root=(1-smooth(.48,1.13,radius))*smooth(-.18,.13,h)
      *(1-smooth(.49,.86,h))
    -- The basal mass is much fuller than S209's translucent distant shoulder.
    -- It is *not* an added alpha floor outside actual cloud source support.
    local owner=max(0,root*.79)
    for k=1,3 do
      local seed=c.seed;local salt=k*89
      local ox=(unit(seed,salt)-.5)*c.rx*.87
      local oz=(unit(seed,salt+1)-.5)*c.rz*.95
      local rise=.76+.49*unit(seed,salt+2)
      local slender=.41+.20*unit(seed,salt+3)
      local tilt=(unit(seed,salt+4)-.5)*.43
      local lean=tilt*clamp(h,0,1.8)*c.rx
      local rr=sqrt(((dx-ox-lean)/(max(8,c.rx*slender)))^2+
        ((dz-oz+lean*.36)/(max(8,c.rz*(slender+.045))))^2)
      local slenderH=clamp(h/max(.01,rise),0,2.2)
      local taper=1+.18*slenderH-.27*slenderH*slenderH
      local crown=(1-smooth(.36,1.12,rr/max(.58,taper)))
        *smooth(.04,.28,h)*(1-smooth(rise*.74,rise*1.12,h))
      -- Every turret has a broad lower throat connecting it to one root.
      local throat=(1-smooth(.54,1.32,rr))
        *smooth(-.09,.16,h)*(1-smooth(.36,.64,h))*.63
      owner=max(owner,crown,throat)
    end
    body=max(body,owner)
  end
  -- S230: the mesoscale second silhouette lives INSIDE the same real 3-D
  -- density material. Single tilted ellipsoids are intentionally unequal and
  -- inherit parent world IDs. Occupied peaks connect via their parent's root.
  for _,b in ipairs(g.billows) do
    local dx=(xw-b.x)/max(7,b.rx)
    local dy=(yw-b.y)/max(7,b.ry)
    local dz=(zw-b.z)/max(7,b.rz)
    local r=sqrt(dx*dx+dy*dy+dz*dz)
    local lobe=(1-smooth(.53,1.18,r))*b.weight
    body=max(body,lobe)
  end
  -- Sparse horizontal bridges connect only real nearby source organisms.
  -- No full-sky average field and no uniformly level bank roof.
  for _,link in ipairs(g.links) do
    local a,b=link.a,link.b
    local vx=b.x-a.x;local vz=b.z-a.z
    local t=clamp(((xw-a.x)*vx+(zw-a.z)*vz)/max(1,vx*vx+vz*vz),0,1)
    local px=a.x+t*vx;local pz=a.z+t*vz
    local side=sqrt((xw-px)^2+(zw-pz)^2)
    local centerY=(a.y+b.y)*.5-25+(wide-.5)*15
    local cross=1-smooth(24,68,side)
    local vertical=1-smooth(23,49,abs(yw-centerY))
    body=max(body,.73*cross*vertical)
  end
  -- Erode the common boundary using physical 3-D meso and micro relief.
  -- Densities inside connected roots remain strongly structured and dense.
  -- S230: independent nested cloud-density scales: 150 m coherent mass,
  -- 35 m billow valleys, 12 m skin. The strongest carving is applied only to
  -- intermediate-density material, preserving connected thick-root cores.
  local erosion=(wide-.5)*.10+(meso-.5)*.35+(edge-.5)*.17
  local erodible=smooth(.10,.43,body)*(1-smooth(.78,1.04,body))
  local valley=(.49-meso)*.22*erodible
  local rho=clamp((body-.139+erosion-valley)*1.47,0,1)
  local clipX=1-smooth(hx*.82,hx*.985,abs(x))
  local clipY=1-smooth(hy*.82,hy*.985,abs(y))
  local clipZ=1-smooth(hz*.82,hz*.985,abs(z))
  return rho*clipX*clipY*clipZ
end
function M.makeRaw(r,hx,hy,hz)
  local g=prepare(r);local rows={};local occupied=0;local thick=0;local sum=0
  for iz=0,M.nz-1 do
    local z=(2*(iz+.5)/M.nz-1)*hz
    for iy=0,M.ny-1 do
      local y=(2*(iy+.5)/M.ny-1)*hy
      for ix=0,M.nx-1 do
        local x=(2*(ix+.5)/M.nx-1)*hx
        local d=M.density(g,x,y,z,hx,hy,hz)
        if d>.08 then occupied=occupied+1 end
        if d>.58 then thick=thick+1 end
        sum=sum+d
        local lo,hi=byteHalf(d)
        rows[#rows+1]=string.char(lo,hi)
      end
    end
  end
  return table.concat(rows),occupied,g,thick,sum/(M.nx*M.ny*M.nz)
end
local function signature(r,hx,hy,hz)
  -- Persistent bank shape is a cloud-genome checkpoint, not a rolling per-frame
  -- resample of advection. Dimension changes under 24 world units are handled
  -- by the moving volume transform without re-uploading every camera frame.
  local out={tostring(r.key),tostring(floor(hx/24+.5)),tostring(floor(hy/24+.5)),tostring(floor(hz/24+.5)),'S230-multi-lobe-v1'}
  for i,c in ipairs(r.members or {}) do
    out[#out+1]=tostring(c.ix)..','..tostring(c.iz)
  end
  return table.concat(out,':')
end
function M.get(r,hx,hy,hz,frame)
  M.frame=frame or M.frame+1
  local key=tostring(r.key);local sig=signature(r,hx,hy,hz)
  local e=M.entries[key]
  if e and e.signature==sig and e.image then
    e.lastFrame=M.frame;M.stats.cacheHits=M.stats.cacheHits+1
    return e.image,e.occupied
  end
  local cat=V.require('FrontVolumeCatalog')
  if not(cat and cat.supports and cat.supports()) then
    M.stats.failures=M.stats.failures+1;return nil,'3D R16F unsupported'
  end
  local raw,occupied,_,thick,mean=M.makeRaw(r,hx,hy,hz)
  if occupied==0 then M.stats.empty=M.stats.empty+1;return nil,'empty group '..key end
  local image,why=cat.unpackVolume(raw,M.nx,M.ny,M.nz)
  if not image then M.stats.failures=M.stats.failures+1;return nil,why end
  M.entries[key]={image=image,signature=sig,occupied=occupied,thick=thick,mean=mean,lastFrame=M.frame}
  M.stats.uploads=M.stats.uploads+1
  if not M.stats.lastSample then M.stats.lastSample={key=key,occupied=occupied,thick=thick,mean=mean,n=M.nx*M.ny*M.nz,owners=#(r.members or {}),billows=#(prepare(r).billows)} end
  return image,occupied
end
function M.trim(active)
  local n=0
  for key,e in pairs(M.entries) do
    if not active[key] or M.frame-e.lastFrame>4 then
      M.entries[key]=nil;M.stats.evictions=M.stats.evictions+1
    else n=n+1 end
  end
  M.stats.active=n
end
return M
