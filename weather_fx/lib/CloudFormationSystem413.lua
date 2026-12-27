local V = ...
-- S413 PRIVATE: ONE shared generative cloud grammar for the existing persistent
-- CloudArchitecture + CloudShapeGenome + StormCells owners. No new cloud/world
-- manager, no camera-relative births, no per-frame RNG and no extra draw calls.
-- A FAMILY constrains a population. It NEVER chooses one fixed silhouette.
-- The pre-existing 19 puff supports are only morphology samples; no clouds
-- are created or destroyed by this module. S413 rendering is opt-in.
local M = {_S497IndependentGenusVariationTrial=false}
local floor,abs,sin,cos,min,max,sqrt = math.floor,math.abs,math.sin,math.cos,math.min,math.max,math.sqrt
local TAU=math.pi*2
local MOD=2147483647
local function clamp(v,a,b) return max(a,min(b,v)) end
local function smooth(v) v=clamp(v,0,1);return v*v*(3-2*v) end
local function mix(a,b,t) return a+(b-a)*t end
-- Structural grammar dimensions: mode, ascent, horizontal shear, variability,
-- gap strength, saturation, filament reach, number of independent macro roots.
-- Values are relative to each resident descriptor's existing world-space span.
local GRAMMAR={
  cirrus=          {'fiber',.10,.82,.74,.38,.34,.95,3},
  cirrocumulus=    {'cell', .25,.56,.81,.72,.49,.58,6},
  cirrostratus=    {'veil', .07,.69,.28,.18,.38,.83,3},
  altocumulus=     {'cell', .42,.42,.70,.63,.64,.29,5},
  altostratus=     {'veil', .15,.38,.38,.30,.75,.23,4},
  cumulus=         {'tower',.78,.36,.72,.56,.75,.18,4},
  stratocumulus=   {'roll', .30,.66,.66,.45,.78,.44,5},
  stratus=         {'veil', .08,.45,.34,.25,.71,.36,4},
  nimbostratus=    {'shield',.23,.54,.58,.30,.88,.19,5},
  cumulonimbus=    {'tower',1.00,.82,.91,.58,.96,.44,6},
}
M.FAMILIES={'cirrus','cirrocumulus','cirrostratus','altocumulus','altostratus','cumulus',
  'stratocumulus','stratus','nimbostratus','cumulonimbus'}
M.GRAMMAR=GRAMMAR
-- Signed integer polynomial hash: no Lua bitops, global RNG, floating sine hash,
-- camera state or iteration-order dependence. Input is immutable world identity.
local function hashKey(key)
  local h=191
  for i=1,#key do h=(h*131+key:byte(i))%MOD end
  return h
end
-- S497 PRIVATE: orthogonal formation streams for every WMO genus. The S413
-- linear salt stream is preserved byte-for-byte when the pilot is OFF. Its
-- different salts are merely fixed rotations of one scalar, producing up to
-- ~.98 cross-parameter correlation and visually recurring macro anatomies.
-- With S497 ON, two 16-bit cross-product avalanche rounds decorrelate EACH
-- salt without floating sine hashes, global RNG, clocks, player or camera.
-- Every integer product is <2^53, so native LuaJIT/standard Lua agree.
-- No finite silhouette library: source owner key x genus x formation epoch x
-- structural axis yields a persistent and effectively unbounded phenotype.
local function independentUnit(h,salt)
  local v=(h+salt*104729)%MOD
  v=(v*48271+salt*131+17389)%MOD
  local lo=v%65521;local hi=floor(v/65521)
  v=(lo*hi*31+lo*69621+hi*48271+salt*17713+89173)%MOD
  lo=v%65521;hi=floor(v/65521)
  v=(lo*hi*43+lo*31991+hi*61981+11939)%MOD
  return v/MOD
end
local function hunit(h,salt)
  if M._S497IndependentGenusVariationTrial==true then
    return independentUnit(h,salt)
  end
  local v=(h+salt*104729)%MOD
  v=(v*48271+17389)%MOD
  v=(v*69621+4093)%MOD
  return v/MOD
end
M._S497IndependentUnit=independentUnit -- pure diagnostics; never selects weather
local function ownerKey(owner,family)
  owner=owner or {}
  local front=owner._frontVolumeOwnerKey
  local epoch=tonumber(owner.genomeFormationSeed) or tonumber(owner.cloudSeed) or 1
  local ix=floor(tonumber(owner.ix) or 0)
  local iz=floor(tonumber(owner.iz) or 0)
  if front~=nil then
    -- One physical front, many world-owned substructures; preserve both
    -- the StormCell owner and deck/geometry identity across stream/culls.
    return 'front:'..tostring(front)..':'..tostring(owner._frontCompositeLayer or owner._frontDeckRole or 'body')
      ..':'..tostring(ix)..':'..tostring(iz)..':'..family..':'..tostring(epoch)
  end
  return 'resident:'..tostring(ix)..':'..tostring(iz)..':'..tostring(epoch)..':'..family
