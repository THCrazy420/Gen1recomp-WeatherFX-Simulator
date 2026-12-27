-- S672. Optional S659 checkpoint. Two independently conserved X/Z/Y
-- tracers are exact doubles. Never serialize GPU data, recipes or code.
-- Header binds this extension to the ordinary owners and air chart.
local V=...
local C=V.require('CloudContact615')
local G=V.require('CloudContactGrid615')
local M={MAX_DATA=5200000}
local floor,min,max,abs=math.floor,math.min,math.max,math.abs
local formats={}
for i=1,32 do formats[i]='<'..string.rep('d',i) end
local function digest(s)return love.data.encode('string','hex',love.data.hash('sha256',s)) end
local function near(a,b)return abs(a-b)<=max(1e-6,1e-10*max(a,b)) end
local function valid(pop,p)
 local a,b=pop.findOwner(p.a,'cumulus'),pop.findOwner(p.b,'cumulus')
 return a and b and a.seed==p.seedA and b.seed==p.seedB
end
-- A positive run has 1..32 doubles. A zero run uses only its byte
-- count. Decoding is bounded by the validated grid, including bad input.
local function writeField(out,values,n)
 assert(#values==n)
 local i=1
 while i<=n do
  local j=i
  if values[i]==0 then
   while j<=n and j<i+128 and values[j]==0 do j=j+1 end
   out[#out+1]=string.char(127+j-i)
  else
   while j<=n and j<i+32 and values[j]~=0 do
    assert(values[j]>0 and values[j]<=8,'invalid contact density')
    j=j+1
   end
   out[#out+1]=string.char(j-i)..love.data.pack('string',formats[j-i],unpack(values,i,j-1))
  end
  i=j
 end
end
local function readField(s,pos,n)
 local values,i={},1
 while i<=n do
  local tag=s:byte(pos);pos=pos+1
  assert(tag and tag>0 and (tag<=32 or tag>=128),'bad contact run')
  local count=tag>=128 and tag-127 or tag
  assert(i+count-1<=n,'contact field overflow')
  if tag>=128 then
   for j=i,i+count-1 do values[j]=0 end
  else
   local v={love.data.unpack(formats[count],s,pos)}
   pos=v[count+1]
   for j=1,count do
    assert(v[j]>0 and v[j]<=8,'invalid contact density')
    values[i+j-1]=v[j]
   end
  end
  i=i+count
 end
 return values,pos
end
local flags={'world672','seeded','anatomy','edge671','relief','hires','folds','tight','mixing'}
local reasons={'grid-budget','boundary-flux','material-invariant'}
local function codec(pop,state,raw)
 local writing=not raw
 local out,pos={},1
 local function number(x,lo,hi,int)
  if not writing then x,pos=love.data.unpack('<d',raw,pos) end
  assert(type(x)=='number' and x>=(lo or -1e12) and x<=(hi or 1e12)
   and (not int or x==floor(x)),'contact scalar')
  if writing then out[#out+1]=love.data.pack('string','<d',x) end
  return x
 end
 local function bool(x)return number(x and 1 or 0,0,1,true)==1 end
 local function vector(a,lo,hi,int)
  local v={}
  for i=1,3 do v[i]=number(a and a[i],lo,hi,int) end
  return v
 end
 local function id(s)
  return 's559:'..number(s and tonumber(s:match('^s559:(%d+)$')),1,pop.serial,true)
 end
 local function key(s)
  local a,b
  if s then a,b=s:match('^(s559:%d+)/(s559:%d+)$') end
  a,b=id(a),id(b);assert(a<b,'invalid contact key')
  return a..'/'..b
 end
 local result=C.new()
 result.packed,result.ready,result.detail,result.fine,result.conservative=true,true,true,true,true
 result._s672Restored=true
 for _,k in ipairs(flags)do result[k]=bool(state[k]) end
 assert(not result.world672 or result.seeded)
 result.clock=number(state.clock,0,pop.time)
 if bool(state.afterKey) then result.afterKey=key(state.afterKey) end
 local blocked,ids={},{}
 if writing then
  for k in pairs(state.blocked)do blocked[#blocked+1]=k end
  -- An owner can expire between transport ticks. Its survivor remains
  -- an ordinary source, never a resurrected contact after loading.
  for k,p in pairs(state.pairs)do if valid(pop,p) then ids[#ids+1]=k end end
  table.sort(blocked);table.sort(ids)
 end
 for i=1,number(#blocked,0,32,true) do
  local k=key(blocked[i])
  result.blocked[k]=number(state.blocked[k],result.clock,result.clock+160)
 end
 local used={}
 local function owners(p)
  local v={a=id(p.a),b=id(p.b)}
  assert(v.a<v.b and not used[v.a] and not used[v.b],'duplicate contact')
  v.seedA=number(p.seedA,1,1e9,true);v.seedB=number(p.seedB,1,1e9,true)
  assert(valid(pop,v),'contact owner mismatch')
  used[v.a],used[v.b]=true,true
  v.born=number(p.born,0,result.clock)
  return v
 end
 local job=state.source672
 if bool(job and not job.failed and valid(pop,job)) then
  assert(result.world672)
  result.source672=owners(job or {})
  -- Preserve the logical source cursor across a second save during
  -- reconstruction. The immutable density bytes are never serialized.
  result.source672.rebuild=number(job and (job.rebuild or job.pos or 0),0,result.hires and 128 or 96,true)
  if not writing then result.source672.tick=pop.time end
 end
 local count=number(#ids,0,C.MAX_PAIRS,true)
 assert(not result.source672 or count<C.MAX_PAIRS)
 for i=1,count do
  local p=writing and state.pairs[ids[i]] or {}
  local v=owners(p)
  local k=v.a..'/'..v.b
  assert(not writing or k==ids[i])
  v.last=number(p.last,v.born,result.clock);v.height=number(p.height,.72,1.82)
  v.centerA=vector(p.centerA);v.centerB=vector(p.centerB)
  local code=0
  for j,r in ipairs(reasons) do if p.deferred==r then code=j end end
  assert(not p.deferred or code>0)
  v.deferred=reasons[number(code,0,#reasons,true)]
  local contact=number(p.contacts or -1,-1,G.MAX_FINE_CELLS*4,true)
  if contact>=0 then v.contacts=contact end
  v.massA=number(p.massA,1e-12,1e9);v.massB=number(p.massB,1e-12,1e9)
  v.sigmaA=number(p.sigmaA,.0001,.06);v.sigmaB=number(p.sigmaB,.0001,.06)
  v.erosionA=number(p.erosionA or 0,0,1);v.erosionB=number(p.erosionB or 0,0,1)
  v.evaporatedA=number(p.evaporatedA or 0,0,v.massA+1e-5)
  v.evaporatedB=number(p.evaporatedB or 0,0,v.massB+1e-5)
  v.initialOverlap=number(p.initialOverlap,0,1e9);v.overlap=number(p.overlap,0,1e9)
  local old=p.grid or {}
  local g={owners={v.a,v.b},fine=true,tight=bool(old.tight),compact659=bool(old.compact659),fluxBound=0}
  g.initialContact=number(old.initialContact,1,G.MAX_FINE_CELLS*4,true)
  g.cut=number(old.cut,.012,.012)
  g.origin=vector(old.origin);g.step=vector(old.step,3,9);g.dims=vector(old.dims,1,256,true)
  assert(g.step[3]<=6)
  g.massA=number(old.massA,1e-12,1e9);g.massB=number(old.massB,1e-12,1e9)
  assert(near(g.massA,v.massA) and near(g.massB,v.massB),'contact admission budget')
  g.voxelVolume=g.step[1]*g.step[2]*g.step[3]
  local n=g.dims[1]*g.dims[2]*g.dims[3]
  assert(n<=G.MAX_FINE_CELLS,'contact budget')
  if writing then
   writeField(out,old.a,n);writeField(out,old.b,n)
   g.a,g.b=old.a,old.b
  else
   g.a,pos=readField(raw,pos,n);g.b,pos=readField(raw,pos,n)
  end
  local a,b,overlap=G.metrics(g)
  assert(near(a+v.evaporatedA,v.massA) and near(b+v.evaporatedB,v.massB)
    and near(overlap,v.overlap),'contact ledger')
  v.grid=g;result.pairs[k]=v
 end
 if writing then
  local body=table.concat(out);assert(#body<=M.MAX_DATA,'contact save limit')
  return body
 end
 assert(pos==#raw+1,'trailing contact data')
 result.stats.restored=count
 return result
end
function M.encode(pop,base,s)
 if not (s and s.conservative and s.ready and s.clock) then return end
 if not (next(s.pairs) or s.source672 or next(s.blocked)) then return end
 local body=codec(pop,s)
 return '672a:'..digest(base)..':'..digest(body)..':'..love.data.encode('string','base64',body)
end
function M.decode(pop,base,s)
 assert(type(s)=='string' and #s<=135+4*math.ceil(M.MAX_DATA/3) and s:sub(1,5)=='672a:')
 if s:sub(6,69)~=digest(base) then return nil,'stale' end
 local body=love.data.decode('string','base64',s:sub(136))
 assert(#body<=M.MAX_DATA and digest(body)==s:sub(71,134),'contact checksum')
 return codec(pop,C.new(),body)
end
return M
