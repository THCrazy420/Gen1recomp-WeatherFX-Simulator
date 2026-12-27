-- S615 bounded CPU contact field. Material is independent of draw authority.
-- Conservative cell-overlap remap for axis-aligned source grids (x,z,y).
-- Every field carries its own provenance. No visual alpha blending.
local M={MAX_CELLS=16000,MAX_SOURCE=16000,MAX_FINE_CELLS=160000,MAX_FINE_SOURCE=100000}
local floor,ceil,min,max,abs=math.floor,math.ceil,math.min,math.max,math.abs
local function finite(v)return type(v)=='number' and v==v and math.abs(v)<1e9 end
local function validate(s,fine)
 if type(s)~='table' or type(s.id)~='string' or #s.id==0 or type(s.center)~='table' or type(s.extent)~='table' or type(s.dims)~='table' or type(s.rho)~='table' then return false end
 local n=1
 for d=1,3 do
  if not finite(s.center[d]) or not finite(s.extent[d]) or s.extent[d]<=0 or not finite(s.dims[d]) or s.dims[d]<1 or floor(s.dims[d])~=s.dims[d] then return false end
  n=n*s.dims[d]
 end
 if n>(fine and M.MAX_FINE_SOURCE or M.MAX_SOURCE) or #s.rho~=n then return false end
 for i=1,n do if not finite(s.rho[i]) or s.rho[i]<0 then return false end end
 return true
