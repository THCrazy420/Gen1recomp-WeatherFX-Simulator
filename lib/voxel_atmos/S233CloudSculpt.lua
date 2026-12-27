-- Weather FX S233 PRIVATE: improved separate small-cloud volumes; persistent-descriptor multi-lobe genuine 3D cumulus material.
-- Provenance: new isolated hypothesis derived from S206R WorldCloudDensity world-coordinate contract.
-- Geometry & GPU voxels are never camera-dependent; source owners are unchanged.
-- NEVER enable in public modes without paired Yellow/Crystal native GBA art+cost review.
local V=...
local abs,floor,max,min,sqrt,sin,cos,pi=math.abs,math.floor,math.max,math.min,math.sqrt,math.sin,math.cos,math.pi
local D=V.require('WorldCloudDensityS206R')
local M={nx=48,ny=40,nz=48,limit=12,entries={},frame=0,stats={uploads=0,cacheHits=0,misses=0,failures=0,zero=0,active=0,evictions=0}}
local function clamp(v,a,b) return max(a,min(b,v)) end
local function smooth(a,b,x) local t=clamp((x-a)/max(1e-7,b-a),0,1);return t*t*(3-2*t) end
local function key(c)
  return tostring(c.cloudID or c._persistentKey or c.id or ('lattice:'..tostring(c.ix or '')..':'..tostring(c.iz or '')..':'..tostring(c.subtype or '')))
end
local function hash(s)
  local v=5381
  for i=1,#s do v=(v*33+s:byte(i))%2147483647 end
  return v
end
local function unit(n,salt)
  return ((n*1103515245+salt*12345)%2147483647)/2147483647
end
-- Distinct bodies/turrets are FAMILY GENES, not stamped random spheres.
-- Per-cloud positions, lobe ages and genome remain stable across camera 360 and reload.
function M.prepare(c)
  local seed=hash(key(c))
  local n=6+floor(unit(seed,101)*4)
  local lobes={}
  for i=1,n do
    local a=2*pi*((i-1)/n+.27*unit(seed,i*193))
    local off=.18+.40*unit(seed,i*193+1)
    lobes[i]={
      x=cos(a)*off+.13*(unit(seed,i*193+2)-.5),
      z=sin(a)*off+.13*(unit(seed,i*193+3)-.5),
      radius=.27+.18*unit(seed,i*193+4),
      top=.35+.49*unit(seed,i*193+5),
      tiltX=.05+.17*(unit(seed,i*193+6)-.5),
      tiltZ=.04+.20*(unit(seed,i*193+7)-.5),
      rough=unit(seed,i*193+8),
    }
  end
  lobes[1].top=max(lobes[1].top,.77) -- asymmetric main tower
  -- S232: attached, physically bounded secondary bulges, including protruding
  -- crowns visible from the side and front. Not camera-facing sprites.
  local satellites={}
  for i,l in ipairs(lobes) do
    local salt=620+i*47
    local a=2*pi*(unit(seed,salt))
    local grow=.50+.35*unit(seed,salt+1)
    local layer=.60+.32*unit(seed,salt+2)
    satellites[#satellites+1]={
      x=l.x+cos(a)*l.radius*grow,
      z=l.z+sin(a)*l.radius*grow,
      y=-.72+(.72+l.top)*layer,
      rx=.18+.09*unit(seed,salt+3),
      ry=.17+.08*unit(seed,salt+4),
      rz=.19+.08*unit(seed,salt+5),
      weight=.88+.12*unit(seed,salt+6),
    }
  end
  return {key=key(c),seed=seed,lobes=lobes,satellites=satellites,
    noiseSeed=seed*.00017+4.2,
    spanX=max(18,tonumber(c.spanX) or 70),
    spanY=max(8,tonumber(c.spanY) or 30),
    spanZ=max(18,tonumber(c.spanZ) or 70)}
