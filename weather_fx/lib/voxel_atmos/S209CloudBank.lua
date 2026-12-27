-- S210 PRIVATE: coherent regional Cumulus mass from REAL persistent world cloud descriptors.
-- Zero camera/orbit dependency. Not a global family AABB or independently alpha shaded tiles.
-- Shapes build a continuous R16F 3D material. Inactive unless QA explicit manual gate.
local V=...
local D=V.require('WorldCloudDensityS206R')
local abs,ceil,floor,max,min,sqrt=math.abs,math.ceil,math.floor,math.max,math.min,math.sqrt
local M={nx=48,ny=32,nz=48,entries={},frame=0,limit=10,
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
  local links={}
  for i=1,#members do for j=i+1,#members do
    local a,b=members[i],members[j]
    local dist=sqrt((a.x-b.x)^2+(a.z-b.z)^2)
    if dist<290 then links[#links+1]={a=a,b=b,extent=dist,seed=seed+i*51+j*17} end
  end end
  return {key=id,seed=seed,members=members,links=links}
end
-- wp coordinates are LOCAL world units; each source cloud contributes asymmetric
-- billows to one connected mass. Bridges lie between EXISTING neighboring owners,
-- and never create a giant global bank spanning unrelated distant weather cells.
function M.density(g,x,y,z,hx,hy,hz)
  if abs(x)>hx or abs(y)>hy or abs(z)>hz then return 0 end
  local noise=D.noise3
  local wx=x+g.seed*.000037;local wz=z-g.seed*.000041
  local large=noise(wx/87,y/59,wz/89,g.seed*.00017)
  local medium=noise(wx/33,y/31,wz/34,g.seed*.00017+12)
  local fine=noise(wx/15,y/15,wz/16,g.seed*.00017+37)
  -- Linked features, irregular at three physical spatial frequencies.
  local warpX=(large-.5)*18+(medium-.5)*11
  local warpZ=(medium-.5)*15+(fine-.5)*5
  local warpY=(large-.5)*13+(medium-.5)*6
  local xw,yw,zw=x+warpX,y+warpY,z+warpZ
  local source,roots=0,0
  for _,c in ipairs(g.members) do
    local dx=(xw-c.x)/c.rx
    local dz=(zw-c.z)/c.rz
    local alt=(yw-c.y)/c.ry
    -- Each original resident contributes a broad asymmetric lower shoulder,
    -- a taller tower and fine attached secondary lobes (not unrelated balls).
    local radial=sqrt(dx*dx+dz*dz)
    local base=(1-smooth(.50,1.16,radial))
      *smooth(-.98,-.75,alt)*(1-smooth(.08,.90,alt))
    local lean=.22*(c.tilt-.5)*smooth(-.35,1.1,alt)
    local upperR=sqrt((dx-lean)*(dx-lean)*1.06+dz*dz*.94)
    local towerTop=.85+.50*c.tower+.15*(medium-.5)
    local tower=(1-smooth(.25,.91,upperR))
      *smooth(-.75,-.38,alt)*(1-smooth(towerTop-.42,towerTop+.12,alt))
    local shoulderX=dx-(c.shoulder-.5)*.75
    local shoulder=sqrt(shoulderX*shoulderX+dz*dz)
    local side=(1-smooth(.25,.85,shoulder))
      *smooth(-.67,-.31,alt)*(1-smooth(.08,.53,alt))*.82
    local d=max(base*.81,max(tower,side))
    source=max(source,d)
  end
  for _,link in ipairs(g.links) do
    local a,b=link.a,link.b
    local qx=b.x-a.x;local qz=b.z-a.z
    local t=clamp(((xw-a.x)*qx+(zw-a.z)*qz)/max(1,qx*qx+qz*qz),0,1)
    local cx=a.x+t*qx;local cz=a.z+t*qz
    local dist=sqrt((xw-cx)^2+(zw-cz)^2)
    -- Low, eroded interconnecting condensate is intermittent, with a variable
    -- roof; this avoids rows of independent mushrooms and uniform ribbons.
    local ymid=a.y+(b.y-a.y)*t-21+7*(large-.5)
    local corridor=(1-smooth(39,89,dist))
      *(1-smooth(28,69,abs(yw-ymid)))
      *(0.63+0.16*medium)
    roots=max(roots,corridor)
  end
  -- Union is physically contiguous but does not simply add opacity per member.
  local body=max(source,roots)
  local detail=(medium-.5)*.24+(fine-.5)*.12+(large-.5)*.13
  local density=clamp((body+detail-.11)*1.32,0,1)
  -- All six bounds are EMPTY well before sampling edges: no box-shaped slab.
  local fx=1-smooth(hx*.82,hx*.995,abs(x))
  local fy=1-smooth(hy*.82,hy*.995,abs(y))
  local fz=1-smooth(hz*.82,hz*.995,abs(z))
  return density*fx*fy*fz
end
function M.makeRaw(r,hx,hy,hz)
  local g=prepare(r);local rows={};local occupied=0
  for iz=0,M.nz-1 do
    local z=(2*(iz+.5)/M.nz-1)*hz
    for iy=0,M.ny-1 do
      local y=(2*(iy+.5)/M.ny-1)*hy
      for ix=0,M.nx-1 do
        local x=(2*(ix+.5)/M.nx-1)*hx
        local d=M.density(g,x,y,z,hx,hy,hz)
        if d>.08 then occupied=occupied+1 end
        local lo,hi=byteHalf(d)
        rows[#rows+1]=string.char(lo,hi)
      end
    end
  end
  return table.concat(rows),occupied,g
end
local function signature(r,hx,hy,hz)
  -- Persistent bank shape is a cloud-genome checkpoint, not a rolling per-frame
  -- resample of advection. Dimension changes under 24 world units are handled
  -- by the moving volume transform without re-uploading every camera frame.
  local out={tostring(r.key),tostring(floor(hx/24+.5)),tostring(floor(hy/24+.5)),tostring(floor(hz/24+.5)),'S210-v1'}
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
  local raw,occupied=M.makeRaw(r,hx,hy,hz)
  if occupied==0 then M.stats.empty=M.stats.empty+1;return nil,'empty group '..key end
  local image,why=cat.unpackVolume(raw,M.nx,M.ny,M.nz)
  if not image then M.stats.failures=M.stats.failures+1;return nil,why end
  M.entries[key]={image=image,signature=sig,occupied=occupied,lastFrame=M.frame}
  M.stats.uploads=M.stats.uploads+1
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
