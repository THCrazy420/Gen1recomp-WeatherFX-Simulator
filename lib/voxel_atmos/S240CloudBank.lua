-- S240 PRIVATE ROOTED CROWN / ENTRAINMENT ANATOMY A/B (derived from preserved S234) (protects S216 and S230) (separate S216 art preserved): explicit 3D bank anatomy and bounded optical ownership from REAL persistent world cloud descriptors.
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
  -- S231: genuine staggered 3D height/depth hierarchy. The root connects
  -- THREE towers per owner, with an irregular 3D cluster of lobes centered
  -- around the exposed rim and front/back shoulders of each tower.
  -- This alters the SURFACE/SILHOUETTE, not just the opacity of a flat plane.
  local towers,billows={},{}
  for _,c in ipairs(members) do
    for k=1,3 do
      local salt=301+k*97
      local u=unit(c.seed,salt)
      local v=unit(c.seed,salt+1)
      local tower={
        x=c.x+(u-.5)*c.rx*.95,
        z=c.z+(v-.5)*c.rz*1.09,
        base=c.y-c.ry*(.54+.13*unit(c.seed,salt+2)),
        top=c.y+c.ry*(.58+.48*unit(c.seed,salt+3)),
        rx=c.rx*(.31+.13*unit(c.seed,salt+4)),
        rz=c.rz*(.34+.12*unit(c.seed,salt+5)),
        tiltX=(unit(c.seed,salt+6)-.5)*c.rx*.23,
        tiltZ=(unit(c.seed,salt+7)-.5)*c.rz*.21,
        seed=c.seed+salt,
      }
      towers[#towers+1]=tower
      for j=1,5 do
        local bseed=tower.seed+j*59
        local phi=(j*2.3999632297 +unit(bseed,17)*1.70)
        local layer=.46+.51*unit(bseed,18)
        local radial=.55+.32*unit(bseed,19)
        local dx=math.cos(phi)*tower.rx*radial
        local dz=math.sin(phi)*tower.rz*radial
        local elevation=tower.base+(tower.top-tower.base)*layer
        billows[#billows+1]={
          x=tower.x+dx+tower.tiltX*layer,
          y=elevation,
          z=tower.z+dz+tower.tiltZ*layer,
          rx=tower.rx*(.42+.17*unit(bseed,20)),
          ry=(tower.top-tower.base)*(.11+.08*unit(bseed,21)),
          rz=tower.rz*(.43+.14*unit(bseed,22)),
          weight=.87+.13*unit(bseed,23),
          seed=bseed,
        }
      end
      -- S234: the previous 45 billows lived mostly INSIDE the parent towers.
      -- Give each physically owned tower two offset exterior grandchildren at
      -- unequal front/back depths, protruding across the actual 3D silhouette.
      -- These are still attached to the parent shaft, not floating spheres.
      for side=1,2 do
        local gseed=tower.seed+side*791
        local ang=(side==1 and -.33 or 2.76)+1.11*unit(gseed,37)
        local outward=.81+.23*unit(gseed,38)
        local level=.51+.28*unit(gseed,39)
        billows[#billows+1]={
          x=tower.x+math.cos(ang)*tower.rx*outward,
          y=tower.base+(tower.top-tower.base)*level,
          z=tower.z+math.sin(ang)*tower.rz*outward,
          rx=tower.rx*(.48+.13*unit(gseed,40)),
          ry=(tower.top-tower.base)*(.13+.065*unit(gseed,41)),
          rz=tower.rz*(.47+.10*unit(gseed,42)),
          weight=.91+.07*unit(gseed,43),
          seed=gseed,
        }
      end
    end
  end
  -- S240: Explicit parent-owned, 3D *crown* anatomy rather than unrelated
  -- spherical noise. Each plume has three deliberately unequal upper lobes
  -- rooted to its existing rising tower. Their centers are fully in world XYZ.
  -- The associated dry-air notches are NOT independent clouds or flat slices.
  local crowns,notches={},{}
  for _,t in ipairs(towers) do
    local ht=max(32,t.top-t.base)
    for j=1,3 do
      local bseed=t.seed+1301+j*179
      local phi=2.3999632297*j+unit(bseed,9)*.96
      local lift=(j==1 and .77 or (j==2 and .89 or 1.005))
        +(unit(bseed,10)-.5)*.080
      local spread=.46+.24*unit(bseed,11)
      local crx=t.rx*(.31+.17*unit(bseed,12))
      local cry=ht*(.11+.075*unit(bseed,13))
      local crz=t.rz*(.30+.18*unit(bseed,14))
      crowns[#crowns+1]={
        x=t.x+t.tiltX*lift+math.cos(phi)*t.rx*spread,
        y=t.base+ht*lift,
        z=t.z+t.tiltZ*lift+math.sin(phi)*t.rz*spread,
        rx=crx,ry=cry,rz=crz,seed=bseed,
      }
    end
    -- Tilted entrainment vents live in the skirt/shoulders of THIS tower.
    -- Narrowest near the physical mid-body; they open toward the outer flank
    -- and naturally terminate before the solid basal root. No periodic bands.
    for j=1,2 do
      local v=t.seed+2207+j*311
      local phi=unit(v,9)*6.28318530718
      local side=.67+.07*unit(v,10)
      local lift=.47+.20*unit(v,11)
      notches[#notches+1]={
        x=t.x+math.cos(phi)*t.rx*side+t.tiltX*lift,
        y=t.base+ht*lift,
        z=t.z+math.sin(phi)*t.rz*side+t.tiltZ*lift,
        rx=t.rx*(.28+.12*unit(v,12)),
        ry=ht*(.14+.06*unit(v,13)),
        rz=t.rz*(.31+.13*unit(v,14)),
        strength=.24+.14*unit(v,15),
      }
    end
  end
  local links={}
  for i=1,#members do for j=i+1,#members do
    local a,b=members[i],members[j]
    local dist=sqrt((a.x-b.x)^2+(a.z-b.z)^2)
    if dist<290 then links[#links+1]={a=a,b=b,extent=dist,seed=seed+i*51+j*17} end
  end end
  return {key=id,seed=seed,members=members,towers=towers,billows=billows,links=links,crowns=crowns,notches=notches}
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
  -- The low shared root is deliberately shallow and uneven. Keeping the S230
  -- broad constant-height root here washed the tower valleys into a flat band.
  for _,c in ipairs(g.members) do
    local dx=xw-c.x;local dz=zw-c.z
    local basalY=c.y-c.ry*.66
    local h=(yw-basalY)/max(1,c.ry)
    local radius=sqrt((dx/c.rx)^2+(dz/c.rz)^2)
    local lateral=1-smooth(.48,1.13,radius)
    local lower=smooth(-.08,.16,h)*(1-smooth(.22,.57,h))
    local basal=.73*lateral*lower
    body=max(body,basal)
  end
  -- Unequal cloud towers, physical front/back volumes with divergent height,
  -- yaw/depth, taper and lateral tilt, replacing repetitive stacked puff cards.
  for _,t in ipairs(g.towers) do
    local height=max(32,t.top-t.base)
    local v=(yw-t.base)/height
    local rise=clamp(v,0,1.35)
    local dx=xw-t.x-t.tiltX*rise
    local dz=zw-t.z-t.tiltZ*rise
    local neck=1-smooth(.65,1.12,sqrt((dx/(t.rx*1.06))^2+(dz/(t.rz*1.10))^2))
    local baseSupport=neck*smooth(-.13,.11,v)*(1-smooth(.39,.64,v))*.65
    local bulge=1.0+.17*math.sin(5.4*v+t.seed*.0025)-.20*rise*rise
    local r=sqrt((dx/max(12,t.rx*max(.60,bulge)))^2+
      (dz/max(12,t.rz*max(.60,bulge)))^2)
    local bodyT=(1-smooth(.48,1.12,r))*smooth(-.08,.19,v)
      *(1-smooth(.73,1.09,v))
    body=max(body,bodyT,baseSupport)
  end
  -- Attached secondary cauliflower billows. Each changes the true 3D outline
  -- from all view directions instead of adding only subpixel speckle.
  for _,b in ipairs(g.billows) do
    local dx=(xw-b.x)/max(8,b.rx)
    local dy=(yw-b.y)/max(8,b.ry)
    local dz=(zw-b.z)/max(8,b.rz)
    local r=sqrt(dx*dx+dy*dy+dz*dz)
    local lobe=(1-smooth(.55,1.20,r))*b.weight
    body=max(body,lobe)
  end
  -- S240 root-attached high-frequency SOLID lobe bodies. Narrow material
  -- transition is deliberate: detailed silhouette is carved by morphology,
  -- not manufactured by increasing global alpha or a screen-edge filter.
  -- The parent tower beneath each crown prevents floating puff balls.
  for _,b in ipairs(g.crowns) do
    local dx=(xw-b.x)/max(8,b.rx)
    local dy=(yw-b.y)/max(8,b.ry)
    local dz=(zw-b.z)/max(8,b.rz)
    local rr=sqrt(dx*dx+dy*dy+dz*dz)
    body=max(body,1.035*(1-smooth(.66,1.04,rr)))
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
  -- S231: remove bulk where separate bell-forms should show negative space.
  -- Three independent world-registered density bands: deep towers, 25-40 m
  -- concave billow seams, and gentle ~12 m skin variation. Carving is bounded
  -- to intermediate density, so attached root/tower cores do not pop away.
  local boundary=smooth(.10,.37,body)*(1-smooth(.77,.98,body))
  -- S234: expose real attached lobe boundaries: dry-air entrainment has
  -- stronger 3D volume variation at 20-45m than at 10m.  The prior noise
  -- amplitudes left a smooth, mist-filled interface between almost every
  -- lobe; selective inter-lobe valleys now resolve in FULL volume XYZ.
  local crack=(.53-meso)*(.37+.23*max(0,.56-wide))*boundary
  local emboss=(wide-.5)*.075+(meso-.5)*.31+(edge-.5)*.10
  local h=smooth(.12,.56,yw/max(1,hy))
  local dry=(1-smooth(.66,.91,body)) * smooth(.52,.79,meso)
  local pocket=.23*h*dry*smooth(.17,.42,body)
  -- S240: subtract physical dry-air passages that interrupt otherwise fused
  -- exterior lobes. Carve at the meso scale, taper smoothly, and leave the
  -- wet central shafts and connected bases; never detach a bank from its owner.
  local entrainment=0
  for _,v in ipairs(g.notches) do
    local xx=(xw-v.x)/max(8,v.rx)
    local yy=(yw-v.y)/max(8,v.ry)
    local zz=(zw-v.z)/max(8,v.rz)
    local rr=sqrt(xx*xx+yy*yy+zz*zz)
    entrainment=max(entrainment,v.strength*(1-smooth(.40,1.13,rr)))
  end
  local interLobe=smooth(.23,.56,body)*(1-smooth(.83,1.0,body))
  local rho=clamp((body-.163+emboss-crack-pocket-entrainment*interLobe)*1.86,0,1)
  -- S242 PRIVATE: density transfer on the SAME S240 sculpt, not a new cloud
  -- or an image-space sharpen. Retain 28% of the fine mist/filaments, gently
  -- steepen only the low/intermediate 3D material to expose inter-billow gaps.
  -- Dense rooted shafts and the outer conservative AABB fade remain intact.
  -- OFF is byte-equivalent to S240; the gate also participates in the cache key.
  if M._S242DefinitionTrial==true then
    rho=clamp(.28*rho+.72*smooth(.15,.83,rho),0,1)
  end
  local clipX=1-smooth(hx*.82,hx*.985,abs(x))
  local clipY=1-smooth(hy*.82,hy*.985,abs(y))
  local clipZ=1-smooth(hz*.82,hz*.985,abs(z))
  return rho*clipX*clipY*clipZ
end
function M.makeRaw(r,hx,hy,hz,nx,ny,nz)
  nx=nx or M.nx;ny=ny or M.ny;nz=nz or M.nz
  local g=prepare(r);local rows={};local occupied=0;local thick=0;local sum=0
  for iz=0,nz-1 do
    local z=(2*(iz+.5)/nz-1)*hz
    for iy=0,ny-1 do
      local y=(2*(iy+.5)/ny-1)*hy
      for ix=0,nx-1 do
        local x=(2*(ix+.5)/nx-1)*hx
        local d=M.density(g,x,y,z,hx,hy,hz)
        if d>.08 then occupied=occupied+1 end
        if d>.58 then thick=thick+1 end
        sum=sum+d
        local lo,hi=byteHalf(d)
        rows[#rows+1]=string.char(lo,hi)
      end
    end
  end
  return table.concat(rows),occupied,g,thick,sum/(nx*ny*nz)
end
local function signature(r,hx,hy,hz)
  -- Persistent bank shape is a cloud-genome checkpoint, not a rolling per-frame
  -- resample of advection. Dimension changes under 24 world units are handled
  -- by the moving volume transform without re-uploading every camera frame.
  local out={tostring(r.key),tostring(floor(hx/24+.5)),tostring(floor(hy/24+.5)),tostring(floor(hz/24+.5)),'S240-crown-notch-sculpt-v1'}
  for i,c in ipairs(r.members or {}) do
    out[#out+1]=tostring(c.ix)..','..tostring(c.iz)
  end
  return table.concat(out,':')
end
function M.get(r,hx,hy,hz,frame)
  M.frame=frame or M.frame+1
  local key=tostring(r.key)
  local nx,ny,nz=M.nx,M.ny,M.nz
  if M._S238AnisotropicOneOwnerTrial==true and
      tostring(M._S238AnisotropicOwnerKey)==key then
    -- Private PROOF ONLY. 128x48x96 improves XY-plane near-edge detail
    -- while retaining the original 48 vertical slices. One actual owner,
    -- not the global density catalogue; other 3D clouds are unchanged.
    nx,ny,nz=128,48,96
  end
  local sig=signature(r,hx,hy,hz)..':'..nx..':'..ny..':'..nz
    ..':s242='..(M._S242DefinitionTrial==true and 'defined' or 's240-original')
  -- S237: instrument the ACTUAL selected S234 density source. S231 is
  -- bypassed whenever S234 cavity geometry is enabled; log pitch here, not
  -- on a retired/unbound cache. Does not change any density, texel or shape.
  M.stats.measuredOwners=M.stats.measuredOwners or {}
  M.stats.lastMeasuredOwner={key=key,hx=hx,hy=hy,hz=hz,
    nx=nx,ny=ny,nz=nz,
    pitchX=2*hx/nx,pitchY=2*hy/ny,pitchZ=2*hz/nz,
    microScale=11,undersampledX=(2*hx/nx)*2>11,
    undersampledY=(2*hy/ny)*2>11,
    undersampledZ=(2*hz/nz)*2>12}
  M.stats.measuredOwners[key]=M.stats.lastMeasuredOwner
  local e=M.entries[key]
  if e and e.signature==sig and e.image then
    e.lastFrame=M.frame;M.stats.cacheHits=M.stats.cacheHits+1
    return e.image,e.occupied
  end
  local cat=V.require('FrontVolumeCatalog')
  if not(cat and cat.supports and cat.supports()) then
    M.stats.failures=M.stats.failures+1;return nil,'3D R16F unsupported'
  end
  local buildStart=os.clock()
  local raw,occupied,_,thick,mean=M.makeRaw(r,hx,hy,hz,nx,ny,nz)
  if occupied==0 then M.stats.empty=M.stats.empty+1;return nil,'empty group '..key end
  local image,why=cat.unpackVolume(raw,nx,ny,nz)
  if not image then M.stats.failures=M.stats.failures+1;return nil,why end
  M.entries[key]={image=image,signature=sig,occupied=occupied,thick=thick,mean=mean,lastFrame=M.frame}
  M.stats.lastBuildSeconds=os.clock()-buildStart
  M.stats.lastBuildOwner=key
  M.stats.lastBuildSize={nx,ny,nz}
  M.stats.uploads=M.stats.uploads+1
  if not M.stats.lastSample then M.stats.lastSample={key=key,occupied=occupied,thick=thick,mean=mean,n=nx*ny*nz,owners=#(r.members or {}),billows=#(prepare(r).billows),towers=#(prepare(r).towers),crowns=#(prepare(r).crowns),notches=#(prepare(r).notches)} end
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
