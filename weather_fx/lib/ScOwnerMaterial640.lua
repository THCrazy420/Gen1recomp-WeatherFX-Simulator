-- S640 PRIVATE: compact, finite, owner-specific stratocumulus condensate.
-- No new population, camera dependence, opacity boost or regional tile takeover.
-- Coefficients are dimensionless game morphology, not measured cloud physics.
local M={}
local sin,cos,sqrt,abs,min,max,floor=math.sin,math.cos,math.sqrt,math.abs,math.min,math.max,math.floor
local function clamp(t)return max(0,min(1,t))end
local function smooth(t)t=clamp(t);return t*t*(3-2*t)end
local function integer(seed,salt)
 local n=(floor(abs(seed))+salt*104729)%2147483647
 n=(n*48271+salt*131+17389)%2147483647
 return n
end
local function unit(seed,salt)return integer(seed,salt)/2147483647 end
-- Keep the spacing, width and angle distribution. Decorrelate the
-- phase of individual rolls instead of shifting all three in lockstep.
local function phase(seed,salt,lens)
 local i=integer(seed,salt)
 if lens then return i/2147483647*6.2831853 end
 local lo,hi=i%65521,floor(i/65521)
 return ((lo*hi*43+lo*31991+hi*61981+11939)%2147483647)/2147483647*6.2831853
end
function M.prepare(o,morph)
 assert(type(o.seed)=='number' and o.family=='stratocumulus')
 local seed=o.seed;local theta=unit(seed,2)*2*math.pi
 local kind=o.subtype or 'stratiformis';local humidity=clamp(o.humidity or .6)
 local rough=morph and morph.rough or .5
 local lens=kind=='lenticularis'
 return {seed=seed,kind=kind,h=humidity,rough=rough,ca=cos(theta),sa=sin(theta),
   p=phase(seed,5,lens),q=phase(seed,7,lens),r=phase(seed,11,lens),
   spacing=4.1+2.7*unit(seed,13),width=.76+.15*unit(seed,17),
   length=.88+.07*unit(seed,19)}
end
-- Correlated, unequal rolls within a joined wet layer. The storage box is
-- only a conservative sampling bound. Every face has a genuinely empty rim.
function M.column(p,x,z,age,reuse,empty)
 if abs(x)>=.97 or abs(z)>=.97 or
    (p.kind~='lenticularis' and .934-x*x-z*z+.30*x*x*z*z<0) then
  if empty then return empty end
  if not reuse then return {0,0,0,0,0,0} end
  reuse[1],reuse[2],reuse[3],reuse[4],reuse[5],reuse[6]=0,0,0,0,0,0
  return reuse
 end
 age=clamp(age or 0)
 local u=x*p.ca+z*p.sa;local v=-x*p.sa+z*p.ca
 local bend=.14*sin(3.3*u+p.p)+.073*sin(6.7*u+2.2*v+p.q)
 local macro=.5+.28*sin(3.8*u+1.9*v+p.q)*sin(2.6*v-1.1*u+p.r)+.16*sin(5.3*u-4.1*v+p.p)
 local w=p.width;local l=p.length
 if p.kind=='volutus' then w=w*.70 elseif p.kind=='lenticularis' then w=w*.87 end

 -- Feed the outer rolls unevenly along the shear, keeping lenticular
 -- profiles smooth and allowing individual moist fingers to extend.
 local fine=.5+.27*sin(12.1*u+8.4*v+p.q)*sin(9.8*v-4.3*u+p.r)+.16*sin(15.7*u-11.5*v+p.p)
 local curl=2.34*(fine-.5)
 local outer
 if p.kind=='lenticularis' then
  local radial=sqrt(((u+.058*sin(4*v+p.q))/l)^2+((v+.07*sin(5*u+p.r))/w)^2)
  local entrain=.20*(.41*(macro-.5)+.12*curl+.28*bend)
  outer=smooth((.97-radial+entrain)/.30)*smooth(((1-x*x)*(1-z*z)-.082+.023*curl)/.167)
 else
  -- S698. Correlated dry inlets penetrate the rim along the roll.
  -- Reuse the cloud's own condensation field. A separate conservative
  -- guard decays to zero ahead of the storage corners.
  local radius2=((u+.06*curl)/l)^2+((v+.40*bend)/w)^2
  local inlet=.67*(macro-.5)+.209*curl+.57*bend
  local guard=.88-x*x-z*z+.30*x*x*z*z+min(.053,.069*curl+.18*bend)
  outer=smooth((1.006-radius2+1.75*inlet)/.55)*smooth(guard/.156)
 end
 if empty and outer<=0 then return empty end
 local crest=smooth(.50+.43*sin(p.spacing*(v+bend)+p.p+.09*age)+.14*sin(5.5*u+2.4*v+p.r))
 if p.kind=='volutus' then crest=1-smooth(abs(v+bend)/(.58*w)) end
 local wet=clamp(.44*macro+.32*crest+.24*fine)
 local connected=smooth((wet-(.24-.10*p.h))/.36)
 local gap=smooth((.50-wet)/.34)*(1-.65*p.h)
 local base=-.25-(.23+.16*p.rough)*crest+.19*gap+.14*(macro-.5)+.06*(fine-.5)
 local roof=.17+.21*crest+.18*(macro-.5)
 if p.kind=='castellanus' then roof=roof+.20*crest*crest
 elseif p.kind=='lenticularis' then base=-.28-.09*outer+.05*(macro-.5);roof=.26+.13*outer end
 -- A/B ages modify small existing contours, not the immutable footprint.
 local relief=(.025+.035*p.rough)*age*sin(5*u+7*v+p.r)
 local density=outer*connected*(.48+.31*p.h+.10*crest)*(1-.40*gap)
 if reuse then
  reuse[1],reuse[2],reuse[3]=base+relief,roof+relief,density
  reuse[4],reuse[5],reuse[6]=u,v,p.rough
  return reuse
 end
 return {base+relief,roof+relief,density,u,v,p.rough}
end
function M.sampleColumn(c,y)
 if c[3]<=0 or abs(y)>=.96 then return 0 end
 local a=.045+.06*c[6]
 -- A sine product can move the two surfaces by at most a and .7*a.
 if y<c[1]-a-1e-9 or y>c[2]+.7*a+1e-9 then return 0 end
 local n=sin(11*c[4]+5*c[5]+8.1*y)*sin(-6*c[4]+13*c[5]-9.3*y)
 local base=c[1]+a*n;local roof=c[2]+a*.7*n
 local edge=.095+.032*(1-c[6])
 local value=c[3]*smooth((y-base)/edge)*smooth((roof-y)/(edge*1.18))
 return clamp(value*(.91+.09*n)*(1-smooth((abs(y)-.85)/.10)))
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