end
M.ownerKey=ownerKey
local function finite(x,default)
  x=tonumber(x);if x==nil or x~=x or x==math.huge or x==-math.huge then return default end
  return x
end
function M.derive(owner,family,genome,out)
  owner=owner or {};family=tostring(family or 'cumulus')
  local rule=GRAMMAR[family];if not rule then return nil,'unknown WMO genus' end
  local key=ownerKey(owner,family)
  local hash=hashKey(key)
  out=out or {};out.key=key;out.family=family;out.hash=hash;out.mode=rule[1]
  out._s497Variation=M._S497IndependentGenusVariationTrial==true
  local moist=clamp(finite(owner.visualHumidity or owner.humidity,.61),0,1)
  local shear=clamp(finite(owner.vShear or owner.shear,.35),0,1)
  local conv=clamp(finite(owner.visualStorm or owner.convectiveEnergy,.48),0,1)
  -- Variations are anchored at formation, not resampled as weather or camera
  -- changes. Later lifecycle evolution uses the already existing world clock.
  out.humidity=moist;out.shear=shear;out.convection=conv
  out.ascent=rule[2]*(.82+.27*hunit(hash,11))*(.70+.30*conv)
  out.shearScale=rule[3]*(.66+.50*hunit(hash,13))*(.75+.25*shear)
  out.variation=rule[4]*(.65+.55*hunit(hash,17))
  out.gap=rule[5]*(.55+.63*hunit(hash,19))*(1-.22*moist)
  out.saturation=rule[6]*(.78+.27*moist)
  out.fiber=rule[7]*(.78+.37*hunit(hash,23))
  out.tilt=(hunit(hash,29)*2-1)*out.shearScale
  out.leanX=(hunit(hash,31)*2-1)*out.shearScale
  out.leanZ=(hunit(hash,37)*2-1)*out.shearScale
  -- Independent continuous morphology around a FAMILY constraint. The genus
  -- still controls ascent/sheet/filament anatomy; these are individual traits,
  -- not extra cloud births, changing cover, or a handful of selectable prefabs.
  -- Max +/-30% source aspect, bounded puff displacement and optical changes.
  if out._s497Variation then
    out.aspectX=.73+.57*hunit(hash,41)
    out.aspectZ=.74+.56*hunit(hash,43)
    out.aspectY=.77+.49*hunit(hash,47)
    out.silhouetteBias=hunit(hash,53)*2-1
    out.branchTwist=hunit(hash,59)*2-1
    out.edgeFrequency=2.1+2.0*hunit(hash,61)
    out.edgeRelief=.035+.055*hunit(hash,67)
    out.opacityBias=.92+.16*hunit(hash,71)
  else
    out.aspectX,out.aspectZ,out.aspectY=1,1,1
    out.silhouetteBias,out.branchTwist,out.edgeRelief=0,0,0
    out.edgeFrequency,out.opacityBias=0,1
  end
  -- A small connected graph of nested lobes, never one exemplar VDB. Masses
  -- draw from the preexisting structural genome's macro centre/roughness.
  local complexity=genome and finite(genome.baseComplexity,.5) or .5
  local n=clamp(rule[8]-1+floor(complexity*3),2,8)
  out.count=n
  local lobes=out.lobes or {};out.lobes=lobes
  for i=1,n do
    local l=lobes[i] or {};lobes[i]=l
    local t=(i-1)/max(1,n-1)
    local az=TAU*hunit(hash,101+i*13)
    local radial=(i==1 and .045 or (.09+.26*hunit(hash,131+i*17)))
    -- Root branches inherit their parent's centre; avoid detached sprite balls.
    local parent=lobes[max(1,i-1)]
    local bx=i==1 and 0 or parent.x*.35
    local bz=i==1 and 0 or parent.z*.35
    l.x=clamp(bx+cos(az)*radial,-.68,.68)
    l.z=clamp(bz+sin(az)*radial,-.68,.68)
    l.y=clamp((t-.48)*.78+(hunit(hash,151+i*19)-.5)*.17,-.62,.64)
    l.radius=.30+.26*hunit(hash,173+i*23)
    l.height=.30+.34*hunit(hash,191+i*29)
    l.phase=TAU*hunit(hash,199+i*31)
    l.gap=.38+.60*hunit(hash,211+i*37)
  end
  for i=n+1,#lobes do lobes[i]=nil end
  out.verticalReach=(family=='cumulonimbus' or family=='cumulus') and 'deep' or
    (family=='cirrus' or family=='cirrostratus' or family=='cirrocumulus') and 'high' or
    (family=='altostratus' or family=='altocumulus') and 'middle' or 'low'
  return out
