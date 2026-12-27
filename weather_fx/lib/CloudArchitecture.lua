local V = ...

-- Physical cloud taxonomy and multi-deck authority.  This module is descriptor
-- only: it reuses the existing cloud renderer and therefore cannot accidentally
-- create a second sky/cloud owner.
local C={}
local state={primary="cumulus",family="cumulus",subtype="humilis",secondary="cirrus",low=nil,layers={},opticalDepth=.2,
  underside=.15,edgeSoftness=.65,internalFlash=0,flashSerial=0,flashAge=9,serial=0,
  cloudID=1,seed=1,modifierMask=0,patternMask=0,lifecycle="mature",lifecycleU=.55,growth=1,decay=0,
  formationAlpha=1,organization=1,maturity=1,erosion=0,fragmentation=0,mergeBias=0,splitBias=0}
local layers={{},{},{}}
state.layers=layers
local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end return v end
local function smooth(v) v=clamp(v,0,1);return v*v*(3-2*v) end

-- 8.5.6 V77 vertical cloud-deck architecture.
--
-- Earlier 8.5.x families had meteorological names and separate wind roles, but
-- several of their authored Y bands still overlapped heavily. The primary
-- renderer also started from one generic 92..176 centre range, so low, middle
-- and high genera could read as if they occupied the same ceiling. These bands
-- deliberately leave clear-air separation between the ordinary low/mid/high
-- decks while giving every deck more vertical room for shape variation.
--
-- Cumulonimbus is the controlled exception: a deep convective tower is allowed
-- to bridge all three altitude regimes. Scud is a separate near-base role below
-- the low deck. Values are renderer world-Y authoring units BEFORE the existing
-- Cloud Height / Director scale is applied.
local DECK_BANDS={
  -- V81 Fronts-only vertical airspace.  The bands are intentionally deeper
  -- AND farther apart than V77.  This is not a global altitude rescale: plain
  -- 2D/plain 3D still use LEGACY_DECK_BANDS below.  The extra clear air is what
  -- makes translation/parallax expose separate decks in FPV instead of reading
  -- as one crowded cloud ceiling.
  scud={34,70,"low-fragment"},
  stratus={76,116,"low"},
  stratocumulus={80,130,"low"},
  nimbostratus={74,136,"low"},
  cumulus={86,146,"low"},
  altostratus={166,216,"mid"},
  altocumulus={170,224,"mid"},
  cirrostratus={246,288,"high"},
  cirrocumulus={250,296,"high"},
  cirrus={254,300,"high"},
  -- Deep convection is still the deliberate vertical bridge through low and
  -- middle air, but its ordinary body now stops below the independent high-ice
  -- deck.  Overshooting/anvil morphology remains inside the cumulonimbus
  -- renderer rather than forcing every high cloud to occupy the tower itself.
  cumulonimbus={72,226,"deep"},
}
C.DECK_BANDS=DECK_BANDS
local function deckBand(name)
  local q=DECK_BANDS[name] or DECK_BANDS.cumulus
  return q[1],q[2],q[3]
end

-- Plain 2D / plain 3D intentionally retain the original one-deck weather bank.
-- V104 3D Fronts also keeps one persistent ordinary lattice, but it is an
-- independent ambient/fair-weather regime. Physical fronts, storm multi-deck
-- anatomy and precipitation clouds are separate descriptors owned by StormCells.
-- A missing style helper fails closed: non-Director tiers never borrow a StormCell.
local LEGACY_DECK_BANDS={
  cumulonimbus={72,174},nimbostratus={82,120},stratus={68,92},
  stratocumulus={74,104},altocumulus={112,138},altostratus={108,132},
  cirrostratus={148,168},cirrocumulus={146,172},cirrus={150,166},cumulus={96,130},
}
local function frontCloudArchitectureEnabled()
  local ok,S=pcall(V.require,"Settings");if not ok then S=nil end
  if S and S.frontStyleEnabled then
    local ok,v=pcall(S.frontStyleEnabled);if ok then return v==true end
  end
  if S and S.weatherStyle then
    local ok,v=pcall(S.weatherStyle);if ok and v~=nil then return v=="front3d" end
  end
  -- Missing or unavailable Settings is NOT permission to activate Fronts.
  -- Avoid attaching a physical StormCell cloud subsystem to a legacy 2D/3D host.
  return false
end
C.frontCloudArchitectureEnabled=frontCloudArchitectureEnabled
local function activeDeckBand(name,fronts)
  if fronts then return deckBand(name) end
  local q=LEGACY_DECK_BANDS[name] or LEGACY_DECK_BANDS.cumulus
  return q[1],q[2],"legacy-single"
end

-- Cached authority references. CloudArchitecture runs several times per second;
-- successful module resolution is stable for the lifetime of a loaded mod and
-- should not be repeated once per channel/family query.
local _Types,_Settings,_Director,_Simulation,_WeatherState,_Lifecycle,_Config,_WindEngine
local function cached(name)
  local slot = name=="Types" and _Types or name=="Settings" and _Settings or name=="WeatherDirector" and _Director
    or name=="WeatherSimulation" and _Simulation or name=="WeatherState" and _WeatherState
    or name=="WeatherLifecycle" and _Lifecycle or name=="Config" and _Config or name=="WindEngine" and _WindEngine
  if slot then return slot end
  local ok,m=pcall(V.require,name);if not(ok and m) then return nil end
  if name=="Types" then _Types=m elseif name=="Settings" then _Settings=m elseif name=="WeatherDirector" then _Director=m
  elseif name=="WeatherSimulation" then _Simulation=m elseif name=="WeatherState" then _WeatherState=m
  elseif name=="WeatherLifecycle" then _Lifecycle=m elseif name=="Config" then _Config=m elseif name=="WindEngine" then _WindEngine=m end
  return m
end

-- Base-family authority remains the existing ten-family bank. The added model is
-- metadata only in Pass 2: renderers still consume the same persistent bank and
-- morph weights until the later morphology/visual passes explicitly opt in.
local shapes={"stratus","stratocumulus","cumulus","nimbostratus","altocumulus","altostratus","cirrus","cirrostratus","cirrocumulus","cumulonimbus"}
C.FAMILIES=shapes
-- S135 SYSTEM ROUTING. WMO genus/altitude classification is separate from
-- presentation ownership: ordinary (non-precipitating) genera can inhabit the
-- persistent ambient 3D-Fronts lattice; Ns/Cb have their own physical StormCell
-- system with precipitation and multilayer storm anatomy. These records never
-- spawn weather or create a new cloud owner.
C.FAMILY_SYSTEMS={
  stratus={owner="ambient",altitude="low"},
  stratocumulus={owner="ambient",altitude="low"},
  cumulus={owner="ambient",altitude="low-vertical"},
  altocumulus={owner="ambient",altitude="middle"},
  altostratus={owner="ambient",altitude="middle-to-high"},
  cirrus={owner="ambient",altitude="high"},
  cirrostratus={owner="ambient",altitude="high"},
  cirrocumulus={owner="ambient",altitude="high"},
  nimbostratus={owner="front-storm",altitude="middle-to-low-precipitation"},
  cumulonimbus={owner="front-storm",altitude="low-through-high-convective"},
}
function C.systemForFamily(family)
  local entry=C.FAMILY_SYSTEMS[tostring(family or "")]
  return entry and entry.owner or nil
end
function C.ambientFamilyAllowed(family)
  return C.systemForFamily(family)=="ambient"
end
local FAMILY_INDEX={} for i,n in ipairs(shapes) do FAMILY_INDEX[n]=i end
local function dominantFamily(weights,fallback)
  local best,bestW=fallback or "cumulus",-1
  if type(weights)=="table" then
    -- Fixed taxonomy order makes equal-weight crossings deterministic.  The
    -- renderer must consume the family that actually dominates the displayed
    -- morphology, not a target taxonomy that may still be only a few percent.
    for _,name in ipairs(shapes) do
      local w=tonumber(weights[name]) or 0
      if w>bestW then best,bestW=name,w end
    end
  end
  return best,bestW
end

-- WMO-aligned species where they exist. `standard` means the genus has no
-- applicable species in the compact Weather FX model; it is not a new cloud.
C.SUBTYPES={
  cirrus={"fibratus","uncinus","spissatus","castellanus","floccus"},
  cirrocumulus={"stratiformis","castellanus","floccus"},
  cirrostratus={"fibratus","nebulosus"},
  altocumulus={"stratiformis","lenticularis","castellanus","floccus"},
  altostratus={"standard"}, nimbostratus={"standard"},
  stratocumulus={"stratiformis","lenticularis","castellanus","volutus"},
  stratus={"nebulosus","fractus"},
  cumulus={"humilis","mediocris","congestus","fractus"},
  cumulonimbus={"calvus","capillatus"},
}
C.MODIFIER_BITS={
  MAMMATUS=1,PILEUS=2,VELUM=4,PANNUS=8,ARCUS=16,SHELF=32,ROLL=64,WALL_CLOUD=128,
  FLANKING_LINE=256,INFLOW_BAND=512,OVERSHOOTING_TOP=1024,BACK_SHEARED_ANVIL=2048,
  SCUD=4096,FALLSTREAK=8192,VIRGA=16384,CAVUM=32768,INCUS=65536,ASPERITAS=131072,FLUMEN=262144,
}
C.PATTERN_BITS={UNDULATUS=1,RADIATUS=2,LACUNOSUS=4,DUPLICATUS=8,PERLUCIDUS=16,OPACUS=32,
  TRANSLUCIDUS=64,FLUCTUS=128,OPEN_CELL=256,CLOSED_CELL=512,CLOUD_STREET=1024,MACKEREL=2048}