end
local function index(x,z,y,d)return (y*d[2]+z)*d[1]+x+1 end
local function mass(a,volume)local v=0;for i=1,#a do v=v+a[i] end;return v*volume end
M.mass=mass
local function bounds(s,d)return s.center[d]-s.extent[d],s.center[d]+s.extent[d] end
local function remap(s,g)
 local n=g.dims[1]*g.dims[2]*g.dims[3];local out={};for i=1,n do out[i]=0 end
 local sizes,base={},{},nil
 for d=1,3 do sizes[d]=2*s.extent[d]/s.dims[d];base[d]=s.center[d]-s.extent[d] end
 -- Precompute exact overlaps in each dimension. This does not sample at
 -- an approximate center and therefore preserves integrated density*volume.
 local axis={}
 for d=1,3 do
  local stride=d==1 and 1 or (d==2 and g.dims[1] or g.dims[1]*g.dims[2])
  axis[d]={};for i=0,s.dims[d]-1 do
  local l,h=base[d]+i*sizes[d],base[d]+(i+1)*sizes[d];local v={}
  for j=max(0,floor((l-g.origin[d])/g.step[d])),min(g.dims[d]-1,ceil((h-g.origin[d])/g.step[d])-1) do
   local gl,gh=g.origin[d]+j*g.step[d],g.origin[d]+(j+1)*g.step[d];local o=max(0,min(h,gh)-max(l,gl));if o>0 then v[#v+1]=stride*j;v[#v+1]=o end
  end;axis[d][i]=v
 end end
 -- S697. The overlap offsets above already include the target stride.
 -- Keep source order and each exact X/Z/Y contribution, without triples
 -- of nested pair tables and destination index multiplications per hit.
 local X,Z,Y=axis[1],axis[2],axis[3]
 local at=0
 for y=0,s.dims[3]-1 do for z=0,s.dims[2]-1 do
  local vz,vy=Z[z],Y[y]
  for x=0,s.dims[1]-1 do
   at=at+1
   local rho=s.rho[at]
   if rho>0 then
    local vx=X[x]
    for i=1,#vx,2 do for j=1,#vz,2 do for k=1,#vy,2 do
     local idx=1+vx[i]+vz[j]+vy[k]
     out[idx]=out[idx]+rho*vx[i+1]*vz[j+1]*vy[k+1]/g.voxelVolume
    end end end
   end
  end
 end end
 return out,mass(s.rho,sizes[1]*sizes[2]*sizes[3])
end
-- S673. Mark the two ends of each contact exactly once. A dry cell
-- cannot start a cross-tracer face, even when its neighbour is wet.
-- Private numeric scratch stays local to this synchronous grid module.
-- Never use the committed tracer arrays as temporary storage.
local faceMark,fluxA,fluxB={},{},{}
local function interface(g,a,b,cut)
 local mark,contacts=faceMark,0
 local nx,nz,ny=g.dims[1],g.dims[2],g.dims[3]
 local plane=nx*nz
 for i=1,#a do mark[i]=false end
 local i=0
 for y=1,ny do for z=1,nz do for x=1,nx do
  i=i+1
  local l,r=a[i]>cut,b[i]>cut
  if l or r then
   if l and r then mark[i]=true;contacts=contacts+1 end
   if x<nx and ((l and b[i+1]>cut) or (r and a[i+1]>cut)) then
    mark[i],mark[i+1]=true,true;contacts=contacts+1
   end
   if z<nz and ((l and b[i+nx]>cut) or (r and a[i+nx]>cut)) then
    mark[i],mark[i+nx]=true,true;contacts=contacts+1
   end
   if y<ny and ((l and b[i+plane]>cut) or (r and a[i+plane]>cut)) then
    mark[i],mark[i+plane]=true,true;contacts=contacts+1
   end
  end
 end end end
 return mark,contacts
end
local function occupied(a,g)
 local nx,nz,ny=g.dims[1],g.dims[2],g.dims[3]
 local x0,z0,y0,x1,z1,y1=nx,nz,ny,-1,-1,-1
 -- Two boundary samples per occupied row suffice for an exact box.
 -- Include every positive value, down to the last transported fringe.
 local row=1
 for y=0,ny-1 do for z=0,nz-1 do
  local left=0
  while left<nx and a[row+left]<=0 do left=left+1 end
  if left<nx then
   local right=nx-1
   while a[row+right]<=0 do right=right-1 end
   x0,z0,y0=min(x0,left),min(z0,z),min(y0,y)
   x1,z1,y1=max(x1,right),max(z1,z),y
  end
  row=row+nx
 end end
 return {x0,z0,y0},{x1,z1,y1}
end
-- S627: conservative occupied-cell support bounds. Include every positive
-- sample, including faint fringes, as the full source cell volume. No threshold
-- culling, no fitted ellipsoid, no camera or visibility dependency.
local function sourceSupport(s)
 local d=s.dims
 local lo,hi=occupied(s.rho,s)
 if hi[1]<0 then return nil end
 local low,high={},{}
 for k=1,3 do
  local a,b=bounds(s,k);local h=(b-a)/d[k]
  low[k]=a+lo[k]*h;high[k]=a+(hi[k]+1)*h
 end
 return low,high
end
function M.pair(a,b,step,cut,fine,tight)
 fine=fine==true
 if not validate(a,fine) or not validate(b,fine) or a.id==b.id then return nil,'invalid-owner' end
 -- Same material phase only in this first prototype. No cross-layer false merge.
 if a.phase~='liquid' or b.phase~='liquid' or a.family~='cumulus' or b.family~='cumulus' then return nil,'unqualified-material' end
 local yl,yh=bounds(a,3);local zl,zh=bounds(b,3);if min(yh,zh)<=max(yl,zl) then return nil,'vertical-separation' end
 tight=tight==true and fine
 local alo,ahi,blo,bhi
 if tight then
  alo,ahi=sourceSupport(a);blo,bhi=sourceSupport(b)
  if not alo or not blo then return nil,'no-sampled-contact' end
 end
 local g={origin={},dims={},step={},voxelVolume=1,fine=fine,tight=tight};local n=1
 for d=1,3 do
  if not finite(step[d]) or step[d]<=0 then return nil,'invalid-step' end
  local al,ah=bounds(a,d);local bl,bh=bounds(b,d)
  -- No grid construction for pairs with a physical separation greater than one cell.
  if max(al,bl)-min(ah,bh)>step[d] then return nil,'separated-bounds' end
  -- Broad-phase validation above is unchanged. Trim only the empty allocation.
  local lower=tight and min(alo[d],blo[d]) or min(al,bl)
  local upper=tight and max(ahi[d],bhi[d]) or max(ah,bh)
  g.origin[d]=(floor(lower/step[d])-3)*step[d];g.dims[d]=ceil((upper-g.origin[d])/step[d])+3;g.step[d]=step[d];g.voxelVolume=g.voxelVolume*step[d];n=n*g.dims[d]
 end
 if n>(tight and floor(M.MAX_FINE_CELLS*.82) or (fine and M.MAX_FINE_CELLS or M.MAX_CELLS)) then return nil,'grid-budget' end
 g.a,g.massA=remap(a,g);g.b,g.massB=remap(b,g);g.owners={a.id,b.id};g.cut=cut or .02
 if tight then
  -- Independently verify the conservative overlap integral at admission.
  local ea,eb=abs(mass(g.a,g.voxelVolume)-g.massA),abs(mass(g.b,g.voxelVolume)-g.massB)
  if max(ea,eb)>max(1e-6,max(g.massA,g.massB)*1e-10) then return nil,'support-mass-invariant' end
 end
 local _,contacts=interface(g,g.a,g.b,g.cut);if contacts==0 then return nil,'no-sampled-contact' end
 g.initialContact=contacts;return g
end
-- S672. The world dissolution envelope supplies the fractional loss over
-- the elapsed interval. Unsaturated cells exposed to drier air lose their
-- margins faster. Combined local density provides shelter, including in
-- a genuine shared core. Return actual removed mass, never a fitted alpha.
function M.erode672(g,fromA,toA,fromB,toB)
 if fromA>=toA and fromB>=toB then return 0,0 end
 local fa=toA>fromA and (toA-fromA)/(1-fromA) or 0
 local fb=toB>fromB and (toB-fromB)/(1-fromB) or 0
 local da,db=0,0
 for i=1,#g.a do
  local a,b=g.a[i],g.b[i]
  if a+b>0 then
   local exposure=.8*max(0,1-a-b)
   local l=a*fa*(1+(1-fa)*exposure)
   local r=b*fb*(1+(1-fb)*exposure)
   g.a[i],g.b[i]=max(0,a-l),max(0,b-r)
   da,db=da+l,db+r
  end
 end
 return da*g.voxelVolume,db*g.voxelVolume
end
function M.metrics(g)
 local mixed,negative,peak,ma,mb=0,0,0,0,0
 for i=1,#g.a do
  local a,b=g.a[i],g.b[i]
  mixed=mixed+min(a,b);negative=min(negative,a,b);peak=max(peak,a+b)
  ma,mb=ma+a,mb+b
 end
 return ma*g.voxelVolume,mb*g.voxelVolume,mixed*g.voxelVolume,negative,peak
end
-- A reference shared extinction field. Sum material contributions; do not
-- average/clamp independent tracers or alpha-composite duplicate volumes.
function M.rho(g,i)return g.a[i]+g.b[i] end
-- Conservative finite-volume translation of two tracers in a comoving grid.
-- No material can cross the allocated bounds; reject the entire transaction
-- if the boundary is reached rather than silently clip or normalize it.
local function shift(a,g,dx,dz,dy)
 local d=g.dims;local out={};for i=1,#a do out[i]=0 end
 local sx,sz,sy=dx/g.step[1],dz/g.step[2],dy/g.step[3]
 local bx,bz,by=floor(sx),floor(sz),floor(sy)
 local fx,fz,fy=sx-bx,sz-bz,sy-by
 local bad=0
 for y=0,d[3]-1 do for z=0,d[2]-1 do for x=0,d[1]-1 do
  local v=a[index(x,z,y,d)]
  if v>0 then
   for k=0,1 do for j=0,1 do for i=0,1 do
    local q=v*(i==0 and 1-fx or fx)*(j==0 and 1-fz or fz)*(k==0 and 1-fy or fy)
    if q>0 then
     local xx,zz,yy=x+bx+i,z+bz+j,y+by+k
     if xx<0 or zz<0 or yy<0 or xx>=d[1] or zz>=d[2] or yy>=d[3] then bad=bad+q
     else local at=index(xx,zz,yy,d);out[at]=out[at]+q end
    end
   end end end
  end
 end end end
 -- Reject even tiny boundary loss; caller retains the old grid atomically.
 if bad>0 then return nil,'boundary-flux' end
 return out
end
-- S616: transactionally extend a comoving grid only when the proposed
-- finite-volume translation needs it. Padding is never mass. A budget failure
-- returns the old field intact; the shadow ledger can retire without touching
-- the actual world-owned source. Do not silently throw away tail material.
local function expanded(g,da,db)
 local low,high={0,0,0},{g.dims[1]-1,g.dims[2]-1,g.dims[3]-1}
 for _,v in ipairs({{g.a,da},{g.b,db}})do
  local lo,hi=occupied(v[1],g)
  if hi[1]>=0 then for d=1,3 do
   local s=v[2][d]/g.step[d]
   local l,h=lo[d]+floor(s),hi[d]+ceil(s)
   if l<low[d] then low[d]=l-1 end
   if h>high[d] then high[d]=h+1 end
  end end
 end
 local d={};local n=1;for i=1,3 do d[i]=high[i]-low[i]+1;n=n*d[i] end
 if n>(g.fine and M.MAX_FINE_CELLS or M.MAX_CELLS) then return nil,'grid-budget' end
 if d[1]==g.dims[1] and d[2]==g.dims[2] and d[3]==g.dims[3] then return g end
 local q={dims=d,step=g.step,origin={},voxelVolume=g.voxelVolume,a={},b={}}
 for i=1,3 do q.origin[i]=g.origin[i]+low[i]*g.step[i] end
 for i=1,n do q.a[i]=0;q.b[i]=0 end
 for y=0,g.dims[3]-1 do for z=0,g.dims[2]-1 do for x=0,g.dims[1]-1 do
  local i=index(x,z,y,g.dims);local j=index(x-low[1],z-low[2],y-low[3],d)
  q.a[j],q.b[j]=g.a[i],g.b[i]
 end end end
 return q
end
-- S622 conservative monotone piecewise-linear shift. Reconstruct each cell
-- using a minmod slope and integrate the outgoing fractional slab exactly.
-- Directional splitting is bounded and positivity preserving. Constant and
-- integer shifts are exact; no global renormalization or sharpening overshoot.
local function minmod(a,b)
 if a*b<=0 then return 0 end
 return (a>0 and 1 or -1)*min(abs(a),abs(b))
end
local function shiftAxis(a,g,axis,delta)
 if delta==0 then return a end
 local d=g.dims;local cells=delta/g.step[axis];local direction=cells>=0 and 1 or -1
 local whole=floor(abs(cells));local f=abs(cells)-whole
 local stride=axis==1 and 1 or (axis==2 and d[1] or d[1]*d[2])
 local out={};for i=1,#a do out[i]=0 end
 local bad=0
 for y=0,d[3]-1 do for z=0,d[2]-1 do for x=0,d[1]-1 do
  local i=index(x,z,y,d);local v=a[i]
  if v>0 then
   local c=axis==1 and x or (axis==2 and z or y)
   local l=c>0 and a[i-stride] or 0;local r=c<d[axis]-1 and a[i+stride] or 0
   local slope=minmod(v-l,r-v)
   local q=max(0,min(v,f*v+direction*.5*f*(1-f)*slope))
   local j=c+direction*whole;local k=j+direction
   if j<0 or j>=d[axis] then bad=bad+(v-q) else local at=i+(j-c)*stride;out[at]=out[at]+v-q end
   if q>0 then if k<0 or k>=d[axis] then bad=bad+q else local at=i+(k-c)*stride;out[at]=out[at]+q end end
  end
 end end end
 if bad>0 then return nil,'boundary-flux' end
 return out
end
local function shiftDetail(a,g,dx,dz,dy)
 local x,e=shiftAxis(a,g,1,dx);if not x then return nil,e end
 local z,e=shiftAxis(x,g,2,dz);if not z then return nil,e end
 return shiftAxis(z,g,3,dy)
end
-- S623: interface exchange mixes tracer identity without filling dry air.
-- A limited occupied-face exchange of total condensate still allows the
-- contacting bodies to evolve. Both tracer budgets and positivity survive.
-- S697. Only faces touching a marked cell participate. Store the two
-- scratch fluxes in contiguous row spans covering every marked cell
-- and its six neighbours. Neither input tracer is used for scratch.
local rowLo,rowHi,rowOffset={},{},{}
local function include(r,l,h)
 rowLo[r]=min(rowLo[r],l);rowHi[r]=max(rowHi[r],h)
end
local function spans(mark,a,b,nx,nz,ny)
 local rows=nz*ny
 for r=1,rows do rowLo[r]=nx+1;rowHi[r]=0 end
 for r=1,rows do
  local base=(r-1)*nx
  local l=1
  -- Retain the positivity check and tiny negative clamp even outside
  -- the active interface when passed a marginal proposal.
  while l<=nx and not mark[base+l] and a[base+l]>=0 and b[base+l]>=0 do l=l+1 end
  if l<=nx then
   local h=nx
   while not mark[base+h] and a[base+h]>=0 and b[base+h]>=0 do h=h-1 end
   include(r,max(1,l-1),min(nx,h+1))
   local z=(r-1)%nz
   if z>0 then include(r-1,l,h) end
   if z+1<nz then include(r+1,l,h) end
   if r>nz then include(r-nz,l,h) end
   if r+nz<=rows then include(r+nz,l,h) end
  end
 end
 local size=0
 for r=1,rows do
  rowOffset[r]=size+1-rowLo[r]
  size=size+max(0,rowHi[r]-rowLo[r]+1)
 end
 for i=1,size do fluxA[i],fluxB[i]=0,0 end
end
local function exchange(a,b,i,j,u,cut,q,si,sj)
 local ai,bi,aj,bj=a[i],b[i],a[j],b[j]
 local v=aj+bj
 if v>cut then
  local cross=q*min(u,v)*(ai/u-aj/v)
  local fa=q*.22*(ai-aj)+cross;local fb=q*.22*(bi-bj)-cross
  fluxA[si]=fluxA[si]-fa;fluxA[sj]=fluxA[sj]+fa
  fluxB[si]=fluxB[si]-fb;fluxB[sj]=fluxB[sj]+fb
 end
end
-- Original symmetric finite-volume diffusion also visits dry receivers.
-- k<=1/6 guarantees positivity. S623 uses the stricter 1/8 limit.
local function diffuse(a,b,i,j,u,cut,q,si,sj)
 local fa=q*(a[i]-a[j]);local fb=q*(b[i]-b[j])
 fluxA[si]=fluxA[si]-fa;fluxA[sj]=fluxA[sj]+fa
 fluxB[si]=fluxB[si]-fb;fluxB[sj]=fluxB[sj]+fb
end
local function transportStep(g,k,mixing)
 if not finite(k) or k<0 or k>(mixing and 1/8 or 1/6) then return false,'unstable-step' end
 local a,b,cut=g.a,g.b,g.cut
 local mark,contacts=interface(g,a,b,cut);if contacts==0 then return true,0 end
 local da,db=fluxA,fluxB
 local nx,nz,ny=g.dims[1],g.dims[2],g.dims[3]
 spans(mark,a,b,nx,nz,ny)
 local plane=nx*nz
 local smallest=min(g.step[1],g.step[2],g.step[3])
 local qx,qz,qy=k*(smallest/g.step[1])^2,k*(smallest/g.step[2])^2,k*(smallest/g.step[3])^2
 -- Preserve X,Z,Y contribution order, including faces where the marked
 -- end is the second cell. Only S623 excludes dry receivers.
 local transfer=mixing and exchange or diffuse
 local r=0
 for y=1,ny do for z=1,nz do
  r=r+1
  local base,offset=(r-1)*nx,rowOffset[r]
  for x=rowLo[r],rowHi[r] do
   local i,s=base+x,offset+x
   local u=a[i]+b[i]
   if not mixing or u>cut then
    local m=mark[i]
    if x<nx and (m or mark[i+1]) then transfer(a,b,i,i+1,u,cut,qx,s,s+1) end
    if z<nz and (m or mark[i+nx]) then transfer(a,b,i,i+nx,u,cut,qz,s,rowOffset[r+1]+x) end
    if y<ny and (m or mark[i+plane]) then transfer(a,b,i,i+plane,u,cut,qy,s,rowOffset[r+nz]+x) end
   end
  end
 end end
 if mixing then
  for row=1,nz*ny do
   local base,offset=(row-1)*nx,rowOffset[row]
   for x=rowLo[row],rowHi[row] do
    local i,s=base+x,offset+x
    if a[i]+da[s]<-1e-12 or b[i]+db[s]<-1e-12 then return false,'negative-limited-step' end
   end
  end
 end
 for row=1,nz*ny do
  local base,offset=(row-1)*nx,rowOffset[row]
  for x=rowLo[row],rowHi[row] do
   local i,s=base+x,offset+x
   local xA,xB=a[i]+da[s],b[i]+db[s]
   if mixing then xA,xB=max(0,xA),max(0,xB) end
   a[i],b[i]=xA,xB
  end
 end
 return true,contacts
end
function M.step(g,k)return transportStep(g,k,false) end
function M.stepDetail(g,k)return transportStep(g,k,true) end
function M.advect(g,da,db,detail)
 for d=1,3 do if not finite(da[d]) or not finite(db[d]) then return false,'invalid-displacement' end end
 local mid,ra,rb={},{},{};for d=1,3 do mid[d]=.5*(da[d]+db[d]);ra[d]=da[d]-mid[d];rb[d]=db[d]-mid[d] end
 local q,why=expanded(g,ra,rb);if not q then return false,why end
 local transport=detail and shiftDetail or shift
 local a,why=transport(q.a,q,ra[1],ra[2],ra[3]);if not a then return false,why end
 local b,why=transport(q.b,q,rb[1],rb[2],rb[3]);if not b then return false,why end
 -- No changes to the old grid until both remaps have completed successfully.
 g.a,g.b,g.dims=a,b,q.dims
 local origin={};for d=1,3 do origin[d]=q.origin[d]+mid[d] end;g.origin=origin
 return true
end

-- S659. Keep the two actual tracers through separation and renewed contact.
-- Work in X/Z/Y throughout. The caller retains the old grid until *both*
-- transports, interface exchange and conservation checks have succeeded.
local maxPitch={9,9,6} -- never coarser than S619's fine contact fallback
local function transportBounds(g,da,db)
 local mid,low,high={},{},{}
 for i=1,3 do
  if not finite(da[i]) or not finite(db[i]) then return nil,'invalid-displacement' end
  mid[i]=(da[i]+db[i])*.5
  low[i],high[i]=math.huge,-math.huge
 end
 local fields={{values=g.a,delta=da},{values=g.b,delta=db}}
 for _,f in ipairs(fields) do
  local lo,hi=occupied(f.values,g)
  if hi[1]<0 then return nil,'empty-tracer' end
  f.lo,f.hi,f.shift,f.rest=lo,hi,{},{}
  for i=1,3 do
   local relative=f.delta[i]-mid[i]
   local cells=relative/g.step[i]
   local shift=cells<0 and ceil(cells) or floor(cells)
   f.shift[i]=shift
   f.rest[i]=relative-shift*g.step[i]
   low[i]=min(low[i],lo[i]+floor(cells))
   high[i]=max(high[i],hi[i]+ceil(cells))
  end
 end
 return fields,mid,low,high
end

-- Reclaim only empty margins, with a real empty guard on both faces. If
-- *occupied* support still exceeds the cap, increase pitch on the most
-- extended axis and conservatively integrate cell overlaps. This trades
-- resolution, not tracer mass, for space. No residual threshold or clipping.
local function targetGrid(g,low,high,mid)
 local step={g.step[1],g.step[2],g.step[3]}
 local dims,origin={},{}
 local coarser=false
 local budget=g.fine and M.MAX_FINE_CELLS or M.MAX_CELLS
 while true do
  local n,axis=1,nil
  for i=1,3 do
   dims[i]=ceil((high[i]-low[i]+1)*g.step[i]/step[i])+2
   origin[i]=g.origin[i]+mid[i]+low[i]*g.step[i]-step[i]
   n=n*dims[i]
   if step[i]<maxPitch[i] and (not axis or dims[i]>dims[axis]) then axis=i end
  end
  if n<=budget and max(dims[1],dims[2],dims[3])<=256 then
   return {origin=origin,dims=dims,step=step,voxelVolume=step[1]*step[2]*step[3],
           fine=g.fine,tight=g.tight,owners=g.owners,cut=g.cut,initialContact=g.initialContact,
           massA=g.massA,massB=g.massB,coarsened=coarser,compact659=true,fluxBound=0}
  end
  if not axis then return nil,'grid-budget' end
  step[axis]=min(maxPitch[axis],step[axis]*1.5)
  coarser=true
 end
end

-- Fractional S622 remainder in place on the *proposal* only. Sweep lines
-- in flow order with two unmodified neighbors and a single incoming flux.
-- This avoids four to six grid-sized scratch arrays per two-tracer tick.
local function fractional659(a,g,axis,delta,lo,hi)
 if delta==0 then return true end
 local d=g.dims
 local stride=axis==1 and 1 or (axis==2 and d[1] or d[1]*d[2])
 local jump=delta>0 and stride or -stride
 -- Other sweeps change only transverse coordinates. Every original
 -- line is supported inside [lo,hi] with one extra downstream receiver.
 -- Keep the original scan order and the final boundary-flux check.
 local outer,inner=axis==3 and 2 or 3,axis==1 and 2 or 1
 local first,last=lo[axis],hi[axis]
 local len=last-first+2
 if delta>0 then hi[axis]=last+1 else lo[axis]=first-1 end
 if lo[axis]<0 or hi[axis]>=d[axis] then return false end
 local start=1+(delta>0 and first or last)*stride
 local outerPitch=outer==3 and d[1]*d[2] or d[1]
 local innerPitch=inner==2 and d[1] or 1
 local f=abs(delta)/g.step[axis]
 local half=.5*f*(1-f)
 local flux=0
 for row=lo[outer],hi[outer] do
  local base=start+row*outerPitch
  for col=lo[inner],hi[inner] do
   local i=base+col*innerPitch
   local prev,incoming=0,0
   for j=1,len do
    local v=a[i]
    local q=0
    if v>0 then
     local following=j<len and a[i+jump] or 0
     q=max(0,min(v,f*v+half*minmod(v-prev,following-v)))
     -- Limit subcell transfers, never the sample. If one piece is below
     -- 1e-14 density (R16F min 2^-24), retain both in the larger piece's
     -- cell. This avoids artificial tails moving one cell per tiny shift.
     local small=min(q,v-q)
     if small>0 and small<1e-14 then
      flux=flux+small
      q=q>v*.5 and v or 0
     end
    end
    a[i]=(v-q)+incoming
    incoming,prev=q,v
    i=i+jump
   end
   if incoming>0 then return false end
  end
 end
 -- Bound on mass shifted at most one cell from the unlimited result.
 g.fluxBound=g.fluxBound+flux*g.voxelVolume
 return true
end

local function moveField(g,q,f,low)
 if q.coarsened then
  local center,extent={},{}
  for i=1,3 do
   extent[i]=g.dims[i]*g.step[i]*.5
   center[i]=g.origin[i]+extent[i]+f.delta[i]
  end
  return remap({center=center,extent=extent,dims=g.dims,rho=f.values},q)
 end
 -- Index translation is exact for integral motion. Keep S622's monotone
 -- reconstruction for the fractional remainder of each parcel's shift.
 local out={}
 for i=1,q.dims[1]*q.dims[2]*q.dims[3] do out[i]=0 end
 local sx,sz,sy=f.shift[1]-low[1]+1,f.shift[2]-low[2]+1,f.shift[3]-low[3]+1
 for y=f.lo[3],f.hi[3] do
  for z=f.lo[2],f.hi[2] do
   local old=index(0,z,y,g.dims)
   local dest=index(sx,z+sz,y+sy,q.dims)
   for x=f.lo[1],f.hi[1] do out[dest+x]=f.values[old+x] end
  end
 end
 -- Track each tracer independently. Include all incoming flux from
 -- previous sweeps when bounding the next pair of transverse axes.
 local lo,hi={},{}
 for axis=1,3 do
  local offset=f.shift[axis]-low[axis]+1
  lo[axis],hi[axis]=f.lo[axis]+offset,f.hi[axis]+offset
 end
 for axis=1,3 do
  if not fractional659(out,q,axis,f.rest[axis],lo,hi) then return nil,'boundary-flux' end
 end
 return out
end

function M.transport659(g,da,db)
 local fields,mid,low,high=transportBounds(g,da,db)
 if not fields then return nil,mid end
 local q,why=targetGrid(g,low,high,mid)
 if not q then return nil,why end
 q.a,why=moveField(g,q,fields[1],low)
 if not q.a then return nil,why end
 q.b,why=moveField(g,q,fields[2],low)
 if not q.b then return nil,why end
 return q
end
return M