end
-- Coordinates normalized around a real cloud's own world descriptor. All 3 axes
-- influence shape. Small-scale erosion cannot turn one cloud into a rectangular tile.
function M.density(g,u,v,w)
  if abs(u)>1.03 or abs(v)>1.03 or abs(w)>1.03 then return 0 end
  local nw=D.noise3
  local s=g.noiseSeed
  -- Distort 3-D isosurfaces with persistent, correlated turbulent advection.
  local n0=nw(u*2.9+s,v*2.2,w*2.9-s,s)
  local n1=nw(u*6.8-s,w*6.1,v*5.7+s,s+13)
  local n2=nw(w*5.8,v*6.4+s,u*5.6,s+31)
  local du=(n0-.5)*.29+(n2-.5)*.09
  local dw=(n1-.5)*.22-(n0-.5)*.07
  local dy=(n2-.5)*.14
  local x,y,z=u+du,v+dy,w+dw
  -- S233: physical scalloped cloud underside, NOT a uniform horizontal plane.
  -- Raise peripheral basal air while retaining a denser uneven central throat;
  -- radial underside curvature and 3D turbulence are evaluated at the same
  -- true material XYZ for camera and sunlight probes. No camera-facing facets.
  local horiz=sqrt((x*.97)^2+(z*1.02)^2)
  local undersideR=smooth(.22,.94,horiz)
  local base=-.66 + .30*undersideR + .13*(n0-.5) + .065*(n1-.5)
  if y<base-.13 then return 0 end
  local root=(1-smooth(.27,.78,horiz)) * smooth(base-.105,base+.13,y)
    * (1-smooth(-.39,.065,y))
  local crown=0
  for i=1,#g.lobes do
    local l=g.lobes[i]
    local climb=clamp((y-base)/1.5,0,1)
    -- Shear means the actual 3-D tower sides are not vertical cylinders.
    local cx=l.x+l.tiltX*climb
    local cz=l.z+l.tiltZ*climb
    local capR=clamp(1.12-.26*climb+.11*sin(5.7*climb+i*2.1),.68,1.18)
    local xr=(x-cx)/(l.radius*capR)
    local zr=(z-cz)/(l.radius*(capR+.035))
    local radial=sqrt(xr*xr+zr*zr)
    -- Three-dimensional rippling increases with height but does not create
    -- repeated equal-radius spheres or vertically sliced pancake shelves.
    local plume=smooth(-.43,.31,y) * (1-smooth(.66,1.04,y))
    radial=radial*(1.0-.22*plume*(n1-.5)-.17*(n2-.5))
    local top=l.top+(.27+.12*l.rough)*(n0-.5)+.18*(n1-.5)
    local lobe=(1-smooth(.49,1.17,radial))*smooth(base-.10,base+.13,y)
      *(1-smooth(top-.31,top+.14,y))
    -- Attached lower throat connects each tower into the shared basal mass.
    local throat=(1-smooth(.46,1.30,radial))*smooth(base-.1,base+.1,y)
       *(1-smooth(-.14,.25,y))*.48
    crown=max(crown,max(lobe,throat))
  end
  -- S232 physical overlapped satellite lobes lift the previously flat roofs
  -- and sides. Bounded in the SAME world-space material that sun probes read.
  for _,b in ipairs(g.satellites) do
    local dx=(x-b.x)/max(.02,b.rx)
    local dy=(y-b.y)/max(.02,b.ry)
    local dz=(z-b.z)/max(.02,b.rz)
    local radius=sqrt(dx*dx+dy*dy+dz*dz)
    crown=max(crown,(1-smooth(.58,1.18,radius))*b.weight)
  end
  local core=max(root*.60,crown)
  -- Additional mesoscale 3D breakup raises/grows billow valleys selectively:
  -- it acts only on occupied density and cannot draw a screen-space border.
  local pocket=smooth(.43,.74,n1)*smooth(-.13,.63,y)
  local erosion=(n0-.5)*.33+(n1-.5)*.26+(n2-.5)*.12 - .095*pocket
  local d=clamp((core+erosion-.15)*1.55,0,1)
  -- Soft detached edge wisps belong to the same true volume; no separate quads.
  local fringe=clamp((core+.24*(n0-.5)-.030)*.36,0,.08)
  -- Continuous zero-density margin on ALL SIX FACES: the volume AABB can
  -- never clip a nonzero lobe into the giant quadrilateral artifact.
  local margin=max(abs(u),max(abs(v),abs(w)))
  local faceFade=1-smooth(.79,.995,margin)
  return clamp(max(d,fringe)*smooth(base-.10,base+.13,y)*faceFade,0,1)
