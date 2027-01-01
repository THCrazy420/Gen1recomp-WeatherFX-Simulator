-- Compact, world-owned high ice and stratiform sources. All lengths are
-- relative to the existing source bounds. The wind value in the save is a
-- speed proxy, not a bearing. A seeded axis is retained for the whole life.
local V=...
local unit=V.require('CloudMorphology575').unit
local M={supported={cirrus=true,cirrostratus=true,cirrocumulus=true,altostratus=true,stratus=true}}
local abs,sin,cos,min,max,floor,sqrt=math.abs,math.sin,math.cos,math.min,math.max,math.floor,math.sqrt
local function sat(x) return min(1,max(0,x)) end
local function smooth(x) x=sat(x);return x*x*(3-2*x) end
local function bit(mask,flag) return flag and floor((mask or 0)/flag)%2==1 or false end
local function signed(seed,n) return 2*unit(seed,n)-1 end
local function makeField(p)
  -- Values are generated locally, never serialized or shared with a worker.
  local t={}
  for i=0,1023 do t[i+1]=signed(p.seed,1700+i) end
  p.field=t
end
local function noise(t,u,v,k)
  local i,j=floor(u),floor(v)
  local a,b=smooth(u-i),smooth(v-j)
  i=(i+k)%32;j=(j+k*13)%32
  local l,h=1+j*32,1+((j+1)%32)*32
  local n=(i+1)%32
  local x=t[l+i]+(t[l+n]-t[l+i])*a
  local z=t[h+i]+(t[h+n]-t[h+i])*a
  return x+(z-x)*b
end
local function sources(p)
  local seed=p.seed
  local n=4+floor(unit(seed,51)*3)
  local branches={}
  local turn=signed(seed,72)
  for i=1,n do
    local k=100+i*13
    -- Generate one stronger pocket and an unequal group of nearby sources.
    -- Vary longitudinal position independently from lateral separation.
    local cross=i==1 and .13*turn or ((i-2)*.618034+unit(seed,74))%1-.5
    local power=i==1 and 1 or unit(seed,k+1)
    local side=unit(seed,k+2)>.5 and 1 or -1
    local start=-.30+.39*signed(seed,k+3)+cross*.27*turn
    if i==1 then start=-.47+.14*signed(seed,1249) end
    local reach=min(.94-start,(.60+.84*unit(seed,k+4))*(.89+.28*p.wind))
    if i==1 then reach=1.33 end
    if p.tuft then reach=reach*(.57+.32*power) end
    branches[i]={u=start,v=cross*(.79+.31*unit(seed,17))+.092*signed(seed,k+5),
      y=.15+.21*power+.13*signed(seed,k+6),reach=reach,
      bend=.16*turn+.18*signed(seed,k+7),tilt=.21*signed(seed,k+8),
      side=side,power=.60+.40*power,phase=unit(seed,k+9)*6.283185,
      dive=(.22+.30*unit(seed,k+10))*(p.fiber and .49 or p.hook and 1.28 or 1),
      width=(.087+.059*power)*(p.dense and 1.25 or 1)}
  end
  p.sources=branches
end
function M.prepare(r,o,architecture)
  local m=r._s575Morph
  local angle=unit(r.hash,347)*6.283185
  local pattern,modifier=architecture.PATTERN_BITS or {},architecture.MODIFIER_BITS or {}
  local p={seed=r.hash,phase=unit(r.hash,48)*6.283185,ca=cos(angle),sa=sin(angle),
    family=r.family,wind=m.shear,wet=m.humidity,rough=m.rough,vertical=m.vertical,
    fiber=m.subtype=='fibratus',hook=m.subtype=='uncinus',tuft=m.subtype=='floccus',
    castle=m.subtype=='castellanus',dense=m.subtype=='spissatus',broken=m.subtype=='fractus',
    double=bit(o.patternMask,pattern.DUPLICATUS),waves=bit(o.patternMask,pattern.UNDULATUS),
    banded=bit(o.patternMask,pattern.MACKEREL),radial=bit(o.patternMask,pattern.RADIATUS),
    translucent=bit(o.patternMask,pattern.TRANSLUCIDUS),opaque=bit(o.patternMask,pattern.OPACUS),
    fall=bit(o.modifierMask,modifier.FALLSTREAK) or bit(o.modifierMask,modifier.VIRGA),
    cavum=bit(o.modifierMask,modifier.CAVUM),pannus=bit(o.modifierMask,modifier.PANNUS),
    deep=r._s584ColumnField==true,
    slant=.14*signed(r.hash,41),wavelength=15+10*unit(r.hash,42),
    scale=.85+.29*unit(r.hash,43),gapU=.27*signed(r.hash,44),gapV=.24*signed(r.hash,45)}
  if p.family=='cirrus' then sources(p) end
  return p
