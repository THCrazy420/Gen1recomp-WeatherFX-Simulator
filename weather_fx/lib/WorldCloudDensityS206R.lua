-- Weather FX S206R RECONSTRUCTED research prototype. NOT original S206 source.
-- Pure deterministic continuous 3D density from persistent WORLD-space cloud descriptors.
-- Deliberately not connected to the active render path; no visual approval implied.
local D={}
local abs,floor,max,min,sqrt,sin,cos,exp=math.abs,math.floor,math.max,math.min,math.sqrt,math.sin,math.cos,math.exp
local function clamp(v,a,b) return max(a,min(b,v)) end
local function fract(x) return x-floor(x) end
local function h(x,y,z,seed)
  return fract(sin(x*127.1+y*311.7+z*74.7+seed*29.7)*43758.5453123)
end
local function smooth(t) return t*t*(3-2*t) end
-- World-continuous cubic-grid value noise: cell samples agree on all tile boundaries.
local function noise3(x,y,z,seed)
  local ix,iy,iz=floor(x),floor(y),floor(z)
  local fx,fy,fz=smooth(x-ix),smooth(y-iy),smooth(z-iz)
  local function lerp(a,b,t) return a+(b-a)*t end
  local x00=lerp(h(ix,iy,iz,seed),h(ix+1,iy,iz,seed),fx)
  local x10=lerp(h(ix,iy+1,iz,seed),h(ix+1,iy+1,iz,seed),fx)
  local x01=lerp(h(ix,iy,iz+1,seed),h(ix+1,iy,iz+1,seed),fx)
  local x11=lerp(h(ix,iy+1,iz+1,seed),h(ix+1,iy+1,iz+1,seed),fx)
  return lerp(lerp(x00,x10,fy),lerp(x01,x11,fy),fz)
end
local ALLOWED={cumulus=true,stratocumulus=true,stratus=true,altocumulus=true,
  altostratus=true,nimbostratus=true,cirrus=true,cirrostratus=true,
  cirrocumulus=true,cumulonimbus=true,scud=true}
local function descriptorId(c)
  if type(c.id)=='number' then return c.id end
  if type(c._ownerID)=='number' then return c._ownerID end
  if type(c.seed)=='number' then return c.seed end
  -- Deterministic, camera-independent lattice fallback for older descriptors.
  return (tonumber(c.ix) or 0)*23+(tonumber(c.iz) or 0)*37+127
end
-- Inputs are copies of existing ownership information; never replace originals.
function D.normalize(c)
  assert(type(c)=='table','cloud descriptor required')
  local family=tostring(c.cloudType or c.family or 'cumulus'):lower()
  if not ALLOWED[family] then family='cumulus' end
  local seed=descriptorId(c)
  local sx=max(1,abs(tonumber(c.spanX) or 70))
  local sy=max(1,abs(tonumber(c.spanY) or 30))
  local sz=max(1,abs(tonumber(c.spanZ) or 50))
  return {id=seed,family=family,x=tonumber(c.cx) or 0,y=tonumber(c.cy) or 0,z=tonumber(c.cz) or 0,
    sx=sx,sy=sy,sz=sz,coverage=clamp(tonumber(c._ambientCoverage or c.coverage) or 0.65,0,1),
    fade=clamp(tonumber(c.fadeAlpha) or 1,0,1),phase=tonumber(c.phase) or 0,
    windX=tonumber(c.windX or c.vx) or 0,windY=tonumber(c.windY or c.vy) or 0,
    windZ=tonumber(c.windZ or c.vz) or 0,
    sourceVDB=c.sourceVDB or c._vdbSource or c.vdbField}
