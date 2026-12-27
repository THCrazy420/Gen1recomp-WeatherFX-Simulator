-- Private S541. A single formation-space field is sampled by overlapping
-- R16F tiles of the existing ambient 3x3 CloudArchitecture cell groups.
local M={}
local floor,min,max,abs,sqrt=math.floor,math.min,math.max,math.abs,math.sqrt
local half=.71 -- core half-width .5, remainder is conservative sampling margin
local crossfade=.12
local epochs=setmetatable({},{__mode='v'})
local current,previous
local function smooth(x)
  x=min(1,max(0,x))
  return x*x*(3-2*x)
end
function M.parse(owner)
  if type(owner)~='string' then return end
  local ix,iz,epoch=owner:match('^ambient:stratocumulus:stratocumulus:s415:(%-?%d+):(%-?%d+):(%d+)$')
  if epoch then return tonumber(ix),tonumber(iz),epoch end
end
function M.reset()
  epochs=setmetatable({},{__mode='v'})
  current,previous=nil,nil
end
function M.prepare(owner,wind)
  local ix,iz,epoch=M.parse(owner)
  if not ix then return end
  local e=epochs[epoch]
  if not e then
    local wx,wz=wind.direction()
    local seed=(tonumber(epoch)*48271+142789)%2147483647
    local p={}
    for i=0,511 do
      seed=(seed*48271+17)%2147483647
      p[i]=floor(seed/2147483647*512)
    end
    e={wx=wx,wz=wz,p=p}
    epochs[epoch]=e
  end
  if e~=current then previous,current=current,e end
  return {ix=ix,iz=iz,epoch=epoch,field=e}
end
-- The chart origin is the SAME map correction + integrated wind displacement
-- used to generate descriptor centres; altitude comes from the live Sc band.
function M.worldBox(tile,cell,ox,oz,bandBase,bandTop,center,extent)
  local span=3*cell
  center[1],center[2],center[3]=ox+(tile.ix+.5)*span,(bandBase+bandTop)*.5,oz+(tile.iz+.5)*span
  extent[1],extent[2],extent[3]=half*span,.46*(bandTop-bandBase),half*span
  return 1.10*sqrt(extent[1]^2+extent[2]^2+extent[3]^2)
end
-- Periodic, unclamped signed lattice coordinates. Values interpolate across
-- every tile line, including negative cells. Separate offsets select fields.
local function lattice(p,i,j,s)
  return p[(i+p[(j+s)%512]+s)%512]/511
end
local function noise(p,x,z,s)
  local i,j=floor(x),floor(z)
  local u,v=smooth(x-i),smooth(z-j)
  local a,b=lattice(p,i,j,s),lattice(p,i+1,j,s)
  local c,d=lattice(p,i,j+1,s),lattice(p,i+1,j+1,s)
  return a+(b-a)*u+(c-a+(a-b-c+d)*u)*v
end
local function axis(t)
  return smooth((t+crossfade)/(2*crossfade))*smooth((1+crossfade-t)/(2*crossfade))
end
function M.weight(tile,x,z)
  local p=tile.field.p
  local tx=x-tile.ix+.105*(noise(p,x*1.30,z*1.54,41)-.5)
  local tz=z-tile.iz+.112*(noise(p,x*1.59,z*1.23,65)-.5)
  return axis(tx)*axis(tz)
end
-- The difference between the nearest and second-nearest irregular cell
-- centres describes thicker roll interiors and locally forked, finite troughs.
-- The seed positions are in regional coordinates, never owner-local UV.
local function cellular(p,u,v)
  local i,j=floor(u),floor(v)
  local near,nextNear=100,100
  for dj=-1,1 do
    for di=-1,1 do
      local k,l=i+di,j+dj
      local dx=k+.25+.50*lattice(p,k,l,11)-u
      local dz=l+.22+.56*lattice(p,k,l,73)-v
      local d=dx*dx+dz*dz
      if d<near then nextNear,near=near,d
      elseif d<nextNear then nextNear=d end
    end
  end
  return smooth((sqrt(nextNear)-sqrt(near))/.51)