-- Compatibility is intentionally restrictive. Rare detail is selected only from
-- families where the feature is meteorologically plausible; this prevents the
-- future visual passes from turning every sky into an exotic-cloud sampler.
C.MODIFIER_COMPAT={
  cirrus={MAMMATUS=true,FALLSTREAK=true},
  cirrocumulus={MAMMATUS=true,FALLSTREAK=true,VIRGA=true,CAVUM=true},
  cirrostratus={},
  altocumulus={MAMMATUS=true,FALLSTREAK=true,VIRGA=true,CAVUM=true,ASPERITAS=true},
  altostratus={FALLSTREAK=true,VIRGA=true,PANNUS=true},
  nimbostratus={FALLSTREAK=true,VIRGA=true,PANNUS=true},
  stratocumulus={MAMMATUS=true,FALLSTREAK=true,VIRGA=true,CAVUM=true,ASPERITAS=true,ROLL=true},
  stratus={PANNUS=true},
  cumulus={PILEUS=true,VELUM=true,FALLSTREAK=true,VIRGA=true,SCUD=true,ARCUS=true},
  cumulonimbus={MAMMATUS=true,PILEUS=true,VELUM=true,PANNUS=true,ARCUS=true,SHELF=true,ROLL=true,WALL_CLOUD=true,
    FLANKING_LINE=true,INFLOW_BAND=true,OVERSHOOTING_TOP=true,BACK_SHEARED_ANVIL=true,SCUD=true,
    FALLSTREAK=true,VIRGA=true,INCUS=true,FLUMEN=true},
}
C.PATTERN_COMPAT={
  cirrus={RADIATUS=true,DUPLICATUS=true,FLUCTUS=true},
  cirrocumulus={UNDULATUS=true,LACUNOSUS=true,DUPLICATUS=true,RADIATUS=true,MACKEREL=true},
  cirrostratus={DUPLICATUS=true,TRANSLUCIDUS=true},
  altocumulus={UNDULATUS=true,RADIATUS=true,LACUNOSUS=true,DUPLICATUS=true,PERLUCIDUS=true,OPACUS=true,TRANSLUCIDUS=true,FLUCTUS=true,MACKEREL=true},
  altostratus={DUPLICATUS=true,TRANSLUCIDUS=true,OPACUS=true},
  nimbostratus={OPACUS=true,DUPLICATUS=true},
  stratocumulus={UNDULATUS=true,RADIATUS=true,LACUNOSUS=true,DUPLICATUS=true,PERLUCIDUS=true,OPACUS=true,TRANSLUCIDUS=true,FLUCTUS=true,OPEN_CELL=true,CLOSED_CELL=true,CLOUD_STREET=true},
  stratus={UNDULATUS=true,OPACUS=true,TRANSLUCIDUS=true},
  cumulus={RADIATUS=true,FLUCTUS=true,CLOUD_STREET=true},
  cumulonimbus={},
}

local function hash01(seed,salt)
  local n=math.sin((tonumber(seed) or 1)*12.9898+(tonumber(salt) or 0)*78.233)*43758.5453123
  return n-math.floor(n)
end
local function stableSeed(id,serial,family)
  local fi=FAMILY_INDEX[family] or 1
  local n=(tonumber(id) or 1)*1103515245+(tonumber(serial) or 0)*12345+fi*2654435761
  return math.floor(math.abs(n)%2147483646)+1
end
local function hasCompat(map,family,name) return map[family] and map[family][name]==true end
local function addBit(mask,bits,name) return mask+(bits[name] or 0) end

function C.visualLifecycle(u)
  u=clamp(u,0,1)
  if u<.04 then return "initial" elseif u<.12 then return "forming" elseif u<.22 then return "growing"
  elseif u<.34 then return "organizing" elseif u<.72 then return "mature" elseif u<.82 then return "weakening"
  elseif u<.90 then return "breaking" elseif u<.96 then return "remnant" end
  return "dissipating"
end

-- Translate the shared six-stage WeatherLifecycle into the richer visual cloud
-- lifecycle without making a second weather clock. Stable weather is mature.
-- During a retarget the displayed phase is smoothed from its current value, so
-- an interrupted transition never snaps the cloud back to an initial preset.
function C.lifecycleTarget(life)
  life=life or {};local stage=tostring(life.stage or "mature");local u=clamp(life.u or 1,0,1)
  if stage=="formation" then return .02+.18*u
  elseif stage=="approach" then return .18+.16*u
  elseif stage=="arrival" then return .34+.18*u
  elseif stage=="mature" then return .55
  elseif stage=="weakening" then return .72+.10*u
  elseif stage=="clearing" then return .82+.18*u end
  return .55
end

local function lifecycleEnvelopes(phase,humidity,wind,cloud,decay,out)
  phase=clamp(phase,.0,1);humidity=clamp(humidity,0,1);wind=clamp(wind,0,1);cloud=clamp(cloud,0,1);decay=clamp(decay,0,1)
  -- Formation grows body/opacity progressively; organization peaks before full
  -- maturity. Clearing preferentially erodes edges/regions instead of relying
  -- on one whole-cloud alpha fade.
  local form=smooth(clamp(phase/.24,0,1))
  local organize=smooth(clamp((phase-.12)/.28,0,1))*(1-smooth(clamp((phase-.82)/.18,0,1)))
  local mature=smooth(clamp((phase-.30)/.22,0,1))*(1-smooth(clamp((phase-.72)/.18,0,1)))
  local breakup=smooth(clamp((phase-.70)/.24,0,1))
  local erosion=clamp(math.max(decay,breakup*.92),0,1)
  out.formationAlpha=form;out.organization=organize;out.maturity=mature
  out.erosion=erosion;out.fragmentation=clamp(erosion*(.45+.55*wind),0,1)
  out.mergeBias=clamp(organize*humidity*cloud*(1-erosion),0,1)
  out.splitBias=clamp(erosion*(.58+.42*wind)*(1-humidity*.28),0,1)
end

-- Fill an existing record; tiny wisps never receive their own Lua object. This is
-- deterministic metadata derived from existing weather state and persistent IDs.
function C.profileInto(family,ctx,seed,out)
  family=(FAMILY_INDEX[family] and family) or "cumulus";ctx=ctx or {};out=out or {}
  seed=tonumber(seed) or 1
  local conv=clamp(ctx.convectiveEnergy or ctx.storm or 0,0,1)
  local shear=clamp(ctx.shear or ctx.wind or 0,0,1)
  local humidity=clamp(ctx.humidity or .5,0,1)
  local decay=clamp(ctx.decay or 0,0,1);local lifeU=clamp(ctx.lifecycleU or 1,0,1)
  local precip=clamp(ctx.precipPotential or ctx.precip or 0,0,1)
  local subtype="standard"
  if family=="cumulus" then
    subtype=(decay>.72 and "fractus") or (conv>.68 and "congestus") or (conv>.36 and "mediocris") or "humilis"
  elseif family=="cumulonimbus" then subtype=(lifeU<.46 and "calvus") or "capillatus"
  elseif family=="stratus" then subtype=(decay>.54 and "fractus") or "nebulosus"
  elseif family=="altocumulus" then subtype=(conv>.52 and "castellanus") or (humidity<.48 and hash01(seed,4)>.58 and "floccus") or "stratiformis"
  elseif family=="stratocumulus" then subtype=(shear>.70 and hash01(seed,5)>.62 and "volutus") or (conv>.48 and "castellanus") or "stratiformis"
  elseif family=="cirrus" then subtype=(shear>.72 and "uncinus") or (conv>.46 and "spissatus") or (hash01(seed,6)>.78 and "floccus") or "fibratus"
  elseif family=="cirrocumulus" then subtype=(conv>.50 and "castellanus") or (humidity<.46 and "floccus") or "stratiformis"
  elseif family=="cirrostratus" then subtype=(shear>.58 and "fibratus") or "nebulosus" end
  local mods=0
  if hasCompat(C.MODIFIER_COMPAT,family,"VIRGA") and precip>.18 and humidity<.72 then mods=addBit(mods,C.MODIFIER_BITS,"VIRGA") end
  if hasCompat(C.MODIFIER_COMPAT,family,"FALLSTREAK") and precip>.10 and humidity<.62 and hash01(seed,11)>.66 then mods=addBit(mods,C.MODIFIER_BITS,"FALLSTREAK") end
  if hasCompat(C.MODIFIER_COMPAT,family,"CAVUM") and humidity>.40 and humidity<.74 and hash01(seed,12)>.91 then mods=addBit(mods,C.MODIFIER_BITS,"CAVUM") end
  if hasCompat(C.MODIFIER_COMPAT,family,"ASPERITAS") and conv>.55 and shear>.38 and hash01(seed,13)>.78 then mods=addBit(mods,C.MODIFIER_BITS,"ASPERITAS") end
  -- Research 109/261/644: roll cloud is a rare detached outflow accessory,
  -- not a generic lower cloud stripe.  CloudArchitecture owns eligibility; the
  -- persistent front renderer later decides whether the real front has enough
  -- presentation envelope to display it.  Strong shear/precip and a bounded
  -- mature-window keep ROLL uncommon and prevent formation/clearing pop.
  if hasCompat(C.MODIFIER_COMPAT,family,"ROLL") and shear>.56 and precip>.22 and lifeU>.34 and lifeU<.78
      and hash01(seed,22)>.84 then mods=addBit(mods,C.MODIFIER_BITS,"ROLL") end
  if family=="cumulonimbus" then
    if lifeU>.48 then mods=addBit(mods,C.MODIFIER_BITS,"INCUS") end
    if conv>.72 and lifeU>.40 then mods=addBit(mods,C.MODIFIER_BITS,"OVERSHOOTING_TOP") end
    if shear>.50 and lifeU>.40 then mods=addBit(mods,C.MODIFIER_BITS,"BACK_SHEARED_ANVIL") end
    if conv>.56 and lifeU>.30 then mods=addBit(mods,C.MODIFIER_BITS,"FLANKING_LINE") end
    if conv>.52 and shear>.34 then mods=addBit(mods,C.MODIFIER_BITS,"INFLOW_BAND") end
    if conv>.62 and lifeU>.32 and hash01(seed,14)>.42 then mods=addBit(mods,C.MODIFIER_BITS,"ARCUS") end
    if conv>.68 and lifeU>.35 and hash01(seed,15)>.56 then mods=addBit(mods,C.MODIFIER_BITS,"SHELF") end
    if conv>.66 and humidity>.58 and hash01(seed,16)>.70 then mods=addBit(mods,C.MODIFIER_BITS,"WALL_CLOUD") end
    if lifeU<.40 and conv>.48 and hash01(seed,17)>.58 then mods=addBit(mods,C.MODIFIER_BITS,"PILEUS") end
    if lifeU<.46 and conv>.40 and hash01(seed,18)>.72 then mods=addBit(mods,C.MODIFIER_BITS,"VELUM") end
    -- Research 641/677: mammatus belongs to a mature/weakening anvil. The shared
    -- stable-weather lifecycle deliberately rests at lifeU=.55, so the old >.58
    -- gate made MAMMATUS effectively unreachable during normal 3D-Fronts
    -- mature storms before the Director handed the cell off to another family.
    -- Enter only in late mature incus-capable state; deterministic rarity and
    -- convection gates are unchanged, so this does not make every storm mammatus.
    if lifeU>.52 and conv>.58 and hash01(seed,19)>.62 then mods=addBit(mods,C.MODIFIER_BITS,"MAMMATUS") end
    if humidity>.66 and lifeU>.42 then mods=addBit(mods,C.MODIFIER_BITS,"PANNUS") end
    if shear>.58 and humidity>.52 and hash01(seed,20)>.66 then mods=addBit(mods,C.MODIFIER_BITS,"FLUMEN") end
  elseif family=="cumulus" and lifeU<.45 and conv>.44 and hash01(seed,21)>.72 then mods=addBit(mods,C.MODIFIER_BITS,"PILEUS") end
  local patterns=0
  if hasCompat(C.PATTERN_COMPAT,family,"UNDULATUS") and shear>.44 then patterns=addBit(patterns,C.PATTERN_BITS,"UNDULATUS") end
  if hasCompat(C.PATTERN_COMPAT,family,"RADIATUS") and shear>.38 and hash01(seed,31)>.52 then patterns=addBit(patterns,C.PATTERN_BITS,"RADIATUS") end
  if hasCompat(C.PATTERN_COMPAT,family,"LACUNOSUS") and decay>.32 and hash01(seed,32)>.66 then patterns=addBit(patterns,C.PATTERN_BITS,"LACUNOSUS") end
  if hasCompat(C.PATTERN_COMPAT,family,"DUPLICATUS") and hash01(seed,33)>.78 then patterns=addBit(patterns,C.PATTERN_BITS,"DUPLICATUS") end
  if hasCompat(C.PATTERN_COMPAT,family,"PERLUCIDUS") and humidity<.62 then patterns=addBit(patterns,C.PATTERN_BITS,"PERLUCIDUS") end
  if hasCompat(C.PATTERN_COMPAT,family,"OPACUS") and humidity>.70 then patterns=addBit(patterns,C.PATTERN_BITS,"OPACUS") end
  if hasCompat(C.PATTERN_COMPAT,family,"TRANSLUCIDUS") and humidity>=.46 and humidity<=.72 then patterns=addBit(patterns,C.PATTERN_BITS,"TRANSLUCIDUS") end
  if hasCompat(C.PATTERN_COMPAT,family,"FLUCTUS") and shear>.72 and hash01(seed,34)>.74 then patterns=addBit(patterns,C.PATTERN_BITS,"FLUCTUS") end
  if hasCompat(C.PATTERN_COMPAT,family,"OPEN_CELL") and humidity<.60 and conv>.24 and hash01(seed,35)>.58 then patterns=addBit(patterns,C.PATTERN_BITS,"OPEN_CELL") end
  if hasCompat(C.PATTERN_COMPAT,family,"CLOSED_CELL") and humidity>.62 and conv<.55 then patterns=addBit(patterns,C.PATTERN_BITS,"CLOSED_CELL") end
  if hasCompat(C.PATTERN_COMPAT,family,"CLOUD_STREET") and shear>.48 and hash01(seed,36)>.58 then patterns=addBit(patterns,C.PATTERN_BITS,"CLOUD_STREET") end
  if hasCompat(C.PATTERN_COMPAT,family,"MACKEREL") and hash01(seed,37)>.68 then patterns=addBit(patterns,C.PATTERN_BITS,"MACKEREL") end
  out.family,out.subtype,out.seed=family,subtype,seed;out.modifierMask,out.patternMask=mods,patterns
  return out
