-- S655, opt-in. Topology is measured in the evolving S652 material, not
-- projected pixels, draw counts or the number of disconnected birth rolls.
-- The density cut identifies load-bearing cores ONLY. Every positive half,
-- including detached mist, still goes into one of the original S646 crops.
local M={MIN_EROSION=.08,DWELL=6,MAX_GAP=20}
local floor,min,max,abs=math.floor,math.min,math.max,math.abs

-- A whole-volume topology scan revisits each source half up to eight times.
-- Decode once, validating even the unused edges. Arrays are temporary and
-- capped by S646's cell budget. Keep S617's exact X/Z/Y summation order.
local function axis(u,n)
 local p=max(0,min(n-1,u*n-.5))
 local a=floor(p)
 return a,min(n-1,a+1),p-a
end
local function sample(t,base,step,z,y,fx,fz,fy)
 local u,v,w=1-fx,1-fz,1-fy
 if fy==0 then
  return t[base]*u*v+t[base+z]*u*fz+t[base+step]*fx*v+t[base+step+z]*fx*fz
 end
 return t[base]*u*v*w+t[base+y]*u*v*fy+
        t[base+z]*u*fz*w+t[base+z+y]*u*fz*fy+
        t[base+step]*fx*v*w+t[base+step+y]*fx*v*fy+
        t[base+step+z]*fx*fz*w+t[base+step+z+y]*fx*fz*fy
end
function M.reader(a,b,d,packed,pause)
 local nx,nz,ny=d[1],d[2],d[3]
 -- X/Z/Y traversal needs at most two adjacent Y planes. Validate the high
 -- byte of every R16F, even unsampled guard cells. 0x7c is the first NaN
 -- or infinity exponent and 0x80 begins the negative half range (S617).
 local n=nx*nz
 for i=1,n*ny do
  if pause and i%512==0 then pause() end
  local l,r=a:byte(2*i),b:byte(2*i)
  if not l or not r or l>=124 or r>=124 then return nil end
 end
 local l,r,at={},{},{}
 local function plane(y)
  local p=y%2
  if at[p]==y then return end
  local offset,base=p*n,y*n
  for i=1,n do
   if pause and i%512==0 then pause() end
   local j=2*(base+i)
   l[offset+i]=packed.decode(a:byte(j-1,j))
   r[offset+i]=packed.decode(b:byte(j-1,j))
  end
  at[p]=y
 end
 local prior
 return function(u,v,w)
  local x,x1,fx=axis(u,nx)
  local z,z1,fz=axis(v,nz)
  local y,y1,fy=axis(w,ny)
  if prior~=y then plane(y);plane(y1);prior=y end
  local base=1+x+nx*z+(y%2)*n
  local dx,dz,dy=x1-x,(z1-z)*nx,((y1%2)-(y%2))*n
  return sample(l,base,dx,dz,dy,fx,fz,fy),sample(r,base,dx,dz,dy,fx,fz,fy)
 end
end

-- Each scan uses the S646 interval budget. Remember one candidate for the
-- next scan, then resume round-robin regardless of confirmation or failure.
-- A weak-key table retains only tiny prior-connected receipts, no textures.
function M.begin(state,o,maxParts,mature)
 state._s655History=state._s655History or setmetatable({},{__mode='k'})
 local w=state._s655Watch
 state._s655Watch=nil
 return {state=state,owner=o,frame=o._s646Frame,limit=maxParts,mature=mature,
         prior=state._s655History[o],watch=w and w.owner==o and w or nil}
end

local function sameSource(a,f,d)
 if not a or a.key~=f.key or a.seed~=f.seed or a.feather~=f.feather or
    a.phase~=f.receipt.phase or a.rough~=f.receipt.rough or
    f.age<=a.age or f.observedTime<=a.time or f.receipt.erosion<=a.erosion then return false end
 for i=1,3 do
  if a.dims[i]~=d[i] or abs(a.extent[i]-f.extent[i])>max(.01,.02*a.extent[i]) or
     abs(a.offset[i]-f.offset[i])>max(.01,.02*a.extent[i]) then return false end
 end
 return true
end

local function record(f,d)
 return {key=f.key,seed=f.seed,feather=f.feather,phase=f.receipt.phase,rough=f.receipt.rough,
         age=f.age,time=f.observedTime,erosion=f.receipt.erosion,dims={d[1],d[2],d[3]},
         extent=f.extent,offset=f.offset}
end