end

-- A column can contain multiple, vertically separated strands. Each entry
-- describes a finite 3D section. The varying surface shear and entrainment
-- are evaluated at the actual sample altitude, not at the column midpoint.
local function section(c,y,depth,water,rough,phase)
  if water<=.0001 or depth<=0 then return end
  local k=#c
  c[k+1]=y;c[k+2]=1/depth;c[k+3]=water;c[k+4]=rough;c[k+5]=phase
end
local function streaks(p,c,u,v,broad,roll,eddy,grain,t)
  -- Ice generated at discrete moist heads settles out as it is advected.
  -- Shear separates older crystals from the head and spreads fall speeds
  -- into adjacent strands. Hook curvature is confined to the younger ice.
  local drift=.082*roll+.024*eddy+.012*grain
  local plume=p.tuft or p.castle
  local fibers=noise(p.field,u*2.56+t*.1,v*8.15+roll+.15*eddy,19)
  local headSpace=noise(p.field,4.78*u+roll,5.7*v-.15*broad,31)
  local trailMoisture=.76+.24*roll+.24*eddy+.33*fibers+.18*grain+.11*(p.wet-.6)
  for i,a in ipairs(p.sources) do
    local age=(u-a.u)/a.reach
    -- Include the entire young plume. Tuft heads reach age -.33 even
    -- though the narrow downwind strand only starts at -.205.
    if age>-.34 and age<1.06 then
      local f=sat(age)
      local turn=p.hook and a.side*.19*smooth(1-f/.24) or 0
      local cross=a.v+a.bend*f*f+a.tilt*f+.075*sin(a.phase+4.7*f)
      cross=cross+turn+drift+f*(p.radial and a.v*.23 or 0)
      local path=p.hook and (.57*f+.43*smooth(f/.30)) or (.56*f+.44*f*f)
      local dy=(a.dive+.13*p.wind+(p.fall and .14 or 0))*path
      local y=a.y-dy+.069*broad+.034*eddy+.046*sin(a.phase+5*f)+.025*t*(.5-f)
      local d=v-cross
      local head=smooth(1-abs(age)/(plume and .33 or .22))
      local wide=a.width*(1-.31*f+.17*roll+.13*grain+.13*eddy)
      local root=(plume and 1.20 or .72)*head*(1+.37*headSpace)
      local q=d/(wide*(1+.40*root))
      local support=smooth((age+.205)/.25)*smooth((1.05-age)/.46)
      local ice=a.power*support*max(0,trailMoisture+.15*head)
      local ribbon=smooth(1-q*q)
      local thick=(.096+.052*a.power)*(1-.24*f)
      local crest=root*smooth(1-q*q*.85)
      local height=crest*(p.castle and .27 or p.tuft and .14 or p.hook and .095 or .032)
      section(c,y+height*.54,thick*(.65+.49*ribbon)+.5*height,
        ribbon*ice*(plume and .40 or .72)+.38*crest,.22+.16*p.rough,a.phase)
      -- A lighter divergent filament bends with the same parent. No new
      -- owners and no material bridging a genuine deep clear channel.
      local offset=(.027+.20*f+.025*sin(6*f+a.phase))*a.side
      local trail=smooth(1-((d-offset)/(.091+.024*roll))^2)
      section(c,y-.062-.076*f,thick*.84,trail*ice*(.23+.16*head+.10*eddy),.29,a.phase+1.3)
      local split=smooth(1-((d+.66*offset+.049*eddy)/.081)^2)
      section(c,y+.058+.045*f,thick*.82,split*ice*smooth(f/.24)*(.22-.10*grain),.25,a.phase-.8)
      if p.dense then
        section(c,y-.06,.17,ice*.18*smooth(1-(q*.59)^2),.19,a.phase)
      end
    end
  end