end
local function blendShape(dest,from,target,u)
  for _,name in ipairs(shapes) do
    local v=(from and from[name] or (name==target and 1 or 0))*(1-u)
       +(name==target and u or 0)
    dest[name]=clamp(v,0,1)
  end
end
local function ch(id,k)
  local T=cached("Types");if not T then return 0 end
  local d=T.get and T.get(id);return d and tonumber(T.channel(d,k)) or 0
end
local function classify(id,sim,life)
  id=tostring(id or "CLEAR"):upper();sim=sim or {};life=life or {}
  local cloud=clamp(sim.cloud or 0,0,1);local precip=clamp(sim.precip or 0,0,1)
  local storm=clamp(sim.storm or 0,0,1);local humidity=clamp(sim.humidity or 0,0,1)
  local wind=clamp(sim.wind or 0,0,1)
  -- S135: real thunder/hail weather belongs to deep convection even during
  -- a low-amplitude life-stage sample (pre-arrival/clearing). Without this,
  -- THUNDERSNOW could be classed as a flat Ns rain sheet in the same front.
  if id=="STORM" or id=="HAIL" or id=="THUNDERSNOW" or id=="DRAGONSTORM"
      or id=="PSYSTORM" then return "cumulonimbus",cloud,precip,storm,humidity,wind end
  if storm>.46 or ch(id,"strike")>5 then return "cumulonimbus",cloud,precip,storm,humidity,wind end
  if precip>.42 or id:find("RAIN",1,true) or id=="SLEET" or id=="THUNDERSNOW" then return "nimbostratus",cloud,precip,storm,humidity,wind end
  if id=="FOG" or id=="MIST" or id=="SMOG" then return "stratus",cloud,precip,storm,humidity,wind end
  if cloud>.78 and wind>.34 then return "stratocumulus",cloud,precip,storm,humidity,wind end
  if cloud>.66 then return "stratus",cloud,precip,storm,humidity,wind end
  if cloud>.54 and humidity>.55 then return "altostratus",cloud,precip,storm,humidity,wind end
  if cloud>.40 and wind>.38 then return "altocumulus",cloud,precip,storm,humidity,wind end
  if cloud>.25 or humidity>.48 then return "cumulus",cloud,precip,storm,humidity,wind end
  if humidity>.34 then return "cirrostratus",cloud,precip,storm,humidity,wind end
  if wind>.48 then return "cirrocumulus",cloud,precip,storm,humidity,wind end
  return "cirrus",cloud,precip,storm,humidity,wind
end
-- Public pure classifier for remote/persistent front descriptors. It reuses the
-- exact local cloud-family rules without advancing state or creating a second
-- cloud authority.
function C.familyFor(id,sim,life)
  local family=classify(id,sim or {},life or {})
  return family
end

-- Fronts-only high-ice family selection. This is a grammar decision inside the
-- existing CloudArchitecture authority, not a new cloud scheduler. Broad wet
-- stratiform systems retain a cirrostratus veil; deep convection retains
-- cirrus/anvil outflow. Cirrocumulus is intentionally rarer and appears only
-- when an otherwise non-stratiform high layer is sufficiently wind/shear
-- organized, relatively dry, and weakly precipitating. The seed is persistent
-- Front/cloud identity, so camera movement, culling and frame time cannot
-- reroll the genus.
function C.highIceRegimeFor(primary)
  primary=tostring(primary or 'cumulus')
  if primary=='cirrus' or primary=='cirrostratus' or primary=='cirrocumulus' then return 'high:'..primary end
  if primary=='nimbostratus' or primary=='altostratus' or primary=='stratus' then return 'stratiform' end
  if primary=='cumulonimbus' then return 'convective' end
  return 'organized'
end
function C.highIceFamilyFor(primary,ctx,seed)
  primary=tostring(primary or 'cumulus');ctx=ctx or {}
  if primary=='cirrus' or primary=='cirrostratus' or primary=='cirrocumulus' then return primary end
  if primary=='nimbostratus' or primary=='altostratus' or primary=='stratus' then return 'cirrostratus' end
  if primary=='cumulonimbus' then return 'cirrus' end
  local wind=clamp(math.max(tonumber(ctx.wind) or 0,tonumber(ctx.shear) or 0),0,1)
  local humidity=clamp(tonumber(ctx.humidity) or .55,0,1)
  local precip=clamp(tonumber(ctx.precip) or tonumber(ctx.precipPotential) or 0,0,1)
  local storm=clamp(tonumber(ctx.storm) or tonumber(ctx.convectiveEnergy) or 0,0,1)
  local structured=wind>=.50 and humidity<=.68 and precip<=.24 and storm<=.30
  if structured and hash01(seed or 1,1709)>=.57 then return 'cirrocumulus' end
  return 'cirrus'
end
local VALID={} for _,n in ipairs(shapes) do VALID[n]=true end
local function selectedType(fallback)
  local Set=cached("Settings")
  local manual=Set and Set.cloudType and Set.cloudType() or "director"
  if manual~="director" and VALID[manual] then return manual end
  local owns=Set and Set.directorOwns and Set.directorOwns("clouds")
  if owns~=false then
    local D=cached("WeatherDirector")
    if D and D.active and D.active() and D.cloudType then
      local okT,t=pcall(D.cloudType);if okT and VALID[t] then return t end
    end
  end
  return fallback
end
local function setLayer(i,name,base,top,coverage,density,optical,soft)
  local q=layers[i];q.name=name;q.baseY=base;q.topY=top;q.coverage=clamp(coverage,0,1);q.density=clamp(density,0,1);q.opticalDepth=clamp(optical,0,1);q.edgeSoftness=clamp(soft,0,1)
  local _,_,role=activeDeckBand(name,state.frontCloudArchitecture~=false);q.deckClass=role;q.deckDepth=math.max(0,top-base)
  return q
end

-- Vertical wind shear without a second wind authority. WindEngine owns the
-- continuously integrated prevailing advection. CloudArchitecture derives two
-- persistent RELATIVE trajectories from each tiny WindEngine displacement: a
-- faster high deck and a slower near-surface/scud deck. Because we integrate
-- deltas (rather than globalTime*direction), veering wind never teleports a
-- bank. The offsets are world state; camera, player and map changes are absent.
local function layerMotion(role)
  state._layerMotion=state._layerMotion or {}
  local q=state._layerMotion[role]
  if not q then q={x=0,z=0,angle=0,speed=1};state._layerMotion[role]=q end
  return q
end
local function rotated(dx,dz,a,scale)
  local ca,sa=math.cos(a),math.sin(a);scale=tonumber(scale) or 1
  return (dx*ca-dz*sa)*scale,(dx*sa+dz*ca)*scale
end
-- Lightning is a fast source riding inside a slower scattering carrier.  Keep
-- the envelope analytic and deterministic so low-end tiers get the same event
-- identity without a temporal volume/history buffer.  Serial-derived offsets
-- prevent restrikes from turning into a rhythmic strobe; all support remains at
-- the immutable world-space source published by observeLightning().
local function flashTri(age,center,halfWidth)
  local x=1-math.abs(age-center)/math.max(.001,halfWidth)
  if x<=0 then return 0 end
  return x*x*(3-2*x)
end
local function lightningCloudEnvelope(age,serial,className,power)
  age=math.max(0,tonumber(age) or 9)
  if age>=.44 then return 0 end
  serial=tonumber(serial) or 0
  className=tostring(className or "intracloud")
  power=clamp(power or 1,0,2)
  -- First-frame electrical source: immediate and intentionally short.
  local source=math.exp(-age/0.037)
  -- Scattered carrier fills a nearby cloud volume just after the source, then
  -- dies quickly. It is not temporal-history persistence.
  local carrier=flashTri(age,.045,.075)*.56
  local multi=(className=="ground" or className=="branched_ground" or className=="large_fork")
  local h1,h2=hash01(serial+17,1701),hash01(serial+31,1702)
  local r1=multi and flashTri(age,.085+h1*.052,.017+h2*.011)*(.42+.22*h2) or 0
  local r2=multi and flashTri(age,.175+h2*.075,.014+h1*.014)*(.25+.20*h1) or 0
  if className=="intracloud" or className=="sheet" or className=="cloud_to_cloud" then
    -- Hidden channels read as a broader internal luminosity evolution rather
    -- than repeated exposed return strokes.
    carrier=math.max(carrier,flashTri(age,.105+h1*.055,.105)*(.42+.15*h2))
  end
  return clamp(math.max(source,carrier,r1,r2)*power,0,1.4)
end
C._lightningCloudEnvelope=lightningCloudEnvelope

