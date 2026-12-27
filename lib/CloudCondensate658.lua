-- S658. Condensation in a sheared, entraining air parcel. All coordinates
-- are in the source box. No samples of the observer or the global RNG.
-- Coefficients are dimensionless visual proxies for lift and moisture.
local M={}
local abs,min,max,floor,sin,cos=math.abs,math.min,math.max,math.floor,math.sin,math.cos
local function smooth(t)
 t=min(1,max(0,t));return t*t*(3-2*t)
end
local function lattice(p)
 -- Each volume owns a short-lived, toroidal 16^3 value lattice. Copy seam
 -- values to the faces for adjacent reads, not to the cloud's own boundary.
 local r,n={},p.seed
 for k=0,15 do for j=0,15 do
  local o=289*k+17*j
  for i=0,15 do n=n*48271%2147483647;r[1+o+i]=n/2147483647-.5 end
  r[o+17]=r[o+1]
 end
 for i=1,17 do r[289*k+272+i]=r[289*k+i] end
 end
 for i=1,289 do r[4624+i]=r[i] end
 p.lattice=r;return r
end
local function field(r,x,y,z)
 local i,j,k=floor(x),floor(y),floor(z)
 x,y,z=x-i,y-j,z-k
 x,y,z=x*x*(3-2*x),y*y*(3-2*y),z*z*(3-2*z)
 local a=1+i%16+17*(j%16)+289*(k%16)
 local b=a+289
 local u=(r[a]+(r[a+1]-r[a])*x)*(1-y)+(r[a+17]+(r[a+18]-r[a+17])*x)*y
 local v=(r[b]+(r[b+1]-r[b])*x)*(1-y)+(r[b+17]+(r[b+18]-r[b+17])*x)*y
 return u+(v-u)*z
end
function M.prepare(owner,r,anatomy)
 local m=r._s575Morph
 local angle=owner.seed*16807%2147483647*(2*math.pi/2147483647)
 local cu=r.family=='cumulus'
 local sc=r.family=='stratocumulus'
 local tower=owner.subtype=='castellanus' or owner.subtype=='congestus'
 local shallow=owner.subtype=='humilis' or owner.subtype=='lenticularis' or owner.subtype=='volutus'
 local broken=owner.subtype=='fractus' or owner.subtype=='floccus'
 -- Use a common condensation base for Cu, longer ribbons in the low
 -- inversion and smaller, separated cells in the middle layer.
 local p={seed=1+(owner.seed*69621+12449)%2147483646,
  ca=cos(angle),sa=sin(angle),cu=cu,sc=sc,rough=m.rough,moist=m.humidity,
  broken=broken,tower=tower,shallow=shallow,wind=m.shear,
  scale=cu and 2.65 or sc and 3.2 or 4.05,
  cross=sc and .59 or .95,
  liftScale=(tower and .43 or shallow and .15 or cu and .33 or sc and .29 or .23)*(.72+.56*m.mound),
  tiltX=r.leanX or 0,tiltZ=r.leanZ or 0}
 if anatomy then
  p.anatomy=true
  p.frequency=(cu and 2.21 or sc and 2.76 or 3.45)*(.84+.32*(p.seed%293)/292)
  p.relief=(shallow and .39 or tower and 1.14 or 1)*(.77+.36*p.rough)
 end
 return p
end
-- S668. A patch of uneven ascent feeds each cap. Cache the horizontal
-- footprint at the source resolution, then fold and erode it with the
-- existing volume fields at each height. The same patches feed both ages.
local function parcel(p,l,x,z,a,b,t)
 local u=(x*p.ca+z*p.sa)*p.frequency+.61*a-.10*p.wind*t
 local v=(z*p.ca-x*p.sa)*p.frequency+.63*b
 local i,j=floor(u),floor(v)
 local core=0
 for k=j-1,j+1 do
  local row=1+289*(k%16)
  for h=i-1,i+1 do
   local q=row+h%16
   local dx=u-h-.5-.78*l[q]
   local dz=v-k-.5-.78*l[q+17]
   local size=.61+.50*l[q+34]+.19*p.moist
   local strength=(1-(dx*dx+dz*dz)/(size*size))*(.84+.60*l[q+51])
   core=max(core,strength)
  end
 end
 return core