end
local function byteHalf(v)
  v=clamp(v,0,1)
  if v<=0 then return 0,0 end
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
-- GPU UV origin is the physically bounded world-space volume box, not a billboard plane.
-- Actual dims come from S137's volume proxy and can vary between species.
function M.makeRaw(c,hx,hy,hz)
  local g=M.prepare(c)
  local nx,ny,nz=M.nx,M.ny,M.nz
  local rows,occupied={},0
  for iz=0,nz-1 do
    local z=(2*(iz+.5)/nz-1)*hz
    for iy=0,ny-1 do
      local y=(2*(iy+.5)/ny-1)*hy
      for ix=0,nx-1 do
        local x=(2*(ix+.5)/nx-1)*hx
        local d=M.density(g,x/max(1,hx),y/max(1,hy),z/max(1,hz))
        if d>.08 then occupied=occupied+1 end
        local lo,hi=byteHalf(d)
        rows[#rows+1]=string.char(lo,hi)
      end
    end
  end
  return table.concat(rows),occupied,g
end
local function signature(c,hx,hy,hz)
  local function round(n,d) return floor((tonumber(n) or 0)/d+.5) end
  -- Cloud translation and camera do not invalidate source geometry.
  -- Quantized dimension and cloud type/seed changes really do.
  return table.concat({key(c),round(hx,2),round(hy,2),round(hz,2),
    round(c.spanX,2),round(c.spanY,2),round(c.spanZ,2),tostring(c.subtype or ''),'S233-SCALLOPED-BASE-1'},':')
end
function M.get(c,hx,hy,hz,frame)
  M.frame=frame or (M.frame+1)
  local k=key(c);local sig=signature(c,hx,hy,hz)
  local entry=M.entries[k]
  if entry and entry.signature==sig and entry.image then
    entry.lastFrame=M.frame;M.stats.cacheHits=M.stats.cacheHits+1
    return entry.image,entry.occupied
  end
  local cat=V.require('FrontVolumeCatalog')
  if not(cat and cat.supports and cat.supports()) then
    M.stats.failures=M.stats.failures+1;return nil,'native GPU R16F volume unsupported'
  end
  local raw,occupied,g=M.makeRaw(c,hx,hy,hz)
  if occupied==0 then M.stats.zero=M.stats.zero+1;return nil,'zero voxels for '..k end
  local image,why=cat.unpackVolume(raw,M.nx,M.ny,M.nz)
  if not image then M.stats.failures=M.stats.failures+1;return nil,why or 'GPU source rejected' end
  M.entries[k]={image=image,lastFrame=M.frame,signature=sig,occupied=occupied}
  M.stats.uploads=M.stats.uploads+1;M.stats.active=M.stats.active+1
  return image,occupied
end
function M.trim(active)
  -- Visible distinct cloud IDs only. No eviction of in-flight textures mid draw.
  for k,entry in pairs(M.entries) do
    if not active[k] or (M.frame-(entry.lastFrame or 0))>4 then
      M.entries[k]=nil;M.stats.active=max(0,M.stats.active-1);M.stats.evictions=M.stats.evictions+1
    end
  end
end
M.key=key
return M
