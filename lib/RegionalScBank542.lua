-- Private S542. Strengthen existing regional Sc bank interiors. Dry columns
-- retain the S541 source exactly; regional registration and weights are shared.
local V=...
local chart=V.require('RegionalStratocumulus541')
local M={}
local floor,min,max=math.floor,math.min,math.max
local function smooth(x)
  x=max(0,min(1,x))
  return x*x*(3-2*x)
end
local function finiteUnit(value,fallback)
  if type(value)~='number' or value~=value then return fallback end
  return max(0,min(1,value))
end
-- A formation samples the director once per epoch. Resident tiles keep their
-- shared record alive. Only the last two formations have extra strong refs.
local epochs=setmetatable({},{__mode='v'})
local current,previous
function M.reset()
  epochs=setmetatable({},{__mode='v'})
  current,previous=nil,nil
end
function M.prepare(owner,wind,climate)
  local tile=chart.prepare(owner,wind)
  if not tile then return end
  local field=epochs[tile.epoch]
  if not field then
    climate=climate or {}
    -- Keep the original chart record alive for a later S541 rollback across
    -- several epochs, including when the sole resident tiles are S542.
    field={registration=tile.field,p=tile.field.p,wx=tile.field.wx,wz=tile.field.wz,
      cover=finiteUnit(climate.ambientCoverage,.26),humidity=finiteUnit(climate.humidity,.52)}
    epochs[tile.epoch]=field
  end
  if current~=field then previous,current=current,field end
  tile.field=field
  return tile
end
local function hash(p,i,j,s)
  return p[(i+p[(j+s)%512]+s)%512]/511
end
local function noise(p,x,z,s)
  local i,j=floor(x),floor(z)
  local u,v=smooth(x-i),smooth(z-j)
  local a,b=hash(p,i,j,s),hash(p,i+1,j,s)
  local c,d=hash(p,i,j+1,s),hash(p,i+1,j+1,s)
  return a+(b-a)*u+(c-a+(a-b-c+d)*u)*v
end
-- Neighboring, unequal updrafts deform a single layer. Compact kernels
-- vanish smoothly at their footprint. Their sums merge at damp saddles.
local function crowns(p,u,v)
  local i,j=floor(u),floor(v)
  local sum=0
  for dj=-1,1 do
    for di=-1,1 do
      local k,l=i+di,j+dj
      local x=u-k-.21-.58*hash(p,k,l,43)
      local z=v-l-.20-.60*hash(p,k,l,77)
      z=z+(.56*hash(p,k,l,131)-.28)*x
      local ax=.68+.36*hash(p,k,l,173)
      local az=.48+.35*hash(p,k,l,229)
      local d=x*x/(ax*ax)+z*z/(az*az)
      if d<1 then
        sum=sum+(1-d)^2*(1+2*d)*(.60+.40*hash(p,k,l,283))
      end
    end
  end
  return min(1,sum)
end
local function interior(tile,y,phase,lo,hi,gain,a,c)
  if gain==0 or y<lo-.14 or y>hi+.14 then return 0 end
  local p=tile.field.p
  local n=noise(p,8.4*a+.98*y+.08*phase,10.7*c-1.52*y,317)-.5
  local m=noise(p,13.2*a-1.73*y,15.7*c+.84*y+.12*phase,359)-.5
  local thickness=hi-lo
  local edge=min(1,thickness/.30)
  local base=lo+edge*(.17*n+.08*m)
  local top=hi+edge*(.14*n-.08*m)
  if y<=base or y>=top then return 0 end
  local height=(y-base)/(top-base)
  local water=(.60+.40*smooth(height/.64))*(.95+.18*n+.11*m)
  return min(1,gain*water*smooth((y-base)/.14)*smooth((top-y)/.16))
end

-- The original control field selects the strengthened regions. Its depth times
-- gain estimates the column integral in normalized source Y, with a half-ramp
-- correction for each of its two surfaces. The threshold scales with the
-- actual layer when mapped to world units. No live camera information enters.
local function parameters(tile,x,z,phase)
  local lo,hi,g,u,v=chart.columnParameters(tile,x,z,phase)
  local bulk=math.max(0,hi-lo-.205)*g*.90
  local e=tile.field
  local start=.035-.014*(e.cover-.26)-.008*(e.humidity-.52)
  local blend=smooth((bulk-start)/.23)
  if blend<=0 then return lo,hi,g,u,v,0,0,0,0 end
  local p=e.p
  local twist=noise(p,u*1.24,v*1.67,31)-.5
  local drift=noise(p,u*2.13,v*1.32,107)-.5
  local crown=crowns(p,2.47*(u+.21*drift)+.28*twist,4.19*(v+.31*twist)+.22*drift)
  local patch=noise(p,u*3.26,v*3.04,151)
  local rag=noise(p,u*7.11,v*8.41,271)-.5
  local bottom=max(-.81,lo-.052-.26*crown+.095*rag)
  local top=min(.80,hi+.045+.12*crown+.055*(patch-.5))
  local gain=min(.96,.67+.21*crown+.08*patch)
  return lo,hi,g,u,v,blend,bottom,top,gain
end
local function value(tile,y,phase,lo,hi,g,u,v,blend,bottom,top,gain)
  local old=chart.densityFromColumn(tile,y,phase,lo,hi,g,u,v)
  if blend==0 then return old end
  local bank=interior(tile,y,phase,bottom,top,gain,u,v)
  return old+blend*max(0,bank-old)
end
function M.fieldAt(tile,x,y,z,phase)
  return value(tile,y,phase,parameters(tile,x,z,phase))
end
function M.sample(tile,x,y,z,phase)
  local gx,gz=tile.ix+.5+.71*x,tile.iz+.5+.71*z
  return chart.weight(tile,gx,gz)*M.fieldAt(tile,gx,y,gz,phase)
end
function M.columns(tile,width,height,phase,first,last,grid)
  local q=tile.columns
  if q and q.width==width and q.height==height and q.phase==phase then return q end
  q=grid or {width=width,height=height}
  q.phase=phase
  -- A partial build is private to this entry. Publish the cache only
  -- after its final row so other sampler calls cannot read stale columns.
  local k=((first or 1)-1)*width*10
  for j=first or 1,last or height do
    local z=tile.iz+.5+(-1+(2*j-1)/height)*.71
    for i=1,width do
      local x=tile.ix+.5+(-1+(2*i-1)/width)*.71
      local weight=chart.weight(tile,x,z)
      if weight>0 then
        q[k+1],q[k+2],q[k+3],q[k+4],q[k+5],q[k+6],q[k+7],q[k+8],q[k+9]=parameters(tile,x,z,phase)
      end
      q[k+10]=weight
      k=k+10
    end
  end
  if not last or last==height then tile.columns=q end
  return q
end
function M.sampleColumn(tile,q,index,y)
  local k=(index-1)*10
  if q[k+10]==0 then return 0 end
  return q[k+10]*value(tile,y,q.phase,q[k+1],q[k+2],q[k+3],q[k+4],q[k+5],
                         q[k+6],q[k+7],q[k+8],q[k+9])
end
-- Shared parent field for the S545 material exchange.
M.columnParameters=parameters
M.densityFromColumn=value
M.layerNoise=noise
return M
