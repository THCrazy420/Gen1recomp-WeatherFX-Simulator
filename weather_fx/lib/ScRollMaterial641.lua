-- Private S641: connected stratocumulus roll material in an immutable owner box.
-- Source morphology only: no change to opacity multiplier, celestial packet,
-- position, material coefficient, or population. Normalized game-space units.
local M={}
local sin,cos,sqrt,abs,min,max,floor=math.sin,math.cos,math.sqrt,math.abs,math.min,math.max,math.floor
local function clamp(t)return max(0,min(1,t))end
local function smooth(t)t=clamp(t);return t*t*(3-2*t)end
local function unit(seed,salt)
 local n=(floor(abs(seed))+salt*104729)%2147483647
 return ((n*48271+salt*131+17389)%2147483647)/2147483647
end
function M.prepare(o,morph)
 assert(type(o.seed)=='number' and o.family=='stratocumulus')
 local seed=o.seed;local theta=unit(seed,2)*2*math.pi
 local humidity=clamp(o.humidity or .6);local coverage=clamp(o.coverage or .6)
 local rough=clamp(morph and morph.rough or .5)
 return {seed=seed,kind=o.subtype or 'stratiformis',h=humidity,c=coverage,rough=rough,
  ca=cos(theta),sa=sin(theta),p=unit(seed,5)*6.2831853,q=unit(seed,7)*6.2831853,r=unit(seed,11)*6.2831853,
  spacing=4.7+2.4*unit(seed,13),width=.84+.08*unit(seed,17),length=.91+.05*unit(seed,19),
  join=clamp(.56*humidity+.44*coverage),is641=true}
end
-- An irregular finite footprint, with a shallower connected layer over
-- flattened, individually curved roll cross-sections. Adjacent lobes share
-- condensate via max-union, not additive spheres or independent alpha layers.
function M.column(p,x,z,age)
 if abs(x)>=.97 or abs(z)>=.97 then return {0} end
 age=clamp(age or 0)
 local u=x*p.ca+z*p.sa;local v=-x*p.sa+z*p.ca
 local bend=.16*sin(3.5*u+p.p)+.065*sin(7*u+2*v+p.q)
 local macro=clamp(.5+.32*sin(3.8*u+1.7*v+p.q)*sin(2.6*v-1.3*u+p.r)+.18*sin(5.3*u-4.1*v+p.p))
 local fine=clamp(.5+.28*sin(12.1*u+8.4*v+p.q)*sin(9.8*v-4.3*u+p.r)+.17*sin(15.7*u-11.5*v+p.p))
 local w,l=p.width,p.length
 if p.kind=='volutus' then w=w*.69 elseif p.kind=='lenticularis' then w=w*.87 end
 local a=abs((u+.062*sin(4*v+p.q))/l);local b=abs((v+.068*sin(5*u+p.r))/w)
 local radial=(a^2.25+b^2.25)^(1/2.25)
 local outer=(1-smooth((radial+.15*(macro-.5)-.77)/.22))*(1-smooth((abs(x)-.84)/.13))*(1-smooth((abs(z)-.84)/.13))
 if outer<=0 then return {0} end
 local rollPhase=p.spacing*(v+bend)+p.p+.08*age
 local d=abs(sin(.5*rollPhase))
 if p.kind=='volutus' then d=abs(v+bend)/(.62*w) end
 local ridge=sqrt(max(0,1-(d/(.87+.12*p.join))^2))
 -- Longitudinal changes break the identical sausage appearance; the connected
 -- deck is thicker in humid covered regions, but sparse regions retain holes.
 local longitudinal=clamp(.68+.22*sin(5.1*u+2.3*v+p.r)+.14*sin(9.6*u-1.8*v+p.q))
 local wet=clamp(.52*macro+.28*ridge+.20*fine)
 local connected=smooth((wet-(.32-.19*p.join))/.29)
 local center=.02+.13*(macro-.5)+.038*age*sin(5*u+7*v+p.r)
 local half=.26+.15*p.join+.075*(macro-.5)
 local lower=(.18+.23*p.rough)*ridge*(.55+.45*longitudinal)
 local upper=.12*ridge
 if p.kind=='castellanus' then upper=upper+.20*ridge^3*longitudinal
 elseif p.kind=='lenticularis' then lower=.11*outer;upper=.10*outer;half=.29+.10*p.join
 elseif p.kind=='volutus' then half=.23+.10*p.join;upper=.13*ridge;lower=.26*ridge;connected=connected*ridge end
 -- Trim core geometry before storage faces. Edge transitions are intrinsic,
 -- not a screen mask. A shared upper layer spans the roll troughs.
 local density=outer*connected*(.49+.31*p.h+.10*ridge)
 return {density,center,min(.81,half+lower),min(.80,half+upper),ridge,u,v,p.rough,macro,fine,p.join}
end
function M.sampleColumn(c,y)
 if c[1]<=0 or abs(y)>=.97 then return 0 end
 local n=sin(11*c[6]+5*c[7]+8.1*y)*sin(-6*c[6]+13*c[7]-9.3*y)
 local n2=sin(18*c[6]-12*c[7]+15*y)*sin(15*c[6]+16*c[7]+11*y)
 local shift=(.032+.055*c[8])*n+.022*n2
 local dy=y-c[2]+shift
 -- True depth-dependent rolled contours: allow scalloping on the lower
 -- face without cutting uniform holes through the whole layer.
 local edge=.074+.035*(1-c[8]);local inward=min(dy+c[3],c[4]-dy)
 local relief=smooth(inward/edge)
 local lower=1-smooth((dy+c[3])/(.16+.13*c[8]))
 local carve=lower*(.035+.085*c[8])*max(0,-n2)*max(0,-n)
 return clamp(max(0,c[1]*relief*(.92+.08*n)-c[1]*carve)* (1-smooth((abs(y)-.84)/.12)))
end
function M.sample(p,x,y,z,age)return M.sampleColumn(M.column(p,x,z,age),y)end
function M.columns(p,w,h,age)
 local cols={}
 for z=1,h do for x=1,w do cols[#cols+1]=M.column(p,-1+2*(x-.5)/w,-1+2*(z-.5)/h,age)end end
 return cols
end
return M
