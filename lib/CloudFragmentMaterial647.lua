-- S647: atomic, incremental GPU staging for independently advected S646
-- material components. No draw ownership change. Textures are immutable;
-- per-component world position and opacity come from the simulation registry.
-- S654 retains one complete R16F source pair per transferring group. Keep
-- its short-lived allocation separate from the permanent crop ledger.
local M={_S647FragmentMaterialTrial=false,UPLOADS_PER_FRAME=2,MAX_GROUPS=4,MAX_BYTES=4*98304*2,
 MAX_BRIDGE_BYTES=4*2*98304*2,BRIDGE_SECONDS=8}
local Cache={};Cache.__index=Cache
function M.new()
 return setmetatable({slots={},failed={},bytes=0,bridgeBytes=0,frame=0,
  stats={uploads=0,releases=0,failed=0,published=0,peakBytes=0,peakUploads=0,
   bridgeUploads=0,peakBridgeBytes=0,retries=0}},Cache)
end
local function release(self,slot)
 if slot and slot.tex then
  if slot.tex.release then pcall(slot.tex.release,slot.tex) end
  if slot.bridge then self.bridgeBytes=self.bridgeBytes-slot.bytes
  else self.bytes=self.bytes-slot.bytes end
  self.stats.releases=self.stats.releases+1;slot.tex=nil
 end
end
local function releaseBridge(self,slot)
 release(self,slot.a);release(self,slot.b);slot.a=nil;slot.b=nil
end
local function drop(self,id)
 local g=self.slots[id]
 if g then
  releaseBridge(self,g)
  for _,s in pairs(g.slots)do release(self,s) end
  self.slots[id]=nil
 end
end
function Cache:clear()
 for id in pairs(self.slots)do drop(self,id) end
 self.state=nil;self.failed={};self.bytes=0;self.bridgeBytes=0;self.frame=0