end

local function veil(p,c,u,v,broad,roll,eddy,grain,wave,t)
  -- Shared sloping ice sheet with long wind-parallel folds. Saturation
  -- decreases toward the dry side before the geometric storage taper.
  local center=.25+p.slant*u+.096*broad+.043*roll+.022*eddy
  local streak=noise(p.field,u*2.2+t*.08,v*9.4+.55*roll,17)
  local lift=.33*broad+.33*roll+.18*eddy+.16*grain
  local waveLift=wave*(p.fiber and .16 or .047)
  local fiber=streak*(p.fiber and .35 or .105)
  local supply=sat(.59+.52*lift+fiber+waveLift+.12*(p.wet-.5))
  local amount=smooth((.92-.60*u*u-1.22*v*v+.42*lift)/.63)
  local q=amount*supply
  section(c,center+.03*wave,.088+.085*q,.39*q,.16,p.phase)
  if p.double then
    section(c,center-.17-.07*roll,.103,.105*amount*smooth(.53-.34*broad+.38*streak),.12,p.phase+.8)
  end
end

local function cells(p,c,u,v,broad,roll,eddy,grain,wave,t)
  -- Unequal pockets of convective lift organized by a long gravity wave.
  -- Sum smooth kernels, not Voronoi polygons: activation dies away before
  -- dry saddles between adjacent updrafts, with no discontinuous cell IDs.
  local freq=p.scale*(p.castle and 4.03 or 4.82)
  local x=(u+.052*eddy)*freq
  local z=(v+.045*grain)*freq*(p.banded and 1.18 or 1)
  local i,j=floor(x),floor(z)
  local centers=0
  for b=j-1,j+1 do for a=i-1,i+1 do
    local idx=1+(a%32)+(b%32)*32
    local r=p.field[idx]
    local s=p.field[1+(idx+332)%1024]
    local radius=.602+.118*p.field[1+(idx+815)%1024]
    local dx,dz=x-a-.5-.35*r,z-b-.5-.35*s
    local d=(dx*dx+dz*dz)/(radius*radius)
    if d<1 then centers=centers+smooth(1-d)*(.88+.18*r) end
  end end
  local dry=smooth((1-.95*u*u-1.38*v*v+.29*broad+.22*roll)/.51)
  local lift=(p.waves or p.banded) and .32 or .12
  local feed=.72+.26*broad+.22*roll+.18*eddy+lift*wave+.16*(p.wet-.62)
  local core=sat(centers*(feed+.13*grain)-.04)
  local cover=dry*smooth(core/.63)
  local level=-.054+.133*broad+.064*roll+.039*wave
  local depth=(p.deep and (.20+.36*core) or .265)*p.vertical
  if p.castle then depth=depth*(1+.15*core) end
  depth=min(.74,depth)
  if p.tuft then level=level+.12*eddy end
  if p.cavum then
    local delta=((u-p.gapU)/.235)^2+((v-p.gapV)/.19)^2
    cover=cover*smooth((delta-.55)/.74)
    -- The clearing retains a fine downgradient tail of precipitating ice.
    local ice=smooth(1-((u-p.gapU-.09)/.23)^2-((v-p.gapV+.02)/.089)^2)
    section(c,level-.12-.39*(u-p.gapU),.13,.26*ice,.17,p.phase)
  end
  local mound=cover*(.54+.26*core)
  section(c,level+.5*depth,depth*.59,mound,.24+p.rough*.14,p.phase)
  if p.castle then section(c,level+.029,.09,.072*dry*smooth(feed-.17),.24,p.phase+1) end
