-- S643: nonperiodic, seed-owned stratocumulus material. Experimental only.
-- An airmass can sustain a connected layer, broken rolls, or thin cloudy
-- patches. No closed periodic ridge, camera dependence, or extra draw layer.
local M={}
local sin,cos,sqrt,abs,min,max,floor=math.sin,math.cos,math.sqrt,math.abs,math.min,math.max,math.floor
local function clamp(x)return max(0,min(1,x))end
local function smooth(x)x=clamp(x);return x*x*(3-2*x)end
local function unit(seed,salt)
 local n=(floor(abs(seed))+salt*104729)%2147483647
 n=(n*48271+salt*131+17389)%2147483647
 local lo,hi=n%65521,floor(n/65521)
 return ((lo*hi*43+lo*31991+hi*61981+11939)%2147483647)/2147483647
end
function M.prepare(o,morph,moistureTrial)
 assert(type(o.seed)=='number' and o.family=='stratocumulus')
 local seed=o.seed;local h=clamp(o.humidity or .6);local c=clamp(o.coverage or .6)
 local kind=o.subtype or 'stratiformis';local theta=unit(seed,2)*2*math.pi
 local rough=clamp(morph and morph.rough or .5)
 local wet=clamp(.52*h+.48*c+.22*(unit(seed,19)-.5))
 local soft=clamp(morph and morph.soft or .54)
 local p={seed=seed,kind=kind,h=h,c=c,rough=rough,soft=soft,wet=wet,
  ca=cos(theta),sa=sin(theta),p=unit(seed,5)*6.2831853,q=unit(seed,7)*6.2831853,r=unit(seed,11)*6.2831853,
  width=.78+.12*unit(seed,17)+.05*wet,length=.88+.08*unit(seed,23)+.025*wet,is641=true,is643=true,rolls={}}
 -- S645: horizontal coverage is not condensate concentration. Preserve the
 -- existing thin/dry branch exactly; continuously separate the loading and
 -- vertical depth of moist owners from their horizontal patch coverage.
 -- Birth humidity is an existing procedural proxy, NOT a measured RH or LWC.
 if moistureTrial then
  local moist=smooth((h-.55)/.24)
  local liquid=clamp(.88*h+.12*unit(seed,19))
  p.loading=wet+moist*max(0,liquid-wet)
  p.moistRelief=moist
 end
 -- Independent roll lengths and orientations, tied to immutable formation.
 -- Some broad, fairly smooth layers have very little exposed roll relief.
 local n=kind=='volutus' and 1 or (kind=='lenticularis' and 1 or 2+floor(unit(seed,31)*3))
 for i=1,n do
  local v=n==1 and 0 or (-.63+1.26*(i-1)/(n-1)+.12*(unit(seed,41+i)-.5))
  p.rolls[i]={v=v,u=.25*(unit(seed,53+i)-.5),length=.52+.53*unit(seed,67+i),
   width=n==1 and (.30+.18*unit(seed,81+i)) or (.22+.20*unit(seed,81+i)),
   tilt=.37*(unit(seed,97+i)-.5),bend=.07+.13*unit(seed,113+i),
   phase=6.2831853*unit(seed,127+i),strength=.64+.36*unit(seed,139+i)}
 end
 if kind=='lenticularis' then p.rough=min(p.rough,.20);p.rolls[1].width=.57;p.rolls[1].length=.86 end
 return p
end
-- Keep each worker's age A slot in place even for dry age B columns.
-- Preserve the public one-element result and leave no stale wet values.
local function dry(reuse,empty)
 if empty then return empty end
 if not reuse then return {0} end
 reuse[1]=0
 for i=2,#reuse do reuse[i]=nil end
 return reuse