end
function D.normalizeAll(clouds)
  local out={}
  for _,c in ipairs(clouds or {}) do out[#out+1]=D.normalize(c) end
  table.sort(out,function(a,b)
    if a.id~=b.id then return a.id<b.id end
    if a.family~=b.family then return a.family<b.family end
    if a.x~=b.x then return a.x<b.x end
    return a.z<b.z
  end)
  return out
end
local function one(c,x,y,z,t)
  local sx,sy,sz=c.sx*.5,c.sy*.5,c.sz*.5
  -- Advection changes sampled FIELD, not cloud identity or camera registration.
  local X,Y,Z=x-c.x,y-c.y,z-c.z
  local u=X/sx;local v=Y/sy;local w=Z/sz
  if abs(u)>1.6 or abs(v)>1.6 or abs(w)>1.6 then return 0 end
  local baseSeed=c.id*.01837+9.2
  local wx=X-(t or 0)*c.windX
  local wy=Y-(t or 0)*c.windY
  local wz=Z-(t or 0)*c.windZ
  local n=noise3(wx/24+baseSeed,wy/19,wz/24,baseSeed)
  local fine=noise3(wx/7,wy/5+baseSeed,wz/7,baseSeed+11)
  local detail=(n-.5)*.22+(fine-.5)*.06
  local elliptical=u*u+v*v+w*w
  local family=c.family
  local s=0
  if family=='cumulus' then
    local bottom=clamp((v+.82)*9,0,1)
    local r=sqrt(u*u+w*w)+max(0,v)*.16
    local tower=(1-r*r)*(.86-.30*max(0,v))
    s=(tower - abs(v)*.40+detail)*bottom
  elseif family=='cumulonimbus' then
    local tower=1-sqrt(u*u+w*w)*(1.1+max(0,-v)*.18)-max(0,-v-0.5)*.2
    local anvil=(v>.35 and (0.82-abs(v-.65)*2.0-sqrt(u*u+w*w)*.45)) or -1
    s=max(tower,anvil) - max(0,abs(v)-1.0)*2+detail
  elseif family=='stratus' or family=='altostratus' or family=='cirrostratus' then
    s=.63-.38*(u*u+w*w)-.46*v*v+detail*.52
  elseif family=='nimbostratus' then
    s=.78-.36*(u*u+w*w)-.55*v*v+detail*.68
  elseif family=='stratocumulus' then
    local cells=noise3(wx/34+baseSeed,wy/12,wz/34,baseSeed+4)
    s=.58-.36*(u*u+w*w)-.47*v*v+(cells-.5)*.55+detail
  elseif family=='altocumulus' or family=='cirrocumulus' then
    local scale=(family=='cirrocumulus') and 13 or 29
    local cells=noise3(wx/scale,wy/(scale*.58),wz/scale,baseSeed+8)
    s=.34-.25*elliptical+(cells-.5)*.8+detail*.7
  elseif family=='cirrus' then
    local shear=.45*v
    local strand=sin(wx/15+0.9*sin(wz/30+baseSeed)+shear*4)
    s=.48-.32*(u*u+w*w)-.32*v*v-abs(strand)*.23+detail*.45
  else -- scud, fractus
    s=.48-.45*elliptical+detail
  end
  local alpha=clamp((s-.06)*2.2,0,1)
  return alpha*c.fade*c.coverage
end
function D.sampleNormalized(x,y,z,t,normalizedClouds)
  x,y,z,t=tonumber(x) or 0,tonumber(y) or 0,tonumber(z) or 0,tonumber(t) or 0
  -- Bounded union: adding clouds increases occupancy without infinite additive opacity.
  local trans=1
  for i=1,#(normalizedClouds or {}) do
    local a=one(normalizedClouds[i],x,y,z,t)
    trans=trans*(1-a)
  end
  return clamp(1-trans,0,1)
end
function D.sample(x,y,z,t,clouds)
  return D.sampleNormalized(x,y,z,t,D.normalizeAll(clouds))
end
function D.stats(clouds)
  local n,byFamily=0,{}
  for _,c in ipairs(clouds or {}) do
    n=n+1
    local f=c.family or c.cloudType or 'cumulus'
    byFamily[f]=(byFamily[f] or 0)+1
  end
  return {descriptorCount=n,families=byFamily,worldSpace=true,visibleRendererIntegrated=false}
end
D.families=ALLOWED
D.noise3=noise3
return D