end

local function layer(p,c,u,v,broad,roll,eddy,grain,wave,t)
  local low=p.family=='stratus'
  local lift=.45*roll+.24*broad+.21*eddy+.10*grain
  local moist=.69+lift*.63+.19*(p.wet-.55)
  if p.waves then moist=moist+.11*wave end
  local patch=noise(p.field,u*3.8+eddy*.28,v*7.5+roll*.3+t*.11,20)
  local moisture=moist+.14*patch
  local supply=smooth((moisture-(p.broken and .42 or p.translucent and .24 or .075))/.63)
  local taper=smooth((1.10-.91*u*u-1.12*v*v+.52*lift+.14*patch)/.54)
  local strength=supply*taper
  -- A low inversion anchors the lower condensation surface of stratus.
  -- The mid-level sheet instead tilts across the moist ascent zone, with
  -- embedded rolls, sinking streaks and thinner gaps on the drying side.
  local bottom,top
  if low then
    bottom=-.625+.068*broad+.039*roll+.039*eddy+.047*patch
    top=-.245+.19*roll+.115*eddy+.081*patch+.047*grain+.14*supply
    if p.broken then bottom=bottom+.17*eddy+.071*grain;top=top-.065*patch end
  else
    local tilt=p.slant*u+.079*wave+.103*broad
    bottom=-.30+tilt-.113*roll-.112*patch-.062*eddy
    top=.12+tilt+.105*roll+.072*grain+.094*supply
  end
  -- S712. Reuse the column's humidity and patch structure at the dry
  -- boundary. Keep the two decks and hanging scraps attached to the
  -- same surfaces as they move through the wind field.
  local loss=max(0,top-bottom-.081)*smooth((.69-moisture)/.43)
  bottom=bottom+.32*loss
  top=top-.22*loss
  local deep=max(.081,(top-bottom)*(.83+.27*supply))
  local water=(p.opaque and .87 or p.translucent and .66 or .80)*strength
  section(c,bottom+.5*deep,deep*.54,water,.29+p.rough*.12,p.phase)
  if p.double then
    section(c,top+.12+.057*patch,.116,.28*taper*smooth(.58+.55*eddy-.36*roll),.25,p.phase+.57)
  end
  if p.pannus or p.fall then
    local drop=smooth((.62*patch+.36*eddy+.28*roll+.17)/.81)
    local fall=(low and .104 or .23)*drop
    section(c,bottom-fall*.53,.074+fall*.93,.33*strength*drop,.35,p.phase+2)
  end
end