end
local function column(tile,x,z,phase)
  local e=tile.field
  local p=e.p
  local along=x*e.wx+z*e.wz
  local across=-x*e.wz+z*e.wx
  local bend=noise(p,along*.84,across*.97,99)-.5
  local bend2=noise(p,along*1.43,across*1.17,102)-.5
  local a=along+.14*bend2+phase*.022
  local c=across+.26*bend+.068*bend2
  local wet=.44*noise(p,x*.96,z*.86,17)+.37*noise(p,a*1.72,c*2.25,29)+
            .19*noise(p,a*3.45,c*4.05,125)
  local folds=cellular(p,a*1.92+.25*bend,c*3.85+.34*bend2)
  local patches=noise(p,a*2.51+.22*folds,c*3.46,151)
  local crown=.65*folds+.35*patches
  -- At wet saddles a shallow common sheet joins multiple roll interiors.
  -- Drier patches thin the sheet and can open a genuine gap.
  local water=smooth((wet-.29)/.29)
  local rag=noise(p,a*7.2,c*8.8,177)-.5
  local root=.14-.39*water-.34*crown+.15*bend2+.12*rag
  local roof=.10+.30*water+.23*crown+.16*(patches-.5)
  local gain=water*(.31+.32*water+.27*crown)
  return root,roof,gain,a,c
end
local function density(tile,y,phase,root,roof,gain,a,c)
  if gain<=0 or y<root-.13 or y>roof+.13 then return 0 end
  local p=tile.field.p
  -- Two nonparallel oblique cuts through noise give Y-dependent surfaces and
  -- interior variation, while both stored ages preserve the same main banks.
  local n=noise(p,a*8.1+y*.72+phase*.08,c*10.9-y*.85,193)-.5
  local m=noise(p,a*13.3-y*1.46,c*14.9+y*1.15+phase*.12,227)-.5
  local base=root+.14*n+.072*m
  local top=roof+.13*n-.055*m
  return gain*smooth((y-base)/.20)*smooth((top-y)/.21)*(.90+.15*n+.11*m)
end
-- Expose the same closures to the opt-in S542 interior source, including
-- the original formation parameters and both age-dependent noise cuts.
M.rollInterior=cellular
M.columnParameters=column
M.densityFromColumn=density
function M.fieldAt(tile,x,y,z,phase)
  return density(tile,y,phase,column(tile,x,z,phase))
end
function M.sample(tile,x,y,z,phase)
  local gx,gz=tile.ix+.5+x*half,tile.iz+.5+z*half
  return M.weight(tile,gx,gz)*M.fieldAt(tile,gx,y,gz,phase)
end
-- The 2-D neighbourhood is identical at all Y voxels. Build it once per
-- age, discard it at the end of that age and retain only the packed volume.
function M.columns(tile,width,height,phase,first,last,grid)
  local cached=tile.columns
  if cached and cached.width==width and cached.height==height and cached.phase==phase then return cached end
  local q=grid or {width=width,height=height}
  q.phase=phase
  -- A partial build is private to this entry. Publish the cache only
  -- after its final row so other sampler calls cannot read stale columns.
  local k=((first or 1)-1)*width*5
  for j=first or 1,last or height do
    local z=tile.iz+.5+(-1+(2*j-1)/height)*half
    for i=1,width do
      local x=tile.ix+.5+(-1+(2*i-1)/width)*half
      local w=M.weight(tile,x,z)
      if w>0 then
        local lo,hi,g,a,c=column(tile,x,z,phase)
        q[k+1],q[k+2],q[k+3],q[k+4],q[k+5]=lo,hi,w*g,a,c
      else q[k+3]=0 end
      k=k+5
    end
  end
  if not last or last==height then tile.columns=q end
  return q
end
function M.sampleColumn(tile,q,index,y)
  local k=(index-1)*5
  if q[k+3]==0 then return 0 end
  return density(tile,y,q.phase,q[k+1],q[k+2],q[k+3],q[k+4],q[k+5])
end
return M
