-- S224 PRIVATE: explicit 3D bank anatomy and bounded optical ownership from REAL persistent world cloud descriptors.
-- Zero camera/orbit dependency. Not a global family AABB or independently alpha shaded tiles.
-- Shapes build a continuous R16F 3D material. Inactive unless QA explicit manual gate.
local V=...
local D=V.require('WorldCloudDensityS206R')
local abs,ceil,floor,max,min,sqrt=math.abs,math.ceil,math.floor,math.max,math.min,math.sqrt
local M={nx=48,ny=36,nz=48,entries={},frame=0,limit=10,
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
  for _,a in ipairs(r.members or {}) do
    local cid=hash(tostring(a.ix or 0)..':'..tostring(a.iz or 0)..':'..tostring(a._persistentKey or ''))
    local c={
      x=(tonumber(a.cx) or 0)-(tonumber(r.cx) or 0),
      y=(tonumber(a.cy) or 0)-(tonumber(r.cy) or 0),
      z=(tonumber(a.cz) or 0)-(tonumber(r.cz) or 0),
      rx=65+(tonumber(a.spanX) or 70)*.39,
      rz=62+(tonumber(a.spanZ) or 45)*.50,
      ry=52+(tonumber(a.spanY) or 50)*.43,
      seed=cid,pods={},plumes={},voids={}
    }
    local baseY=c.y-.65*c.ry
    -- Connected, unequally sized basal condensate cells instead of a ONE-OWNER ellipsoid.
    -- All centres/radii exist in the cloud's WORLD coordinate system, never camera space.
    for k=1,7 do
      local v=501+k*67
      local a0=6.283185307*unit(cid,v)
      local radius=.18+.67*math.sqrt(unit(cid,v+1))
      local horizontalX=math.cos(a0)*radius
      local horizontalZ=math.sin(a0)*radius
      local cell={
        x=c.x+horizontalX*c.rx*.75,
        y=baseY+(.10+.30*unit(cid,v+2))*c.ry,
        z=c.z+horizontalZ*c.rz*.72,
        rx=c.rx*(.32+.29*unit(cid,v+3)),
        ry=c.ry*(.28+.23*unit(cid,v+4)),
        rz=c.rz*(.33+.27*unit(cid,v+5)),
        twist=unit(cid,v+6)*6.283185307,
      }
      c.pods[k]=cell
    end
    -- Actual three-dimensional, branched updrafts. Each has 4 DIFFERENT spatial
    -- knots and 3 thick segments; no global horizontal roof or sky-spanning sheet.
    for k=1,6 do
      local salt=1501+k*109
      local startx=(unit(cid,salt)-.5)*1.22*c.rx
      local startz=(unit(cid,salt+1)-.5)*1.22*c.rz
      local rise=.70+.90*unit(cid,salt+2)
      local curveX=(unit(cid,salt+3)-.5)*c.rx*.72
      local curveZ=(unit(cid,salt+4)-.5)*c.rz*.78
      local profile={points={}, seed=salt}
      for j=0,3 do
        local t=j/3
        local ay=t*rise
        local x=c.x+startx + curveX*(t*t)+math.sin(t*5.1+k*1.76)*.13*c.rx*t
        local z=c.z+startz + curveZ*(t*t)+math.cos(t*4.7+k*1.12)*.15*c.rz*t
        local y=baseY + (0.13 + ay)*c.ry
        local scale=(1-.32*t)*(1+.23*math.sin(t*10.1+k*1.63))
        profile.points[j+1]={x=x,y=y,z=z,rx=c.rx*(.29+.16*unit(cid,salt+6))*scale,
          ry=c.ry*(.31+.13*unit(cid,salt+7))*scale,
          rz=c.rz*(.29+.18*unit(cid,salt+8))*scale}
      end
      c.plumes[k]=profile
    end
    -- Source-conditioned concave bays between updrafts, NOT detached clouds.
    for k=1,4 do
      local n=3061+k*93
      c.voids[k]={x=c.x+(unit(cid,n)-.5)*c.rx*1.7,
        y=baseY+(.55+.68*unit(cid,n+1))*c.ry,
        z=c.z+(unit(cid,n+2)-.5)*c.rz*1.75,
        rx=c.rx*(.20+.16*unit(cid,n+3)),
        ry=c.ry*(.23+.16*unit(cid,n+4)),
        rz=c.rz*(.20+.18*unit(cid,n+5))}
    end
    members[#members+1]=c
  end
  table.sort(members,function(a,b)if a.x~=b.x then return a.x<b.x end return a.z<b.z end)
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
-- S216 RESEARCH: non-card cloud *source anatomy*, not an opacity/noise retune.
-- Each world owner contributes a real deep basal root, asymmetrical growing
-- turrets, and attached meso lobes.  Only actual near neighbours connect.
-- Texture-aligned columns are sculpted with continuous 3-D material, and
-- all six physical bounds reach zero before the box faces.
function M.density(g,x,y,z,hx,hy,hz)
  if abs(x)>hx or abs(y)>hy or abs(z)>hz then return 0 end
  local noise=D.noise3
  local s=g.seed*.000037
  local wide=noise(x/109+s,y/101,z/98-s,s+9)
  local meso=noise(x/34-s,y/32,z/28+s,s+19)
  local edge=noise(x/15+s,y/13,z/13-s,s+43)
  local xw=x+(wide-.5)*23+(meso-.5)*11
  local yw=y+(wide-.5)*11+(meso-.5)*7
  local zw=z+(wide-.5)*21+(meso-.5)*8
  local body=0
  for _,c in ipairs(g.members) do
    local owner=0
    -- Actual 3D branching source support. Pods have independent xyz centers,
    -- tilt and radii; there is NO 2D xy envelope and NO collective top cutoff.
    for _,pod in ipairs(c.pods) do
      local dx=xw-pod.x;local dy=yw-pod.y;local dz=zw-pod.z
      local twist=(.12+.07*wide)*math.sin(pod.twist+dy/max(1,pod.ry)*2.4)
      local ux=(dx+dz*twist)/pod.rx
      local uy=(dy+dx*twist*.31)/pod.ry
      local uz=(dz-dx*twist)/pod.rz
      local d2=ux*ux+uy*uy+uz*uz
      local mass=(1-smooth(.39,1.47,d2))*(.86+.10*wide)
      owner=max(owner,mass)
    end
    -- Evolving condensate along tilted continuous segments; unlike S216 no
    -- single stretched ellipsoid is allowed to encapsulate the entire cloud.
    for _,plume in ipairs(c.plumes) do
      local pts=plume.points
      for k=1,#pts-1 do
        local a,b=pts[k],pts[k+1]
        local vx=b.x-a.x;local vy=b.y-a.y;local vz=b.z-a.z
        local t=clamp(((xw-a.x)*vx+(yw-a.y)*vy+(zw-a.z)*vz)/max(1,vx*vx+vy*vy+vz*vz),0,1)
        local px=a.x+t*vx;local py=a.y+t*vy;local pz=a.z+t*vz
        local rx=a.rx+(b.rx-a.rx)*t
        local ry=a.ry+(b.ry-a.ry)*t
        local rz=a.rz+(b.rz-a.rz)*t
        local xx=(xw-px)/max(5,rx)
        local yy=(yw-py)/max(5,ry)
        local zz=(zw-pz)/max(5,rz)
        local rr=xx*xx+yy*yy+zz*zz
        local plumeMass=(1-smooth(.30,1.48,rr))*(.91+.07*meso)
        owner=max(owner,plumeMass)
      end
    end
    -- Subtractive 3D air-gap carving creates concavity and crossed relief rather
    -- than the smooth circular outline obtained from a positive SDF union alone.
    local carve=0
    for _,v in ipairs(c.voids) do
      local dx=(xw-v.x)/max(1,v.rx)
      local dy=(yw-v.y)/max(1,v.ry)
      local dz=(zw-v.z)/max(1,v.rz)
      local d=dx*dx+dy*dy+dz*dz
      carve=max(carve,1-smooth(.10,1.24,d))
    end
    owner=max(0,owner-.27*carve)
    body=max(body,owner)
  end
  for _,link in ipairs(g.links) do
    local a,b=link.a,link.b
    local vx=b.x-a.x;local vz=b.z-a.z
    local t=clamp(((xw-a.x)*vx+(zw-a.z)*vz)/max(1,vx*vx+vz*vz),0,1)
    local px=a.x+t*vx;local pz=a.z+t*vz
    local side=sqrt((xw-px)^2+(zw-pz)^2)
    local centerY=(a.y+b.y)*.5-29+(wide-.5)*19
    local cross=1-smooth(18,56,side)
    local vertical=1-smooth(19,42,abs(yw-centerY))
    body=max(body,.64*cross*vertical)
  end
  -- Fine detail only modulates preexisting 3D structure; never adds an opacity
  -- floor beyond the authored scaffold or pretends noise creates cloud towers.
  local erosion=(wide-.5)*.095+(meso-.5)*.17+(edge-.5)*.11
  local rho=clamp((body-.106+erosion)*1.44,0,1)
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
  local out={tostring(r.key),tostring(floor(hx/24+.5)),tostring(floor(hy/24+.5)),tostring(floor(hz/24+.5)),'S224-branched-scaffold-v1'}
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
  if not M.stats.lastSample then M.stats.lastSample={key=key,occupied=occupied,thick=thick,mean=mean,n=M.nx*M.ny*M.nz,owners=#(r.members or {})} end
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
