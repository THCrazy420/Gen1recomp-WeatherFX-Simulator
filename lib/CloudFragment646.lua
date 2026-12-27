-- S646: bounded, simulation-owned fragment research for genuine packed Sc.
-- Draw registration supplies immutable SOURCE bounds only. No renderer lease,
-- camera-clock motion, or suppression of the original cloud in this pass.
local V=...
local Packed=V.require('CloudContactPacked617')
local Remnant=V.require('CloudRemnant644')
local Decay=V.require('CloudDecay608')
local Morph=V.require('CloudMorphodynamics417')
local Regional=V.require('CloudRegionalAir579')
local M={_S646FragmentRegistryTrial=false,_S651NaturalFragmentHandoffTrial=false,_S652CoherentPendingTrial=false,_S653SelectiveFragmentErosionTrial=false,LEASE_SECONDS=12,MAX_RENDER_PARTS=4,MAX_GROUPS=4,MAX_CELLS=98304,MAX_COMPONENTS=24,MAX_BYTES=4*98304*2,INTERVAL=8}
M._S655PersistentTopologyTrial=false
M._S664MatureBreakupTrial=false
local min,max,floor,exp,abs,sin,cos=math.min,math.max,math.floor,math.exp,math.abs,math.sin,math.cos
local function finite(x)return type(x)=='number' and x==x and abs(x)<math.huge end
local function vec(v)return type(v)=='table' and finite(v[1]) and finite(v[2]) and finite(v[3]) end
local function copy(v)return {v[1],v[2],v[3]} end
local function clamp(x)return max(0,min(1,x))end
local function smooth(x)x=clamp(x);return x*x*(3-2*x)end
local function dimCount(d)
 if not vec(d) then return nil end
 local n=1;for j=1,3 do if d[j]<1 or d[j]~=floor(d[j]) or d[j]>256 then return nil end;n=n*d[j] end
 if n>M.MAX_CELLS then return nil end;return n
end
-- Packed storage is X/Z/Y; all public positions/spacing/bounds are X/Y/Z.
-- Quantize only once, after the *same* A/B mix, shear, edge and S644 survival.
-- Return an explicit resampling/quantization ledger; do not call this SI mass.
local function snapshot(scan,a,b,d,shape,mix,erosion,phase,rough,feather,topology,pause)
 local n=dimCount(d)
 if not n or not Packed.valid(a,d) or not Packed.valid(b,d) or not vec(shape) or not finite(shape[4]) or
    not finite(mix) or mix<0 or mix>1 or not finite(erosion) or erosion<0 or erosion>1 or not finite(phase) or not finite(rough) then return nil,'invalid-source' end
 local nx,nz,ny=d[1],d[2],d[3];local chunks={};local before,after,packed=0,0,0
 -- Fail closed on *every* nonfinite or negative half, including unused edges.
 local reader
 if topology or scan then
  reader=V.require('CloudFragmentTopology655').reader(a,b,d,Packed,pause)
  if not reader then return nil,'invalid-half' end
 else
  for k=1,2*n,2 do if Packed.decode(a:byte(k,k+1))==nil or Packed.decode(b:byte(k,k+1))==nil then return nil,'invalid-half' end end
 end
 local i=0
 local horizontal=max(.2,shape[1])
 local early=erosion<=.06
 local peak,occupied=0,0
 for y=0,ny-1 do
  local w=(y+.5)/ny
  local top=smooth((w-.22)/.64)
  local sw=.37+(w-.37)/max(.2,shape[2])
  for z=0,nz-1 do
   local sv=.5+((z+.5)/nz-.5)/horizontal-shape[4]*top
   for x=0,nx-1 do
    i=i+1
    if pause and i%512==0 then pause() end
    local su=.5+((x+.5)/nx-.5)/horizontal-shape[3]*top
    local rho=0
    if min(su,sv,sw)>=0 and max(su,sv,sw)<=1 then
     local A,B
     if reader then A,B=reader(su,sv,sw)
     else A,B=Packed.sample(a,d,su,sv,sw),Packed.sample(b,d,su,sv,sw) end
     if A==nil or B==nil then return nil,'invalid-half' end
     rho=A+(B-A)*mix
     if feather then rho=rho*smooth((min(su,1-su,sv,1-sv)-.018)/.112)*smooth((min(sw,1-sw)-.024)/.131) end
    end
    if not finite(rho) or rho<0 or rho>1 then return nil,'invalid-density' end
    if reader and rho==0 then
     if scan then scan.rho[i]=0 else chunks[i]='\0\0' end
    else
     before=before+rho
     -- Both S644 survival terms are one before .06 erosion.
     local v2=early and rho*(1-erosion)
       or rho*Remnant.survival(rho,su,sw,sv,erosion,phase,rough)
     after=after+v2
     local q=Packed.encode(v2);if not q then return nil,'quantization' end
     local lo,hi=q%256,floor(q/256)
     local stored=Packed.decode(lo,hi);packed=packed+stored
     if scan then
      scan.rho[i]=stored;peak=max(peak,stored)
      if stored>0 then occupied=occupied+1 end
     else chunks[i]=string.char(lo,hi) end
    end
   end
  end
 end
 if scan then scan.total,scan.peak,scan.occupied=packed,peak,occupied end
 return scan or table.concat(chunks),{before=before,after=after,packed=packed,evaporated=before-after,quantization=after-packed}