local function updateLayerAdvection(dt,windAmount,stormAmount)
  local W=cached("WindEngine");local w=W and W.peek and W.peek() or nil
  if type(w)~="table" then return end
  local ax,az=tonumber(w.advectX),tonumber(w.advectZ);if not(ax and az) then return end
  if state._windAdvX==nil then state._windAdvX,state._windAdvZ=ax,az;return end
  local dx,dz=ax-state._windAdvX,az-state._windAdvZ;state._windAdvX,state._windAdvZ=ax,az
  -- WindEngine reset/hot-reload is a new origin, not a kilometre-scale gust.
  if math.abs(dx)>8 or math.abs(dz)>8 then return end
  local shear=clamp((tonumber(windAmount) or 0)*.72+(tonumber(stormAmount) or 0)*.48,0,1)
  local sign=hash01(state.seed or 1,913)>=.5 and 1 or -1
  local upperTarget=sign*(.18+1.02*shear)
  -- Strongly sheared systems can genuinely have an upper deck moving across,
  -- and occasionally against, the low-level flow. This is deterministic per
  -- cloud identity, not random camera-facing motion.
  if shear>.82 and hash01(state.seed or 1,914)>.72 then upperTarget=sign*(1.62+.42*shear) end
  local lowTarget=-sign*(.04+.26*shear)
  local upper,low=layerMotion("upper"),layerMotion("low")
  local k=1-math.exp(-math.min(math.max(tonumber(dt) or 0,0),.25)/7.0)
  upper.angle=upper.angle+(upperTarget-upper.angle)*k;low.angle=low.angle+(lowTarget-low.angle)*k
  upper.speed=upper.speed+((1.28+.62*shear)-upper.speed)*k
  low.speed=low.speed+((.68+.20*shear)-low.speed)*k
  local ux,uz=rotated(dx,dz,upper.angle,upper.speed)
  local lx,lz=rotated(dx,dz,low.angle,low.speed)
  -- Store only displacement RELATIVE to the primary lattice; the renderer has
  -- already applied WindEngine's base advectX/Z to every primary descriptor.
  upper.x,upper.z=upper.x+(ux-dx),upper.z+(uz-dz)
  low.x,low.z=low.x+(lx-dx),low.z+(lz-dz)
end
-- 8.5.6 V104 WORLD-SIMULATION AMBIENT CLOUD REGIME
--
-- 3D Fronts owns TWO kinds of cloud geometry inside ONE existing cloud world:
--   1) this slow, non-precipitating ambient lattice (clear/partly/cloudy days), and
--   2) explicit StormCell/front descriptors appended by CinematicAtmos.
--
-- The ambient lattice is deliberately NOT derived from WeatherState.id, regional
-- forecast IDs, StormCell precipitation, or Director local readback. Therefore a
-- distant RAIN/STORM source cannot rebuild the whole ordinary bank, and entering
-- one physical rain footprint cannot retag every cloud in the world as storm cloud.
-- Regime changes take minutes and only adjust deterministic occupancy/family of the
-- SAME persistent lattice. No camera/player value participates in this scheduler.
-- S489 PRIVATE: rare independent high-ice veil in ordinary ambient regimes.
-- OFF by default pending genuine Yellow/Crystal multi-owner visual review.
-- This does NOT add cloud objects, force equal amounts or change storm ownership.
C._S489NaturalCirrostratusRegimeTrial=false
-- S490 private experiment. Multi-layer atmospheric intent shares the SAME
-- regional ambient scheduler and uses existing secondary deck descriptors.
-- Never activate automatically; 3D artwork/native multi-owner QA is pending.
C._S490MixedAmbientCohortsTrial=false
local _s490Planner=nil
local function s490Planner()
  if _s490Planner then return _s490Planner end
  local ok,p=pcall(V.require,'CloudCohortPlan490')
  if ok and p and type(p.plan)=='function' then _s490Planner=p end
  return _s490Planner
end
function C._S490AmbientCohortProbe(serial,primary,coverage,humidity,wind)
  local p=s490Planner()
  return p and p.plan(serial,primary,coverage,humidity,wind) or nil
end
local function ambientRegime(serial,humidity,wind,salt)
  serial=math.max(1,tonumber(serial) or 1);humidity=clamp(humidity or .5,0,1);wind=clamp(wind or .3,0,1)
  local base=104729+serial*7919+(tonumber(salt) or 0)*17
  local r=hash01(base,2401)
  local coverage
  if r<.18 then coverage=0
  elseif r<.43 then coverage=.08+hash01(base,2402)*.16
  elseif r<.75 then coverage=.26+hash01(base,2403)*.22
  elseif r<.93 then coverage=.50+hash01(base,2404)*.18
  else coverage=.69+hash01(base,2405)*.12 end
  local f=hash01(base,2411)
  local family
  if coverage<.04 then
    family=(f<.58 and "cirrus") or (f<.80 and "cirrocumulus") or "cumulus"
  elseif coverage<.25 then
    if wind>.64 and f<.38 then family="cirrocumulus"
    elseif f<.55 then family="cumulus"
    elseif f<.78 then family="cirrus" else family="altocumulus" end
  elseif coverage<.50 then
    if humidity>.70 and f<.30 then family="stratocumulus"
    elseif f<.48 then family="cumulus"
    elseif f<.76 then family="altocumulus"
    elseif f<.90 then family="stratocumulus" else family="cirrus" end
  else
    if humidity>.76 and f<.34 then family="stratus"
    elseif f<.50 then family="stratocumulus"
    elseif f<.76 then family="altocumulus"
    elseif f<.92 then family="altostratus" else family="cumulus" end
  end
  -- WMO: cirrostratus is a translucent broad ice veil, not an all-sky prefab.
  -- The source already supports this genus, but the unmodified ambient selector
  -- never picks it naturally. Opt-in adds a rare regime through existing
  -- persistent world cells only, without inventing a second cloud population.
  if C._S489NaturalCirrostratusRegimeTrial==true and coverage>=.24 and
     coverage<=.68 and humidity>=.30 and wind<=.70 and f>=.90 and f<.97 then
    family='cirrostratus'
  end
  -- Long enough to read as weather evolving through a day, never a game-state
  -- swap. Coverage itself has an additional slow response below.
  local duration=1200+hash01(base,2421)*1200
  return clamp(coverage,0,.84),family,duration
end

-- S489 read-only reproducible probe for the actual natural weather-regime
-- selection. Does not advance a clock or choose a visible cloud.
function C._S489AmbientRegimeProbe(serial,humidity,wind)
  local coverage,family,duration=ambientRegime(serial,humidity,wind)
  return {coverage=coverage,family=family,duration=duration,
    worldOwned=true,stormOwned=false}
end

local function s133AmbientPreview()
  local Set=cached("Settings")
  if not (Set and Set.get and Set.weatherStyle and Set.weatherStyle()=="front3d") then return nil end
  local family=Set.get("cloudFamilyPreview")
  -- The ambient preview must NEVER reclassify a non-raining sky cell as
  -- nimbostratus/cumulonimbus. Those two genera are inspected only on genuine
  -- Director-owned fronts and stay coupled to their precipitation footprint.
  if family and family~="director" and C.ambientFamilyAllowed(family) then return family end
  return nil