end
-- A dry roll is rejected before publication. Hand the internal sampler a
-- read-only zero result so it can avoid building a disposable column.
local dry699={0,0,0}
function M.column(p,x,z,t,bank,reuse)
 local edge=max(abs(x),abs(z))
 if edge>=.965 then return false end
 local l=p.lattice or lattice(p)
 local u,v=(x*p.ca+z*p.sa)*p.scale*p.cross,(z*p.ca-x*p.sa)*p.scale
 -- Two coherent horizontal displacements advect the source footprint.
 -- A/B represent ages of the same evolving seed.
 local a=field(l,u,1.31,v+.12*t)
 local b=field(l,u+4.1,7.75,v-.08*t)
 local w=field(l,u*1.84+a,5.27,v*1.75+b)
 local d=(.17+.30*p.rough)*smooth((.965-edge)/.28)
 local qx=x+d*(a+.34*w)
 local qz=z+d*(b-.36*w)
 -- S675. A bank outside the warped footprint has zero density for
 -- every height. Reject it before sampling lift and all nine parcels.
 local roll=bank and bank.column(p.roll,qx,qz,t,reuse and reuse.sc,dry699)
 if roll and roll[p.roll.is641 and 1 or 3]<=0 then return false end
 local lift=field(l,u*.9+.46*b,9.63,v*.85+.42*a)
 local crest=smooth(.52+1.49*lift+.62*w)
 local boost=(crest-.38)*p.liftScale*(.84+.34*p.moist+.26*t)
 local root=(p.cu and .04 or .16)*(.7*a+.42*b)
 local c=reuse
 if c then
  -- Worker grid belongs to this exact parcel and recipe. Every active
  -- scalar for this age, including the optional anatomy below, is new.
  c[1],c[2],c[3],c[4],c[5],c[6]=qx,qz,u+.42*b,v-.53*a,boost,root
  c[7],c[8],c[9]=smooth((.965-edge)/.14),t,crest
 elseif not (p.anatomy or bank) then
  c={qx,qz,u+.42*b,v-.53*a,boost,root,smooth((.965-edge)/.14),t,crest}
 else
  -- Reserve room for the crown and bounds up front. Growing a table
  -- after inserting the first nine fields leaves the first array as waste.
  c={qx,qz,u+.42*b,v-.53*a,boost,root,smooth((.965-edge)/.14),t,crest,nil,nil,nil,nil,nil,nil}
 end
 if roll then c.sc=roll end
 if p.anatomy then
  local core=parcel(p,l,x,z,a,b,t)
  c[10]=core
  if p.edge671 and p.cu and not p.broken then
   -- A broad entraining thermal fans out near its neutral level. Keep
   -- neighboring plumes at different heights with a common rooted base.
   local energy=smooth(.48+.77*lift+.36*w+.65*(core-.45))
   c[12]=energy
   c[13]=.40+.48*energy+.06*t
  end
  if p.sc then
   -- Low banks taper into the inversion instead of terminating in a
   -- wall. Use the actual sheared footprint and feed individual rolls.
   local radius=math.sqrt((qx*qx+qz*qz+x*x+z*z)*.5)
   c[11]=smooth((.895-radius+.13*(core-.45)+.14*w)/.46)
  elseif p.cu then
   c[11]=smooth((math.sqrt(x*x+z*z)-.31)/.40)
  elseif not p.cu then
   -- A broken convergence line bends and staggers middle-level cells.
   c[1]=qx+.24*p.relief*b*c[7]
   c[2]=qz-.28*p.relief*a*c[7]
  end
 end
 return c
