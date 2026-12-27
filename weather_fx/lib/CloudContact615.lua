-- S615 contact fields. S659 optionally retains conservative mixed material across saves.
-- A bounded proof stage, NOT a replacement for the renderer's independent volumes.
local V=...
local G=V.require('CloudContactGrid615')
local F=V.require('AmbientFootprint563')
local Packed=V.require('CloudContactPacked617')
local Optics=V.require('CloudCondensate580')
local M={INTERVAL=8,MAX_PAIRS=2,MAX_AGE=160,STEP={18,18,12},FINE_STEP={9,9,6},HI_STEP={6,6,4},TIGHT_STEP={4,4,3},TIGHT_FALLBACK={5,5,3.5},N=12}
M._S659ConservativeGridTrial=false
local min,max,floor,sin,sqrt,abs=math.min,math.max,math.floor,math.sin,math.sqrt,math.abs
local function clamp(x,a,b)return max(a,min(b,x))end
local function smooth(x)x=clamp(x,0,1);return x*x*(3-2*x)end
local function hash(x,z,s)local n=sin(x*127.1+z*311.7+s*74.7)*43758.5453123;return n-floor(n) end
function M.frame(P,o,height)
 -- Exactly the persistent Cu centre jitter, S563 horizontal span, and final
 -- ordinary Cu volume clamps. For the current band (86..146) and the
 -- renderer's .72..1.82 scale, mature Cu spans at most
 -- max(50, .56*60*1.82) before the 42-unit half-height floor.
 if o.family~='cumulus' or o.layer~=1 or o.baseY~=86 or o.topY~=146 then return nil end
 height=clamp(height,.72,1.82)
 local x,z=P.position(o);x=x+(hash(o.ix,o.iz,232)*.76-.38)*P.cell;z=z+(hash(o.ix,o.iz,233)*.76-.38)*P.cell
 local y=(o.baseY+(o.topY-o.baseY)*(.45+hash(o.ix,o.iz,734)*.20))*height
 local sx,sz=F.span(o,P.cell);if not sx then return nil end
 return {id=o.id,seed=o.seed,center={x,z,y},extent={max(82,min(220,sx*.59)),max(66,min(220,sz*.58)),42},family=o.family,phase='liquid',owner=o,height=height}
end
local function mature(P,o)
 if not o or o.family~='cumulus' or o.humidity<.35 then return false end
 local _,grow,decay=P.envelope(o);return grow>=.999 and decay<1e-6
end
local function close(a,b)
 for d=1,3 do if abs(a.center[d]-b.center[d])>a.extent[d]+b.extent[d]+M.STEP[d] then return false end end
 return abs(a.center[3]-b.center[3])<a.extent[3]+b.extent[3]
end
local function resident(f,gen)
 if not gen.contactPackedPair then return nil,'packed-interface-unavailable' end
 local a,b,r=gen.contactPackedPair('ambient:cumulus:'..f.owner.id,'cumulus',f.owner.seed)
 if not r or not Packed.valid(a,r.dims) or not Packed.valid(b,r.dims) then return nil,'packed-source-not-ready' end
 return {a=a,b=b,r=r}