local function column(p,x,z,t,reuse)
  if not p.field then makeField(p) end
  local radial=1-x*x-z*z
  -- The irregular taper may extend beyond the inscribed circle. Only
  -- cull where even its maximum positive perturbation cannot reach.
  if radial<=-.30 or max(abs(x),abs(z))>=.961 then return false end
  local sheet=p.family=='stratus' or p.family=='altostratus' or p.family=='cirrostratus'
  -- The signed exterior field is bounded above by .919 - radius²
  -- + .33 x² z². Reject whole empty columns before four noise lookups.
  if sheet and radial+.33*x*x*z*z<-.082 then return false end
  local a=x*p.ca+z*p.sa
  local b=-x*p.sa+z*p.ca
  local broad=noise(p.field,a*1.51,b*1.85,2)
  local roll=noise(p.field,a*2.57+.32*b,b*3.28-.23*a+.082*t,7)
  local eddy=noise(p.field,a*5.08-.76*b+.24*roll,b*6.22+.31*broad-.084*t,11)
  local grain=noise(p.field,a*9.43+.21*broad,b*8.82-.16*eddy+.15*t,25)
  local edge
  if sheet then
    -- The crosswind condensation line meanders through several scales of
    -- the existing humidity field. A diffuse, oblique margin reaches zero
    -- ahead of the texture faces, even where two wet lobes meet.
    local r=a+.16*roll-.09*broad
    local h=b-.16*a*a+.12*eddy
    -- S698. Use the existing shear and humidity field to shape a
    -- continuous edge profile. Its transverse recesses are shared by
    -- every section of the column, including separated decks.
    local span,margin
    if p.family=='cirrostratus' or p.broken then
      span=.96-.79*r*r-1.12*h*h+.64*roll+.42*eddy+.22*grain
      margin=.110*grain+.084*eddy+.069*broad
    else
      -- S714. Let the wind rolls bend the outline itself. Widen the
      -- trailing cross section while keeping broad dry inlets aligned
      -- through all sections. The earlier empty-column limit still holds.
      span=1.108-.79*r*r-(1.12+.82*a)*h*h+1.04*roll+.49*eddy+.18*grain
      margin=.33*roll+.14*eddy+.30*broad+.014
    end
    local taper=.87-x*x-z*z+.33*x*x*z*z+min(.049,margin)
    edge=smooth(taper/.166)*smooth((span+.055)/.40)
  else
    edge=smooth(min((.961-max(abs(x),abs(z)))/.175,
      (radial-.105+.196*roll+.117*eddy+.087*grain)/.42))
  end
  if edge<=.0001 then return false end
  local warp=p.family=='cirrus' and .069 or .136
  local stretch=1+.18*(p.wind-.52)
  local u=a/stretch+warp*broad+.034*eddy-.034*t*p.wind
  local v=b*stretch+warp*roll+.026*grain+.038*broad
  local wave=sin((v+.17*u+.043*broad)*p.wavelength+p.phase+t*.109)
  local c=reuse
  if c then
    -- Strand counts vary between ages. Clear every old section before
    -- recomputing this column, including columns that become empty.
    for i=1,#c do c[i]=nil end
    c.edge,c.phase,c.noise=edge,7.6*u+11.7*v+.92*roll+t*.15,18.3*v-5.1*u+1.65*grain
  else
    -- Reserve one complete five-value section before the first write.
    c={nil,nil,nil,nil,nil,edge=edge,phase=7.6*u+11.7*v+.92*roll+t*.15,noise=18.3*v-5.1*u+1.65*grain}
  end
  if p.family=='cirrus' then streaks(p,c,u,v,broad,roll,eddy,grain,t)
  elseif p.family=='cirrostratus' then veil(p,c,u,v,broad,roll,eddy,grain,wave,t)
  elseif p.family=='cirrocumulus' then cells(p,c,u,v,broad,roll,eddy,grain,wave,t)
  else layer(p,c,u,v,broad,roll,eddy,grain,wave,t) end
  if #c==0 then return false end
  return c
end
function M.sampleColumn(c,y)
  if not c or abs(y)>=.953 then return 0 end
  local water=0
  for i=1,#c,5 do
    local delta=(y-c[i])*c[i+1]
    if abs(delta)<1 then
      local mix=sin(c.phase+7.81*y+c[i+4])*sin(c.noise-13.26*y)
      local shear=c[i+3]*smooth((1-delta*delta)/(.76+c[i+2]*.19))
      local v=sat(c[i+2]*smooth((1-delta*delta)/.78)*(1-shear*(.5+.5*mix)))
      water=water+(1-water)*v
    end
  end
  if water==0 then return 0 end
  return water*c.edge*smooth((.953-abs(y))/.18)
end
function M.columns(r,w,h,t,first,last,grid)
  local out=grid or r._s672._grid693 or {}
  out.indices=nil -- Rebuild the sparse support for this age.
  for j=first or 1,last or h do for i=1,w do
    local k=(j-1)*w+i
    out[k]=column(r._s672,2*(i-.5)/w-1,2*(j-.5)/h-1,t or 0,out[k])
  end end
  return out
end
function M.sample(r,x,y,z,t) return M.sampleColumn(column(r._s672,x,z,t or 0),y) end
return M