end
function M.column(p,x,z,age,reuse,empty)
 if abs(x)>=.96 or abs(z)>=.96 or
    (p.kind~='lenticularis' and .917-x*x-z*z+.32*x*x*z*z<0) then return dry(reuse,empty) end
 age=clamp(age or 0)
 local u=x*p.ca+z*p.sa;local v=-x*p.sa+z*p.ca
 local macro=clamp(.5+.28*sin(3.2*u+2.1*v+p.q)*sin(2.8*v-1.2*u+p.r)+.18*sin(5.6*u-3.1*v+p.p))
 local fine=clamp(.5+.28*sin(11.2*u+7.1*v+p.q)*sin(8.5*v-4.1*u+p.r)+.12*sin(16.2*u-10.5*v+p.p))
 local radial=sqrt(((u+.055*sin(3*v+p.q))/p.length)^2+((v+.058*sin(4*u+p.r))/p.width)^2)
 -- Roll ends erode according to the same supply as their interiors.
 -- Retain a smoother margin on the naturally lens-shaped subtype.
 local outer
 if p.kind=='lenticularis' then
  local edge=.2*(.43*(macro-.5)+.34*(fine-.5))
  outer=smooth((.98-radial+edge)/.27)*smooth(((1-x*x)*(1-z*z)-.10+.042*(fine-.5))/.164)
 else
  -- S698. Dry subregions cut a continuous indentation through both ages.
  local edge=.70*(macro-.5)+.63*(fine-.5)
  local guard=.87-x*x-z*z+.32*x*x*z*z+min(.046,.17*(fine-.5))
  outer=smooth((1.002-radial+edge)/.29)*smooth(guard/.163)
 end
 if outer<=0 then return dry(reuse,empty) end
 local ridge=0
 for _,r in ipairs(p.rolls) do
  local a=(u-r.u)/r.length
  local center=r.v+r.tilt*u+r.bend*sin(3.1*u+r.phase)+.035*sin(7.2*u+r.phase+.06*age)
  local b=(v-center)/(r.width*(.86+.20*sin(3.4*u+r.phase)))
  -- Finite filled cross-section, not a ring, with a tapered open ridge.
  local d=sqrt(a*a+b*b)
  local value=r.strength*(1-smooth((d-.25)/.75))
  ridge=max(ridge,value)
 end
 local deck=smooth((macro-(.50-.59*p.wet))/.29)
 local joined=smooth((p.wet-.20)/.52)
 local patch=clamp(max(ridge,deck*joined)*(.84+.16*fine))
 -- Sparse owners preserve low optical density and mist-like edges, while
 -- moist, covered owners build thick merged banks. These are game proxies,
 -- not calibrated liquid-water concentrations or formal WMO variety labels.
 local loading=p.loading or p.wet
 local density=outer*patch*(.36+.60*loading)
 if empty and density<=0 then return empty end
 local half=.16+.33*loading+.055*(macro-.5)
 local base=-half-(.10+.27*p.rough)*ridge+.07*(macro-.5)
 local roof=half+.11*ridge+.06*(macro-.5)
 if p.moistRelief then
  -- Retain dense connected cores and creases, while the original patch
  -- support still determines gaps; do not fill clear space or sharpen wisps.
  base=base-.09*p.moistRelief*ridge
  roof=roof+.065*p.moistRelief*ridge
 end
 if p.kind=='castellanus' then roof=roof+.20*ridge^2
 elseif p.kind=='volutus' then base=-.15-.32*ridge;roof=.15+.21*ridge
 elseif p.kind=='lenticularis' then base=-.18-.12*ridge;roof=.18+.12*ridge end
 local drift=.032*age*sin(4.7*u+5.2*v+p.r)
 if reuse then
  reuse[1],reuse[2],reuse[3],reuse[4],reuse[5]=density,base+drift,roof+drift,u,v
  reuse[6],reuse[7],reuse[8],reuse[9]=p.rough,p.soft,loading,p.p
  return reuse
 end
 return {density,base+drift,roof+drift,u,v,p.rough,p.soft,loading,p.p}
end
function M.sampleColumn(c,y)
 if c[1]<=0 or abs(y)>=.95 then return 0 end
 -- Bound both vertical ripple terms before their four sines.
 local a=.022+.063*c[6]
 local shiftMax=a+.012+1e-9
 if y<c[2]-shiftMax or y>c[3]+.7*shiftMax then return 0 end
 local n=sin(10.6*c[4]+5.2*c[5]+7.8*y+c[9])*sin(-6.3*c[4]+11.8*c[5]-8.8*y)
 local n2=sin(18*c[4]-12*c[5]+14*y)*sin(14*c[4]+15*c[5]+11*y+c[9])
 local shift=a*n+.012*n2
 local edge=.066+.13*c[7]+.045*(1-c[8])
 local inward=min(y-c[2]+shift,c[3]-y-shift*.7)
 local relief=smooth(inward/edge)
 return clamp(c[1]*relief*(.90+.10*n)*(1-smooth((abs(y)-.81)/.14)))
end
function M.sample(p,x,y,z,age)return M.sampleColumn(M.column(p,x,z,age),y)end
function M.columns(p,w,h,age)
 local cols=p._grid693 or {}
 for z=1,h do for x=1,w do
  local i=(z-1)*w+x
  cols[i]=M.column(p,-1+2*(x-.5)/w,-1+2*(z-.5)/h,age,cols[i])
 end end
 return cols
end
return M