end
-- The renderer can prepare the horizontal field over multiple frames.
-- Preserve row order (including the sparse roll indices) for the exact
-- same parcel coordinates and packed densities as the one-shot worker.
function M.columnRows(p,w,h,t,sc,columns,first,last)
 local bank=sc and p.sc and sc
 if bank and first==1 then columns.indices={} end
 for iz=first,last do for ix=1,w do
  local slot=(iz-1)*w+ix
  local c=M.column(p,2*(ix-.5)/w-1,2*(iz-.5)/h-1,t,bank,p._grid693 and columns[slot])
  if c and sc then
   if bank then
    local r=c.sc
    -- S696. Include all generated Sc materials, even without advanced
    -- anatomy. Bound each edge shift by the sum of its sine amplitudes.
    -- The older roll stores distance to the center, S640 stores density
    -- at index three. Each bound is padded outward against roundoff.
    local patch=r[p.roll.is641 and 1 or 3]
    if p.roll.is643 then
     local edge=.022+.063*r[6]+.012+1e-9
     c[12]=max(-.95,r[2]-edge)
     c[13]=min(.95,r[3]+.7*edge)
    elseif p.roll.is641 then
     local edge=.032+.055*r[8]+.022+1e-9
     c[12]=max(-.97,r[2]-r[3]-edge)
     c[13]=min(.97,r[2]+r[4]+edge)
    else
     local edge=.045+.06*r[6]+1e-9
     c[12]=max(-.96,r[1]-edge)
     c[13]=min(.96,r[2]+.7*edge)
    end
    if p.anatomy then
     c[14]=(.26+.74*c[11])*(.78+.22*min(1,patch*3.6))
     c[15]=p.relief*(.52+.48*c[11])
    else
     c[10],c[14],c[15]=0,1,0
    end
    columns.indices[#columns.indices+1]=(iz-1)*w+ix
   else
    c.sc=sc.column(p.roll,c[1],c[2],t,c.sc)
   end
  end
  columns[slot]=c
 end end
 return columns
end
function M.columns(p,w,h,t,sc)
 return M.columnRows(p,w,h,t,sc,p._grid693 or {},1,h)
end
-- Evaluate a genuinely 3D deformation and local dry intrusion before
-- packing. A turbulent flank may lean over a recess below it. The base
-- remains relatively level unless the birth subtype is broken.
local function deform(p,c,y,sc)
 if not c or abs(y)>=.948 then return end
 local patch
 if p.anatomy and sc then
  -- Roll and morph materials store support first. The original S640
  -- column places it after the base and roof elevations.
  patch=c.sc[p.roll.is641 and 1 or 3]
  if patch<=0 then return end
 end
 local t=c[8]
 local h=smooth((y+(p.cu and .76 or .53))/(p.cu and 1.17 or .98))
 if sc and c[14] then
  -- Support of three trilinear fields lies in [-.5,.5]. The lift
  -- bound is half (.28+.105+.13), supply half (.60+.32+.26).
  -- Reject only if no possible deformation can overlap the bank.
  local rough=(.40+.80*p.rough)*(p.shallow and .63 or 1)
  local taper=smooth((.948-abs(y))/.22)
  local base=y-taper*(c[6]+(.32+.68*h)*c[5])
  local slope=(.16+.41*h)*taper*c[15]
  local center=base-(c[10]-.48)*slope
  local spread=.2575*rough*taper+.59*slope+1e-9
  if center-spread>c[13]*c[14] or center+spread<c[12]*c[14] then return end
 end
 local u,v=c[3]-.38*p.wind*h,c[4]+.24*c[9]*h
 local r0=p.lattice
 local eddy=field(r0,1.72*u+.48*y,2.42*y-.24*t,1.65*v-.73*y)
 local rim=field(r0,2.86*v+eddy+.60*y,4.45*y-.37*t,2.91*u+.57*y)
 local neck=field(r0,u*1.13+y*.46,1.78*y+11.2-.13*t,v*1.25-.35*y)
 local rough=(.40+.80*p.rough)*(p.shallow and .63 or 1)
 local development=p.cu and not p.broken and smooth((y+.77)/.36) or 1
 local taper=smooth((.948-abs(y))/.22)
 local lift=development*((.32+.68*h)*c[5]+rough*(.28*eddy+.105*rim+.13*neck))
 local qy=y-taper*(c[6]+lift)
 local supply
 if p.anatomy then
  -- Rising bubbles broaden near their heads. Weak channels between
  -- them entrain dry air and terminate lower. Leave the Cu base anchored.
  supply=(c[10]-.48)+.60*eddy+.32*neck+.26*rim
  local relief=p.relief*supply
  if p.sc then
   local depth=c[14] or (.26+.74*c[11])*(.78+.22*min(1,patch*3.6))
   qy=(qy-(.16+.41*h)*relief*taper*(.52+.48*c[11]))/depth
  elseif p.cu then
   -- Narrow the outer turrets as their local supply runs out, retaining
   -- full height above the interior and a few strong peripheral caps.
   local decay=c[11]*(1-c[10])
   qy=qy+development*(.24*h*decay-.69*relief*(.22+.78*h)*taper)
   if c[12] then
    -- Round the fed cap and narrow its throat. A subsiding dry
    -- interstice can fall below the shoulder of the adjacent updraft.
    local plume=smooth(1-abs(h-c[13])/.44)
    local lift672=(c[12]-.47)*(.13+.25*plume)+(.10+.14*plume)*eddy
    qy=qy-p.relief*development*taper*lift672
   end
  else
   qy=-.39+(qy+.39)*max(.58,1.05-.78*relief)
  end
 end
 local qx,qz=0,0
 if not sc then
  local fold=rough*development*c[7]
  qx=c[1]+fold*(.24*eddy+.10*rim)-p.tiltX*.13*h*t
  qz=c[2]+fold*(.23*neck-.09*rim)-p.tiltZ*.13*h*t
  if p.anatomy and p.cu then
   local narrow=development*p.relief*((.105+.13*c[11])*h-.23*c[10]*(1-abs(2*h-1)))
   if c[12] then
    local bulb=1-abs(h-c[13])/.35
    narrow=narrow+p.relief*development*(.022-.155*c[12]*smooth(bulb))
   end
   qx=qx*(1+narrow)
   qz=qz*(1+narrow)
  end
 end
 return qx,qy,qz,eddy,rim,neck,supply,u,v,development,rough
end
local function erode(p,c,y,rho,eddy,rim,neck,supply,u,v,development,rough)
 if rho<=0 then return 0 end
 local t,r0=c[8],p.lattice
 -- Moister updrafts protect the core. Erode the downwind and upper
 -- interface more than the condensation base, retaining dilute wisps.
 local dry=smooth((.10-.21*p.moist-.79*eddy-.58*rim-.35*neck)/.45)
 local skin=1-smooth((rho-.10)/.65)
 local loss=(p.broken and .88 or .69)*(.36+.64*skin)*(.45+.55*development)*dry
 local mix=1+(.50*eddy+.28*rim+.20*neck)*rough
 if p.anatomy then
  local factor=p.cu and .46 or p.sc and .72 or .95
  mix=mix*max(.06,1+factor*supply*(.36+.64*development))
 end
 if p.edge671 and skin>0 then
  -- S671. Corrugate the unsaturated margin in the same sheared frame as
  -- the main updraft. The fine field is oblique to the lattice, moves
  -- slowly with the plume and weakens at the rooted condensation level.
  -- No new support outside the actual parent material.
  local curl=field(r0,3.64*u+1.84*v+1.41*neck,6.15*y+1.22*eddy-.34*t,
    3.93*v-1.93*u+.82*rim-.58*y)
  local factor=(p.cu and 1.04 or p.sc and .86 or .76)*(.82+.40*p.rough)
  local edge=skin*(.42+.58*development)*factor
  local pocket=2.06*curl+.95*rim+.46*eddy
  mix=mix*max(.12,1+edge*(pocket+.46*(smooth(rho/.39)-.48)))
 end
 return min(1,max(0,rho*c[7]*smooth((.948-abs(y))/.125)*mix*(1-loss)))
end

function M.sample(p,r,c,y,source,sc)
 local x,h,z,eddy,rim,neck,supply,u,v,dev,rough=deform(p,c,y,sc)
 if not x or (sc and c[14] and (h<c[12] or h>c[13])) then return 0 end
 local rho=sc and sc.sampleColumn(c.sc,h) or source(r,x,h,z,c[8])
 return erode(p,c,y,rho,eddy,rim,neck,supply,u,v,dev,rough)
end

-- S673. Keep the identical scalar arithmetic, but allow a whole layer of
-- parcels to finish each stage before starting the next. Combining all
-- three stages into one loop exhausts LuaJIT spill slots for seeded Cu.
-- Only numbers are retained in this per-VM workspace, never live owners.
local work={x={},y={},z={},eddy={},rim={},neck={},supply={},u={},v={},rho={},index={}}
function M.slab(p,r,cols,y,phase,batch,compact)
 local w=work
 -- Development and roughness depend only on the parcel and layer height.
 local n,dev,rough=0,nil,nil
 -- Ac has bounded vertical support. The three smooth value fields lie
 -- in [-.5,.5], so vertical displacement varies by at most .2575*rough.
 -- Advanced anatomy scales the displacement about -.39 by at least .58.
 local crop=compact and r.family=='altocumulus' and not p.cu and not p.sc
 local taper=smooth((.948-abs(y))/.22)
 local h=.32+.68*smooth((y+.53)/.98)
 local span=.2575*(.40+.80*p.rough)*(p.shallow and .63 or 1)*taper+1e-9
 local lo,hi=r._s590AcVolume and -.495 or -.49,r._s590AcVolume and .86 or .395
 if p.anatomy then lo=-.39+(lo+.39)/.58;hi=-.39+(hi+.39)/.58 end
 lo,hi=lo-span,hi+span
 for i=1,#cols do
  local c=cols[i]
  if crop and c then
   local center=y-taper*(c[6]+h*c[5])
   if center<lo or center>hi then c=false end
  end
  if c then
   n=n+1
   w.index[n]=i
   w.x[n],w.y[n],w.z[n],w.eddy[n],w.rim[n],w.neck[n],w.supply[n],w.u[n],w.v[n],dev,rough=deform(p,c,y,nil)
  end
 end
 batch(r,w,n,phase)
 for j=1,n do
  local value=w.rho[j]
  if value>0 then
   w.rho[j]=erode(p,cols[w.index[j]],y,value,w.eddy[j],w.rim[j],w.neck[j],w.supply[j],w.u[j],w.v[j],dev,rough)
  end
 end
 return w,n
end
return M
