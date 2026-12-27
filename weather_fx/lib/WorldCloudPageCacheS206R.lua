-- Weather FX S206R RECONSTRUCTED source-only research prototype (NOT original S206).
-- Fixed-world XYZ page identity, shared halo samples, hard memory/generation caps.
-- Pages are a DATA CACHE only; never used to blend separate rendered billboards.
local D=require('lib.WorldCloudDensityS206R')
local P={};P.__index=P
local floor,max,min=math.floor,math.max,math.min
local function key(x,y,z) return string.format('%d:%d:%d',x,y,z) end
local function copyCoords(c) return {floor(c[1]),floor(c[2]),floor(c[3])} end
function P.new(opts)
  opts=opts or {}
  local core=math.max(4,math.min(20,math.floor(tonumber(opts.core) or 12)))
  local halo=math.max(1,math.min(2,math.floor(tonumber(opts.halo) or 1)))
  local size=core+halo*2
  local maxPages=math.max(1,math.min(48,math.floor(tonumber(opts.maxPages) or 24)))
  local maxBuilds=math.max(1,math.min(4,math.floor(tonumber(opts.maxBuildsPerStep) or 2)))
  return setmetatable({core=core,halo=halo,size=size,voxelSize=math.max(0.25,math.min(64,tonumber(opts.voxelSize) or 8)),
    maxPages=maxPages,maxBuilds=maxBuilds,capBytes=size^3*32*maxPages, -- approximate Lua working-set reservation (not measured RSS)
    active={},next=nil,queue=nil,index=1,revision=nil,publishedRevision=nil,
    built=0,uploads=0,commits=0,pendingRevision=nil,source={},time=0},P)
end
function P:pageOf(wx,wy,wz)
  local step=self.core*self.voxelSize
  return floor(wx/step),floor(wy/step),floor(wz/step)
end
function P:worldVoxel(px,py,pz,ix,iy,iz)
  local q=self.voxelSize
  return (px*self.core+ix-self.halo)*q,(py*self.core+iy-self.halo)*q,(pz*self.core+iz-self.halo)*q
end
function P:_build(px,py,pz)
  local len=self.size
  local voxels={}
  local n=0
  for z=0,len-1 do for y=0,len-1 do for x=0,len-1 do
    local wx,wy,wz=self:worldVoxel(px,py,pz,x,y,z)
    n=n+1;voxels[n]=D.sampleNormalized(wx,wy,wz,self.time,self.source)
  end end end
  return {px=px,py=py,pz=pz,n=len,voxels=voxels,revision=self.pendingRevision}
end
function P:stage(revision,rawClouds,worldPages,atTime)
  assert(type(revision)=='string' or type(revision)=='number','revision identifier required')
  assert(type(worldPages)=='table' and #worldPages<=self.maxPages,'requested pages exceed hard budget')
  local seen,queue={},{}
  for i=1,#worldPages do
    local c=copyCoords(worldPages[i]);local k=key(c[1],c[2],c[3])
    if not seen[k] then seen[k]=true;queue[#queue+1]=c end
  end
  table.sort(queue,function(a,b) return key(a[1],a[2],a[3])<key(b[1],b[2],b[3]) end)
  self.source=D.normalizeAll(rawClouds)
  self.time=tonumber(atTime) or 0
  self.pendingRevision=revision;self.queue=queue;self.next={};self.index=1
  return #queue
end
function P:step()
  if not self.queue then return true,0 end
  local built=0
  while self.index<=#self.queue and built<self.maxBuilds do
    local c=self.queue[self.index]
    local pg=self:_build(c[1],c[2],c[3]);self.next[key(c[1],c[2],c[3])]=pg
    self.index=self.index+1;self.built=self.built+1;built=built+1
  end
  if self.index>#self.queue then
    -- Atomic publish: no partial mixtures of old and new page revisions.
    self.active=self.next;self.next=nil;self.queue=nil
    self.publishedRevision=self.pendingRevision;self.pendingRevision=nil
    self.commits=self.commits+1
    return true,built
  end
  return false,built
end
function P:get(px,py,pz)
  return self.active[key(px,py,pz)]
end
function P:voxel(pg,ix,iy,iz)
  if not pg then return nil end
  local n=pg.n
  if ix<0 or iy<0 or iz<0 or ix>=n or iy>=n or iz>=n then return nil end
  return pg.voxels[1+ix+n*(iy+n*iz)]
end
function P:sampleXYZ(wx,wy,wz)
  -- Cache lookup for exact lattice positions. Interpolation is delegated to renderer,
  -- which must use one shared extinction/radiance integration over all pages.
  local ix=floor(wx/self.voxelSize+0.5)
  local iy=floor(wy/self.voxelSize+0.5)
  local iz=floor(wz/self.voxelSize+0.5)
  local px,py,pz=floor(ix/self.core),floor(iy/self.core),floor(iz/self.core)
  local pg=self:get(px,py,pz)
  return self:voxel(pg,ix-px*self.core+self.halo,iy-py*self.core+self.halo,iz-pz*self.core+self.halo)
end
function P:stats()
  local count=0;for _ in pairs(self.active) do count=count+1 end
  local staged=0;if self.next then for _ in pairs(self.next) do staged=staged+1 end end
  return {activePages=count,pendingPages=staged,pageCap=self.maxPages,
    activeBytes=count*self.size^3*32,hardCapBytes=self.capBytes,
    r16fPayloadBytes=count*self.size^3*2, -- only the theoretical GPU payload, not Lua allocations
    fullPageBuilds=self.built,commits=self.commits,revision=self.publishedRevision,
    maxBuildsPerStep=self.maxBuilds}
end
return P