end
function M.snapshot(...)return snapshot(nil,...)end
-- 26-neighbour connectivity on *every* nonzero representable sample. No
-- arbitrary 'dust' threshold: tiny but nonzero wisps belong to a component.
-- Crop each component with one cell of zero guard, preserving source spacing.
-- On excessive topology/byte budget reject the whole transaction, not pieces.
local function partition(scan,raw,d,center,extent,ownerID,seed,byteBudget,topology,pause)
 local n=dimCount(d)
 if not n or (not scan and not Packed.valid(raw,d)) or not vec(center) or not vec(extent) or min(extent[1],extent[2],extent[3])<=0 or type(ownerID)~='string' or not finite(seed) then return nil,'invalid-volume' end
 local nx,nz,ny=d[1],d[2],d[3];local dx,dy,dz=2*extent[1]/nx,2*extent[2]/ny,2*extent[3]/nz
 local vol=dx*dy*dz;local rho,labels={},{};local total=0
 local function xyz(i)local a=i-1;return a%nx,floor(a/(nx*nz)),floor(a/nx)%nz end
 local function index(x,y,z)return 1+x+nx*(z+nz*y)end
 if scan then
  rho,total=scan.rho,scan.total
  if not topology and total>0 then
   for i=1,n do
    if pause and i%512==0 then pause() end
    labels[i]=false
   end
  end
 else
  for i=1,n do
   local v=Packed.decode(raw:byte(2*i-1),raw:byte(2*i))
   if v==nil then return nil,'invalid-half' end
   rho[i]=v;total=total+v
   -- Dense indexed storage avoids sparse hash probes during the 26-way flood.
   if topology then labels[i]=false end
  end
 end
 if total<=0 then return nil,'empty' end
 -- S655 supplies complete ownership lists only on confirmation. Reuse the
 -- existing exact crop, transport, upload and ledger code for both paths.
 local parts,reason
 if topology then
  parts,reason=V.require('CloudFragmentTopology655').resolve(rho,labels,d,extent,total,topology,scan and scan.peak,pause)
  if not parts then return nil,reason end
 end
 local comps,bytes,visited={},0,0
 for i=1,parts and #parts or n do
  if pause and i%512==0 then pause() end
  if parts or (rho[i]>0 and not labels[i]) then
  if #comps>=M.MAX_COMPONENTS then return nil,'component-budget' end
  local label=#comps+1;local q=parts and parts[i] or {i};labels[q[1]]=label;local head=1;local mass,squared,wx,wy,wz=0,0,0,0,0
  local lx,ly,lz=nx,ny,nz;local hx,hy,hz=-1,-1,-1
  while head<=#q do
   visited=visited+1
   if pause and visited%512==0 then pause() end
   local k=q[head];head=head+1;local x,y,z=xyz(k);local r=rho[k];mass=mass+r;squared=squared+r*min(1,r);wx=wx+r*(x+.5);wy=wy+r*(y+.5);wz=wz+r*(z+.5)
   lx,ly,lz=min(lx,x),min(ly,y),min(lz,z);hx,hy,hz=max(hx,x),max(hy,y),max(hz,z)
   if not parts then
    for zz=max(0,z-1),min(nz-1,z+1) do for yy=max(0,y-1),min(ny-1,y+1) do for xx=max(0,x-1),min(nx-1,x+1) do
     local j=index(xx,yy,zz);if rho[j]>0 and not labels[j] then labels[j]=label;q[#q+1]=j end
    end end end
   end
  end
  -- Include an empty cell around each interior cut. An occupied S655
  -- exterior face must retain the source's clamp-to-edge interpolation.
  -- Padding beyond it both attenuates the edge and spends extra GPU bytes.
  lx,ly,lz=lx-1,ly-1,lz-1;hx,hy,hz=hx+1,hy+1,hz+1
  if topology then
   lx,ly,lz=max(0,lx),max(0,ly),max(0,lz)
   hx,hy,hz=min(nx-1,hx),min(ny-1,hy),min(nz-1,hz)
  end
  local sx,sy,sz=hx-lx+1,hy-ly+1,hz-lz+1
  bytes=bytes+2*sx*sy*sz;if bytes>(byteBudget or M.MAX_BYTES) then return nil,'byte-budget' end
  if scan and not parts and label==1 and #q==scan.occupied then return nil,'connected' end
  local chunks,pieces,count={},{},0
  for y=ly,hy do for z=lz,hz do for x=lx,hx do
   count=count+1
   if pause and count%512==0 then pause() end
   local j=(x>=0 and x<nx and y>=0 and y<ny and z>=0 and z<nz) and index(x,y,z) or nil
   if j and labels[j]==label then
    if scan then
     -- These values are already exact, representable R16F samples.
     local q=Packed.encode(rho[j]);chunks[count]=string.char(q%256,floor(q/256))
    else chunks[count]=raw:sub(2*j-1,2*j) end
   else chunks[count]='\0\0' end
   if count==1024 then
    pieces[#pieces+1]=table.concat(chunks)
    count=0
   end
  end end end
  if count>0 then pieces[#pieces+1]=table.concat(chunks,'',1,count) end
  local origin={center[1]-extent[1],center[2]-extent[2],center[3]-extent[3]}
  local p={origin[1]+(lx+sx*.5)*dx,origin[2]+(ly+sy*.5)*dy,origin[3]+(lz+sz*.5)*dz}
  local centroid={origin[1]+wx/mass*dx,origin[2]+wy/mass*dy,origin[3]+wz/mass*dz}
  comps[label]={id=ownerID..':'..tostring(seed)..':fragment:'..q[1],first=q[1],raw=table.concat(pieces),dims={sx,sz,sy},
   center=p,centroid=centroid,extent={sx*.5*dx,sy*.5*dy,sz*.5*dz},crop={lx,ly,lz},cells=#q,
   initialMass=mass*vol,mass=mass*vol,evaporated=0,opacity=1,densityMoment=squared/mass,edgeLoss=0,velocity={0,0,0},age=0,rate=.0015+.005*(1-clamp(mass/#q))}
 end end
 if #comps<2 then return nil,'connected' end
 table.sort(comps,function(a,b)if a.mass==b.mass then return a.first<b.first end;return a.mass>b.mass end)
 local sum=0;for _,c in ipairs(comps)do sum=sum+c.mass end
 if abs(sum-total*vol)>max(1,total*vol)*1e-10 then return nil,'ledger' end
 return {owner=ownerID,seed=seed,components=comps,initialMass=sum,bytes=bytes,voxelVolume=vol,age=0,evaporated=0}
end
function M.partition(...)return partition(nil,...)end
function M.advance(c,dt,wind,humidity)
 if not finite(dt) or dt<0 or not vec(wind) or not finite(humidity) then return false end
 local tau=45;local h=dt/tau;local a=1-exp(-h);local b=h<.001 and tau*h*h*(.5-h/6+h*h/24) or dt-tau*a
 for j=1,3 do local v=c.velocity[j];local move=v*dt+(wind[j]-v)*b;c.center[j]=c.center[j]+move;c.centroid[j]=c.centroid[j]+move;c.velocity[j]=v+(wind[j]-v)*a end
 local dry=1-clamp(humidity)
 c.opacity=c.opacity*exp(-c.rate*dry*dt)
 -- S653: irreversible selective entrainment. Low density samples lose a
 -- larger fraction than dense pockets. The CPU ledger is the exact sum at
 -- stored voxel centres; interpolated ray integration is an approximation.
 if c._s653Edge then
  c.edgeLoss=1-(1-(c.edgeLoss or 0))*exp(-c.rate*1.6*dry*dt)
 end
 c.mass=c.initialMass*c.opacity*(1-(c.edgeLoss or 0)*(1-(c.densityMoment or 1)))
 c.evaporated=max(0,c.initialMass-c.mass);c.age=c.age+dt;return true
end
function M.commit(state,g)
 if not state or state.groups[g.owner]~=g then return false end
 if g._s651Pending and not g._s651Committed then
  g._s651Committed=true;g._s651Pending=nil;state.stats.committed=(state.stats.committed or 0)+1
 end
 return true
end
function M.ledger(g)
 local mass,evap=0,g.evaporated or 0;for _,c in ipairs(g.components)do mass=mass+c.mass;evap=evap+c.evaporated end
 return mass,evap,g.initialMass-mass-evap
end
function M.new()return {groups={},bytes=0,nextScan=0,stats={scans=0,attempts=0,admitted=0,retired=0,components=0,peakBytes=0,connected=0,rejected=0,expiredPending=0,committed=0}} end
-- Registration is read-only w.r.t. transport. No GPU texture references are
-- retained here; copy the exact box and small recipe controls. World chart
-- registration survives camera rotations; a missing/stale source never splits.
function M.observe(pop,o,entry,center,extent,feather,receipt)
 local pending=o and pop._s646 and pop._s646.groups[o.id]
 if not M._S646FragmentRegistryTrial or not o or (o._s646Fragmented and not (pending and pending._s652Anchor and pending._s651Pending)) or o.family~='stratocumulus' or not entry or not entry.recipe or not entry.recipe._s640Sc or
    entry.recipe._s617BirthSeed~=o.seed or not entry._s561Compact or not vec(center) or not vec(extent) or min(extent[1],extent[2],extent[3])<=0 then return false end
 local px,pz=pop.position(o);local r=entry.recipe
 -- A probe or committed optics may still reference an earlier receipt.
 -- Share only identical immutable geometry and recipe records. Every draw
 -- gets a fresh acknowledgement slot, even if the pose is unchanged.
 local prev=o._s646Frame
 if prev and (prev.key~=entry.key or prev.owner~=entry.owner or prev.seed~=o.seed) then prev=nil end
 local recipe=prev and prev.recipe
 if not recipe or recipe.key~=r.key or recipe.family~=r.family or recipe.hash~=r.hash or recipe.leanX~=r.leanX or
    recipe.leanZ~=r.leanZ or recipe.gap~=r.gap or recipe._s575Morph~=r._s575Morph then
  recipe={key=r.key,family=r.family,hash=r.hash,leanX=r.leanX,leanZ=r.leanZ,gap=r.gap,_s575Morph=r._s575Morph}
 end
 local box,offset=prev and prev.extent,prev and prev.offset
 if not box or box[1]~=extent[1] or box[2]~=extent[2] or box[3]~=extent[3] then box=copy(extent) end
 local x,z=center[1]-px,center[3]-pz
 if not offset or offset[1]~=x or offset[2]~=center[2] or offset[3]~=z then offset={x,center[2],z} end
 -- When enabled, the source must carry the actual bound lifecycle recipe.
 -- Do not reconstruct a different erosion phase while GPU staging is pending.
 if M._S652CoherentPendingTrial then
  if not receipt or not vec(receipt.shape) or not finite(receipt.shape[4]) or not finite(receipt.mix) or not finite(receipt.erosion) or not finite(receipt.phase) or not finite(receipt.rough) then return false end
  local s=receipt.shape
  receipt={shape={s[1],s[2],s[3],s[4]},mix=receipt.mix,erosion=receipt.erosion,phase=receipt.phase,rough=receipt.rough}
 end
 o._s646Frame={key=entry.key,owner=entry.owner,seed=o.seed,offset=offset,extent=box,
  recipe=recipe,feather=feather==true,observedTime=pop.time,receipt=receipt,age=o.age}
 return true
end
local function start(pop,o,gen,budget,topology,pause)
 local f=o._s646Frame;if not f or f.seed~=o.seed or not gen.fragmentPackedPair then return nil,'no-source' end
 if M._S651NaturalFragmentHandoffTrial and (not finite(f.observedTime) or pop.time-f.observedTime>M.LEASE_SECONDS or f.observedTime>pop.time) then return nil,'stale-source-observation' end
 local matched=M._S652CoherentPendingTrial and V.require('CloudFragmentRender648')._S654OpticalTransferTrial
 if matched and (not f.optics or not M._S651NaturalFragmentHandoffTrial) then return nil,'unverified-parent-optics' end
 local a,b,d=gen.fragmentPackedPair(f.key,f.owner,o.family,o.seed);if not a then return nil,'no-source' end
 local t=Decay.ambientErosion(o,o.age);local age=clamp(o.age/o.life);local mix=.05+.90*smooth((age-.04)/.90)
 local motion=Morph.controls(f.recipe,{age=age,sourceOwner=f.recipe.key,growth=smooth(o.age/max(1,o.grow)),dissolution=t});if not motion then return nil,'invalid-motion' end
 local shape,phase,rough=motion.shape,motion.dissolve[3],Remnant.profile(f.recipe._s575Morph,motion.dissolve[2])
 if M._S652CoherentPendingTrial then
  if not f.receipt or abs(t-f.receipt.erosion)>.025 then return nil,'source-evolution-changed' end
  local b=f.receipt;shape,mix,t,phase,rough=b.shape,b.mix,b.erosion,b.phase,b.rough
 end
 -- Most topology scans yield no crops. Keep only the already-quantized
 -- field during the probe, avoiding an entire string pack/decode round trip.
 local scan={rho={}}
 local raw,ledger=snapshot(scan,a,b,d,shape,mix,t,phase,rough,f.feather,topology,pause)
 if not raw then return nil,ledger end
 local x,z=pop.position(o);local center={x+f.offset[1],f.offset[2],z+f.offset[3]}
 local g,why=partition(scan,raw,d,center,f.extent,o.id,o.seed,budget,topology,pause);if not g then return nil,why end
 -- A moving parent remains the only owner during a sliced partition.
 -- Translate the finished crops exactly once to its current world position.
 if pause then
  local px,pz=pop.position(o)
  local dx,dz=px-x,pz-z
  x,z=px,pz
  center[1],center[3]=center[1]+dx,center[3]+dz
  for _,c in ipairs(g.components) do
   c.center[1],c.center[3]=c.center[1]+dx,c.center[3]+dz
   c.centroid[1],c.centroid[3]=c.centroid[1]+dx,c.centroid[3]+dz
  end
 end
 if topology then g._s655Topology=topology.evidence end
 if matched or topology then
  ledger.voxelVolume=g.voxelVolume
  ledger.beforeVolume=ledger.before*g.voxelVolume
  ledger.evaporatedVolume=ledger.evaporated*g.voxelVolume
  ledger.quantizationVolume=ledger.quantization*g.voxelVolume
  ledger.residual=ledger.beforeVolume-ledger.evaporatedVolume-ledger.quantizationVolume-g.initialMass
 end
 if M._S651NaturalFragmentHandoffTrial and #g.components>M.MAX_RENDER_PARTS then return nil,'render-component-budget' end
 local vx,vz=pop.velocity(o);for _,c in ipairs(g.components)do c.velocity={vx,0,vz};c._s653Edge=M._S653SelectiveFragmentErosionTrial==true end
 if M._S652CoherentPendingTrial then
  g._s652Anchor={x=x,z=z,offset=copy(f.offset),extent=copy(f.extent),erosion=t,mix=mix,shape=shape,phase=phase,rough=rough,feather=f.feather}
 end
 g.layer=o.layer;g.family=o.family;g.source=f.key;g.sourceLedger=ledger;g.splitTime=pop.time;g.sourceSigma=V.require("CloudCondensate580").coefficient(o)
 if matched then V.require('CloudFragmentOptics654').capture(g,f,a,b,d,center) end
 if M._S651NaturalFragmentHandoffTrial then g._s651Pending=true end
 return g
end
-- Pending material is still owned by the original volume. Match its
-- authoritative translation and refuse significant lifecycle/geometry changes
-- rather than committing a stale independently evolved snapshot.
function M.pendingCurrent(g,pop,o)
 local a=g._s652Anchor;if not a then return true end
 local f=o and o._s646Frame
 if not f or f.seed~=g.seed or f.key~=g.source or not f.receipt or f.feather~=a.feather then return false end
 if g._s654 and (not f.optics or not V.require('CloudFragmentRender648')._S654OpticalTransferTrial) then return false end
 if g._s655Topology and g._s655Topology.mature and
    (not M._S664MatureBreakupTrial or not f.optics or not finite(f.optics.scale) or
     f.optics.scale<V.require('CloudFragmentMature664').MIN_SCALE) then return false end
 local b=f.receipt
 if not finite(f.observedTime) or pop.time-f.observedTime>M.LEASE_SECONDS or f.observedTime>pop.time then return false end
 if abs(Decay.ambientErosion(o,o.age)-a.erosion)>.025 or abs(b.erosion-a.erosion)>.025 or abs(b.mix-a.mix)>.02 or abs(b.phase-a.phase)>1e-6 or abs(b.rough-a.rough)>1e-6 then return false end
 for i=1,4 do if abs(b.shape[i]-a.shape[i])>.015 then return false end end
 for i=1,3 do if abs(f.extent[i]-a.extent[i])>max(.01,.02*a.extent[i]) or abs(f.offset[i]-a.offset[i])>max(.01,.02*a.extent[i]) then return false end end
 return true
end
function M.followPending(g,pop,o)
 if not M.pendingCurrent(g,pop,o) then return false end
 local a=g._s652Anchor;local x,z=pop.position(o);local vx,vz=pop.velocity(o)
 local dx,dz=x-a.x,z-a.z
 for _,c in ipairs(g.components)do
  c.center[1]=c.center[1]+dx;c.center[3]=c.center[3]+dz
  c.centroid[1]=c.centroid[1]+dx;c.centroid[3]=c.centroid[3]+dz
  c.velocity[1],c.velocity[2],c.velocity[3]=vx,0,vz
 end
 if g._s654 then
  local f=o._s646Frame
  V.require('CloudFragmentOptics654').refresh(g,f)
  local center=g._s654.center
  center[1],center[2],center[3]=x+f.offset[1],f.offset[2],z+f.offset[3]
  g._s654.extent=f.extent
 end
 a.x,a.z=x,z;return true
end
local function finish(state,chosen,younger,g,why)
 if g then
  if younger then
   -- Keep the bounded prior until normal eviction. A failed GPU lease
   -- may retry only after a fresh onset and dwell, within the same limits.
   state.stats.matureSplits=(state.stats.matureSplits or 0)+1
  end
  chosen._s646Fragmented=true;state.groups[chosen.id]=g;state.bytes=state.bytes+g.bytes;state.stats.admitted=state.stats.admitted+1;state.stats.components=state.stats.components+#g.components;state.stats.peakBytes=max(state.stats.peakBytes,state.bytes)
 elseif why=='topology-dwell' then state.stats.topologyDwell=(state.stats.topologyDwell or 0)+1
 elseif why=='connected' or why=='empty' then state.stats.connected=state.stats.connected+1 else state.stats.rejected=state.stats.rejected+1 end
 state.lastReason=g and 'admitted' or why;return state
end
-- S697. The simulation keeps the parent until one whole probe succeeds.
-- Snapshot, topology, growth and crop loops share one soft CPU deadline
-- and a fallback work limit for coarse clocks. Never catch up a scan by
-- removing these limits during a slow frame, resume or world time jump.
local clock=(love and love.timer and love.timer.getTime) or os.clock
local function options()
 return (M._S651NaturalFragmentHandoffTrial and 1 or 0)
      + (M._S652CoherentPendingTrial and 2 or 0)
      + (M._S653SelectiveFragmentErosionTrial and 4 or 0)
      + (M._S652CoherentPendingTrial and V.require('CloudFragmentRender648')._S654OpticalTransferTrial and 8 or 0)
end
local function step(state,pop,gen,track,mature)
 local j=state._s697Job
 local o=j.owner
 local f=o._s646Frame
 if j.track~=track or j.mature~=mature or j.flags~=options() or pop.records[j.slot]~=o or
    o._s646Fragmented or o.age<j.age or o.age>=o.life or o.family~='stratocumulus' or o.id~=j.id or
    not f or f.seed~=j.seed or o.seed~=j.seed or f.key~=j.key or f.owner~=j.source or
    pop.time<j.start or pop.time-j.start>M.LEASE_SECONDS then
  state._s697Job=nil
  return finish(state,o,j.younger,nil,'cancelled-probe')
 end
 j.deadline=clock()+.0009
 j.left=32
 local ok,g,why=coroutine.resume(j.thread,pop,o,gen,M.MAX_BYTES-state.bytes,j.probe,j.pause)
 if ok and coroutine.status(j.thread)~='dead' then
  state.stats.slices697=(state.stats.slices697 or 0)+1
  return state
 end
 state._s697Job=nil
 if not ok then
  state.stats.scanErrors697=(state.stats.scanErrors697 or 0)+1
  state.lastScanError697=tostring(g):sub(1,200)
  return finish(state,o,j.younger,nil,'scan-error')
 end
 if g then
  -- A saved set may have resumed in the meantime. Do not evict one of
  -- those owners or spend bytes that were only free at the start.
  local count=0
  for _ in pairs(state.groups) do count=count+1 end
  if state.groups[o.id] or count>=M.MAX_GROUPS or state.bytes+g.bytes>M.MAX_BYTES then
   return finish(state,o,j.younger,nil,'group-budget')
  end
  if g._s652Anchor and not M.followPending(g,pop,o) then
   return finish(state,o,j.younger,nil,'source-evolution-changed')
  end
 end
 -- Never publish partial evidence, masks or a watch from a cancelled scan.
 if j.probe then
  local result=j.probe.state
  if result._s655History[o] then state._s655History[o]=result._s655History[o] end
  if result._s664History then state._s664History=result._s664History end
  state._s655Watch=result._s655Watch
 end
 return finish(state,o,j.younger,g,why)
end
local function launch(state,pop,gen,o,younger,track,mature,probe)
 local f=o._s646Frame
 local j={owner=o,id=o.id,seed=o.seed,key=f.key,source=f.owner,start=pop.time,age=o.age,
          track=track,mature=mature,younger=younger,flags=options(),probe=probe,
          thread=coroutine.create(start)}
 for k,v in pairs(pop.records)do if v==o then j.slot=k;break end end
 if probe then
  probe.state={_s655History={}}
  if younger and state._s664History then
   local history={}
   for k,v in pairs(state._s664History)do history[k]=v end
   probe.state._s664History=history
  end
 end
 function j.pause()
  j.left=j.left-1
  if j.left<=0 or clock()>=j.deadline then coroutine.yield() end
 end
 state._s697Job=j
 return step(state,pop,gen,track,mature)
end
-- Update from AmbientPopulation's authoritative clock, even if the source
-- GPU/CPU cache evicts or its lattice owner expires. No new visual producer.
function M.update(state,pop,gen,arch,dt)
 if not M._S646FragmentRegistryTrial then return nil end
 state=state or M.new()
 if next(state.groups) then
 local ids=state._s697IDs or {}
 local wind=state._s697Wind or {}
 state._s697IDs,state._s697Wind=ids,wind
 for k in pairs(state.groups)do ids[#ids+1]=k end
 table.sort(ids)
 for _,id in ipairs(ids)do
  local g=state.groups[id];local l=pop.layers[g.layer]
  -- A staged but never submitted group does not own the visible source.
  -- Expire stale transactions atomically and release their parent's lease.
  -- Already committed groups survive camera movement, missing source and
  -- parent retirement; never cancel a committed group by age of observation.
  local abandoned,held=false,false
  if g._s651Pending and not g._s651Committed then
   local owner
   for _,o in pairs(pop.records)do if o.id==id and o.seed==g.seed then owner=o;break end end
   local coherent=true
   if owner and g._s652Anchor then coherent=M.followPending(g,pop,owner);held=coherent end
   if not owner or owner.age>=owner.life or pop.time-g.splitTime>M.LEASE_SECONDS or not coherent then
    if owner then owner._s646Fragmented=nil;owner._s646Frame=nil end
    state.bytes=state.bytes-g.bytes;state.groups[id]=nil;state.stats.expiredPending=(state.stats.expiredPending or 0)+1;abandoned=true
   end
  end
  if not abandoned and not held then
  g.age=g.age+dt
  for i=#g.components,1,-1 do
   local c=g.components[i];local x,z=c.centroid[1],c.centroid[3];local base=pop.layers[1];local region=Regional.at((x-base.x)/pop.cell,(z-base.z)/pop.cell,arch)
   local phase=.37*(x/pop.cell)+.29*(z/pop.cell)+g.layer*1.73+.0016*(pop.time-.5*dt)
   local cross=-.21*(x/pop.cell)+.46*(z/pop.cell)+g.layer*.81-.0011*(pop.time-.5*dt)
   -- Small correlated parcel-scale flow, never per-camera random jitter.
   local oldX,oldY,oldZ=c.center[1],c.center[2],c.center[3]
   wind[1],wind[2],wind[3]=l.vx+.18*cos(phase),.025*sin(cross),l.vz+.18*sin(cross)
   M.advance(c,dt,wind,region.humidity)
   -- Transport the aligned sampling frame with the dominant parcel.
   -- It is not an additional material owner, even during the transition.
   if i==1 and g._s654 then
    local t=g._s654
    t.center[1]=t.center[1]+(c.center[1]-oldX)
    t.center[2]=t.center[2]+(c.center[2]-oldY)
    t.center[3]=t.center[3]+(c.center[3]-oldZ)
    if t.a and g.age>=V.require('CloudFragmentOptics654').SECONDS then t.a,t.b=nil,nil end
   end
   -- Retire only after contribution falls below the R16F minimum relative
   -- representable unit. All remaining condensate is accounted as evaporation.
   if c.opacity<2^-24 then g.evaporated=g.evaporated+c.mass+c.evaporated;g.bytes=g.bytes-#c.raw;state.bytes=state.bytes-#c.raw;table.remove(g.components,i);state.stats.retired=state.stats.retired+1 end
  end
  if #g.components==0 then
   state.stats.retiredGroups=(state.stats.retiredGroups or 0)+1
   state.stats.retiredMass=(state.stats.retiredMass or 0)+g.initialMass
   state.stats.evaporated=(state.stats.evaporated or 0)+g.evaporated
   state.groups[id]=nil
  end
  end
 end
 for i=#ids,1,-1 do ids[i]=nil end
 end
 local track=M._S655PersistentTopologyTrial and M._S652CoherentPendingTrial and M._S651NaturalFragmentHandoffTrial
 if not track then state._s655History=nil;state._s655Watch=nil end
 local mature=track and M._S664MatureBreakupTrial and V.require('CloudFragmentRender648')._S654OpticalTransferTrial
   and V.require('CloudFragmentMature664')
 if not mature then
  state._s664History,state._s664Last,state._s664Turn=nil,nil,nil
  if state._s655Watch and state._s655Watch.mature then state._s655Watch=nil end
 end
 if state._s697Job then return step(state,pop,gen,track,mature) end
 if pop.time<state.nextScan then return state end
 state.nextScan=pop.time+M.INTERVAL;state.stats.scans=state.stats.scans+1
 local count=0;for _ in pairs(state.groups)do count=count+1 end;if count>=M.MAX_GROUPS or state.bytes>=M.MAX_BYTES then return state end
 local topology=track and V.require('CloudFragmentTopology655')
 local watch=state._s655Watch
 local candidates,early,chosen={},{},nil
 for _,o in pairs(pop.records)do
  local f=o._s646Frame
  -- An old receipt cannot be used by coherent handoff. Once its
  -- topology evidence has expired too, stop pinning a distant owner
  -- solely because it was drawn during a previous map visit.
  if track and f and not o._s646Fragmented and not (watch and watch.owner==o)
     and finite(f.observedTime) and pop.time-f.observedTime>(mature and mature.MAX_GAP or M.LEASE_SECONDS) then
   o._s646Frame=nil;f=nil
   if state._s655History then state._s655History[o]=nil end
   if state._s664History then state._s664History[o.id]=nil end
  end
  if o.family=='stratocumulus' and not o._s646Fragmented and f and o.age<o.life and o.age>=o.grow and
     (not track or (f.receipt and finite(f.observedTime) and f.observedTime<=pop.time and pop.time-f.observedTime<=M.LEASE_SECONDS)) then
   local later=Decay.ambientErosion(o,o.age)>=(track and topology.MIN_EROSION or .55)
   local younger=not later and mature and f.optics and finite(f.optics.scale) and f.optics.scale>=mature.MIN_SCALE
     and finite(f.age) and f.age>=o.grow and f.receipt.erosion<topology.MIN_EROSION and f.receipt.mix<.95
   if later then candidates[#candidates+1]=o elseif younger then early[#early+1]=o end
   if watch and o==watch.owner and f.observedTime>watch.time and
      ((watch.mature and younger) or (not watch.mature and later)) then chosen=o end
  end
 end
 table.sort(candidates,function(a,b)return a.id<b.id end)
 -- Round robin by last attempted ID so a connected large cloud cannot starve
 -- another candidate. One expensive full-volume scan per simulation interval.
 local younger=chosen and watch and watch.mature
 if not chosen then
  state._s655Watch=nil
  -- One scan total per interval. Alternate these classes whenever both
  -- are eligible, preserving priority for the immediate dwell check.
  younger=#early>0 and (#candidates==0 or state._s664Turn)
  if mature then state._s664Turn=not younger end
  local list,last=candidates,state.lastID
  if younger then
   list,last=early,state._s664Last
   table.sort(list,function(a,b)return a.id<b.id end)
  end
  for _,o in ipairs(list)do if not last or o.id>last then chosen=o;break end end
  chosen=chosen or list[1]
 end
 if not chosen then return state end
 if younger then
  state._s664Last=chosen.id
  state.stats.matureScans=(state.stats.matureScans or 0)+1
 else state.lastID=chosen.id end
 state.stats.attempts=state.stats.attempts+1
 local probe=track and topology.begin(state,chosen,M.MAX_RENDER_PARTS,younger and mature)
 return launch(state,pop,gen,chosen,younger,track,mature,probe)
end
return M