end
-- S673. The unfeathered 64x48x32 route samples exactly at the centre
-- of each packed Y layer. Its Y fraction is exactly zero (power of two),
-- so two scratch planes suffice. Preserve S655's X/Z summation order and
-- byte validation, including the unused margins beyond the shear.
local function sampleHigh(f,rawA,rawB,motion,blend)
 local nx,nz,ny=64,48,32
 local plane=nx*nz
 local left,right,base,step,weight={},{},{},{},{}
 local out=f.rho
 for y=1,ny do
  local offset=(y-1)*plane
  for i=1,plane do
   local at=2*(offset+i)
   local a=Packed.decode(rawA:byte(at-1,at))
   local b=Packed.decode(rawB:byte(at-1,at))
   if not a or not b then return nil,'invalid-packed-density' end
   left[i],right[i]=a,b
  end
  local top=smooth(((y-.5)/ny-.22)/.64)
  local shiftX,shiftZ=motion.shape[3]*top,motion.shape[4]*top
  for x=1,nx do
   local u=(x-.5)/nx-shiftX
   if u>=0 and u<=1 then
    local p=clamp(u*nx-.5,0,nx-1)
    local j=floor(p)
    base[x],step[x],weight[x]=j+1,min(nx-1,j+1)-j,p-j
   else base[x]=false end
  end
  for z=1,nz do
   local v=(z-.5)/nz-shiftZ
   local row=offset+(z-1)*nx
   if v>=0 and v<=1 then
    local p=clamp(v*nz-.5,0,nz-1)
    local j=floor(p)
    local iz,dz,fz=j*nx,(min(nz-1,j+1)-j)*nx,p-j
    local wz=1-fz
    for x=1,nx do
     local ix=base[x]
     if ix then
      local l,r=iz+ix,iz+ix+step[x]
      local fx=weight[x];local wx=1-fx
      local a=left[l]*wx*wz+left[l+dz]*wx*fz+left[r]*fx*wz+left[r+dz]*fx*fz
      local b=right[l]*wx*wz+right[l+dz]*wx*fz+right[r]*fx*wz+right[r+dz]*fx*fz
      out[row+x]=clamp(a+(b-a)*blend,0,1)
     else out[row+x]=0 end
    end
   else
    for x=1,nx do out[row+x]=0 end
   end
  end
 end
 return f
end
local function source(P,f,gen,packed,fine,conservative)
 -- Use the exact compact source recipe and immutable birth owner. A coarse
 -- analytic sample of its two phases, including current mature-source shear,
 -- is not a byte-identical substitute for GPU trilinear packed density.
 local o=f.owner;local r,rawA,rawB
 if packed then
  rawA,rawB,r=packed.a,packed.b,packed.r
 else
  r=gen.recipe('ambient:cumulus:'..o.id,'cumulus',{_s564Compact=true})
  if not r or not r._s531Anatomy or not r._s581CoherentBody then return nil,'recipe-unqualified' end
 end
 local age=clamp(o.age/o.life,0,1);local blend=.05+.90*smooth((age-.04)/.90)
 local motion=V.require('CloudMorphodynamics417').controls(r,{age=age,sourceOwner=r.key,growth=1,dissolution=0})
 if not motion then return nil end
 f.hires=r.hires==true;local n=M.N;f.dims=fine and {r.dims[1],r.dims[2],r.dims[3]} or {n,n,n};f.rho={}
 local reader
 if packed and fine then
  -- S697. Both fine contact modes use the same trilinear arithmetic.
  -- Reuse two planes instead of decoding two eight-corner stencils for
  -- every voxel when persistent transport is disabled. Preserve the
  -- legacy sampled-only validity test if an unused margin is malformed.
  if r.dims[1]*r.dims[2]*r.dims[3]>G.MAX_FINE_SOURCE then return nil,'source-budget' end
  if f.hires and r.relief==true and r.dims[1]==64 and r.dims[2]==48 and r.dims[3]==32 then
   local sampled,why=sampleHigh(f,rawA,rawB,motion,blend)
   if sampled or conservative then return sampled,why end
  else
   reader=V.require('CloudFragmentTopology655').reader(rawA,rawB,r.dims,Packed)
   if conservative and not reader then return nil,'invalid-packed-density' end
  end
 end
 local function sample(x,z,y)
  local u,v,w=(x-.5)/f.dims[1],(z-.5)/f.dims[2],(y-.5)/f.dims[3]
  local top=smooth((w-.22)/.64);u=u-motion.shape[3]*top;v=v-motion.shape[4]*top
  if u<0 or u>1 or v<0 or v>1 then return 0 end
  local a,b
  if reader then a,b=reader(u,v,w)
  elseif packed then a=Packed.sample(rawA,r.dims,u,v,w);b=Packed.sample(rawB,r.dims,u,v,w)
  else a=gen.sample(r,2*u-1,2*w-1,2*v-1,0);b=gen.sample(r,2*u-1,2*w-1,2*v-1,1) end
  if a==nil or b==nil then return nil end
  -- Coarse field respects smooth zero-density source boundaries; only genuine
  -- occupied material qualifies contact. No optical boost or alpha merging.
  local feather=smooth((min(u,1-u,v,1-v)-.018)/.112)*smooth((min(w,1-w)-.024)/.131)
  if r.relief==true then feather=1 end -- source already has finite compact support
  return clamp((a+(b-a)*blend)*feather,0,1)
 end
 local i=0
 for y=1,f.dims[3] do for z=1,f.dims[2] do for x=1,f.dims[1] do
  local v=sample(x,z,y);if v==nil then return nil,'invalid-packed-density' end
  i=i+1;f.rho[i]=v
 end end end
 return f
