-- S656 private checkpoint for committed, ordinary Sc material only.
-- The base remains readable by earlier builds. Its generation counter survives
-- omission of transferred parents, so neither rollback nor a missing sidecar
-- can give a dead parent ID to a new cloud. No Lua, GPU handles or save paths
-- are interpreted. The save bucket belongs to the currently loaded game.
local V=...
local F=V.require('CloudFragment646')
local Packed=V.require('CloudContactPacked617')
local bridgeSeconds=V.require('CloudFragmentOptics654').SECONDS
local M={}
local MAX_DATA=F.MAX_BYTES+4*F.MAX_GROUPS*F.MAX_CELLS+65536
local function digest(s)
 return love.data.encode('string','hex',love.data.hash('sha256',s))
end
local function near(a,b)
 return math.abs(a-b)<=1e-8*math.max(1,math.abs(a),math.abs(b))
end
-- Bounded zero-run coding for immutable X/Z/Y half fields. Avoid passing
-- untrusted compressed lengths into a general-purpose stream decompressor.
local function compress(raw)
 local chunks,pos={},1
 while pos<=#raw do
  local i,j=raw:find('%z%z%z%z%z%z%z%z%z%z%z%z%z%z%z%z+',pos)
  if not i then i,j=#raw+1,#raw end
  chunks[#chunks+1]=love.data.pack('string','<I4I4',i-pos,j-i+1)
  chunks[#chunks+1]=raw:sub(pos,i-1)
  pos=j+1
 end
 local s=table.concat(chunks)
 return #s<#raw and s or raw
end
local function expand(s,n)
 if #s==n then return s end
 local chunks,pos,total={},1,0
 while pos<=#s do
  local copies,zeros,nextPos=love.data.unpack('<I4I4',s,pos)
  total=total+copies+zeros
  assert(total<=n and nextPos+copies-1<=#s and
   (zeros>=16 or (zeros==0 and total==n and copies>0)),'bad fragment run')
  chunks[#chunks+1]=s:sub(nextPos,nextPos+copies-1)
  chunks[#chunks+1]=string.rep('\0',zeros)
  pos=nextPos+copies
 end
 assert(total==n,'short fragment run')
 return table.concat(chunks)
end
-- Use a single explicit schema in both directions. All lengths, loop counts
-- and scalar bounds are checked before allocation or publication.
local function codec(pop,groups,binary)
 local writing=binary==nil
 local chunks,pos={},1
 local function number(x,lo,hi,integer)
  if not writing then x,pos=love.data.unpack('<d',binary,pos) end
  assert(type(x)=='number' and x>=(lo or -1e12) and x<=(hi or 1e12)
   and (not integer or x==math.floor(x)),'invalid fragment scalar')
  if writing then chunks[#chunks+1]=love.data.pack('string','<d',x) end
  return x
 end
 local function bool(x)return number(x and 1 or 0,0,1,true)==1 end
 local function vector(v,lo,hi,integer,n)
  local out={}
  for i=1,n or 3 do out[i]=number(v and v[i],lo,hi,integer) end
  return out
 end
 local function bytes(s,max)
  local n=number(writing and #s,1,max,true)
  if writing then chunks[#chunks+1]=s
  else
   assert(pos+n-1<=#binary,'short fragment payload')
   s=binary:sub(pos,pos+n-1);pos=pos+n
  end
  return s
 end
 local function material(raw,n)
  if writing then
   assert(type(raw)=='string' and #raw==n,'invalid field size')
   bytes(compress(raw),n)
   return raw
  end
  raw=expand(bytes(nil,n),n)
  local sum,squared,cells=0,0,0
  for k=1,n,2 do
   local r=Packed.decode(raw:byte(k,k+1))
   assert(r and r<=1,'invalid R16F')
   sum=sum+r;squared=squared+r*r
   if r>0 then cells=cells+1 end
  end
  return raw,sum,squared,cells
 end
 local ids,used,list={},0,{}
 if writing then for id in pairs(groups) do ids[#ids+1]=id end;table.sort(ids) end
 for i=1,number(#ids,1,F.MAX_GROUPS,true) do
  local src=writing and groups[ids[i]] or {}
  if writing then
   assert(src._s651Committed and not src._s651Pending and src._s654 and
    src.owner==ids[i] and src.family=='stratocumulus' and src.layer==1,'uncommitted or unsupported owner')
  end
  local id=bytes(src.owner,32)
  local seq=tonumber(id:match('^s559:([1-9]%d*)$'))
  assert(seq and seq<=pop.serial and not list[id],'invalid fragment owner')
  local g={owner=id,layer=1,family='stratocumulus',components={},bytes=0,
           _s651Committed=true,_s656Durable=true}
  g.seed=number(src.seed,1,1000000000,true)
  g.source=bytes(src.source,1024)
  assert(not g.source:find('%c'),'invalid source key')
  g.splitTime=number(src.splitTime,0,pop.time)
  g.age=number(src.age,0,pop.time+1e-5)
  g.sourceSigma=number(src.sourceSigma,1e-9,16)
  g.voxelVolume=number(src.voxelVolume,1e-15,1e15)
  g.initialMass=number(src.initialMass,1e-18,1e18)
  g.evaporated=number(src.evaporated,0,g.initialMass*1.000001)
  -- A reservation has no ID, seed or material. It carries only the expiring
  -- lattice occupation and the existing S559 coverage approximation.
  local o=writing and (src._s656Reservation or pop.findOwner(id,g.family))
  if bool(o and o.age<o.life) then
   o=o or {}
   local r={layer=1,family=g.family}
   r.ix=number(o.ix,-1e12,1e12,true);r.iz=number(o.iz,-1e12,1e12,true)
   r.age=number(o.age,0);r.life=number(o.life,1)
   r.grow=number(o.grow,1);r.dissolve=number(o.dissolve,1)
   r.humidity=number(o.humidity,0,1)
   r.localX=number(o.localX or 0,-pop.cell,pop.cell)
   r.localZ=number(o.localZ or 0,-pop.cell,pop.cell)
   assert(r.age<r.life,'expired reservation')
   g._s656Reservation=r
  end
  local a=src._s654 or {}
  local h={}
  h.dims=vector(a.dims,1,256,true);h.center=vector(a.center);h.extent=vector(a.extent,1e-6,1e7)
  h.shape=vector(a.shape,-16,16,false,4);h.mix=number(a.mix,0,1);h.erosion=number(a.erosion,0,1)
  h.phase=number(a.phase);h.rough=number(a.rough,0,1);h.feather=bool(a.feather)
  h.scale=number(a.scale,0,1.001);h.rayPhase=number(a.rayPhase);h.steps=number(a.steps,12,128)
  h.exact=bool(a.exact)
  local n=h.dims[1]*h.dims[2]*h.dims[3]
  assert(n<=F.MAX_CELLS,'source over budget')
  if g.age<bridgeSeconds then h.a=material(a.a,2*n);h.b=material(a.b,2*n) end
  g._s654=h
  if bool(src.sourceLedger) then
   local ledger={}
   for _,k in ipairs({'before','after','packed','evaporated','quantization'}) do
    ledger[k]=number(src.sourceLedger and src.sourceLedger[k])
   end
   ledger.voxelVolume=g.voxelVolume
   ledger.beforeVolume=ledger.before*g.voxelVolume
   ledger.evaporatedVolume=ledger.evaporated*g.voxelVolume
   ledger.quantizationVolume=ledger.quantization*g.voxelVolume
   ledger.residual=ledger.beforeVolume-ledger.evaporatedVolume-ledger.quantizationVolume-g.initialMass
   assert(near(ledger.packed*g.voxelVolume,g.initialMass),'source ledger')
   g.sourceLedger=ledger
  end
  if bool(src._s655Topology) then
   local topo={}
   for _,k in ipairs({'connected','first','confirmed','onsetCut','confirmCut','peak','cores'}) do
    topo[k]=number(src._s655Topology and src._s655Topology[k])
   end
   g._s655Topology=topo
  end
  local seen={}
  for j=1,number(src.components and #src.components,1,F.MAX_RENDER_PARTS,true) do
   local p=writing and src.components[j] or {}
   local c={}
   c.first=number(p.first,1,n,true);c.dims=vector(p.dims,1,258,true)
   c.center=vector(p.center);c.centroid=vector(p.centroid);c.extent=vector(p.extent,1e-6,1e7)
   c.crop=vector(p.crop,-1,256,true);c.velocity=vector(p.velocity,-1e6,1e6)
   c.cells=number(p.cells,1,n,true);c.initialMass=number(p.initialMass,1e-18,1e18)
   c.mass=number(p.mass,0,1e18);c.evaporated=number(p.evaporated,0,1e18)
   c.opacity=number(p.opacity,0,1);c.densityMoment=number(p.densityMoment,0,1)
   c.edgeLoss=number(p.edgeLoss,0,1);c._s653Edge=bool(p._s653Edge)
   c.age=number(p.age,0,pop.time+1e-5);c.rate=number(p.rate,0,1)
   c.id=id..':'..g.seed..':fragment:'..c.first
   assert(not seen[c.id] and (not writing or p.id==c.id),'duplicate or invalid child')
   seen[c.id]=true
   local size=2*c.dims[1]*c.dims[2]*c.dims[3]
   used=used+size;g.bytes=g.bytes+size
   assert(used<=F.MAX_BYTES,'crop budget exhausted')
   assert(near(16*c.extent[1]*c.extent[2]*c.extent[3]/size,g.voxelVolume),'cell volume')
   local raw,sum,squared,cells=material(p.raw,size)
   c.raw=raw
   if not writing then
    assert(cells==c.cells and near(sum*g.voxelVolume,c.initialMass)
      and near(squared/sum,c.densityMoment),'crop ledger')
   end
   assert(near(c.initialMass*c.opacity*(1-c.edgeLoss*(1-c.densityMoment)),c.mass)
      and near(c.mass+c.evaporated,c.initialMass),'erosion ledger')
   g.components[j]=c
  end
  local mass,evap=F.ledger(g)
  assert(near(mass+evap,g.initialMass),'group ledger')
  list[id]=g
 end
 -- S580 relaxes toward a regional sample for six simulation seconds. Sampling
 -- again at load made the other clouds' optical depths drift immediately.
 -- Bind two doubles per surviving base row in immutable generation order.
 local owners={}
 for _,o in pairs(pop.records) do
  if o.age<o.life and not o._s656Transferred then owners[#owners+1]=o end
 end
 table.sort(owners,function(a,b)return a.generation<b.generation end)
 local cadence={sweep=number(pop.nextSweep,0)}
 for i,o in ipairs(owners) do
  local target=number(o._s580Target or -1,-1,16)
  local at=number(o._s580Next or -1,-1,pop.time+6.00001)
  assert((target==-1 and at==-1) or (target>0 and at>=0),'invalid condensate cadence')
  if not writing and target>0 then cadence[i]={owner=o,target=target,at=at} end
 end
 if writing then
  local payload=table.concat(chunks)
  assert(#payload<=MAX_DATA,'fragment save budget')
  return payload
 end
 assert(pos==#binary+1,'trailing fragment data')
 for _,o in pairs(pop.records) do assert(not list[o.id],'parent still live') end
 return list,nil,cadence
end
function M.encode(pop,base,groups)
 if not next(groups) then return nil end
 local payload=codec(pop,groups)
 return '656a:'..digest(base)..':'..digest(payload)..':'..love.data.encode('string','base64',payload)
end
function M.decode(pop,base,s)
 assert(type(s)=='string' and #s<=135+4*math.ceil(MAX_DATA/3) and s:sub(1,5)=='656a:','unsupported fragment checkpoint')
 if s:sub(6,69)~=digest(base) then return nil,'stale' end
 local payload=love.data.decode('string','base64',s:sub(136))
 assert(#payload<=MAX_DATA and s:sub(71,134)==digest(payload),'fragment checksum')
 return codec(pop,nil,payload)
end
return M
