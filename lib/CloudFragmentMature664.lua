-- S664. Evidence of separation before late evaporation, on the same
-- acknowledged S416 A/B field. One bit per source site remembers the
-- previously connected core. No source texture or renderer object retained.
local M={HISTORY=24,MAX_GAP=384,MAX_MIX=.23,MIN_SCALE=.98}
local min,max,abs,floor=math.min,math.max,math.abs,math.floor
local bits={1,2,4,8,16,32,64,128}
local function mask(labels,pause)
 local m={}
 for i=1,#labels,8 do
  if pause and i%512==1 then pause() end
  local byte=0
  for j=0,7 do if labels[i+j]==1 then byte=byte+bits[j+1] end end
  m[#m+1]=string.char(byte)
 end
 return table.concat(m)
end
local function contains(m,i)
 return floor(m:byte(floor((i-1)/8)+1)/bits[(i-1)%8+1])%2==1
end
local function remember(ctx,r)
 local history=ctx.state._s664History
 local count,oldest=0,nil
 for id,v in pairs(history) do
  count=count+1
  if not oldest or v.time<history[oldest].time or (v.time==history[oldest].time and id<oldest) then oldest=id end
 end
 if count>=M.HISTORY and not history[ctx.owner.id] then history[oldest]=nil end
 history[ctx.owner.id]=r
end
local function advanced(prior,f,d)
 if not (prior and prior.key==f.key and prior.ownerKey==f.owner and prior.seed==f.seed and
         prior.phase==f.receipt.phase and prior.rough==f.receipt.rough and prior.feather==f.feather and
         f.observedTime>prior.time and f.observedTime-prior.time<=M.MAX_GAP and f.age>prior.age and
         f.receipt.mix>prior.mix and f.receipt.mix-prior.mix<=M.MAX_MIX and
         f.receipt.erosion>=prior.erosion) then return false end
 for i=1,3 do
  if d[i]~=prior.dims[i] or abs(prior.extent[i]-f.extent[i])>max(.01,.02*f.extent[i]) or
     abs(prior.offset[i]-f.offset[i])>max(.01,.02*f.extent[i]) then return false end
 end
 return true
end
function M.resolve(rho,labels,d,extent,total,peak,ctx,detect,assign,record,limits,pause)
 local state,f,w=ctx.state,ctx.frame,ctx.watch
 state._s664History=state._s664History or {}
 local history,id=state._s664History,ctx.owner.id
 local prior=history[id]
 if not advanced(prior,f,d) then prior=nil;history[id]=nil end
 -- Freeze the absolute density cut across the three observations. A rising
 -- peak alone cannot sever a neck. Recheck it at exactly the onset cut.
 local threshold=prior and prior.cut or max(.02,.10*peak)
 local groups,cut=detect(rho,labels,d[1],d[2],d[3],total,peak,false,ctx.limit,threshold,.05,pause)
 if not groups then history[id]=nil;return nil,cut end
 if #groups<2 then
  if #groups==1 and groups[1].share>=.5 then
   local r=record(f,d)
   r.cut,r.mix,r.ownerKey,r.mask=threshold,f.receipt.mix,f.owner,mask(labels,pause)
   remember(ctx,r)
  else history[id]=nil end
  return nil,'connected'
 end
 if not prior then return nil,'no-connected-history' end
 local overlap=1
 for _,g in ipairs(groups)do
  local matched,weight=0,0
  for j,k in ipairs(g.cells)do
   if pause and j%512==0 then pause() end
   weight=weight+rho[k]
   if contains(prior.mask,k) then matched=matched+rho[k] end
  end
  overlap=min(overlap,matched/weight)
 end
 -- A newly condensed island or a previously unrelated roll is not a
 -- separated part of this core. A majority of each must already belong.
 if overlap<.5 then history[id]=nil;return nil,'unrelated-core' end
 if not w then
  local watch=record(f,d)
  watch.owner,watch.ownerKey,watch.mix=ctx.owner,f.owner,f.receipt.mix
  watch.mature,watch.peaks,watch.cut,watch.overlap=true,{},cut,overlap
  for i,g in ipairs(groups) do watch.peaks[i]=g.hot end
  state._s655Watch=watch
  return nil,'topology-dwell'
 end
 local gap=f.observedTime-w.time
 if not w.mature or not advanced(w,f,d) or gap<limits.DWELL or gap>limits.MAX_GAP or
    #groups~=#w.peaks or w.cut~=cut then return nil,'topology-changed' end
 local seen={}
 for _,k in ipairs(w.peaks) do
  local label=labels[k]
  if not label or label<1 or seen[label] then return nil,'topology-changed' end
  seen[label]=true
 end
 ctx.evidence={connected=prior.time,first=w.time,confirmed=f.observedTime,
   onsetCut=w.cut,confirmCut=cut,peak=peak,cores=#groups,mature=true,
   minShared=min(w.overlap,overlap),mixBefore=prior.mix,mixAfter=f.receipt.mix}
 return assign(rho,labels,d,extent,groups,pause)
end
return M