end
local function idsOf(groups)
 local ids={};for id in pairs(groups)do ids[#ids+1]=id end;table.sort(ids);return ids
end
local function valid(c)
 return c and type(c.raw)=='string' and type(c.dims)=='table' and type(c.id)=='string' and #c.dims==3 and
  type(c.dims[1])=='number' and type(c.dims[2])=='number' and type(c.dims[3])=='number' and
  c.dims[1]>0 and c.dims[2]>0 and c.dims[3]>0 and #c.raw==2*c.dims[1]*c.dims[2]*c.dims[3]
end
local function bridgeSource(g)
 if g._s654 and (g.age or 0)<M.BRIDGE_SECONDS then return g._s654 end
end
local function validBridge(p)
 if type(p)~='table' or type(p.a)~='string' or type(p.b)~='string' or
    type(p.dims)~='table' or #p.dims~=3 then return false end
 local n=1
 for j=1,3 do
  local d=p.dims[j]
  if type(d)~='number' or d<1 or d>256 or d~=math.floor(d) then return false end
  n=n*d
 end
 return n<=98304 and #p.a==2*n and #p.b==2*n
end
local function matches(s,p,key)
 return s and s.tex and p and s.raw==p[key] and
  s.x==p.dims[1] and s.z==p.dims[2] and s.y==p.dims[3]
end
local function upload(self,catalog,raw,d,component)
 local ok,tex=pcall(catalog.unpackVolume,raw,d[1],d[2],d[3])
 if not ok or not tex then return nil end
 local stats=self.stats
 stats.uploads=stats.uploads+1
 if component then
  self.bytes=self.bytes+#raw
  stats.peakBytes=math.max(stats.peakBytes,self.bytes)
  return {component=component,tex=tex,bytes=#raw}
 end
 self.bridgeBytes=self.bridgeBytes+#raw
 stats.peakBridgeBytes=math.max(stats.peakBridgeBytes,self.bridgeBytes)
 stats.bridgeUploads=stats.bridgeUploads+1
 return {bridge=true,raw=raw,x=d[1],z=d[2],y=d[3],tex=tex,bytes=#raw}
end
function Cache:sync(state,catalog)
 if self.state~=state then self:clear();self.state=state end
 if not state or not state.groups or not catalog or not catalog.unpackVolume then self:clear();return end
 self.frame=self.frame+1
 -- Group or component retirement releases only its own GPU data. Never
 -- evict a live CPU identity; material is still recoverable after GPU loss.
 for id,g in pairs(self.slots)do
  local live=state.groups[id]
  if not live or g.group~=live then drop(self,id);self.failed[id]=nil
  else
   local p=bridgeSource(live)
   if (g.a or g.b) and (not p or not validBridge(p) or
       (g.a and not matches(g.a,p,'a')) or (g.b and not matches(g.b,p,'b'))) then
    releaseBridge(self,g)
    if p then g.ready=false end
   end
   local seen={};for _,c in ipairs(live.components)do seen[c.id]=c end
   for key,s in pairs(g.slots)do if seen[key]~=s.component then release(self,s);g.slots[key]=nil end end
  end
 end
 for id,g in pairs(self.failed)do if state.groups[id]~=g then self.failed[id]=nil end end
 -- Let retirement and failed-slot cleanup finish even when the final
 -- group just left, then avoid allocating and sorting an empty list.
 if not next(state.groups) then return end
 local count=0;for _ in pairs(self.slots)do count=count+1 end
 local uploaded=0
 for _,id in ipairs(idsOf(state.groups))do
  local g=state.groups[id];local slot=self.slots[id]
  if not slot and count<M.MAX_GROUPS and not self.failed[id] and self.bytes+g.bytes<=M.MAX_BYTES then
   slot={group=g,slots={},ready=false};self.slots[id]=slot;count=count+1
  end
  if slot then
   local p=bridgeSource(g)
   local seen={};local validGroup=#g.components>0;local total=0
   for _,c in ipairs(g.components)do
    if not valid(c) or seen[c.id] then validGroup=false;break end;seen[c.id]=true;total=total+#c.raw
   end
   if not validGroup or total~=g.bytes or total>M.MAX_BYTES or (p and not validBridge(p)) then
    drop(self,id);self.failed[id]=g;self.stats.failed=self.stats.failed+1;count=count-1
   elseif not slot.retryAt or self.frame>=slot.retryAt or (slot.retryPair and not p) then
    local failed,ready=false,true
    for _,c in ipairs(g.components)do
     if not slot.slots[c.id] then
      if uploaded>=M.UPLOADS_PER_FRAME or self.bytes+#c.raw>M.MAX_BYTES then ready=false;break end
      slot.slots[c.id]=upload(self,catalog,c.raw,c.dims,c)
      uploaded=uploaded+1
      if not slot.slots[c.id] then failed=true;break end
     end
    end
    -- Both the parent and its crops consume the same per-sync upload budget.
    -- Never publish an incomplete pair or a subset of the child textures.
    local retryPair=false
    if ready and not failed and p then
     for i=1,2 do
      local key=i==1 and 'a' or 'b'
      if not slot[key] then
       if uploaded>=M.UPLOADS_PER_FRAME or self.bridgeBytes+#p[key]>M.MAX_BRIDGE_BYTES then ready=false;break end
       slot[key]=upload(self,catalog,p[key],p.dims)
       uploaded=uploaded+1
       if not slot[key] then failed=true;retryPair=true;break end
      end
     end
    end
    if failed then
     self.stats.failed=self.stats.failed+1
     if g._s654 then
      -- A committed group can lose its GPU cache after its lease has ended.
      -- Retain valid siblings privately and retry at 2,4,8,16,32 syncs.
      slot.ready=false
      slot.backoff=math.min(32,(slot.backoff or 1)*2)
      slot.retryAt=self.frame+slot.backoff;slot.retryPair=retryPair
      self.stats.retries=self.stats.retries+1
     else
      drop(self,id);self.failed[id]=g;count=count-1
     end
    else
     if ready then slot.backoff=nil;slot.retryAt=nil;slot.retryPair=nil end
     if ready and not slot.ready then self.stats.published=self.stats.published+1 end;slot.ready=ready
    end
   end
  end
 end
 self.stats.peakUploads=math.max(self.stats.peakUploads,uploaded)
end
function Cache:bridge(state,id)
 if self.state~=state or not state or not state.groups then return nil end
 local slot,g=self.slots[id],state.groups[id]
 if not slot or not g or slot.group~=g or not slot.ready then return nil end
 local p=bridgeSource(g)
 if p and validBridge(p) and matches(slot.a,p,'a') and matches(slot.b,p,'b') then
  return slot.a.tex,slot.b.tex
 end
end
-- Read-only renderer-ready packets. All live components must be available
-- before publishing a single packet. Position and opacity are never cached.
function Cache:packets(state,id)
 if self.state~=state or not state or not state.groups then return nil end
 local slot=self.slots[id];local g=state.groups[id]
 if not slot or not g or slot.group~=g or not slot.ready then return nil end
 if bridgeSource(g) and not self:bridge(state,id) then return nil end
 local packets={};for _,c in ipairs(g.components)do
  local s=slot.slots[c.id];if not s or not s.tex or s.component~=c then return nil end
  packets[#packets+1]={id=c.id,texture=s.tex,dims=c.dims,center=c.center,extent=c.extent,opacity=c.opacity,mass=c.mass,edgeLoss=c.edgeLoss or 0}
 end
 if #packets==0 then return nil end
 return packets
end
return M