end
-- Per-support geometric remap. Only consumes persistent descriptors. No births,
-- no 2D mask, no imported atlas edit, no new particles, no world transformations.
-- Physically-owned roll/shelf/wall/front accessories may opt out independently.
function M.remap(r,k,along,y,cross,hw,hh,a,role)
  if not r then return along,y,cross,hw,hh,a end
  k=floor(finite(k,1))
  local i=1+((k*7+floor(k/3))%r.count)
  local l=r.lobes[i]
  local root=smooth((y+.40)/.65)
  local edge=smooth(clamp(abs(along)+abs(cross),0,1))
  local wiggle=sin((along*.73+cross*.41)*4.7+l.phase)
  local amp=r.variation*(.045+.095*l.radius)
  local dx=amp*(l.x*.75+wiggle*.25)
  local dz=amp*(l.z*.75-sin(l.phase+cross*3.1)*.20)
  if r.mode=='tower' then
    -- Related updraft trunks bend progressively with altitude and wind shear,
    -- but retain a bottom anchor rather than moving the base of a storm.
    dx=dx+root*root*r.leanX*.16
    dz=dz+root*root*r.leanZ*.16
    y=y+(l.y*.13+wiggle*.055)*root*r.ascent
    hw=hw*(.92+.19*l.radius+.05*root)
    hh=hh*(.88+.23*l.height+.08*root)
  elseif r.mode=='fiber' then
    dx=dx+r.leanX*.10;dz=dz+r.leanZ*.10
    y=y+.035*wiggle
    hw=hw*(1+.13*r.fiber)
    hh=hh*(.90+.10*l.height)
  elseif r.mode=='cell' then
    dx=dx+l.x*.055;dz=dz+l.z*.055
    y=y+l.y*.06
    hw=hw*(.89+.17*l.radius)
    hh=hh*(.91+.15*l.height)
    a=a*(1-.12*r.gap*edge*l.gap)
  elseif r.mode=='veil' then
    y=y+.025*(wiggle+l.y*.5)
    dx=dx*.57;dz=dz*.57
    hh=hh*(.93+.09*l.height)
  elseif r.mode=='roll' then
    dx=dx+r.tilt*.10;dz=dz+l.z*.038
    y=y+.048*wiggle
    hw=hw*(.96+.13*l.radius)
  else -- shield: no excessive flat underside and no blanket hole punch
    y=y+.045*wiggle+.032*l.y
    dx=dx+l.x*.035;dz=dz+l.z*.035
    hh=hh*(.96+.11*l.height)
  end
  if role=='core' then a=a*(.96+.055*r.saturation)
  elseif role=='edge' then a=a*(1-.13*r.gap*edge) end
  -- S497: family-constrained but continuously varied local aspect/edge shape;
  -- modifications stay in the existing owner's normalized source envelope.
  -- World-registered storm cells keep their root and front precipitation edge.
  if r._s497Variation then
    local relief=sin((along*.81+cross*.59)*r.edgeFrequency+l.phase)
    local dx497=l.x*(r.aspectX-1)*.095+r.branchTwist*.025*root
    local dz497=l.z*(r.aspectZ-1)*.095-r.branchTwist*.023*root
    along=along+dx497+r.edgeRelief*relief*.32
    cross=cross+dz497-r.edgeRelief*relief*.27
    y=y+(r.aspectY-1)*l.y*.085+r.silhouetteBias*.021*edge
    hw=hw*(.87+.13*r.aspectX+.05*l.radius)
    hh=hh*(.87+.13*r.aspectY+.045*l.height)
    a=a*r.opacityBias*(1-.08*r.gap*edge)
  end
  -- Bound change to a descriptor. This is NOT allowed to enlarge the physical
  -- storm footprint or free a branch from its parent cloud's world owner.
  along=clamp(along+dx,-1.20,1.20)
  cross=clamp(cross+dz,-1.20,1.20)
  return along,clamp(y,-1.20,1.20),cross,clamp(hw,.04,1.3),clamp(hh,.03,1.3),clamp(a,0,1)
end
function M.lifecycle(r,age,env,out)
  -- Pure diagnostic/optical envelope driven by existing StormCells world age;
  -- never advance time here. Useful to validate identical results after cull,
  -- frame-rate differences and save/load. No global clock is owned by S413.
  if not r then return nil end
  out=out or {}
  local u=clamp(finite(age,.55),0,1)
  local humidity=clamp(finite(env and env.humidity,r.humidity),0,1)
  local growth=smooth(u/.34)
  local weakening=smooth((u-.72)/.28)
  out.condensation=growth*(1-weakening*.85)*(.7+.30*humidity)
  out.entrainment=weakening*(.30+.70*(1-humidity))
  out.updraft=(r.mode=='tower' and r.ascent or .08)*smooth(u/.25)*(1-weakening)
  out.ice=(r.verticalReach=='high' and 1) or ((r.family=='cumulonimbus') and smooth((u-.25)/.42) or 0)
  out.owner=r.key
  return out
end
return M
