-- S565: advected, tapered multi-strand ice, unequal cells and a continuous veil.
-- One world owner, true XYZ condensate. No camera/time/weather/palette input.
-- A column is a CPU acceleration structure, not a projected image: each
-- vertical sample still evaluates its own three-dimensional density.
local M={}
local abs,min,max,sin,cos,sqrt,floor=math.abs,math.min,math.max,math.sin,math.cos,math.sqrt,math.floor
local function smooth(v) v=max(0,min(1,v));return v*v*(3-2*v) end
local function unit(seed,salt)
  local v=(seed+salt*104729)%2147483647
  v=(v*48271+salt*131+17389)%2147483647
  local lo,hi=v%65521,floor(v/65521)
  v=(lo*hi*43+lo*31991+hi*61981+11939)%2147483647
  return v/2147483647
end
-- S582: a continuous multi-scale ice condensation field. Unequal ridges and
-- moisture patches modulate the small-scale cells, rather than adding a
-- satellite ball to each independent lobe. All coordinates are source-space.
-- The four corners share one module function. Constructing a closure over
-- seed and salt in every lookup generated short-lived garbage.
local function corner697(seed,salt,k,l)
  return unit(seed,salt+(k+64)*197+(l+64)*1009)
end
local function field582(s,x,z,f,salt)
  local u,v=x*f,z*f; local i,j=floor(u),floor(v)
  local a,b=smooth(u-i),smooth(v-j)
  local p,q=corner697(s.seed,salt,i,j),corner697(s.seed,salt,i+1,j)
  local t,w=corner697(s.seed,salt,i,j+1),corner697(s.seed,salt,i+1,j+1)
  return (p+(q-p)*a)*(1-b)+(t+(w-t)*a)*b
end
local function cellField582(s,m,a,b,phase,boundary, saturation)
  -- Domain warping at scales larger than individual grains makes patch
  -- spacing and size spatially correlated, with irregular clear channels.
  local broad=field582(s,a,b,1.55,11)
  local bend=field582(s,a,b,2.15,107)
  local wet=field582(s,a+.19*b,b-.12*a,3.1,197)
  local u=a+.32*(broad-.5)+.08*b
  local v=b+.37*(bend-.5)-.025*phase
  local shape=1-(u/.87)^2-(v/.78)^2+.34*(wet-.5)
  local edge=smooth(shape/.43)*boundary
  if edge<=0 then return false end
  local f=4.2+2.1*unit(s.seed,937)
  local cells=field582(s,u,v*1.23,f,389)
  local fine=field582(s,u+.07*v,v-.11*u,f*1.78,787)
  local ripple=.5+.5*sin((v+.17*sin(u*3.2+s.p))*22+2.1*wet+s.p)
  local strat=m.subtype=='stratiformis' or m.subtype=='standard'
  local castle=m.subtype=='castellanus'
  local granular=(strat and .60 or .77)*cells+(strat and .26 or .15)*fine+(strat and .14 or .08)*ripple
  local group=smooth((.68*wet+.32*broad-.25)/.42)
  local threshold=castle and .435 or (strat and .34 or .37)
  local excess=granular-threshold+.15*(m.merge-.5)+.14*(wet-.5)+(s.budgetBias or 0)
  local core=smooth(excess/.30)*group
  -- Only castellated forms have a shared low condensation layer. The other
  -- species keep physically clear gaps. Thickness is tied to local lift.
  local foot=castle and .065*smooth((wet-.29)/.40)*group or 0
  if core+foot<.0001 then return false end
  local base=.085+.065*(broad-.5)+.045*(bend-.5)
  if not castle and not strat then base=base+.09*(fine-.5) end
  local depth=(.11+.22*core)*m.vertical*(.75+.40*wet)
  local roof=base+depth*(castle and 1.18 or 1.08)
  return {field582=true,x=a,z=b,base=base,roof=roof,core=core,foot=foot,
    wet=wet,edge=edge*(.80+.19*saturation),rough=m.rough,soft=m.soft,phase=phase,p=s.p}