end
-- Sweep actual X bounds. Keep only two candidate records (first/wrap and next)
-- so even a crowded or degenerate 1,600-owner population cannot create a huge
-- list of pairs. Stable owner-key ordering makes scheduling deterministic.
function M.worldCandidate(state,P,height,used,seeded)
 local frames={};for _,o in pairs(P.records)do if mature(P,o) and not used[o.id] then local f=M.frame(P,o,height);if f then frames[#frames+1]=f end end end
 table.sort(frames,function(a,b)local x,y=a.center[1]-a.extent[1],b.center[1]-b.extent[1];if x==y then return a.id<b.id end;return x<y end)
 local first,nextOne,count=nil,nil,0
 for i,a in ipairs(frames) do
  for j=i+1,#frames do
   local b=frames[j];if b.center[1]-b.extent[1]>a.center[1]+a.extent[1]+M.STEP[1] then break end
   if close(a,b) then
    local lo,hi=a,b;if a.id>b.id then lo,hi=b,a end;local k=lo.id..'/'..hi.id
    if not state.blocked[k] then
     count=count+1
     if seeded then
      -- Rank likely contacts in volume coordinates. Never use cache state,
      -- distance to the observer or projected screen overlap as evidence.
      local d=0
      for axis=1,3 do
       local u=(a.center[axis]-b.center[axis])/(a.extent[axis]+b.extent[axis])
       d=d+u*u
      end
      if not first or d<first.d or (d==first.d and k<first.key) then first={key=k,a=lo,b=hi,d=d} end
     else
      if not first or k<first.key then first={key=k,a=lo,b=hi} end
      if (not state.afterKey or k>state.afterKey) and (not nextOne or k<nextOne.key) then nextOne={key=k,a=lo,b=hi} end
     end
    end
   end
  end
 end
 state.stats.worldCandidates=count
 return nextOne or first
end
function M.new()
 return {pairs={},blocked={},clock=nil,cursor=0,stats={ticks=0,attempts=0,accepted=0,transportSteps=0,retired=0,maxCells=0,maxMassError=0,maxOverlapGain=0,drawChecks=0,drawMismatch=0,maxFrameError=0,noContact=0,reasons={}}}
end
local function reason(state,why)state.stats.reasons[why]=(state.stats.reasons[why] or 0)+1 end
function M.update(state,P,gen,height)
 local t=P.time;local packed=P._S617ResidentContactTrial==true
 local fine=packed and P._S619FineContactTrial==true
 local relief=gen._S621ConvectiveReliefTrial==true
 local hires=relief and gen._S624HighDetailTrial==true
 local folds=hires and gen._S625FoldedCondensateTrial==true
 local tight=hires and fine and P._S627OccupiedContactGridTrial==true
 local detail=fine and P._S622DetailAdvectionTrial==true
 local mixing=fine and P._S623LocalMixTrial==true
 local conservative=detail and M._S659ConservativeGridTrial==true
 -- The same two IDs can now point at different compact A/B sources.
 -- Never let a grid from a previous density revision replace their draws.
 local ready=gen._S531AllGenusSourceAnatomyTrial and gen._S561CompactAmbientTrial or false
 local seeded=ready and gen._S658SeededCondensateTrial==true
 local anatomy=seeded and gen._S668CloudAnatomyTrial==true
 local edge671=anatomy and gen._S671BoundaryTrial==true
 local world=conservative and P._S657WorldSeedTrial==true and seeded and gen.makeSlice~=nil
 if state.clock and t<state.clock then return M.new() end
 -- Save restore may precede installation of the compact source profile.
 if state._s672Restored and conservative and not ready then
  -- Waiting for the generator profile earns no replay budget.
  if state.source672 then state.source672.tick=t end
  return state
 end
 state._s672Restored=nil
 if state.conservative~=nil and (state.conservative~=conservative or state.world672~=world) then state=M.new() end
 if state.ready~=nil and (state.ready~=ready or state.seeded~=seeded or state.anatomy~=anatomy or state.edge671~=edge671) then state=M.new() end
 if state.packed~=nil and (state.packed~=packed or (state.fine==true)~=fine or (state.relief==true)~=relief or (state.hires==true)~=hires or (state.folds==true)~=folds or (state.tight==true)~=tight or (state.detail==true)~=detail or (state.mixing==true)~=mixing) then state=M.new() end
 state.packed=packed;state.fine=fine;state.relief=relief;state.hires=hires;state.folds=folds;state.tight=tight;state.detail=detail;state.mixing=mixing
 state.conservative,state.world672=conservative,world
 state.ready,state.seeded,state.anatomy=ready,seeded,anatomy
 state.edge671=edge671
 local prepare=world and V.require('CloudContactSource672')
 if prepare and state.source672 then
  local ok=pcall(prepare.advance,state,P,gen,M.INTERVAL)
  if not ok then state.source672.failed='source-preparation' end
 end
 if state.clock and t-state.clock<M.INTERVAL then return state end
 state.clock=t;local S=state.stats;S.ticks=S.ticks+1
 if not ready then reason(state,'source-route-not-ready');return state end
 local owners={};for _,o in pairs(P.records)do owners[o.id]=o end
 local used,count={},0
 local keys={};for k in pairs(state.pairs)do keys[#keys+1]=k end;table.sort(keys)
 for _,k in ipairs(keys) do
  local p=state.pairs[k];local a,b=owners[p.a],owners[p.b];local ok,why
  if not a or not b or a.age>=a.life or b.age>=b.life or
     (not world and (not mature(P,a) or not mature(P,b))) or a.seed~=p.seedA or b.seed~=p.seedB then why='owner-no-longer-mature'
  elseif not conservative and t-p.born>M.MAX_AGE then why='proof-window-ended'
  elseif not conservative and t-p.last>M.INTERVAL*3 then why='simulation-gap'
  else
   local fa,fb=M.frame(P,a,height),M.frame(P,b,height)
   if not fa or not fb or fa.height~=p.height or fb.height~=p.height then why='source-frame-changed'
   else
    local da,db={},{};for d=1,3 do da[d]=fa.center[d]-p.centerA[d];db[d]=fb.center[d]-p.centerB[d] end
    local grid=p.grid
    if conservative then
     grid,why=G.transport659(p.grid,da,db)
     ok=grid~=nil
    else ok,why=G.advect(grid,da,db,detail) end
    if ok then
     local elapsed=t-p.last;local coeff=min(.12,.10*elapsed/M.INTERVAL)
     local step=mixing and G.stepDetail or G.step
     local good,contacts=step(grid,coeff)
     -- Smaller cells reduce numerical smear. Two stable local mixing
     -- substeps preserve positivity; fine-grid diffusion calibration is
     -- deliberately a separate research trial, not equivalent to S616.
     if good and fine and not mixing then good,contacts=step(grid,coeff) end
     -- Each owner retains its tracer through dissolution. Debit the
     -- actual removed density-volume from its own budget only on commit.
     local ea,eb,lossA,lossB=p.erosionA or 0,p.erosionB or 0,p.evaporatedA or 0,p.evaporatedB or 0
     if good and world then
      local _,_,toA=P.envelope(a)
      local _,_,toB=P.envelope(b)
      ea,eb=max(ea,toA),max(eb,toB)
      local daLoss,dbLoss=G.erode672(grid,p.erosionA or 0,ea,p.erosionB or 0,eb)
      lossA,lossB=lossA+daLoss,lossB+dbLoss
     end
     local ma,mb,overlap,neg=G.metrics(grid)
     local err=max(abs(ma+lossA-p.massA),abs(mb+lossB-p.massB))
     S.maxMassError=max(S.maxMassError,err)
     S.maxCells=max(S.maxCells,#grid.a)
     if not good or neg < -1e-9 or err>max(1e-6,1e-10*max(p.massA,p.massB)) then
      ok=false;why='material-invariant';reason(state,'material-invariant-failed')
     else
      if conservative then
       -- Commit only after both independent tracer budgets pass. A separated
       -- pair keeps its mixed fields, but the solver exchanges no material
       -- across a dry interface. Never infer a permanent physical union.
       S.fluxBound=(S.fluxBound or 0)+grid.fluxBound
       if grid.coarsened then S.coarsened=(S.coarsened or 0)+1 end
       if #grid.a<#p.grid.a then S.compactions=(S.compactions or 0)+1 end
       if p.deferred then S.resumed=(S.resumed or 0)+1 end
       if elapsed>M.INTERVAL*3 then S.longGaps=(S.longGaps or 0)+1 end
       if contacts==0 and p.contacts~=0 then S.separations=(S.separations or 0)+1 end
       if contacts>0 and p.contacts==0 then S.recontacts=(S.recontacts or 0)+1 end
      end
      if world then
       p.erosionA,p.erosionB=ea,eb
       p.evaporatedA,p.evaporatedB=lossA,lossB
       if ea>0 or eb>0 then S.decaySteps=(S.decaySteps or 0)+1 end
      end
      p.grid=grid;p.deferred=nil
      S.maxOverlapGain=max(S.maxOverlapGain,overlap-p.initialOverlap)
      p.last=t;p.centerA,p.centerB=fa.center,fb.center;p.overlap=overlap;p.contacts=contacts
      p.sigmaA,p.sigmaB=Optics.coefficient(a),Optics.coefficient(b)
      S.transportSteps=S.transportSteps+1
      used[p.a],used[p.b]=true,true;count=count+1
     end
    end
   end
  end
  if not ok then
   if conservative and (why=='grid-budget' or why=='boundary-flux' or why=='material-invariant') then
    -- Existing fields remain immutable on pressure. Never draw this stale
    -- pose. Retry from the last good centers on the next simulation tick.
    p.deferred=why;used[p.a],used[p.b]=true,true;count=count+1
    S.deferred=(S.deferred or 0)+1;reason(state,why)
   else
    if world then
     -- Close the shared budget explicitly. Material at expiry leaves
     -- the simulation. A surviving source returns to the independent
     -- renderer and no longer carries a simulated shared grid.
     local ma,mb=G.metrics(p.grid)
     local lost=(p.evaporatedA or 0)+(p.evaporatedB or 0)
     local live=(a and a.age<a.life and ma or 0)+(b and b.age<b.life and mb or 0)
     S.released=(S.released or 0)+live
     S.expired=(S.expired or 0)+max(0,ma+mb-live)
     S.evaporated=(S.evaporated or 0)+lost
     S.retiredMass=(S.retiredMass or 0)+p.massA+p.massB
    end
    state.pairs[k]=nil;state.blocked[k]=t+160;S.retired=S.retired+1;reason(state,why or 'unknown-retirement')
   end
  end
 end
 for k,till in pairs(state.blocked) do if till<t then state.blocked[k]=nil end end
 if count>=M.MAX_PAIRS then return state end
 local c,left,right
 if world then
  local job=state.source672
  if not job then
   local nextJob=M.worldCandidate(state,P,height,used,true)
   if nextJob then prepare.start(state,nextJob,t) end
   return state
  end
  if not job.done and not job.failed then return state end
  state.source672=nil
  local k=job.a..'/'..job.b
  local a,b=owners[job.a],owners[job.b]
  if job.failed or used[job.a] or used[job.b] or not mature(P,a) or not mature(P,b)
     or job.seedA~=a.seed or job.seedB~=b.seed then
   reason(state,job.failed or 'source-changed');state.blocked[k]=t+40;return state
  end
  local fa,fb=M.frame(P,a,height),M.frame(P,b,height)
  if not fa or not fb or not close(fa,fb) then reason(state,'no-longer-near');return state end
  c={key=k,a=fa,b=fb}
  left,right=job.left,job.right
 elseif packed then c=M.worldCandidate(state,P,height,used);if c then state.afterKey=c.key end
 else
 -- Retain original S616 discovery when the new experiment is OFF.
 local candidates={}
 for _,o in pairs(P.records)do if mature(P,o) and not used[o.id] then
  local a=M.frame(P,o,height)
  if a then for dz=-2,2 do for dx=-2,2 do
   local b=P.get(o.ix+dx,o.iz+dz,o.layer)
   if b and o.id<b.id and not used[b.id] and mature(P,b) then
    local k=o.id..'/'..b.id
    if not state.blocked[k] then local f=M.frame(P,b,height);if f and close(a,f) then candidates[#candidates+1]={key=k,a=a,b=f} end end
   end
  end end end
 end end
 table.sort(candidates,function(a,b)return a.key<b.key end)
 if #candidates==0 then return state end
 state.cursor=state.cursor%#candidates+1;c=candidates[state.cursor]
 end
 if not c then return state end
 S.attempts=S.attempts+1
 -- Check both immutable CPU pairs before sampling either one. A cold B
 -- used to incur a complete decode and resample of A on every retry.
 local why
 if packed and not left then
  left,why=resident(c.a,gen)
  if left then right,why=resident(c.b,gen) end
  if not right then reason(state,why);state.blocked[c.key]=t+40;return state end
 end
 local a,why=source(P,c.a,gen,left,fine,conservative)
 if not a then reason(state,why or 'recipe-unqualified');state.blocked[c.key]=t+40;return state end
 local b,why=source(P,c.b,gen,right,fine,conservative)
 if not b then reason(state,why or 'recipe-unqualified');state.blocked[c.key]=t+40;return state end
 local high=fine and a.hires and b.hires
 local g,why
 if tight and high then
  g,why=G.pair(a,b,M.TIGHT_STEP,.012,true,true)
  if not g and why=='grid-budget' then g,why=G.pair(a,b,M.TIGHT_FALLBACK,.012,true,true);if g then reason(state,'tight-grid-budget-fallback') end end
 end
 if not (tight and high) or (not g and why=='grid-budget') then
  g,why=G.pair(a,b,high and M.HI_STEP or (fine and M.FINE_STEP or M.STEP),.012,fine)
  if high and not g and why=='grid-budget' then g,why=G.pair(a,b,M.FINE_STEP,.012,true);if g then reason(state,'fine-grid-budget-fallback') end end
 end
 if not g then S.noContact=S.noContact+1;reason(state,why);state.blocked[c.key]=t+48;return state end
 local ma,mb,overlap=G.metrics(g)
 if conservative then
  local delta=max(abs(ma-g.massA),abs(mb-g.massB))
  S.maxAdmissionError=max(S.maxAdmissionError or 0,delta)
  if delta>max(1e-6,max(g.massA,g.massB)*1e-10) then
   reason(state,'admission-mass');state.blocked[c.key]=t+48;return state
  end
 end
 state.pairs[c.key]={grid=g,a=a.id,b=b.id,seedA=a.seed,seedB=b.seed,born=t,last=t,centerA=a.center,centerB=b.center,massA=ma,massB=mb,initialOverlap=overlap,overlap=overlap,height=a.height,sigmaA=Optics.coefficient(a.owner),sigmaB=Optics.coefficient(b.owner)}
 S.accepted=S.accepted+1;S.maxCells=max(S.maxCells,#g.a)
 return state
end
function M.audit(state,P,o,height,worldCenter,extent)
 local f=M.frame(P,o,height);if not f then return end
 local e=0
 -- Renderer XYZ versus simulation XZY.
 for i,d in ipairs({1,3,2})do e=max(e,abs(worldCenter[i]-f.center[d]),abs(extent[i]-f.extent[d])) end
 local S=state.stats;S.drawChecks=S.drawChecks+1;S.maxFrameError=max(S.maxFrameError,e);if e>1e-4 then S.drawMismatch=S.drawMismatch+1 end
end
return M
