-- S672. A contact candidate may be outside the render cache. Prepare the
-- same compact phases from each immutable birth. No GPU, draw queue, LRU
-- mutation or per-slot worker. At most one pair of sources is in flight.
local V=...
local Packed=V.require('CloudContactPacked617')
local M={MAX_SLICES=16}
local min,max,floor=math.min,math.max,math.floor

local function open(gen,o,hi)
 local name='ambient:cumulus:'..o.id
 local w,h,d=gen.COMPACT_WIDTH,gen.COMPACT_HEIGHT,gen.COMPACT_DEPTH
 if hi then w,h,d=gen.HI_WIDTH,gen.HI_HEIGHT,gen.HI_DEPTH end
 if not w or not h or not d or w*h*d>100000 then return end
 -- Hot and cold sources join at the same simulation boundary. Reuse
 -- immutable CPU bytes when present, with the same virtual work budget.
 if gen.contactPackedPair then
  local a,b,r=gen.contactPackedPair(name,'cumulus',o.seed)
  if r and r.dims and r.dims[1]==w and r.dims[2]==h and r.dims[3]==d
     and Packed.valid(a,r.dims) and Packed.valid(b,r.dims) then
   return {a=a,b=b,r=r,hot=true}
  end
 end
 local recipe=gen.recipe(name,'cumulus',{_s564Compact=true})
 if not recipe or recipe._s617BirthSeed~=o.seed or not recipe._s658 or
    not recipe._s531Anatomy or not recipe._s581CoherentBody then return end
 return {parts={},recipe=recipe,r={
  key=recipe.key,family=recipe.family,hash=recipe.hash,leanX=recipe.leanX,leanZ=recipe.leanZ,
  gap=recipe.gap,birthSeed=o.seed,owner=name,relief=recipe._s621Relief==true,
  folds=recipe._s625Folds==true,hires=hi,dims={w,h,d}}}
end

function M.start(state,c,t)
 state.source672={a=c.a.id,b=c.b.id,seedA=c.a.seed,seedB=c.b.seed,born=t}
 state.stats.preparations=(state.stats.preparations or 0)+1
end

function M.advance(state,pop,gen,interval)
 local job=state.source672
 if not job or job.failed or job.done or pop.time<=job.born or pop.time==job.tick then return end
 local elapsed=pop.time-(job.tick or pop.time)
 job.tick=pop.time
 local a,b=pop.findOwner(job.a,'cumulus'),pop.findOwner(job.b,'cumulus')
 if not a or not b or a.seed~=job.seedA or b.seed~=job.seedB then job.failed='source-changed';return end
 local depth=state.hires and gen.HI_DEPTH or gen.COMPACT_DEPTH
 if not depth or depth<1 or depth>32 then job.failed='source-budget';return end
 local target=min(4*depth,floor(4*depth*(pop.time-job.born)/interval+1e-8))
 local pos=job.pos or 0
 -- S697. A pending save stores only the work cursor. Previously the
 -- first tick paid for the entire saved prefix (up to 128 slices).
 -- Replay at up to three ordinary seconds of work per simulated second.
 -- Carry the fractional slice forward across split supply ticks, so a
 -- 60 Hz resume builds at most one slice even across a boundary.
 -- Late resumes may miss a contact boundary. M.update keeps that job
 -- alive for the next one, rechecking both owners before admission.
 local budget=M.MAX_SLICES
 if job.rebuild then
  local credit=(job.credit or 0)+12*depth*max(0,elapsed)/interval
  budget=min(3*M.MAX_SLICES,max(0,math.ceil(credit-1e-8)))
  job.credit=min(0,credit-budget)
  job.rebuild=target
 end
 for i=pos+1,min(pos+budget,target) do
  local key=i<=2*depth and 'left' or 'right'
  local src=job[key]
  if not src then
   src=open(gen,key=='left' and a or b,state.hires)
   if not src then job.failed='source-recipe';return end
   job[key]=src
  end
  if not src.hot then
   local layer=(i-1)%depth+1
   local phase=floor((i-1)/depth)%2
   local d=src.r.dims
   local slice=gen.makeSlice(src.recipe,layer,phase,d[1],d[2],depth)
   if type(slice)~='string' or #slice~=d[1]*d[2]*2 then job.failed='invalid-packed-density';return end
   src.parts[layer]=slice
   if layer==depth then
    if phase==0 then src.a=table.concat(src.parts);src.parts={}
    else src.b=table.concat(src.parts);src.parts=nil;src.recipe=nil end
   end
   state.stats.coldSlices=(state.stats.coldSlices or 0)+1
  end
  job.pos=i
 end
 if job.rebuild and (job.pos or 0)>=target then job.rebuild=nil end
 job.done=job.pos==4*depth
end
return M