end
-- S584 private condensation-column trial. The pressure/lift proxy controls
-- occupied depth and connected wet support, not radiance. All coordinates
-- remain owner-relative and immutable, with shared phase endpoints.
local function cellField584(s,m,a,b,phase,boundary,saturation)
  local broad=field582(s,a,b,1.55,11)
  local bend=field582(s,a,b,2.15,107)
  local wet=field582(s,a+.19*b,b-.12*a,3.1,197)
  local u=a+.32*(broad-.5)+.08*b
  local v=b+.37*(bend-.5)-.025*phase
  local shape=1-(u/.88)^2-(v/.80)^2+.42*(wet-.5)
  local edge=smooth(shape/.39)*boundary
  if edge<=0 then return false end
  local strat=m.subtype=='stratiformis' or m.subtype=='standard'
  local castle=m.subtype=='castellanus'
  -- Irregular cells within a coherent moisture patch. The two nearest
  -- advected updraft centers give soft channels rather than a grid of holes.
  local f=(strat and 6.0 or 4.6)+1.8*unit(s.seed,937)
  local x,z=u*f,v*f*(strat and 1.20 or 1.04)
  local i,j=floor(x),floor(z)
  local near,second=math.huge,math.huge
  for dz=-1,1 do for dx=-1,1 do
    local k,l=i+dx,j+dz;local salt=(k+64)*197+(l+64)*1009
    local px=k+.10+.80*unit(s.seed,301+salt)
    local pz=l+.10+.80*unit(s.seed,859+salt)
    local d=(x-px)^2+(z-pz)^2
    if d<near then second=near;near=d elseif d<second then second=d end
  end end
  local grain=smooth((sqrt(second)-sqrt(near))/.47)
  local fine=field582(s,u+.07*v,v-.11*u,f*1.62,787)
  local supply=.58*wet+.42*broad
  local group=smooth((supply-(strat and .19 or .25))/.42)
  local moisture=.65*grain+.22*fine+.13*supply
  local threshold=(strat and .20 or .26)-.12*(m.merge-.5)
  local core=smooth((moisture-threshold)/.48)*group
  -- Only castellated elements share a thin condensation foot; no sheet
  -- fills the genuine clear channels of floccus or stratiformis.
  local foot=castle and .09*smooth((wet-.25)/.40)*group or 0
  if core+foot<.0001 then return false end
  local base=-.09+.055*(broad-.5)+.045*(bend-.5)
  if not castle and not strat then base=base+.10*(fine-.5) end
  -- More of the real layer participates in locally lifted cores. Vertical
  -- support is capped below the texture boundary, never by camera distance.
  local depth=(.12+.44*core)*m.vertical*(.78+.38*supply)
  local roof=base+min(.72,depth*(castle and 1.13 or 1.0))
  return {field582=true,x=a,z=b,base=base,roof=roof,core=core,foot=foot,
    wet=wet,edge=edge*(.80+.19*saturation),rough=m.rough,soft=m.soft,phase=phase,p=s.p}
