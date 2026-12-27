-- S617: bounded shared 3D condensate texture. Research only: no draw lease.
-- Preserve both tracer budgets; sum, never clamp shared density to one.
local V=...;local P=V.require('CloudContactPacked617');local G=V.require('CloudContactGrid615')
local M={MAX_UPLOADS=1,MAX_CELLS=G.MAX_CELLS}
local function finite(v)return type(v)=='number' and v==v and math.abs(v)<math.huge end
function M.pack(g,weights,skipZeros)
 local wa,wb=1,1
 if weights then wa,wb=weights[1],weights[2];if not finite(wa) or not finite(wb) or wa<=0 or wb<=0 or wa>4 or wb>4 then return nil,'invalid-optical-weights' end end
 if type(g)~='table' or type(g.a)~='table' or type(g.b)~='table' or type(g.dims)~='table' or type(g.step)~='table' or type(g.origin)~='table' then return nil,'invalid-grid' end
 local n,vol=1,1;local center,extent={},{}
 for i=1,3 do
  local d,s,o=g.dims[i],g.step[i],g.origin[i]
  if not finite(d) or d<1 or d~=math.floor(d) or d>256 or not finite(s) or s<=0 or not finite(o) then return nil,'invalid-bounds' end
  n=n*d;vol=vol*s;extent[i]=d*s*.5;center[i]=o+extent[i]
 end
 if n>(g.fine==true and G.MAX_FINE_CELLS or M.MAX_CELLS) or #g.a~=n or #g.b~=n or not finite(vol) or vol<=0 then return nil,'grid-budget' end
 -- S697. Keep at most 512 half strings live in the staging table
 -- instead of a table entry per voxel (up to 160,000 entries).
 local ma,mb,mq,peak=0,0,0,0;local chunks,out={},{}
 local count=0
 for i=1,n do
  local a,b=g.a[i],g.b[i]
  count=count+1
  if skipZeros and a==0 and b==0 then chunks[count]='\0\0'
  else
   if not finite(a) or not finite(b) or a<0 or b<0 then return nil,'invalid-material' end
   local v=a*wa+b*wb;local q=P.encode(v);if not q then return nil,'r16f-range' end
   local lo,hi=q%256,math.floor(q/256);chunks[count]=string.char(lo,hi)
   ma=ma+a;mb=mb+b;mq=mq+P.decode(lo,hi);peak=math.max(peak,v)
  end
  if count==512 then out[#out+1]=table.concat(chunks);count=0 end
 end
 if count>0 then out[#out+1]=table.concat(chunks,'',1,count) end
 local mass=(ma*wa+mb*wb)*vol;local error=math.abs(mq*vol-mass)
 if mass<=0 or error>mass*.001+1e-8 then return nil,'quantization-budget' end
 return {raw=table.concat(out),dims={g.dims[1],g.dims[2],g.dims[3]},center={center[1],center[3],center[2]},extent={extent[1],extent[3],extent[2]},massA=ma*vol,massB=mb*vol,packedMass=mq*vol,expectedPackedMass=mass,massError=error,peak=peak,weights={wa,wb},fine=g.fine==true}
end
local Cache={};Cache.__index=Cache
local function release(v)if v and v.release then pcall(v.release,v) end end
function M.new()return setmetatable({stats={uploads=0,releases=0,rejections=0,maxBytes=0,maxRelativeError=0,maxResidentBytes=0}},Cache) end
local function releaseSlot(self,tex)
 if tex then release(tex);self.stats.releases=self.stats.releases+1 end
end
function Cache:clear()
 releaseSlot(self,self.tex);releaseSlot(self,self.prev and self.prev.tex)
 self.requested=nil;self.demand=nil
 self.tex=nil;self.prev=nil;self.key=nil;self.rev=nil;self.state=nil;self.meta=nil;self.failed=nil;self.mean=nil;self.weighted=nil;self.continuity=nil
end
local function mean(p)
 if not p.centerA or not p.centerB then return nil end
 return {(p.centerA[1]+p.centerB[1])*.5,(p.centerA[3]+p.centerB[3])*.5,(p.centerA[2]+p.centerB[2])*.5}
end
local function bytes(meta)return meta and 2*meta.dims[1]*meta.dims[2]*meta.dims[3] or 0 end
function Cache:sync(state,catalog,weighted,continuity,onDemand)
 weighted=weighted==true;continuity=continuity==true
 -- Never offer an old texture after a state reset, owner retirement, or
 -- changing the material interpretation. OFF is still the original one-slot route.
 if self.state~=state or not state or not state.packed or not state.pairs or (self.key and not state.pairs[self.key]) or self.weighted~=weighted or self.continuity~=continuity then self:clear() end
 if not state or not state.packed or not catalog or not catalog.unpackVolume then return end
 -- S659 pairs can outlive the original 160 s window. Allow a different
 -- visible isolated pair to request next-frame residency in this one slot.
 -- The simulation never receives the view preference.
 local requested=state.conservative and self.requested
 self.requested=nil
 if requested and (not state.pairs[requested] or state.pairs[requested].deferred) then requested=nil end
 if self.key and (state.pairs[self.key].deferred or (requested and self.key~=requested)) then self:clear() end
 -- S697. S618 can only consume a complete, isolated two-owner queue.
 -- Pack and upload on its request, never for unrelated distant pairs.
 -- A visible pair renews its request every draw, so consecutive transport
 -- revisions still blend. Drop a stale offscreen revision rather than
 -- blending it with a much later one. Upload-only S617 remains eager.
 local demand=onDemand==true and state.conservative==true
 if demand and not requested then
  if self.key and self.rev and self.rev~=state.pairs[self.key].last then self:clear() end
  self.state,self.weighted,self.continuity=state,weighted,continuity
  self.demand=true
  return
 end
 self.demand=demand
 local key=requested or self.key;local p=key and state.pairs[key]
 if not p then for k,v in pairs(state.pairs)do if not v.deferred and (not key or k<key) then key,p=k,v end end end
 if not p then return end
 if self.key==key and self.rev==p.last then return end
 local retry=1
 if self.failed and self.failed.state==state and self.failed.key==key and self.failed.rev==p.last then
  if not state.conservative or not self.failed.wait then return end
  self.failed.wait=self.failed.wait-1
  if self.failed.wait>0 then return end
  retry=self.failed.interval;self.stats.retries=(self.stats.retries or 0)+1
 end
 local weights=nil
 if weighted then
  if not finite(p.sigmaA) or not finite(p.sigmaB) then self:clear();self.demand=demand;self.state=state;self.key=key;self.weighted=weighted;self.continuity=continuity;self.failed={state=state,key=key,rev=p.last};self.stats.rejections=self.stats.rejections+1;return end
  weights={p.sigmaA/.0175,p.sigmaB/.0175}
 end
 -- New texture is fully constructed before either live slot is released.
 local meta,why=M.pack(p.grid,weights,state.conservative);local tex
 if meta then local ok,v=pcall(catalog.unpackVolume,meta.raw,meta.dims[1],meta.dims[2],meta.dims[3]);if ok then tex=v end;meta.raw=nil end
 if not tex then
  self:clear();self.demand=demand;self.state=state;self.key=key;self.weighted=weighted;self.continuity=continuity
  self.failed={state=state,key=key,rev=p.last}
  if state.conservative and meta then
   self.failed.interval=math.min(32,retry*2);self.failed.wait=self.failed.interval
  end
  self.stats.rejections=self.stats.rejections+1;return
 end
 if continuity and self.state==state and self.key==key and self.tex and self.mean and p.last>self.rev then
  releaseSlot(self,self.prev and self.prev.tex)
  self.prev={tex=self.tex,meta=self.meta,rev=self.rev,mean=self.mean}
 else releaseSlot(self,self.tex);releaseSlot(self,self.prev and self.prev.tex);self.prev=nil end
 self.state=state;self.key=key;self.weighted=weighted;self.continuity=continuity;self.failed=nil
 self.rev=p.last;self.tex=tex;self.meta=meta;self.mean=mean(p)
 local s=self.stats;s.uploads=s.uploads+1;s.maxBytes=math.max(s.maxBytes,bytes(meta));s.maxResidentBytes=math.max(s.maxResidentBytes,bytes(meta)+bytes(self.prev and self.prev.meta));s.maxRelativeError=math.max(s.maxRelativeError,meta.massError/meta.expectedPackedMass)
end
return M