-- 26 neighbours include diagonal bridges. A core must carry a meaningful
-- share of the field, not a single hot cell or a quantization island.
local function cores(rho,labels,nx,nz,ny,total,peak,confirm,limit,fixed,share,pause)
 local cut=fixed or max(.016,.08*peak)*(confirm and 1.15 or 1)
 local minimum=total*(share or (confirm and .025 or .035))
 -- Count across cores. Thousands of tiny islands can each finish before
 -- the checkpoint, even though their combined flood is a whole field.
 local groups,visited={},0
 for i=1,#rho do
  if pause and i%512==0 then pause() end
  if not labels[i] and rho[i]>=cut then
   local q={i}
   local head,weight,wx,wy,wz,hot=1,0,0,0,0,i
   labels[i]=-1
   while head<=#q do
    visited=visited+1
    if pause and visited%512==0 then pause() end
    local k=q[head];head=head+1
    local x,z,y=(k-1)%nx,floor((k-1)/nx)%nz,floor((k-1)/(nx*nz))
    local value=rho[k]
    if value>rho[hot] then hot=k end
    weight=weight+value;wx=wx+value*x;wy=wy+value*y;wz=wz+value*z
    for yy=max(0,y-1),min(ny-1,y+1) do
     for zz=max(0,z-1),min(nz-1,z+1) do
      local base=1+nx*(zz+nz*yy)
      for j=base+max(0,x-1),base+min(nx-1,x+1) do
       if not labels[j] and rho[j]>=cut then labels[j]=-1;q[#q+1]=j end
      end
     end
    end
   end
   if #q>=12 and weight>=minimum and rho[hot]>=peak*.2 then
    local label=#groups+1
    if label>limit then return nil,'render-component-budget' end
    for j,k in ipairs(q) do
     if pause and j%512==0 then pause() end
     labels[k]=label
    end
    groups[label]={cells=q,hot=hot,share=weight/total,x=wx/weight,y=wy/weight,z=wz/weight}
   end
  end
 end
 return groups,cut
end

-- Flood out from all cores together through positive support. Fully isolated
-- wisps have no connected route, so use nearest core in WORLD spacing.
-- No extra occupied samples are introduced and zero guard cells remain zero.
local function assign(rho,labels,d,extent,groups,pause)
 local nx,nz,ny=d[1],d[2],d[3]
 local dx,dy,dz=2*extent[1]/nx,2*extent[2]/ny,2*extent[3]/nz
 local todo,parts={},{}
 for label,g in ipairs(groups) do
  parts[label]=g.cells
  for j,i in ipairs(g.cells) do
   if pause and j%512==0 then pause() end
   todo[#todo+1]=i
  end
 end
 local head=1
 while head<=#todo do
  if pause and head%512==0 then pause() end
  local k=todo[head];head=head+1
  local x,z,y=(k-1)%nx,floor((k-1)/nx)%nz,floor((k-1)/(nx*nz))
  local label=labels[k]
  local q=parts[label]
  for yy=max(0,y-1),min(ny-1,y+1) do
   for zz=max(0,z-1),min(nz-1,z+1) do
    local base=1+nx*(zz+nz*yy)
    for j=base+max(0,x-1),base+min(nx-1,x+1) do
     if rho[j]>0 and (labels[j] or 0)<=0 then
      labels[j]=label;q[#q+1]=j;todo[#todo+1]=j
     end
    end
   end
  end
 end
 for i=1,#rho do
  if pause and i%512==0 then pause() end
  if rho[i]>0 and (labels[i] or 0)<=0 then
   local x,z,y=(i-1)%nx,floor((i-1)/nx)%nz,floor((i-1)/(nx*nz))
   local closest,cost=1,math.huge
   for label,g in ipairs(groups) do
    local distance=((x-g.x)*dx)^2+((y-g.y)*dy)^2+((z-g.z)*dz)^2
    if distance<cost then closest,cost=label,distance end
   end
   labels[i]=closest
   local q=parts[closest];q[#q+1]=i
  end
 end
 return parts
end

function M.resolve(rho,labels,d,extent,total,ctx,peak,pause)
 local f,prior,w=ctx.frame,ctx.prior,ctx.watch
 if not peak then
  peak=0
  for i=1,#rho do peak=max(peak,rho[i]) end
 end
 if peak<.08 then return nil,'diffuse-only' end
 -- Avoid allocating a full flood map for an already diffuse scan.
 if labels[1]==nil then
  for i=1,#rho do
   if pause and i%512==0 then pause() end
   labels[i]=false
  end
 end
 if ctx.mature then
  return ctx.mature.resolve(rho,labels,d,extent,total,peak,ctx,cores,assign,record,M,pause)
 end
 local confirm=sameSource(w,f,d)
 local groups,cut=cores(rho,labels,d[1],d[2],d[3],total,peak,confirm,ctx.limit,nil,nil,pause)
 if not groups then return nil,cut end
 if #groups<2 then
  if #groups==1 and groups[1].share>=.5 then
   ctx.state._s655History[ctx.owner]=record(f,d)
  end
  return nil,'connected'
 end
 -- A pair that was already separate at birth is not evidence of a split.
 if not sameSource(prior,f,d) then return nil,'no-connected-history' end
 if not w then
  local nextWatch=record(f,d)
  nextWatch.owner=ctx.owner;nextWatch.peaks={};nextWatch.cut=cut
  for i,g in ipairs(groups) do nextWatch.peaks[i]=g.hot end
  ctx.state._s655Watch=nextWatch
  return nil,'topology-dwell'
 end
 local elapsed=f.observedTime-w.time
 if not confirm or elapsed<M.DWELL or elapsed>M.MAX_GAP or #groups~=#w.peaks then
  return nil,'topology-changed'
 end
 -- Each old peak must belong to a distinct surviving core. A merge beside
 -- a new split cannot pass simply because the component count is unchanged.
 local seen={}
 for _,k in ipairs(w.peaks) do
  local label=labels[k]
  if not label or label<1 or seen[label] then return nil,'topology-changed' end
  seen[label]=true
 end
 ctx.evidence={connected=prior.time,first=w.time,confirmed=f.observedTime,
               onsetCut=w.cut,confirmCut=cut,peak=peak,cores=#groups}
 return assign(rho,labels,d,extent,groups,pause)
end
return M