end
function M.prepare(r)
  if r._s564Structure then return r._s564Structure end
  local seed=r.hash;local angle=(seed%62831)/10000
  local s={ca=cos(angle),sa=sin(angle),parts={},cellular=r.family=='cirrocumulus',veil=r.family=='cirrostratus',seed=seed}
  local function add(p) s.parts[#s.parts+1]=p end
  if s.cellular and r._s582CellField then
    s.field582=true;s.p=angle*1.37
  elseif s.veil then
    -- S577: cirrostratus is a thin diffuse SHEET, not a single convex disk.
    -- Several unequal, overlapping ice bands share one persistent owner.
    -- Fit each band (including its bounded positive perimeter waviness)
    -- to its true storage support. Nebulosus is smooth, fibratus streaked.
    local m=r._s575Morph or {rough=.18,soft=.70,merge=.5,subtype='nebulosus'}
    local fib=m.subtype=='fibratus'
    s.p=angle*1.71;s.cy=.23+.11*unit(seed,103)
    local function band(a,b,rx,rz,phase,level,weight)
      local worldX=a*s.ca-b*s.sa;local worldZ=a*s.sa+b*s.ca
      local edgeAmp=.055+.09*m.rough
      local inflate=sqrt(1+edgeAmp)
      local hx=inflate*sqrt((rx*s.ca)^2+(rz*s.sa)^2)
      local hz=inflate*sqrt((rx*s.sa)^2+(rz*s.ca)^2)
      local fit=min(1,(.97-abs(worldX))/hx,(.97-abs(worldZ))/hz)
      add{a=a,b=b,rx=rx*fit,rz=rz*fit,p=phase,level=level,weight=weight,edgeAmp=edgeAmp}
    end
    -- Offset the main thickness maxima; the broad support remains connected.
    local n=fib and (4+floor(2*unit(seed,105))) or (3+floor(2*unit(seed,105)))
    for j=1,n do
      local k=(j-1)/max(1,n-1)
      local q=unit(seed,120+j*17)
      local a=(k-.5)*(.67+.15*unit(seed,106))+.12*(unit(seed,230+j)-.5)
      local b=.38*sin(j*2.39996323+angle)+.13*(q-.5)
      local rx=(fib and .70 or .66)+.20*unit(seed,320+j)
      local rz=(fib and .33 or .43)+.18*unit(seed,420+j)
      band(a,b,rx,rz,angle+j*1.61,s.cy+.09*(q-.5),.72+.28*q)
    end
  elseif s.cellular then
    -- Unequal clustered members with genuine gaps and differing elevations.
    -- No parallel ribbons for Cc; each ellipsoid has compact XYZ support.
    for i=1,r.count do
      local l=r.lobes[i];local f=unit(seed,100+i)
      local a,b=l.x*1.75,l.z*1.75
      local size=.125+.078*f
      local y=.18+l.y*.36
      add{a=a,b=b,y=y,rx=size,rz=size*(.75+.36*l.gap),ry=.108+.085*l.height,p=l.phase,weight=.80+.16*f}
      local n=1+floor(unit(seed,200+i)*2)
      for j=1,n do
        local q=l.phase+j*2.39996;local d=size*(1.05+.65*unit(seed,300+i*7+j))
        local a2,b2=a+d*cos(q),b+d*sin(q)
        local v=size*(.64+.30*unit(seed,400+i*7+j))
        add{a=a2,b=b2,y=y+.08*sin(q),rx=v,rz=v*(.83+.24*l.gap),ry=.092+.060*l.height,p=q,weight=.62+.23*f}
      end
    end
  else
    -- Each primary spine has a thick root, a sheared, progressively finer
    -- tail and one or two offshoots which share its centerline at the fork.
    -- The seed changes length, angle, curvature, height, separation and split.
    for i=1,r.count do
      local l=r.lobes[i];local f=unit(seed,100+i)
      local a,b=l.x*.95,l.z*1.42
      local len=1.04+.37*f;local y=.18+l.y*.37
      local p=l.phase;local curve=.06+.085*unit(seed,200+i)
      local tilt=(unit(seed,300+i)-.5)*.23
      local thick=.134+.048*l.height
      local width=.095+.048*l.radius
      local root={a=a,b=b,y=y,len=len,p=p,curve=curve,tilt=tilt,thick=thick,width=width,weight=.78+.16*f,fork=0,drift=0}
      add(root)
      -- A second streamwise strand occupies adjacent air, with its own root
      -- and thickness. Not a forked silhouette copied into the same plane.
      local side=unit(seed,900+i)>.5 and 1 or -1
      add{a=a-.09,b=b+side*(.105+.035*f),y=y-.046*side,len=len*(.77+.15*f),p=p+.37,
        curve=curve*.82,tilt=tilt*.8,thick=thick*.72,width=width*.67,weight=.48+.12*f,fork=0,drift=0}
      local n=1+floor(unit(seed,400+i)*2)
      for j=1,n do
        local sign=j==1 and (unit(seed,500+i)>.5 and 1 or -1) or (unit(seed,500+i)>.5 and -1 or 1)
        add{a=a,b=b,y=y,len=len,p=p,curve=curve,tilt=tilt,thick=thick*(.72+.10*j),width=width*.76,weight=.63+.14*f,
          fork=.19+.14*unit(seed,600+i*7+j),drift=sign*(.11+.15*unit(seed,700+i*7+j))}
      end
    end
  end
  r._s564Structure=s;return s
end
-- S583: one bounded condensation-threshold adjustment per immutable source.
-- Match the earlier compact ice field's *normalized* condensate integral on a
-- fixed quadrature grid. This is a private migration guard, not measured water
-- mass, and it changes the condensate support, not extinction or illumination.
-- Use one midpoint age for both endpoint textures; do not normalize each frame.
local function budget583(r,s)
  if not r._s583CellBudget or s.budgetReady then return end
  s.budgetReady=true
  local old={}
  for k,v in pairs(r) do old[k]=v end
  old._s582CellField=false;old._s583CellBudget=false
  old._s564Structure=nil;old._s564Columns=nil
  local function integral(q)
    local total=0
    for j=1,18 do for i=1,20 do
      local c=M.column(q,-1+2*(i-.5)/20,-1+2*(j-.5)/18,.5)
      if c then for k=1,24 do total=total+M.sampleColumn(c,-1+2*(k-.5)/24) end end
    end end
    return total
  end
  local target=integral(old)
  local lo,hi=-.20,.20
  for _=1,8 do
    s.budgetBias=(lo+hi)*.5
    if integral(r)<target then lo=s.budgetBias else hi=s.budgetBias end
  end
  s.budgetBias=(lo+hi)*.5
  s.budgetReference=target;s.budgetAchieved=integral(r)
end
function M.column(r,x,z,phase)
  local s=M.prepare(r)
  if s.field582 and r._s583CellBudget and not r._s584ColumnField then budget583(r,s) end
  local m=r._s575Morph
  local rough=m and (.35+1.25*m.rough) or 1
  local softness=m and (.32+.36*m.soft) or .49
  local boundary=smooth((.96-abs(x))/.18)*smooth((.96-abs(z))/.18)
  if not s.veil and boundary==0 then return false end
  local a,b=x*s.ca+z*s.sa,-x*s.sa+z*s.ca
  if s.field582 then
    local field=r._s584ColumnField and cellField584 or cellField582
    return field(s,m or {subtype='stratiformis',merge=.5,vertical=.85,rough=.4,soft=.55},a,b,phase,boundary,r.saturation or .7)
  end
  local candidates={}
  if s.veil then
    for _,p in ipairs(s.parts) do
      local u,v=a-p.a,b-p.b
      local wave=sin(u*5.1+v*2.7+p.p)*sin(v*5.7-u*2.4+p.p*.73)
      local q=1-(u/p.rx)^2-(v/p.rz)^2+p.edgeAmp*wave
      if q>0 then
        -- Column thickness tapers continuously toward the perimeter. This
        -- creates a gradual optical-depth transition rather than a disk with
        -- a uniform opaque interior. Keep the texture's vertical support.
        local fade=smooth(q/(.62+.16*(m and m.soft or .70)))
        local ridge=.50+.50*sin(v*8.3-u*2.1+p.p)
        local thick=(.093+.052*ridge)*(.42+.58*fade)
        local y=p.level+.045*wave+.015*phase*sin(u*4+p.p)
        candidates[#candidates+1]={y=y,inv=1/thick,edge=fade,weight=p.weight*(.22+.105*ridge),p=p.p}
      end
    end
    if #candidates==0 then return false end
    return {veil=true,parts=candidates,x=x,z=z,p=s.p,phase=phase,rough=rough,softness=m and (.50+.24*m.soft) or .62}
  end
  for _,p in ipairs(s.parts) do
    if s.cellular then
      local da=(a-p.a-.019*phase*cos(p.p))/p.rx
      local db=(b-p.b-.019*phase*sin(p.p))/p.rz
      local q=1-da*da-db*db
      if q>-.09 then candidates[#candidates+1]={q=q,y=p.y+.024*phase*sin(p.p),inv=1/p.ry,w=p.weight,p=p.p} end
    else
      -- s=0 is the upwind root; s=1 the wispy downwind tail.
      local t=(a-p.a)/p.len+.48
      if t>0 and t<1 and (p.fork==0 or t>p.fork) then
        local tail=smooth((1-t)/.26);local head=smooth(t/.15)
        local fork=p.fork==0 and 1 or smooth((t-p.fork)/.16)
        local divergence=p.fork==0 and 0 or p.drift*smooth((t-p.fork)/(1-p.fork))
        local bend=p.b+p.curve*sin(3.6*t+p.p)+p.tilt*t*t+divergence+.018*phase*sin(5*t+p.p)
        local width=p.width*(.62+.38*tail)*(1+.10*sin(12*t+p.p))
        local q=1-((b-bend)/width)^2
        if q>-.09 and head*tail*fork>0 then
          local y=p.y+.12*sin(3.5*t+p.p)+.10*t+p.tilt*t*.45+divergence*.18+.014*phase*cos(p.p+5*t)
          local thick=p.thick*(.70+.30*tail)
          candidates[#candidates+1]={q=q,y=y,inv=1/thick,w=p.weight*head*tail*fork,p=p.p}
        end
      end
    end
  end
  if #candidates==0 then return false end
  return {c=candidates,x=x,z=z,edge=boundary*(.80+.19*(r.saturation or .7)),phase=phase,rough=rough,softness=softness}
end
function M.sampleColumn(c,y)
  if not c or abs(y)>=.96 then return 0 end
  if c.field582 then
    local y0,y1=c.base,c.roof
    if y<y0-.025000001 or y>=max(y1,y0+.12) then return 0 end
    local v=smooth((y-y0)/(.055+.035*c.soft))*smooth((y1-y)/(.075+.035*c.soft))
    local foot=smooth((y-y0+.025)/.045)*smooth((y0+.12-y)/.06)*c.foot
    local wave=sin(c.x*21.3+c.z*17.1-y*13.7+c.p)*sin(c.z*18.2-c.x*11.6+y*23.3+c.phase*.12)
    local rho=(v*c.core+foot*(1-v*c.core))*(.73+.17*c.wet-.13*c.rough*(.5+.5*wave))
    return max(0,min(1,rho*c.edge*smooth((.96-abs(y))/.18)))
  end
  if c.veil then
    local body=0
    for _,p in ipairs(c.parts) do
      local dy=(y-p.y)*p.inv
      -- Even the strongest negative fold cannot reach beyond this slab.
      if 1-dy*dy+.07*c.rough>0 then
        local fold=sin(c.x*12.1+y*8.7+c.z*4.1+p.p)*sin(c.z*9.5-y*11.2+p.p*.61)
        local v=p.edge*p.weight*smooth((1-dy*dy-.07*c.rough*fold)/c.softness)
        body=max(body,v)+.32*min(body,v)*(1-max(body,v))
      end
    end
    return max(0,min(1,body*smooth((.96-abs(y))/.18)))
  end
  local body=0
  for _,p in ipairs(c.c) do
    local dy=(y-p.y)*p.inv;local q=p.q-dy*dy
    if q>0 then
      -- Subtractive coherent XYZ edge entrainment. No independent puffs or
      -- noise-created condensate outside the conservative primitive envelope.
      local wave=sin(c.x*13.7+y*10.1+c.z*8.9+p.p+c.phase*.16)*sin(c.x*8.3-y*12.1+c.z*14.3+p.p*.61)
      -- Two spatial scales erode the surface; the core retains density.
      local fine=sin(c.x*24.7-y*15.1+c.z*19.3+p.p*.81)*sin(c.x*17.3+y*23.1-c.z*12.3+p.p)
      local v=smooth((q-c.rough*(.10*(.5+.5*wave)+.055*(.5+.5*fine)))/c.softness)*p.w*(.90+.10*wave)
      -- Bounded condensate union preserves soft bridge tissue at actual
      -- overlaps without doubling optical density or adding external haze.
      body=max(body,v)+.23*min(body,v)*(1-max(body,v))
    end
  end
  return max(0,min(1,body*c.edge*smooth((.96-abs(y))/.18)))
end
function M.columns(r,width,height,phase,first,last,grid)
  local columns=grid or {}
  local k=((first or 1)-1)*width
  for z=first or 1,last or height do for x=1,width do
    k=k+1;columns[k]=M.column(r,-1+2*(x-.5)/width,-1+2*(z-.5)/height,phase)
  end end
  return columns
end
function M.sample(r,x,y,z,phase) return M.sampleColumn(M.column(r,x,z,phase or 0),y) end
return M