end
local function initialAirMassSeed569()
  -- Once per NEW forecast only. Use a separate random stream so weather
  -- initialization cannot consume the host RNG. Existing slots retain the
  -- saved salt. Neither the current map nor visible weather selects it.
  local P=V.peek and V.peek('AmbientPopulation559')
  if P and P._S657WorldSeedTrial then
    -- Missing legacy forecast data must not turn an existing parcel
    -- checkpoint into a new random world every time it is loaded.
    local history=P._s657Air
    local previous=history and history[#history]
    if previous then return previous._ambientSalt end
    if P.initialized and P._s656Base then
      local key=P._s656Base
      local h=569
      for i=1,#key do h=(h*131+key:byte(i))%1000002 end
      return h+1
    end
    local a=(os and os.time and os.time() or 657)%2147483647
    local b=math.floor((love and love.timer and love.timer.getTime and love.timer.getTime() or 0)*1000000)%2147483647
    if love and love.math and love.math.newRandomGenerator then
      return love.math.newRandomGenerator(a,b):random(1,1000002)
    end
    return 1+(a*48271+b*69621)%1000002
  end
  local D=cached("WeatherDirector");local q=D and D.peek and D.peek() or {}
  local key=tostring(q.region or "world")..":"..tostring(q.ambient or "unassigned")
  local h=569
  for i=1,#key do h=(h*131+key:byte(i))%1000003 end
  return h
end

-- Persist the ambient forecast/air mass separately from the live population.
-- A save-slot reload must not re-roll the future condensation supply.
local suspended
local function packForecast(state)
  if not state._ambientSerial then return end
  local v={state._ambientSalt or 0,state._ambientSerial,state._ambientAge,state._ambientDuration,state._ambientTarget,state._ambientCoverage,state._ambientHumidity,state._ambientWind,state._naturalAmbientFamily,state.cloudID or 104001}
  for i=1,#v do if type(v[i])=="number" then v[i]=string.format("%.17g",v[i]) end end
  return table.concat(v,"|")
end
-- A partial family blend and the current morphology seed cannot be
-- reconstructed from the regime number alone. Keep the ten-field legacy
-- forecast unchanged. Bind the optional blend to its exact forecast.
local airKey,motionKey="ambientAirMass569","ambientMorph665"
local loadedAir,loadedMotion
local function packMotion(a,air)
  if not a._s665Progress then return end
  local fields={a._ambientFamily,a.seed,a._ambientFamilyU,a._shapeBase,a._shapeTop}
  for _,name in ipairs(shapes) do fields[#fields+1]=(a._ambientMorphFrom or {})[name] or 0 end
  for i=2,#fields do fields[i]=string.format("%.17g",fields[i]) end
  return air.."|665|"..table.concat(fields,"|")
end
local function restoreMotion(air,motion)
  local prefix=air.."|665|"
  if type(motion)~="string" or #motion>1500 or motion:sub(1,#prefix)~=prefix then return end
  local f={}
  for v in motion:sub(#prefix+1):gmatch("[^|]+") do f[#f+1]=v end
  if #f~=5+#shapes or not C.ambientFamilyAllowed(f[1]) then return end
  for i=2,#f do
    local n=tonumber(f[i])
    if not n or n~=n or n<0 or n>(i==2 and 2147483647 or (i==4 or i==5) and 1000 or 1) then return end
    f[i]=n
  end
  if f[2]<1 or f[2]~=math.floor(f[2]) or f[4]>=f[5] then return end
  state._ambientFamily,state.ambientFamily,state.seed=f[1],f[1],f[2]
  state._ambientFamilyU,state._shapeBase,state._shapeTop=f[3],f[4],f[5]
  local from={}
  for i,name in ipairs(shapes) do from[name]=f[i+5] end
  state._ambientMorphFrom=from
  blendShape(state._morph,from,f[1],smooth(f[3]))
  state._s665Progress=true
end
function C.persistAmbient569(pop)
  local a=suspended and suspended.state or state
  local packed=packForecast(a)
  if not packed then
    if pop then return pop.persist() end
    return false,"uninitialized air mass"
  end
  local save=V.mod.save
  if save:get(airKey,nil)~=loadedAir or save:get(motionKey,nil)~=loadedMotion then
    return false,"forecast save bucket changed"
  end
  if pop and pop._s656Error then return false,pop._s656Error end
  local motion=packMotion(a,packed)
  -- Publish the forecast and its parcels together. A stale host bucket or
  -- a rejected population write must never advance only the weather clock.
  local function write(key,value)
    local ok,result=pcall(save.set,save,key,value)
    return ok and result~=false
  end
  if motion~=loadedMotion and not write(motionKey,motion) then return false,"blend write rejected" end
  if not write(airKey,packed) then
    if motion~=loadedMotion then write(motionKey,loadedMotion) end
    return false,"forecast write rejected"
  end
  if pop and pop.initialized then
    local ok,saved,reason=pcall(pop.persist)
    if not ok or not saved then
      write(airKey,loadedAir)
      if motion~=loadedMotion then write(motionKey,loadedMotion) end
      return false,reason or "population write rejected"
    end
  end
  loadedAir,loadedMotion=packed,motion
  return true
end
-- A view/style change suspends the forecast, including partial morphs.
-- The public descriptor tables keep their identities in every style.
function C.suspendAmbient()
  if not state._ambientSerial then return end
  local keep={state={},layers={}}
  for k,v in pairs(state) do if k~="layers" then keep.state[k]=v end end
  for i,l in ipairs(layers) do
    local q={};keep.layers[i]=q
    for k,v in pairs(l) do q[k]=v end
  end
  C.reset();suspended=keep
end
function C.resumeAmbient()
  if not suspended then return false end
  local kept=suspended;C.reset()
  for k,v in pairs(kept.state) do state[k]=v end
  for i,l in ipairs(kept.layers) do
    for k in pairs(layers[i]) do layers[i][k]=nil end
    for k,v in pairs(l) do layers[i][k]=v end
  end
  return true
end
function C.restoreAmbient569()
  C.reset()
  loadedAir,loadedMotion=V.mod.save:get(airKey,nil),V.mod.save:get(motionKey,nil)
  local packed=loadedAir
  if type(packed)~="string" or #packed>512 then return false end
  local v={};for x in packed:gmatch("[^|]+") do v[#v+1]=x end
  if #v~=10 or not C.ambientFamilyAllowed(v[9]) then return false end
  for i=1,10 do if i~=9 then v[i]=tonumber(v[i]);if not v[i] or v[i]~=v[i] or math.abs(v[i])>1e12 then return false end end end
  if v[1]<0 or v[1]>=1000003 or v[2]<1 or v[2]~=math.floor(v[2]) or v[3]<0 or v[3]>v[4] or v[4]<1200 or v[4]>2400 then return false end
  for i=5,8 do if v[i]<0 or v[i]>1 then return false end end
  if v[10]<1 then return false end
  state._ambientSalt,state._ambientSerial,state._ambientAge,state._ambientDuration=v[1],v[2],v[3],v[4]
  state._ambientTarget,state._ambientCoverage,state._ambientHumidity,state._ambientWind=v[5],v[6],v[7],v[8]
  state._naturalAmbientFamily,state._ambientFamily,state.cloudID=v[9],v[9],v[10]
  state.ambientCoverage,state.ambientTarget,state.ambientFamily=v[6],v[5],v[9]
  state.ambientAge,state.ambientDuration,state.ambientSerial=v[3],v[4],v[2]
  state.humidity,state.wind=v[7],v[8]
  state._ambientFamilyU=1;state._morph={};blendShape(state._morph,nil,v[9],1)
  state._shapeBase,state._shapeTop=deckBand(v[9]);state.seed=stableSeed(v[10],v[2],v[9])
  restoreMotion(packed,loadedMotion)
  return true
end
local function updateFrontAmbient(dt,sim,regional)
  -- With a regional forecast this quality-routed pass publishes descriptors.
  -- The population clock advances physical fields exactly once.
  local physical=regional and 0 or dt
  local response=math.min(physical,.25)
  sim=sim or {}
  local rawHumidity=clamp(tonumber(sim.humidity) or .52,0,1)
  local rawWind=clamp(tonumber(sim.wind) or .30,0,1)
  -- Ambient fair-weather clouds are part of the larger air mass, not a mirror of
  -- the observer's current StormCell channel state. Filter meteorological context
  -- slowly so crossing one rain footprint cannot instantly retag every unrelated
  -- cloud's subtype/pattern. Shared WindEngine still advects all clouds normally.
  if state._ambientHumidity==nil then state._ambientHumidity=rawHumidity end
  if state._ambientWind==nil then state._ambientWind=rawWind end
  local hk=1-math.exp(-response/210)
  local wk=1-math.exp(-response/70)
  state._ambientHumidity=state._ambientHumidity+(rawHumidity-state._ambientHumidity)*hk
  state._ambientWind=state._ambientWind+(rawWind-state._ambientWind)*wk
  local humidity=clamp(state._ambientHumidity,0,1)
  local wind=clamp(state._ambientWind,0,1)
  if state._ambientSerial==nil then
    state._ambientSerial=1;state._ambientAge=0;state._ambientSalt=state._ambientSalt or initialAirMassSeed569()
    local target,family,duration=ambientRegime(state._ambientSerial,humidity,wind,state._ambientSalt)
    state._naturalAmbientFamily=family
    family=s133AmbientPreview() or family
    state._ambientTarget=target;state._ambientCoverage=target
    state._ambientFamily=family;state._ambientDuration=duration
    state._ambientFamilyU=1
    state._ambientMorphFrom=state._ambientMorphFrom or {}
    state._morph=state._morph or {}
    blendShape(state._morph,nil,family,1)
    state.cloudID=104001
    state.seed=stableSeed(state.cloudID,state._ambientSerial,family)
    local b,t=deckBand(family);state._shapeBase,state._shapeTop=b,t
  end

  state._ambientAge=(tonumber(state._ambientAge) or 0)+physical
  if state._ambientAge >= (tonumber(state._ambientDuration) or 420) then
    state._ambientAge=state._ambientAge-state._ambientDuration
    state._ambientSerial=(tonumber(state._ambientSerial) or 1)+1
    local target,family,duration=ambientRegime(state._ambientSerial,humidity,wind,state._ambientSalt)
    state._naturalAmbientFamily=family
    family=s133AmbientPreview() or family
    state._ambientTarget=target;state._ambientDuration=duration
    if family~=state._ambientFamily then
      state._ambientMorphFrom=state._ambientMorphFrom or {}
      for _,name in ipairs(shapes) do state._ambientMorphFrom[name]=tonumber(state._morph and state._morph[name]) or 0 end
      state._ambientFamily=family;state._ambientFamilyU=0
    end
    -- A genuinely clear interval can end one cloud generation. New fair-weather
    -- clouds after that clear gap receive a new deterministic morphology seed;
    -- changing from partly->cloudy while clouds still exist never rerolls identity.
    if (tonumber(state._ambientCoverage) or 0)<.006 and target>.02 then
      state.cloudID=(tonumber(state.cloudID) or 104001)+1
      state.seed=stableSeed(state.cloudID,state._ambientSerial,family)
    end
  end

  -- Manual preview changes only the existing ambient family. Morph the same
  -- density/position and never reroll cloudID or reset its slow coverage.
  state._ambientPreviewFamily=s133AmbientPreview()
  local requested=state._ambientPreviewFamily or state._naturalAmbientFamily or state._ambientFamily
  if requested~=state._ambientFamily then
    state._ambientMorphFrom=state._ambientMorphFrom or {}
    for _,name in ipairs(shapes) do state._ambientMorphFrom[name]=tonumber(state._morph and state._morph[name]) or 0 end
    state._ambientFamily=requested
    state._ambientFamilyU=0
  end
  local target=clamp(state._ambientTarget or 0,0,.84)
  local current=clamp(state._ambientCoverage or target,0,.84)
  local tau=(target>current) and 135 or 185
  local k=1-math.exp(-response/tau)
  current=current+(target-current)*k
  if not regional and math.abs(target-current)<.0008 then current=target end
  state._ambientCoverage=clamp(current,0,.84)
  state.ambientCoverage=state._ambientCoverage
  state.ambientTarget=target
  state.ambientSerial=state._ambientSerial
  state.ambientAge=state._ambientAge
  state.ambientDuration=state._ambientDuration
  state.ambientFamily=state._ambientFamily

  local family=state._ambientFamily or "cumulus"
  state._morph=state._morph or {}
  if (state._ambientFamilyU or 1)<1 then
    state._ambientFamilyU=math.min(1,(state._ambientFamilyU or 0)+physical/82)
    blendShape(state._morph,state._ambientMorphFrom,family,smooth(state._ambientFamilyU))
  else
    blendShape(state._morph,state._morph,family,1-math.exp(-response/18))
  end
  state.morph=state._morph
  local displayFamily=dominantFamily(state._morph,family)
  state.primary=family;state.displayFamily=displayFamily
  state.secondary=nil;state.low=nil

  local targetBase,targetTop=deckBand(family)
  local shapeK=1-math.exp(-response/82)
  state._shapeBase=(state._shapeBase or targetBase)+(targetBase-(state._shapeBase or targetBase))*shapeK
  state._shapeTop=(state._shapeTop or targetTop)+(targetTop-(state._shapeTop or targetTop))*shapeK
  local base,top=state._shapeBase,state._shapeTop

  -- Ambient clouds never inherit storm/precipitation energy. Humidity/wind can
  -- affect their fine taxonomy, but cannot convert them into Ns/Cb or storm scud.
  state._lifePhase=.55;state.lifecycle="mature";state.lifecycleU=.55
  state.growth,state.decay=0,0
  state.formationAlpha,state.organization,state.maturity=1,.72,1
  state.erosion,state.fragmentation,state.mergeBias,state.splitBias=0,0,clamp(humidity*current*.34,0,.34),0
  state.convectiveEnergy=0;state.precipPotential=0;state.humidity=humidity;state.wind=wind
  local profileCtx={convectiveEnergy=0,shear=wind,wind=wind,humidity=humidity,decay=0,lifecycleU=.55,precipPotential=0}
  C.profileInto(family,profileCtx,state.seed,state)
  state.primary=family
  state._displayProfile=state._displayProfile or {}
  if displayFamily==family then
    state.displaySubtype,state.displayModifierMask,state.displayPatternMask=state.subtype,state.modifierMask,state.patternMask
  else
    C.profileInto(displayFamily,profileCtx,state.seed,state._displayProfile)
    state.displaySubtype=state._displayProfile.subtype
    state.displayModifierMask=state._displayProfile.modifierMask
    state.displayPatternMask=state._displayProfile.patternMask
  end

  updateLayerAdvection(dt,wind,0)
  local opacity=current<=.001 and 0 or clamp(.46+.54*math.sqrt(current),0,1)
  local density=current<=.001 and 0 or clamp(.22+.58*current,0,1)
  local optical=current<=.001 and 0 or clamp(.08+.34*current,0,.48)
  local soft=({stratus=.86,stratocumulus=.76,altostratus=.88,altocumulus=.80,cirrus=.94,cirrostratus=.96,cirrocumulus=.90})[family] or .68
  setLayer(1,family,base,top,opacity,density,optical,soft)
  layers[1].family,layers[1].subtype,layers[1].seed=state.family,state.subtype,state.seed
  layers[1].modifierMask,layers[1].patternMask=state.modifierMask,state.patternMask
  layers[1].lifecycle,layers[1].lifecycleU=state.lifecycle,state.lifecycleU
  layers[1].formationAlpha,layers[1].erosion,layers[1].fragmentation=1,0,0
  layers[1].relativeAdvectX,layers[1].relativeAdvectZ=0,0
  -- S490: opt-in naturally overlapping low/mid/high ambient cohorts. The
  -- source planner uses only the existing slow world-regime serial, filtered
  -- humidity/wind and deliberate target cloud amount. A manual genus preview
  -- still shows ONLY the requested genus and storms remain independent.
  local n=1
  local selectedPlan=nil
  local s490Preview=s133AmbientPreview()
  if C._S490MixedAmbientCohortsTrial==true and not s490Preview then
    local planner=s490Planner()
    if planner then
      local key=tostring(state._ambientSerial)..':'..tostring(state._naturalAmbientFamily)
      if state._s490PlanKey~=key then
        state._s490PlanKey=key
        state._s490Plan=planner.plan(state._ambientSerial,state._naturalAmbientFamily,
          state._ambientTarget,humidity,wind)
      end
      selectedPlan=state._s490Plan
    end
  end
  state._s490Actual=state._s490Actual or {}
  local byRole={}
  if selectedPlan then
    for _,q in ipairs(selectedPlan.layers or {}) do byRole[q.role]=q end
  end
  for _,role in ipairs({'low','mid','high'}) do
    local rt=state._s490Actual[role]
    if not rt then rt={coverage=0};state._s490Actual[role]=rt end
    local want=byRole[role]
    local desired=want and want.family or nil
    -- Do not abruptly reclassify a visible old layer at a regime boundary:
    -- fade the old world-owned cohort out first; then introduce the new one.
    if desired~=rt.family then
      if rt.coverage<=.002 then
        rt.family,rt.seed,rt.coverage=desired,want and want.seed or nil,0
      end
    end
    local goal=(rt.family==desired and want and current>.001)
      and math.min(current*.32,want.partialCoverage) or 0
    if C._S490MixedAmbientCohortsTrial~=true then goal=0 end
    local tau=(goal>rt.coverage) and 105 or 135
    local step=1-math.exp(-math.min(dt,.25)/tau)
    rt.coverage=clamp(rt.coverage+(goal-rt.coverage)*step,0,.21)
    if C._S490MixedAmbientCohortsTrial~=true or s490Preview then rt.coverage=0 end
    if math.abs(goal-rt.coverage)<.0005 then rt.coverage=goal end
    -- Never leave ambient cloud remnants after the ordinary world sky is clear.
    if current<=.001 then rt.coverage=0 end
    if rt.family and rt.coverage>.001 and n<3 then
      n=n+1
      local bf,tf=deckBand(rt.family)
      local density=rt.family=='cirrostratus' and .19 or .25
      local optics=rt.family=='cirrostratus' and .14 or .20
      local softness=role=='high' and .94 or .80
      setLayer(n,rt.family,bf,tf,rt.coverage,density,optics,softness)
      C.profileInto(rt.family,{shear=wind,wind=wind,humidity=humidity,
        decay=0,lifecycleU=.55,precipPotential=0,convectiveEnergy=0},
        rt.seed or stableSeed(state.cloudID or 104001,state._ambientSerial or 1,rt.family),layers[n])
      layers[n].role=role
      layers[n]._s490Cohort=true
      layers[n]._s490WorldRegime=tonumber(state._ambientSerial) or 1
      layers[n].lifecycle,layers[n].lifecycleU='mature',.55
      layers[n].formationAlpha,layers[n].erosion,layers[n].fragmentation=1,0,0
      local motion=layerMotion(role=='high' and 'upper' or (role=='low' and 'low' or 'mid'))
      layers[n].relativeAdvectX,layers[n].relativeAdvectZ=motion.x,motion.z
      layers[n].shearAngle,layers[n].speedFactor=motion.angle,motion.speed
    end
  end
  for i=n+1,3 do for k2 in pairs(layers[i]) do layers[i][k2]=nil end end
  state.layerCount=n;state.secondary=n>=2 and layers[2].name or nil
  state.low=n>=3 and layers[3].name or nil
  state._upperCoverage,state._lowCoverage=0,0
  state._s490PlanCount=selectedPlan and selectedPlan.count or 0
  state.opticalDepth=optical;state.underside=clamp(.08+.18*humidity+.10*current,0,.42);state.edgeSoftness=soft
  state._handoffClear=nil;state._shapeToken,state._shapeSerial,state._shapeTarget=nil,nil,nil
  state.flashAge=(tonumber(state.flashAge) or 9)+dt
  state.internalFlash=lightningCloudEnvelope(state.flashAge,state.flashSerial,state.flashClass,state.flashPower)
  state.serial=(tonumber(state.serial) or 0)+1
  return state
end

-- Called only from the continuous population clock. Stop exactly at each
-- regime boundary so that a partially elapsed step sees both climates.
function C.advanceForecast665(arch,dt,h,w)
  if arch~=state or not state.frontCloudArchitecture or not state._ambientSerial then return end
  state._s665Progress=true
  local remaining=dt
  for _=1,64 do
    local left=math.max(0,state._ambientDuration-state._ambientAge)
    local step=math.min(remaining,left)
    local current,target=state._ambientCoverage,state._ambientTarget
    local tau=target>current and 135 or 185
    local humidity=state._ambientHumidity
    local wind=state._ambientWind
    state._ambientHumidity=humidity+(h-humidity)*(1-math.exp(-step/210))
    state._ambientWind=wind+(w-wind)*(1-math.exp(-step/70))
    state._ambientCoverage=current+(target-current)*(1-math.exp(-step/tau))
    local family=state._ambientFamily
    if state._ambientFamilyU<1 then
      state._ambientFamilyU=math.min(1,state._ambientFamilyU+step/82)
      blendShape(state._morph,state._ambientMorphFrom,family,smooth(state._ambientFamilyU))
    end
    local b,t=deckBand(family)
    local k=1-math.exp(-step/82)
    state._shapeBase=state._shapeBase+(b-state._shapeBase)*k
    state._shapeTop=state._shapeTop+(t-state._shapeTop)*k
    state._ambientAge=state._ambientAge+step
    if step<left then break end
    state._ambientAge=state._ambientDuration
    updateFrontAmbient(0,nil,true)
    remaining=remaining-step
    if remaining<=0 then break end
  end
  state.humidity,state.wind=state._ambientHumidity,state._ambientWind
  state.ambientAge,state.ambientCoverage=state._ambientAge,state._ambientCoverage
end

function C.update(dt)
  dt=math.max(0,tonumber(dt) or 0)
  local Sim=cached("WeatherSimulation");local sim=Sim and Sim.peek and Sim.peek() or {}
  local WS=cached("WeatherState");local id=WS and WS.id or "CLEAR"
  local Life=cached("WeatherLifecycle");local life=Life and Life.peek and Life.peek() or {}
  local frontsClouds=frontCloudArchitectureEnabled()
  state.frontCloudArchitecture=frontsClouds
  if frontsClouds then
    local P=V.peek and V.peek("AmbientPopulation559")
    if P and P._S665RegionalForecastTrial and P._S657WorldSeedTrial then
      if not state._ambientSerial then
        state._ambientSalt=initialAirMassSeed569()
        state._ambientHumidity,state._ambientWind=V.require("CloudWorldSeed657").forecast665(state._ambientSalt,P.time)
      end
      state._s665Progress=true
      return updateFrontAmbient(dt,nil,true)
    end
    return updateFrontAmbient(dt,sim)
  end
  local primary,cloud,precip,storm,humidity,wind=classify(id,sim,life)
  primary=selectedType(primary)
  state.primary=primary;state.secondary=nil;state.low=nil
  local base,top=activeDeckBand(primary,frontsClouds)
  -- A discrete weather ID can change on the menu frame, but the cloud bank
  -- must never jump from clear cumulus height/density straight to the storm
  -- deck before the shared sky and precipitation handoff has advanced.  Use
  -- the EXACT shared sky clock, retaining the last actually drawn geometry
  -- when the player retargets during an unfinished transition. This is a
  -- descriptor-only blend; it adds no clouds, meshes or draw calls.
  local tr=WS and WS.synoptic and WS.synoptic() or nil
  local active=type(tr)=="table" and tr.active==true
  local cloudU=active and clamp(tr.cloudU or tr.u or 0,0,1) or 1
  local target=WS and (WS.visualTo or WS.softTo) or id
  local targetCloud=math.max(0,tonumber(cloud) or 0)
  if not state._morph then
    state._morph={};state._morphFrom={}
    -- A manual weather change before the first cloud frame still starts
    -- with a clear-looking deck, rather than silently booting at storm shape.
    blendShape(state._morph,nil,active and "cirrus" or primary,1)
  end
  if active and (state._shapeToken~=tr or state._shapeSerial~=tr.serial or state._shapeTarget~=target) then
    for _,name in ipairs(shapes) do state._morphFrom[name]=state._morph[name] end
    state._morphTarget,state._morphStartU=primary,0
    state._geometryStartU=0
    state._shapeFromBase=state._shapeBase or base
    state._shapeFromTop=state._shapeTop or top
    state._shapeFromCloud=state._shapeCloud or targetCloud
    state._shapeToken,state._shapeSerial,state._shapeTarget=tr,tr.serial,target
    state.cloudID=(tonumber(tr.serial) or state.cloudID or 0)+1
    state.seed=stableSeed(state.cloudID,tr.serial,primary)
  end
  if active then
    -- Storm intensity may cross a taxonomy threshold while the same weather
    -- handoff is active. Start that secondary morphology change from the
    -- currently DISPLAYED weights at the current clock position; otherwise
    -- changing the target shape at u=.4 would instantly insert 40% of it.
    if state._morphTarget~=primary then
      for _,name in ipairs(shapes) do state._morphFrom[name]=state._morph[name] end
      state._morphTarget,state._morphStartU=primary,cloudU
      -- Target storm severity may cross the 0.46 taxonomy threshold mid-plan.
      -- The old interpolation used the entire elapsed cloudU against the NEW
      -- 174-unit top in that same frame, teleporting its ceiling despite
      -- properly retaining the shape weights. Rebase all deck geometry at
      -- the last actually drawn heights, then use only remaining clock time.
      state._shapeFromBase=state._shapeBase or base
      state._shapeFromTop=state._shapeTop or top
      state._shapeFromCloud=state._shapeCloud or targetCloud
      state._geometryStartU=cloudU
    end
    local geomU=clamp((cloudU-(state._geometryStartU or 0))
      /math.max(.00001,1-(state._geometryStartU or 0)),0,1)
    state._shapeBase=(state._shapeFromBase or base)+(base-(state._shapeFromBase or base))*geomU
    state._shapeTop=(state._shapeFromTop or top)+(top-(state._shapeFromTop or top))*geomU
    state._shapeCloud=(state._shapeFromCloud or targetCloud)+(targetCloud-(state._shapeFromCloud or targetCloud))*geomU
    local shapeU=clamp((cloudU-(state._morphStartU or 0))
      /math.max(.00001,1-(state._morphStartU or 0)),0,1)
    blendShape(state._morph,state._morphFrom,primary,shapeU)
  else
    -- The cloud descriptor may also be sampled between WeatherState ticks;
    -- complete any tiny residual smoothly, including a missing handoff.
    local alpha=1-math.exp(-math.min(dt,0.25)/0.65)
    state._shapeBase=(state._shapeBase or base)+(base-(state._shapeBase or base))*alpha
    state._shapeTop=(state._shapeTop or top)+(top-(state._shapeTop or top))*alpha
    state._shapeCloud=(state._shapeCloud or targetCloud)+(targetCloud-(state._shapeCloud or targetCloud))*alpha
    blendShape(state._morph,state._morph,primary,alpha)
    state._shapeToken,state._shapeSerial,state._shapeTarget=nil,nil,nil
  end
  base,top,cloud=state._shapeBase,state._shapeTop,state._shapeCloud
  -- Shape weights are the actual displayed shape, not the target weather ID.
  -- Capturing them at every new token prevents a second menu change snapping
  -- the puffs back to an earlier taxonomy.
  state.morph=state._morph
  if not state.seed then state.seed=stableSeed(1,0,primary) end
  local lifeTarget=C.lifecycleTarget(life)
  -- Manual pins share WeatherState's visual cloud clock but intentionally do
  -- not run the long natural WeatherLifecycle planner.  Without this bridge a
  -- STORM->CLEAR pin could morph taxonomy and then vanish while every cloud was
  -- still labelled `mature`, bypassing the entrainment/edge-erosion lifecycle.
  -- Compare source/target using WeatherSimulation's OWN cloud-demand equation;
  -- there is no invented weather-id table and no duplicate `cloud` channel.
  local handoffDecay=0
  if active and WS and WS.visualTo and Sim and Sim.cloudTargetFor then
    local T=cached("Types")
    local fromDef=T and T.get and T.get(WS.visualFrom or id) or nil
    local toDef=T and T.get and T.get(WS.visualTo) or nil
    local fromDemand=fromDef and tonumber(Sim.cloudTargetFor(fromDef)) or nil
    local toDemand=toDef and tonumber(Sim.cloudTargetFor(toDef)) or nil
    if fromDemand and toDemand then
      local loss=clamp((fromDemand-toDemand)/math.max(.0001,fromDemand),0,1)
      if loss>0 then
        local serial=tonumber(tr.serial) or 0
        if not state._handoffClear or state._handoffClear.serial~=serial then
          -- Research lifecycle rule: a genuine clearing tail must erode the
          -- SAME visible cloud mass instead of reclassifying its final scraps
          -- through progressively flatter genera. Capture the outgoing
          -- dominant morphology only for a substantial cloud-mass loss; normal
          -- weather-to-weather handoffs remain free to morph taxonomy.
          local outgoing=dominantFamily(state._morph,primary)
          local severeClear=loss>=.45 and toDemand<=fromDemand*.55
          state._handoffClear={serial=serial,fromCloud=fromDemand,toCloud=toDemand,loss=loss,
            lineageFamily=severeClear and outgoing or nil}
        end
        local progress=smooth(cloudU)
        handoffDecay=clamp(progress*loss,0,1)
        lifeTarget=math.max(lifeTarget,.55+.45*handoffDecay)
      else
        -- A new neutral/cloud-building handoff supersedes an old clearing tail.
        state._handoffClear=nil
      end
    end
  elseif state._handoffClear and Sim then
    -- WeatherState's short visible ramp can finish before the physical cloud
    -- reservoir reaches its target. Keep the SAME clearing identity eroding
    -- from the simulation's actual remaining mass instead of snapping mature.
    local q=state._handoffClear
    local span=math.max(.0001,(q.fromCloud or 0)-(q.toCloud or 0))
    local physical=clamp(((q.fromCloud or cloud)-cloud)/span,0,1)
    handoffDecay=clamp(physical*(q.loss or 0),0,1)
    lifeTarget=math.max(lifeTarget,.55+.45*handoffDecay)
  end
  if state._lifePhase==nil then state._lifePhase=lifeTarget end
  -- Bounded exponential tracking is deliberately independent of frame rate and
  -- starts every retarget from the currently DISPLAYED phase. Cosmetic cloud
  -- state therefore cannot fixed-step catch up after a hitch.
  local lifeStep=1-math.exp(-math.min(dt,.25)/(active and .48 or .82))
  state._lifePhase=clamp(state._lifePhase+(lifeTarget-state._lifePhase)*lifeStep,0,1)
  state.lifecycle=C.visualLifecycle(state._lifePhase);state.lifecycleU=state._lifePhase
  state.growth=clamp((tonumber(life.formation) or 0)+(tonumber(life.approach) or 0)+(tonumber(life.arrival) or 0)*.5,0,1)
  state.decay=clamp(math.max((tonumber(life.weakening) or 0)+(tonumber(life.clearing) or 0),handoffDecay),0,1)
  lifecycleEnvelopes(state._lifePhase,humidity,wind,cloud,state.decay,state)
  state.convectiveEnergy=storm;state.precipPotential=precip;state.humidity=humidity;state.wind=wind
  local profileCtx={convectiveEnergy=storm,shear=wind,wind=wind,humidity=humidity,decay=state.decay,
    lifecycleU=state._lifePhase,precipPotential=precip}
  C.profileInto(primary,profileCtx,state.seed,state)
  state.primary=primary -- profile family metadata never replaces the existing public primary authority
  -- Target taxonomy and DISPLAYED morphology are intentionally separate. During
  -- a clearing transition the classifier can move Cb -> Ns -> high cloud while
  -- most visible weight is still the outgoing storm. Publishing its dominant
  -- family/profile prevents the renderer from swapping puff/material catalogues
  -- ahead of the actual morph and turning one eroding tower into flat bands.
  local displayFamily=dominantFamily(state._morph,primary)
  -- During a substantial clearing handoff, preserve the outgoing genus as the
  -- visual lineage through weakening/breaking/remnant. Geometry, opacity and
  -- puff survival still follow the physical erosion envelopes above; only the
  -- catalogue/material identity is held. This prevents a dying cumulonimbus
  -- from turning into nimbostratus/cirrostratus shelves immediately before it
  -- disappears. Cloud-building and partial weather-to-weather transitions keep
  -- the normal dominant-morphology family switch.
  local clearLineage=state._handoffClear and state._handoffClear.lineageFamily or nil
  if clearLineage and state.decay>.015 then displayFamily=clearLineage end
  state.displayFamily=displayFamily
  state._displayProfile=state._displayProfile or {}
  if displayFamily==primary then
    state.displaySubtype,state.displayModifierMask,state.displayPatternMask=state.subtype,state.modifierMask,state.patternMask
  else
    C.profileInto(displayFamily,profileCtx,state.seed,state._displayProfile)
    state.displaySubtype=state._displayProfile.subtype
    state.displayModifierMask=state._displayProfile.modifierMask
    state.displayPatternMask=state._displayProfile.patternMask
  end
  if frontsClouds then updateLayerAdvection(dt,wind,storm) end
  local lifeCloud=tonumber(life.cloud) or 1
  local soft=({stratus=.82,stratocumulus=.72,nimbostratus=.78,altostratus=.84,cirrus=.92,cirrostratus=.94,cirrocumulus=.86})[primary] or .64
  setLayer(1,primary,base,top,math.max(.08,cloud*lifeCloud),math.max(.06,cloud),math.max(.08,cloud*.65+storm*.35),soft)
  -- Primary layer consumes the profile already computed into `state` above.
  -- Re-running profileInto here repeated subtype/modifier/pattern hashes for the
  -- same family/context every CloudArchitecture tick with no visual difference.
  layers[1].family,layers[1].subtype,layers[1].seed=state.family,state.subtype,state.seed
  layers[1].modifierMask,layers[1].patternMask=state.modifierMask,state.patternMask
  layers[1].lifecycle,layers[1].lifecycleU=state.lifecycle,state.lifecycleU
  layers[1].formationAlpha,layers[1].erosion,layers[1].fragmentation=state.formationAlpha,state.erosion,state.fragmentation
  layers[1].relativeAdvectX,layers[1].relativeAdvectZ=0,0
  local n=1
  -- Classification thresholds may change within one simulation tick even
  -- while the shared sky/primary-cloud handoff is still active. Preserve the
  -- LAST DISPLAYED coverage of the existing high/low cloud candidates and
  -- feather both decks in/out instead of popping a fully opaque new layer.
  -- These are two scalar coverage envelopes, not extra banks or draw calls.
  -- Fronts-only upper precursor/veil selection. Warm/occluded stratiform
  -- systems should keep the same high-ice family as they move from distant
  -- horizon descriptors into the local cloud architecture. V84 already used
  -- cirrostratus for a distant non-convective Front, but the local deck was
  -- hard-coded to cirrus; that made one persistent Front change high-cloud
  -- genus as it reached the player. High-cloud primaries do not spawn a
  -- redundant second high deck.
  local primaryIsHigh=(primary=="cirrus" or primary=="cirrostratus" or primary=="cirrocumulus")
  local upperRegime=C.highIceRegimeFor(primary)
  local upperCandidate=C.highIceFamilyFor(primary,{
    wind=wind,shear=wind,humidity=humidity,precip=precip,storm=storm
  },state.seed)
  if state._upperFamilyCloudID~=state.cloudID or state._upperFamilyRegime~=upperRegime or not state._upperFamily then
    state._upperFamily=upperCandidate
    state._upperFamilyCloudID,state._upperFamilyRegime=state.cloudID,upperRegime
  elseif state._upperFamily=="cirrus" and upperCandidate=="cirrocumulus" then
    -- Formation can begin before WindEngine/WeatherSimulation reaches the
    -- organized regime. Permit one deterministic cirrus->cirrocumulus
    -- promotion when that real structure arrives, then keep the selected genus
    -- sticky for this Front identity so threshold noise cannot flip it back.
    state._upperFamily=upperCandidate
  end
  local upperFamily=state._upperFamily
  local upperWanted=frontsClouds and not primaryIsHigh and
    (cloud>.32 or (life.approach or 0)>.08 or storm>.24
      or (upperFamily=="cirrocumulus" and cloud>.12 and wind>.55))
  local lowWanted=frontsClouds and (primary=="cumulonimbus" or primary=="nimbostratus")
    and humidity>.58 and wind>.24
  local deckStep=1-math.exp(-math.min(dt,.25)/.85)
  local upperTarget=upperWanted and clamp(.18+cloud*.34+(life.approach or 0)*.35,0,1) or 0
  -- Cirrostratus is a broad translucent veil: let coverage lead its optical
  -- depth instead of turning it into an opaque second overcast ceiling.
  if upperWanted and upperFamily=="cirrostratus" then
    upperTarget=clamp(upperTarget+.08*(tonumber(life.approach) or 0),0,.82)
  end
  local fogCoupling=clamp(ch(id,"fog"),0,1)
  local lowTarget=lowWanted and clamp(.12+humidity*.30+wind*.18+fogCoupling*.20,0,.68) or 0
  -- Smooth actual ALPHA, not just a 0..1 enable switch: humidity, wind and
  -- classification can all change in one tick. Multiplying an old envelope
  -- by a new target value made the outgoing scud suddenly halve its opacity.
  if frontsClouds then
    state._upperCoverage=clamp((state._upperCoverage or 0)+
      (upperTarget-(state._upperCoverage or 0))*deckStep,0,1)
    state._lowCoverage=clamp((state._lowCoverage or 0)+
      (lowTarget-(state._lowCoverage or 0))*deckStep,0,.62)
  else
    -- Switching out of 3D Fronts is an architecture boundary, not a weather
    -- fade: plain 2D/3D must immediately return to exactly one cloud deck.
    state._upperCoverage,state._lowCoverage=0,0
  end
  -- A high precursor spreads ahead of approaching Fronts and fades out with
  -- the SAME system. Convective/clearer cases use cirrus; broad stratiform
  -- rain/overcast uses a thin cirrostratus veil, matching the distant Front.
  if frontsClouds and state._upperCoverage>.001 then
    local highBase,highTop=deckBand(upperFamily)
    local highDensity=(upperFamily=="cirrostratus") and .20 or .24
    local highOptical=(upperFamily=="cirrostratus") and clamp(.12+.10*humidity,0,.24) or .18
    local highSoft=(upperFamily=="cirrostratus") and .95 or .90
    n=2;state.secondary=upperFamily;setLayer(2,upperFamily,highBase,highTop,
      state._upperCoverage,highDensity,highOptical,highSoft)
    C.profileInto(upperFamily,{shear=wind,wind=wind,humidity=humidity,decay=state.decay,lifecycleU=state._lifePhase},state.seed+101,layers[2])
    layers[2].lifecycle,layers[2].lifecycleU=state.lifecycle,state.lifecycleU
    layers[2].formationAlpha,layers[2].erosion,layers[2].fragmentation=state.formationAlpha,state.erosion,state.fragmentation
    local um=layerMotion("upper");layers[2].relativeAdvectX,layers[2].relativeAdvectZ=um.x,um.z
    layers[2].shearAngle,layers[2].speedFactor=um.angle,um.speed
  end
  -- Low scud remains briefly after the wind/humidity threshold is crossed.
  if frontsClouds and state._lowCoverage>.001 then
    -- Scud bridges the storm base into the existing fog/mist field. More fog
    -- lowers the torn fragments and thickens their coverage, but the layer is
    -- still part of this ONE cloud architecture and disappears with it.
    local scudBase,scudTop=deckBand("scud")
    local scudDepth=scudTop-scudBase
    local lowBase=scudBase-10*fogCoupling-4*state._lowCoverage
    local lowTop=lowBase+scudDepth+5*humidity
    n=n+1;state.low="scud";setLayer(n,"scud",lowBase,lowTop,
      state._lowCoverage,.38+.10*fogCoupling,.32+.10*fogCoupling,.74)
    C.profileInto("stratus",{shear=wind,wind=wind,humidity=humidity,decay=state.decay,lifecycleU=state._lifePhase,precipPotential=precip},state.seed+211,layers[n])
    layers[n].name="scud";layers[n].subtype="fractus";layers[n].groundCoupling=fogCoupling
    layers[n].lifecycle,layers[n].lifecycleU=state.lifecycle,state.lifecycleU
    layers[n].formationAlpha,layers[n].erosion,layers[n].fragmentation=state.formationAlpha,state.erosion,state.fragmentation
    local lm=layerMotion("low");layers[n].relativeAdvectX,layers[n].relativeAdvectZ=lm.x,lm.z
    layers[n].shearAngle,layers[n].speedFactor=lm.angle,lm.speed
  end
  for i=n+1,3 do for k in pairs(layers[i]) do layers[i][k]=nil end end
  state.layerCount=n;state.opticalDepth=layers[1].opticalDepth
  state.underside=clamp(.10+precip*.36+storm*.34,0,.92);state.edgeSoftness=layers[1].edgeSoftness
  state.flashAge=state.flashAge+dt
  state.internalFlash=lightningCloudEnvelope(state.flashAge,state.flashSerial,state.flashClass,state.flashPower)
  state.serial=state.serial+1
  return state
end
-- A sheet event has a world-space centre in the actual cloud deck.  Preserve
-- the class/centre across redraws; do not invent a camera-centred white card.
-- The optional index differentiates members of a simultaneous strike cluster.
function C.observeLightning(serial,power,class,worldX,worldZ,boltIndex)
  serial=tonumber(serial) or 0
  boltIndex=tonumber(boltIndex) or 1
  -- WorldLightning.strikeBurst allocates up to four independently classified
  -- bolts with ONE scheduler serial before the next cloud render. If a sheet
  -- happens to be bolt #1/#2, a later ground member used to replace its class
  -- before any frame could show its actual cloud-local patch. Let the first
  -- sheet with a VALID world source own this burst's short cloud illumination;
  -- ordinary bolts keep their own immutable geometry, light and audio records.
  -- A new serial still replaces the old flash, and an unlocated sheet cannot
  -- hide a later legitimate ground member or create camera-attached light.
  if serial==state.flashSerial and state.flashClass=="sheet"
     and state.flashX and state.flashZ then return end
  if serial~=state.flashSerial or boltIndex~=(state.flashBoltIndex or 1) then
    state.flashSerial=serial;state.flashBoltIndex=boltIndex
    state.flashAge=0;state.flashPower=clamp(power or 1,0,2)
    state.flashClass=class or "intracloud"
    state.flashX=tonumber(worldX);state.flashZ=tonumber(worldZ)
  end
end

-- Reused by all cloud render paths.  A sheet with no reliable world-space
-- centre fails dark rather than reverting to a screen-wide white flash.
function C.sheetPulse()
  if state.flashClass~="sheet" or not state.flashX or not state.flashZ then return nil end
  local amount=C.internalFlash()
  if amount<=.001 then return nil end
  return state.flashX,state.flashZ,130,clamp(amount,0,1)
end

-- Every real 3D strike already has a world-space cloud source. Expose one
-- bounded illumination patch for ALL strike classes so intracloud/cloud-to-
-- cloud/ground-source flashes brighten the density they actually originate in
-- instead of washing the entire cloud bank. `sheetPulse()` remains as the
-- compatibility API for sheet-only callers.
function C.cloudPulse()
  if not state.flashX or not state.flashZ then return nil end
  local amount=C.internalFlash()
  if amount<=.001 then return nil end
  local cls=tostring(state.flashClass or "intracloud")
  local radius=96
  if cls=="sheet" then radius=130
  elseif cls=="cloud_to_cloud" then radius=148
  elseif cls=="intracloud" then radius=92
  elseif cls=="branched_ground" then radius=88
  elseif cls=="large_fork" then radius=108
  elseif cls=="ground" then radius=78 end
  return state.flashX,state.flashZ,radius,clamp(amount,0,1),cls
end
-- The sheet patch and ordinary cloud-volume glow must obey the SAME player
-- flash-brightness and lightning-OFF controls as the 2D draw pass and 3D
-- terrain/cloud light volumes. This changes illumination only, never the
-- scheduler, world source, visible bolt geometry or thunder event. Resolve
-- settings only during a live half-second pulse, not for every clear frame.
local function visibleFlashScale()
  local scale=1
  local S=cached("Settings")
  if S then
    if S.get then
      local good,mode=pcall(S.get,"lightning")
      if good and mode=="off" then return 0 end
    end
    if S.lightningFlashScale then
      local good,value=pcall(S.lightningFlashScale)
      if good and tonumber(value) then scale=clamp(value,0,2) end
    end
  end
  if scale<=0 then return 0 end
  local Cfg=cached("Config")
  if Cfg and Cfg.visual then
    local good,enabled=pcall(Cfg.visual,"lightning")
    if good and enabled==false then return 0 end
  end
  return scale
end
function C.internalFlash()
  local e=lightningCloudEnvelope(state.flashAge,state.flashSerial,state.flashClass,state.flashPower)
  if e<=0 then state.internalFlash=0;return 0 end
  local brightness=clamp(e*visibleFlashScale(),0,1.4)
  state.internalFlash=brightness
  return brightness
end
function C.reset()
  suspended=nil
  -- Preserve table identities because render/debug consumers may retain these
  -- references, but erase all Front-only morphology, lifecycle and motion.
  for i=1,#layers do for k in pairs(layers[i]) do layers[i][k]=nil end end
  for k in pairs(state) do if k~="layers" then state[k]=nil end end
  state.primary="cumulus";state.family="cumulus";state.subtype="humilis"
  state.secondary=nil;state.low=nil;state.layers=layers
  state.opticalDepth=.2;state.underside=.15;state.edgeSoftness=.65
  state.internalFlash=0;state.flashSerial=0;state.flashAge=9;state.serial=0
  state.cloudID=1;state.seed=1;state.modifierMask=0;state.patternMask=0
  state.lifecycle="mature";state.lifecycleU=.55;state.growth=1;state.decay=0
  state.formationAlpha=1;state.organization=1;state.maturity=1
  state.erosion=0;state.fragmentation=0;state.mergeBias=0;state.splitBias=0
  state.frontCloudArchitecture=false;state._upperCoverage=0;state._lowCoverage=0
  local q=LEGACY_DECK_BANDS.cumulus
  setLayer(1,"cumulus",q[1],q[2],.55,.45,.2,.65)
  layers[1].subtype="humilis";layers[1].relativeAdvectX=0;layers[1].relativeAdvectZ=0
  layers[1].shearAngle=0;layers[1].speedFactor=1
  for i=2,#layers do for k in pairs(layers[i]) do layers[i][k]=nil end end
  state.layerCount=1
  return state
end
function C.peek() return state end
function C.layers() return layers,state.layerCount or 1 end
function C.primary() return state.primary end
function C.describe() local names={};for i=1,state.layerCount or 1 do names[#names+1]=layers[i].name end;return table.concat(names,"+") end
return C
