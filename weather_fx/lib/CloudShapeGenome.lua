local V = ...

-- V94 UNIQUE CLOUD MORPHOLOGY.
--
-- This module is intentionally NOT a cloud manager. It owns no world update,
-- renderer, weather authority, camera state or persistent simulation table.
-- It is a pure deterministic codec from an existing persistent cloud identity
-- into a compact structural genome. Full render geometry is reconstructed by
-- CinematicAtmos from the same genome whenever the descriptor streams back in.
--
-- Research basis: Weather FX Research V69 1976-2009/2047-2053. A cloud family
-- defines a constrained phenotype distribution, never a prefab silhouette.
local G = {}

local floor,abs,sin,cos,sqrt,min,max = math.floor,math.abs,math.sin,math.cos,math.sqrt,math.min,math.max
local PI2=math.pi*2
local GOLD=.6180339887498949
local SILVER=.4142135623730950

local function clamp(v,a,b) if v<a then return a elseif v>b then return b end return v end
local function fract(v) return v-floor(v) end
local function hash(x,z,s)
  return fract(sin((tonumber(x) or 0)*127.1+(tonumber(z) or 0)*311.7+(tonumber(s) or 0)*74.7)*43758.5453123)
end
local function seq(ix,iz,seed,salt)
  -- A hashed term prevents visible lattice arithmetic; a low-discrepancy term
  -- spreads important phenotype axes so neighbouring cells do not cluster into
  -- the same tower/lobe arrangement by chance.
  return fract(hash(ix,iz,(seed or 0)+(salt or 0)) + fract(ix*GOLD+iz*SILVER+(salt or 0)*.137503))
end
local function signed(v) return v*2-1 end
local function mix(a,b,t) return a+(b-a)*t end
local function smooth(t) t=clamp(t,0,1);return t*t*(3-2*t) end

-- Flat packed mass layout: x,z,radius,height,density,shear for five possible
-- major structures. Keeping this numeric avoids a tree of heavyweight objects.
local STRIDE=6
local MX,MZ,MR,MH,MD,MS=1,2,3,4,5,6
local function mi(i,f) return (i-1)*STRIDE+f end
local function mget(g,i,f) return g.masses[mi(i,f)] or 0 end

local function rawGenome(ix,iz,formation,attempt,out)
  local g=out or {};local masses=g.masses or {};g.masses=masses
  ix,iz=tonumber(ix) or 0,tonumber(iz) or 0
  formation=tonumber(formation) or 1;attempt=tonumber(attempt) or 0
  local aseed=formation*977+attempt*7919
  g.ix,g.iz,g.formationSeed,g.attempt=ix,iz,formation,attempt
  g.structuralSeed=hash(ix,iz,aseed+11)
  g.erosionSeed=hash(ix,iz,aseed+23)
  g.mergeSeed=hash(ix,iz,aseed+37)
  g.fragmentationSeed=hash(ix,iz,aseed+53)

  g.width=.78+.48*seq(ix,iz,aseed,101)
  g.height=.76+.54*seq(ix,iz,aseed,103)
  g.depth=.76+.50*seq(ix,iz,aseed,107)
  g.axis=signed(seq(ix,iz,aseed,109))*.38
  g.verticalSkew=signed(seq(ix,iz,aseed,113))*.18
  g.lateralSkew=signed(seq(ix,iz,aseed,127))*.24
  g.longitudinalSkew=signed(seq(ix,iz,aseed,131))*.22
  g.comX=signed(seq(ix,iz,aseed,137))*.18
  g.comY=signed(seq(ix,iz,aseed,139))*.10
  g.comZ=signed(seq(ix,iz,aseed,149))*.17
  g.baseSlope=signed(seq(ix,iz,aseed,151))*.055
  g.topBias=signed(seq(ix,iz,aseed,157))*.16
  g.asymmetry=.18+.72*seq(ix,iz,aseed,163)
  -- Scrambled 7x7 low-discrepancy neighbourhood strata.  This is NOT a shape
  -- library: it only spreads major phenotype axes so nearby world IDs are less
  -- likely to collapse into the same visible construction.  Each world block
  -- receives a different deterministic scramble, preventing a repeating 7x7
  -- visual pattern while keeping camera/stream/order independence.
  local block=7
  local bx,bz=floor(ix/block),floor(iz/block)
  local lx,lz=ix-bx*block,iz-bz*block
  local localIndex=lx+lz*block
  local scramble=hash(bx,bz,aseed+347)
  local stratum=fract((localIndex+scramble)/49)
  local localA=fract(stratum*13*GOLD+hash(bx,bz,aseed+349))
  local localB=fract(stratum*17*SILVER+hash(bx,bz,aseed+353))
  g.localStratum,g.localA,g.localB=stratum,localA,localB
  -- Two tiny coprime world-space anti-collision strata.  They never select a
  -- complete cloud shape; they only spread motif/count choices.  Because the
  -- rest of the genome remains continuously hashed/scrambled, these classes do
  -- not create a repeating prefab grid, but immediate neighbours cannot all
  -- land on the same discrete structural counts by chance.
  g.localClassA=((ix+2*iz)%5+5)%5
  g.localClassB=((3*ix+iz)%7+7)%7
  g.massCountCode=fract(seq(ix,iz,aseed,167)*.63+localA*.77)
  g.baseComplexity=fract(seq(ix,iz,aseed,173)*.59+localB*.83)
  g.branchCode=fract(seq(ix,iz,aseed,179)*.61+localA*.47+localB*.31)
  g.waveCode=fract(seq(ix,iz,aseed,181)*.71+localB*.41)
  g.cellCode=fract(seq(ix,iz,aseed,191)*.67+localA*.53)
  g.gapCode=fract(seq(ix,iz,aseed,193)*.57+localA*.29+localB*.61)
  g.towerLean=signed(seq(ix,iz,aseed,197))*.24
  g.anvilBias=signed(seq(ix,iz,aseed,199))*.44
  g.anvilSpread=.72+.70*seq(ix,iz,aseed,211)
  g.hookBias=signed(seq(ix,iz,aseed,223))*.34
  g.forkBias=.15+.70*seq(ix,iz,aseed,227)
  g.waveAmplitude=.04+.16*seq(ix,iz,aseed,229)
  g.waveLength=.62+1.30*seq(ix,iz,aseed,233)
  g.holeX=signed(seq(ix,iz,aseed,239))*.36
  g.holeZ=signed(seq(ix,iz,aseed,241))*.34
  g.holeRadius=.12+.24*seq(ix,iz,aseed,251)
  g.holeEccentric=.55+.85*seq(ix,iz,aseed,257)
  g.edgeRough=.16+.72*seq(ix,iz,aseed,263)
  g.edgeSoft=.28+.64*seq(ix,iz,aseed,269)
  g.fragmentation=.12+.78*seq(ix,iz,aseed,271)
  g.wisp=.08+.72*seq(ix,iz,aseed,277)
  g.indent=.08+.66*seq(ix,iz,aseed,281)
  g.torn=.06+.70*seq(ix,iz,aseed,283)
  g.permutation=floor(seq(ix,iz,aseed,293)*19)

  local dominant=1;local dominantH=-1
  for i=1,5 do
    local angle=PI2*fract(seq(ix,iz,aseed,307+i*13)+i*.381966)
    local radial=(i==1) and (.04+.18*seq(ix,iz,aseed,311+i*17)) or (.16+.48*seq(ix,iz,aseed,313+i*17))
    local mx=cos(angle)*radial+g.comX*.62
    local mz=sin(angle)*radial+g.comZ*.62
    -- Prevent a regular ring: each child is correlated toward the prior mass,
    -- so clusters have shoulders/branches rather than independent scatter.
    if i>1 then
      mx=mx*.72+mget(g,i-1,MX)*.28
      mz=mz*.72+mget(g,i-1,MZ)*.28
    end
    local r=.20+.28*seq(ix,iz,aseed,317+i*19)
    local h=.42+.86*seq(ix,iz,aseed,331+i*19)
    local d=.52+.44*seq(ix,iz,aseed,337+i*19)
    local sh=signed(seq(ix,iz,aseed,347+i*19))*.34
    masses[mi(i,MX)],masses[mi(i,MZ)],masses[mi(i,MR)]=mx,mz,r
    masses[mi(i,MH)],masses[mi(i,MD)],masses[mi(i,MS)]=h,d,sh
    if h*d>dominantH then dominantH=h*d;dominant=i end
  end
  for i=5*STRIDE+1,#masses do masses[i]=nil end
  g.dominant=dominant
  return g
end

local function canonicalMassCount(g)
  return 2+floor(clamp(g.massCountCode or 0,0,.9999)*4) -- 2..5
end

local function latentDistance(a,b)
  local d=0
  d=d+abs(a.width-b.width)/.48+abs(a.height-b.height)/.54+abs(a.depth-b.depth)/.50
  d=d+abs(a.asymmetry-b.asymmetry)/.72+abs(a.massCountCode-b.massCountCode)
  local n=canonicalMassCount(a)
  if n~=canonicalMassCount(b) then d=d+1.2 end
  for i=1,min(n,canonicalMassCount(b)) do
    local ar=sqrt(mget(a,i,MX)^2+mget(a,i,MZ)^2)
    local br=sqrt(mget(b,i,MX)^2+mget(b,i,MZ)^2)
    d=d+abs(ar-br)+abs(mget(a,i,MR)-mget(b,i,MR))+.45*abs(mget(a,i,MH)-mget(b,i,MH))
  end
  return d/(5+min(n,canonicalMassCount(b))*1.45)
end

local function cheapNeighborDistance(g,nx,nz,formation)
  -- Seven scalar phenotype axes are enough to reject an obvious local collision;
  -- do NOT construct a neighbour genome/mass graph just for this precheck.
  local seed=(tonumber(formation) or 1)*977
  local width=.78+.48*seq(nx,nz,seed,101)
  local height=.76+.54*seq(nx,nz,seed,103)
  local depth=.76+.50*seq(nx,nz,seed,107)
  local count=seq(nx,nz,seed,167)
  local branch=seq(nx,nz,seed,179)
  local d=abs((g.width or 1)-width)/.48+abs((g.height or 1)-height)/.54+abs((g.depth or 1)-depth)/.50
  d=d+abs((g.massCountCode or .5)-count)+.72*abs((g.branchCode or .5)-branch)
  return d/4.72
end

local BIRTH_NEIGHBOR_DIRS={{1,0},{-1,0},{0,1},{0,-1}}
local CB_CORE_ANCHOR_T={[1]=0,[5]=.34,[9]=.72,[11]=1}
local CB_CORE_SHELL_T={[2]=.09,[3]=.17,[4]=.25,[6]=.43,[7]=.53,[8]=.63,[10]=.86}

function G.derive(ix,iz,formation,out)
  local g=rawGenome(ix,iz,formation,0,out)
  -- Deterministic local birth rejection. Only a compact five-scalar neighbour
  -- fingerprint is sampled here; full neighbour genomes would multiply cold
  -- creation cost while adding no useful rejection signal. Camera visibility,
  -- draw order and mutable history remain absent. Retry count is hard bounded.
  local dirs=BIRTH_NEIGHBOR_DIRS
  local attempt=0
  while attempt<4 do
    local tooClose=false
    for i=1,#dirs do
      if cheapNeighborDistance(g,(tonumber(ix) or 0)+dirs[i][1],(tonumber(iz) or 0)+dirs[i][2],formation)<.105 then tooClose=true;break end
    end
    if not tooClose then break end
    attempt=attempt+1;rawGenome(ix,iz,formation,attempt,g)
  end
  g.rejectionAttempts=attempt
  return g
end

local function familyMassCount(g,family,subtype)
  local u=fract(clamp(g.massCountCode or 0,0,.9999)+(g.localClassB or 0)*GOLD*.37)
  if family=="cumulus" then
    if subtype=="humilis" then return 1+floor(u*5) end
    if subtype=="mediocris" then return 1+floor(u*4) end
    if subtype=="congestus" then return 2+floor(u*4) end
    return 2+floor(u*4)
  elseif family=="cumulonimbus" then return 2+floor(u*3)
  elseif family=="cirrus" then return 1+floor(u*4)
  elseif family=="cirrocumulus" then
    -- High cloudlets are organized into a few complete morphological elements,
    -- not one mass per far-LOD bead. This keeps the same 19-slot catalogue while
    -- preserving tuft/lens/turret structure at distance.
    if subtype=="floccus" then return 1+floor(u*2) end
    if subtype=="lenticularis" then return 1+floor(u*3) end
    if subtype=="castellanus" then return 2+floor(u*2) end
    return 2+floor(u*3)
  elseif family=="stratocumulus" or family=="altocumulus" then return 2+floor(u*4)
  elseif family=="stratus" or family=="altostratus" or family=="nimbostratus" or family=="cirrostratus" then return 2+floor(u*3) end
  return canonicalMassCount(g)
end
G.familyMassCount=familyMassCount

local function protectedStormIndex(k,mods,subtype)
  local function has(bit) return floor((tonumber(mods) or 0)/bit)%2>=1 end
  if has(8) or has(4096) then if k==2 or k==4 or k==6 then return true end end -- pannus/scud
  if has(1024) and (k==11 or (subtype=="calvus" and k==15)) then return true end
  if has(2) and k==18 then return true end
  if has(4) and k==19 then return true end
  if has(1) and subtype~="calvus" and k>=15 then return true end
  if has(64) and k>=12 then return true end
  if (has(32) or has(16)) and k>=12 and k<=14 then return true end
  if has(256) and k>=7 and k<=10 then return true end
  if has(2048) and k>=12 then return true end
  if (has(512) or has(262144)) and subtype~="calvus" and k>=15 and k<=17 then return true end
  if has(128) and k>=8 and k<=10 then return true end
  return false
end

-- Bounded V94 individuality for StormCell-owned accessories. Ownership, slot
-- count and attachment still come from CinematicAtmos/StormCell; this function
-- only deforms the already-authoritative local accessory geometry using the
-- same persistent cloud genome. The result therefore cannot become a second
-- wall/shelf/mammatus system and cannot wake a second weather authority.
function G.remapStormAccessory(g,subtype,k,along,y,cross,hw,hh,alpha,mods,u,v,w)
  if not g then return along,y,cross,hw,hh,alpha end
  subtype=tostring(subtype or "standard");k=floor(tonumber(k) or 1)
  mods=floor(tonumber(mods) or 0);u=tonumber(u) or .5;v=tonumber(v) or .5;w=tonumber(w) or .5
  local function has(bit) return floor(mods/bit)%2>=1 end
  local dm=clamp(tonumber(g.dominant) or 1,1,5)
  local dx,dz=mget(g,dm,MX),mget(g,dm,MZ)
  local asym=tonumber(g.asymmetry) or .5
  local rough=tonumber(g.edgeRough) or .4
  local torn=tonumber(g.torn) or .3
  local branch=tonumber(g.branchCode) or .4
  local wave=tonumber(g.waveCode) or .4
  local lean=tonumber(g.towerLean) or 0
  local bias=tonumber(g.anvilBias) or 0
  local spread=tonumber(g.anvilSpread) or 1
  local frag=tonumber(g.fragmentation) or .3
  local jx=signed(hash(g.ix,g.iz,1703+k*29+(g.attempt or 0)*131))
  local jz=signed(hash(g.ix,g.iz,1721+k*31+(g.attempt or 0)*137))
  local jy=signed(hash(g.ix,g.iz,1741+k*37+(g.attempt or 0)*139))

  -- Pannus/scud: preserve the caller's low storm-base attachment but break the
  -- repeated three-fragment row with unequal outward drift, height and tearing.
  if (has(8) or has(4096)) and (k==2 or k==4 or k==6) then
    local q=(k==2 and -1) or (k==4 and 0) or 1
    local fan=.78+.40*asym
    along=along+q*.10*(fan-1)+jx*(.045+.045*torn)
    cross=cross+jz*(.065+.055*frag)+q*.025*lean
    y=y+jy*.045-.025*abs(q)*(rough-.4)
    hw=hw*(.82+.30*fract(branch+k*.173));hh=hh*(.78+.34*fract(wave+k*.211))
    alpha=alpha*(.72+.28*fract(g.gapCode+k*.149))
  end

  -- Overshooting tops follow the individual's dominant updraft rather than a
  -- universal centered bubble. Keep offsets small enough to remain attached.
  if has(1024) and (k==11 or (subtype=="calvus" and k==15)) then
    along=along+dx*.16+lean*.10+jx*.025;cross=cross+dz*.16+jz*.025
    y=y+jy*.055+(mget(g,dm,MH)-.5)*.07
    hw=hw*(.84+.30*fract(branch+.17));hh=hh*(.88+.32*fract(asym+.31));alpha=alpha*(.90+.10*w)
  end

  -- Pileus stays tower-owned but may be off-centre, partial and differently
  -- curved/thick rather than the same perfect dome on every storm.
  if has(2) and k==18 then
    along=along+dx*.18+lean*.12+jx*.035;cross=cross+dz*.18+jz*.035
    y=y+jy*.035
    hw=hw*(.80+.34*fract(g.baseComplexity+.27));hh=hh*(.72+.50*fract(rough+.13))
    alpha=alpha*(.68+.32*fract(branch+.59))
  end

  -- Velum remains the caller-owned broad veil; structural asymmetry varies its
  -- segment overlap and slight vertical waviness without turning it into cirrus.
  if has(4) and k==19 then
    along=along+bias*.035+jx*.025;cross=cross+jz*.020;y=y+jy*.020
    hw=hw*(.88+.22*fract(asym+.41));hh=hh*(.82+.30*fract(wave+.37));alpha=alpha*(.82+.18*w)
  end

  -- Mammatus pouches remain attached to the same anvil samples, but pouch
  -- spacing, depth, elongation, clustering and partial strength inherit the
  -- storm genome. No repeated five-sphere field and no extra puff is created.
  if has(1) and subtype~="calvus" and k>=15 then
    local q=k-17
    local cluster=.72+.44*fract(g.cellCode+.19)
    along=along+q*.055*(cluster-1)+jx*.040+bias*.030
    cross=cross+jz*(.045+.035*asym)+((k%2==0) and 1 or -1)*.020*lean
    y=y-jy*.030-.030*fract(g.gapCode+k*.113)
    hw=hw*(.72+.42*fract(branch+k*.167));hh=hh*(.76+.52*fract(rough+k*.137))
    alpha=alpha*(.62+.38*fract(g.fragmentation+k*.197))
  end

  -- Detached roll: retain one horizontal coherent tube, but vary curvature,
  -- thickness and weak/broken intervals so it cannot resolve into a repeated
  -- perfect cylinder. Alpha never falls low enough to erase ownership cues.
  if has(64) and subtype~="calvus" and k>=12 then
    local t=(k-12)/7
    local bend=sin((t*(1.0+.65*wave)+branch)*PI2)*(.020+.055*rough)
    along=along+jx*.030+bias*(t-.5)*.055;cross=cross+bend+jz*.018
    y=y+sin((t+.17*asym)*PI2)*(.008+.022*frag)+jy*.010
    hw=hw*(.86+.22*fract(branch+k*.071));hh=hh*(.78+.34*fract(wave+k*.109))
    alpha=alpha*(.74+.26*fract(g.gapCode+k*.151))
  end

  -- Shelf: preserve its outflow-relative wedge but vary leading-edge curvature,
  -- depth/raggedness and the central shoulder. This remains exactly the three
  -- pre-existing shelf slots owned by the Front descriptor.
  if (has(32) or has(16)) and k>=12 and k<=14 then
    local q=k-13
    along=along+q*.030*(asym-.5)+jx*.022
    cross=cross+((q==0) and 1 or -1)*bias*.025+jz*.025
    y=y+q*lean*.020+jy*.025
    hw=hw*(.86+.24*fract(branch+k*.101));hh=hh*(.82+.30*fract(rough+k*.131))
    alpha=alpha*(.84+.16*fract(g.cellCode+k*.157))
  end

  -- Flanking line keeps the existing stair-step maturity ordering while each
  -- tower receives a different width/spacing/height progression from history.
  if has(256) and k>=7 and k<=10 then
    local q=k-7
    local prog=q/3
    along=along-q*.025*(asym-.5)+jx*.020;cross=cross+jz*.035
    y=y+jy*.030+(1-prog)*.035*(branch-.5)
    hw=hw*(.84+.28*fract(g.baseComplexity+k*.143));hh=hh*(.84+.30*fract(g.massCountCode+k*.181))
    alpha=alpha*(.86+.14*w)
  end

  -- Back-sheared anvil keeps the same owner/upwind direction but its reach and
  -- curvature are individual, retaining storm history under persistent shear.
  if has(2048) and k>=12 and k<=19 then
    local t=(k-12)/7
    along=along-bias*(.025+.060*(1-t))*spread+lean*.018*(1-t)
    cross=cross+jz*.020+sin((t+branch)*PI2)*.018*asym
    y=y+jy*.018
  end

  -- Inflow bands remain storm-relative feeding features but avoid three equal
  -- bars by varying spacing, taper and vertical offset.
  if (has(512) or has(262144)) and subtype~="calvus" and k>=15 and k<=17 then
    local q=k-15
    along=along-q*.035*(.6+asym)+jx*.025;cross=cross+jz*.030+q*lean*.018;y=y+jy*.020
    hw=hw*(.84+.26*fract(branch+k*.117));hh=hh*(.80+.32*fract(wave+k*.149));alpha=alpha*(.82+.18*w)
  end

  -- Wall cloud stays localized beneath the StormCell inflow/updraft region. A
  -- persistent left/right bias and unequal lower lobes stop the universal
  -- symmetric three-puff lowering without ever turning it into a funnel.
  if has(128) and k>=8 and k<=10 then
    local q=k-9
    along=along+dx*.08+q*.028*(asym-.5)+jx*.020
    cross=cross+dz*.08+jz*.025+bias*.018
    y=y+jy*.025-((k==10) and .025*fract(g.gapCode+.3) or 0)
    hw=hw*(.84+.28*fract(g.cellCode+k*.163));hh=hh*(.84+.30*fract(rough+k*.127));alpha=alpha*(.86+.14*w)
  end
  return along,y,cross,hw,hh,alpha
end

-- Return a family-specific structural sample. The function replaces the base
-- topology, not merely its texture/noise. Existing severe-storm accessories are
-- protected because they already have StormCell-relative ownership in the caller.
function G.remapPuff(g,family,subtype,k,along,y,cross,hw,hh,alpha,mods,pats,role,u,v,w,s498Trial)
  if not g then return along,y,cross,hw,hh,alpha end
  family=tostring(family or "cumulus");subtype=tostring(subtype or "standard")
  k=floor(tonumber(k) or 1);u=tonumber(u) or .5;v=tonumber(v) or .5;w=tonumber(w) or .5
  if family=="cumulonimbus" and protectedStormIndex(k,mods,subtype) then return along,y,cross,hw,hh,alpha end

  local n=familyMassCount(g,family,subtype)
  -- The raw genome owns five candidate masses, but a family grammar may use
  -- only the first 1..4. Resolve dominance INSIDE that active set. Otherwise a
  -- one-mass humilis/mediocris can inherit a raw dominant index such as 3 or 5,
  -- causing its only active tower to be treated as secondary and late samples
  -- to fall through onto an inactive mass at the crown.
  local activeDominant=1;local activeScore=-1
  for ai=1,n do local sc=mget(g,ai,MH)*mget(g,ai,MD);if sc>activeScore then activeScore,activeDominant=sc,ai end end
  local shifted=(k-1+(g.permutation or 0))%19
  local mi0=(shifted%n)+1
  local mx,mz=mget(g,mi0,MX),mget(g,mi0,MZ)
  local mr,mh,md=mget(g,mi0,MR),mget(g,mi0,MH),mget(g,mi0,MD)
  local jitterX=signed(hash(g.ix,g.iz,401+k*17+g.attempt*101))
  local jitterZ=signed(hash(g.ix,g.iz,409+k*19+g.attempt*103))
  local jitterY=signed(hash(g.ix,g.iz,419+k*23+g.attempt*107))

  if family=="cumulus" then
    -- V94 visible-topology pass: shallow cumulus used to converge because every
    -- individual carried the same 3..5-puff support shelf.  The condensation
    -- level remains flat, but the NUMBER and spacing of persistent support
    -- centres now varies by subtype/genome.  This is structural variation, not
    -- opacity/noise dressing, and still uses the exact same 19-slot budget.
    local spatialPhase=fract((g.ix or 0)*GOLD+(g.iz or 0)*SILVER)
    local morphPhase=fract((g.ix or 0)*.7548776662466927+(g.iz or 0)*.5698402909980532)
    -- Low-discrepancy STRUCTURAL mode, not a prefab selector. Nearby cells are
    -- deliberately spread across different tower-budget / shoulder / vertical
    -- profiles, while all continuous genome values still shape the result.
    local structureClass=((g.localClassA or 0)*2+(g.localClassB or 0)*3)%7
    local growthProfile=((g.localClassA or 0)*3+(g.localClassB or 0)*2)%5
    local baseU=fract((g.baseComplexity or 0)*.61+spatialPhase*.89+(g.structuralSeed or 0)*.17)
    local baseCount
    if subtype=="humilis" then baseCount=2+((floor(baseU*4)+(g.localClassA or 0))%4)      -- 2..5
    elseif subtype=="mediocris" then baseCount=2+((floor(baseU*5)+(g.localClassA or 0))%5) -- 2..6
    else baseCount=3+((floor(baseU*3)+(g.localClassA or 0))%3) end                       -- 3..5
    local vert=(subtype=="humilis" and .78) or (subtype=="mediocris" and 1.38) or (subtype=="congestus" and 2.18) or .88
    local baseSpread=(.90+.64*fract((g.cellCode or 0)*.53+(g.asymmetry or 0)*.31+(g.structuralSeed or 0)*.17+spatialPhase*.83))
      *(.88+.045*(structureClass%6))
    local gapTheta=PI2*fract((g.gapCode or 0)*.51+(g.fragmentationSeed or 0)*.29+spatialPhase*.71)
    local gapStrength=.18+.70*(g.indent or .3)
    -- Ordinary cumulus may own several growth centres, but they must still read
    -- as one correlated condensation object unless lifecycle fragmentation has
    -- actually separated them. Clamp only extreme major-mass separation toward
    -- the dominant growth centre. Humilis is tightest; mediocris permits wider
    -- competing lobes; congestus retains the widest multi-tower organization.
    -- The limit itself is genome-owned, so this is not one shared silhouette.
    local massSepBase=(subtype=="humilis" and (n>1 and .24 or .15)) or (subtype=="mediocris" and (n>1 and .28 or .18)) or .20
    local massSepRange=(subtype=="humilis" and (n>1 and .10 or .06)) or (subtype=="mediocris" and (n>1 and .12 or .07)) or .08
    local massSepLimit=massSepBase+massSepRange*(g.baseComplexity or .5)
    -- V94 native cohesion calibration: major masses are authored in the genome
    -- around an already-offset COM and the shared phenotype adds COM again after
    -- family grammar.  Recentering only the ACTIVE cumulus mass cluster avoids
    -- a single base/turret being pushed to the edge of a 100+ world-unit span
    -- while preserving all relative mass angles/radii/asymmetry and the final
    -- genome COM. This is structural centre correction, not puff enlargement.
    local massCx,massCz=0,0
    for mm=1,n do massCx=massCx+mget(g,mm,MX);massCz=massCz+mget(g,mm,MZ) end
    massCx,massCz=massCx/max(1,n),massCz/max(1,n)
    local clusterScale=(subtype=="humilis" and (n>1 and .94 or .78)) or (subtype=="mediocris" and (n>1 and .96 or .84)) or .90
    local function centeredMass(m)
      return (mget(g,m,MX)-massCx)*clusterScale,(mget(g,m,MZ)-massCz)*clusterScale
    end
    local domX,domZ=centeredMass(activeDominant)
    local function cumulusMassPos(m)
      local x,z=centeredMass(m)
      if m~=activeDominant then
        local dx,dz=x-domX,z-domZ;local dist=sqrt(dx*dx+dz*dz)
        if dist>massSepLimit and dist>1e-5 then
          local t=massSepLimit/dist;x=domX+dx*t;z=domZ+dz*t
        end
      end
      return x,z
    end
    -- Unequal ownership is the key anti-prefab change. Each individual has the
    -- same bounded 19 samples, but those samples are distributed among its
    -- major masses according to persistent density/asymmetry. A one-dominant-
    -- tower cloud, two competing towers and a shallow multi-lobe heap therefore
    -- do not share one hidden tier skeleton.
    local upperCount=19-baseCount
    -- Reserve a small coherent chain for every growth centre, then give the
    -- dominant tower a larger share of the SAME fixed upper-lobe budget. This
    -- produces one continuous primary convective body with shorter secondary
    -- turrets instead of stretching two-lobe side towers across full height.
    local minPer=(upperCount>=n*2) and 2 or 1
    local extras=max(0,upperCount-minPer*n)
    -- With a single growth centre there are no side towers to receive the
    -- remainder. The old allocator still held back "sideExtra", so late puff
    -- slots fell through ownerInfo() and all reused the tower's final/top
    -- occurrence. That produced a large shoulder->crown gap followed by a pile
    -- of same-level cotton beads. Give the sole tower the complete fixed upper
    -- budget; multi-centre clouds retain the weighted distribution below.
    local domShare=.30+.075*(structureClass%5)+.10*(g.asymmetry or .5)
    local domExtra=(n<=1) and extras or min(extras,max(1,floor(extras*domShare+.5)))
    local sideExtra=extras-domExtra
    local sideN=max(1,n-1)
    local sideBase=(n>1) and floor(sideExtra/sideN) or 0
    local sideRem=(n>1) and (sideExtra-sideBase*sideN) or 0
    local sideRot=(n>1) and ((g.localClassB or 0)%sideN) or 0
    local orderRot=(g.localClassA or 0)%n
    local function sideRank(m)
      if n<=1 or m==activeDominant then return 0 end
      local r=((m-activeDominant-1)%n)+1
      r=((r-1-sideRot)%sideN)+1
      return r
    end
    local function towerCount(m)
      if m==activeDominant then return minPer+domExtra end
      local rank=sideRank(m)
      return minPer+sideBase+((rank>0 and rank<=sideRem) and 1 or 0)
    end
    local function ownerInfo(q)
      local acc=0
      for step=0,n-1 do
        local m=1+((step+orderRot)%n);local count=towerCount(m)
        if q<acc+count then return m,q-acc+1,count end
        acc=acc+count
      end
      local m=activeDominant;local count=towerCount(m)
      return m,count,count
    end
    if k<=baseCount then
      local q=k-1
      local m=(q==0) and activeDominant or (1+((q-1+floor((g.gapCode or 0)*n))%n))
      mx,mz=cumulusMassPos(m);mr=mget(g,m,MR)
      -- The condensation base stays meteorologically flat while its planform
      -- follows different major masses/shoulders. A persistent gap can weaken
      -- one support instead of every cloud owning the same five-puff shelf.
      -- For one/two-centre clouds, do not collapse all base samples onto one
      -- point.  Spread them around the owned mass in a persistent irregular fan;
      -- multi-centre clouds remain attached to their individual growth centres.
      -- Small-base-count individuals still need several supports, but the old
      -- fan could place the outer support 25-35 world units away before the
      -- descriptor span was applied. Keep a clearly irregular base without
      -- turning one condensation centre into a detached satellite lobe.
      local fan=(baseCount<=3) and ((q-(baseCount-1)*.5)*(.075+.070*(g.baseComplexity or .5))) or 0
      local fanBend=signed(fract((g.waveCode or 0)+q*.381966))*.042
      along=mx*(1.08+.34*baseSpread)+fan+jitterX*(.055+.050*(g.edgeRough or .4))
      cross=mz*(1.04+.30*baseSpread)+fanBend+jitterZ*(.095+.055*(g.asymmetry or .4))
      if subtype=="humilis" and n==1 and baseCount>=4 then
        -- A one-centre humilis with many condensation supports should not render
        -- those supports on top of each other. Lay them along a short irregular
        -- crescent owned by the same growth centre. This changes negative space
        -- and base silhouette without adding puffs or creating a symmetric row.
        local arcPhase=PI2*fract((g.localA or 0)*.63+(g.gapCode or 0)*.37)
        local arcT=(baseCount<=1) and 0 or (q/(baseCount-1)-.5)
        local arc=arcPhase+arcT*(.72+.42*(g.asymmetry or .5))
        local rr=.075+.035*abs(arcT)+.018*fract((g.localB or 0)+q*.381966)
        along=mx*(1.08+.34*baseSpread)+cos(arc)*rr+jitterX*.035
        cross=mz*(1.04+.30*baseSpread)+sin(arc)*rr+jitterZ*.040
      end
      -- Condensation bases may be irregular, but an ordinary cumulus base is one
      -- connected condensation object. Clamp only pathological support-centre
      -- excursions; angle, mass ownership and gap/weak-support identity remain.
      local baseRadius=((subtype=="humilis" and .18) or (subtype=="mediocris" and .20) or .23)+.060*(g.baseComplexity or .5)
      local br=sqrt(along*along+cross*cross)
      if br>baseRadius and br>1e-6 then local bt=baseRadius/br;along,cross=along*bt,cross*bt end
      y=-.36+(g.baseSlope or 0)*along+jitterY*.025
      hw=.23+.105*u+mr*(.11+.055*baseSpread);hh=.145+.058*v;alpha=.38+.17*w
      local weak=1+floor((g.gapCode or 0)*baseCount)
      if k==weak and (g.gapCode or 0)>.40 then alpha=alpha*(.30+.28*(g.indent or .3));hw=hw*(.70+.15*(g.edgeSoft or .4)) end
    else
      local q=k-baseCount-1
      local m,occurrence,total=ownerInfo(q)
      -- A growth centre with only one upper sample cannot depict a full tower.
      -- Treat it as an attached shoulder near condensation level; placing that
      -- lone lobe at 24% height produced a visible floating bead above the base.
      local loneT=(subtype=="humilis" and .07) or (subtype=="mediocris" and .09) or .11

      -- V94 native FPV/upward morphology closure: a dominant one-centre cloud
      -- must not spend its entire upper budget as one lobe per unique height.
      -- That mathematically smooth ladder is exactly what produced the visible
      -- pearl-necklace / stacked-bead tell in Yellow. Build CAULIFLOWER TIERS
      -- instead: several sibling lobes can share one growth level while their
      -- lateral arrangement, occupancy and curvature remain genome-owned. The
      -- same fixed 19 puff slots are reused; no draw-call or density increase.
      local tierCount=total
      local tier=max(0,occurrence-1)
      local tierSize,tierSlot=1,0
      local tiered=false
      if subtype=="congestus" and total>=5 and (m==activeDominant or n==1) then
        local desired
        if subtype=="humilis" then desired=2+((structureClass+growthProfile)%3)      -- 2..4 shallow billow levels
        elseif subtype=="mediocris" then desired=3+((structureClass+growthProfile)%3) -- 3..5 unequal levels
        else desired=4+((structureClass+growthProfile)%4) end                         -- 4..7 congestus levels
        tierCount=min(total,max(2,desired))
        -- Unequal genome-owned occupancy avoids replacing one repeated ladder
        -- with one repeated 2/3-lobe tier template. The monotonic warp keeps
        -- parent/child order intact while shifting how many siblings each
        -- growth level receives. No per-frame/global RNG is involved.
        local tierWarp=.90+.22*fract((g.branchCode or 0)*.61+(g.baseComplexity or 0)*.33+(g.localB or .5)*.29)
        local function tierOf(o)
          local uu=clamp((o-.5)/max(1,total),0,1)
          return min(tierCount-1,max(0,floor((uu^tierWarp)*tierCount)))
        end
        tier=tierOf(occurrence)
        local first,last=occurrence,occurrence
        while first>1 and tierOf(first-1)==tier do first=first-1 end
        while last<total and tierOf(last+1)==tier do last=last+1 end
        tierSize=max(1,last-first+1)
        tierSlot=occurrence-first
        tiered=tierSize>1
      end
      local rawT=(total<=1) and loneT or ((tierCount<=1) and 0 or tier/(tierCount-1))
      mx,mz=cumulusMassPos(m);mr,mh,md=mget(g,m,MR),mget(g,m,MH),mget(g,m,MD)
      local towerTop=vert*(.58+.52*mh)
      if m~=activeDominant then
        -- Secondary towers are real but usually terminate below the dominant
        -- updraft. Their own height/density controls stature; sparse two-lobe
        -- turrets no longer jump from shoulder straight to the cloud crown.
        towerTop=towerTop*(.46+.34*mh+.12*md)
        if total<=2 then towerTop=towerTop*.78 end
      end
      -- Humilis can have several broad shallow lobes without turning into
      -- vertically stacked mediocris; congestus retains strong tower chains.
      if subtype=="humilis" then towerTop=towerTop*(.72+.18*md) end
      -- Native upward views showed that a two- or three-sample tower could spend
      -- one lobe at its shoulder and the next at the mathematical full crown,
      -- leaving a sky gap even though the latent skeleton was connected. Limit
      -- vertical reach by the number of samples actually owned by THIS growth
      -- centre. More samples recover the full family height; sparse towers stay
      -- shorter rather than becoming pearl necklaces. The limit is structural
      -- centre placement, not renderer scaling, and is FPS/camera independent.
      local profileHeight=.88+.04*structureClass
      local verticalSamples=tiered and tierCount or total
      local familyTop
      if subtype=="humilis" then familyTop=((verticalSamples<=2 and .50) or (verticalSamples==3 and .68) or .78)*profileHeight
      elseif subtype=="mediocris" then familyTop=((verticalSamples<=2 and .58) or (verticalSamples==3 and .76) or .92)*profileHeight
      else familyTop=((verticalSamples<=2 and .66) or (verticalSamples==3 and .84) or .98)*profileHeight end
      familyTop=min(1.08,familyTop)
      local stepNorm=((subtype=="humilis" and .34) or (subtype=="mediocris" and .40) or .44)*(.90+.035*((structureClass+2)%7))
      local effectiveHeight=max(.18,towerTop*max(.76,tonumber(g.height) or 1))
      local sampleTop=(verticalSamples<=1) and (.18+.018*structureClass) or min(familyTop,((verticalSamples-1)*stepNorm)/effectiveHeight)
      local growthExp=({.68,.86,1.04,1.22,1.38})[growthProfile+1]+.055*(g.localB or .5)
      growthExp=growthExp*(.82+.38*morphPhase)
      local t=(rawT^growthExp)*sampleTop
      local lean=(g.towerLean or 0)*t+mget(g,m,MS)*.19*t
      -- Siblings on one cauliflower tier fan around their persistent parent
      -- instead of stacking on top of one another. Tier radius and arc width
      -- are shared by the siblings (correlated randomness), while the next tier
      -- may bend another direction. This produces one coherent tower history,
      -- not independently scattered puffs or a finite "three-ball" motif set.
      local tierSeed=hash(g.ix,g.iz,1709+tier*41+m*137+(g.attempt or 0)*19)
      local tierSeed2=hash(g.ix,g.iz,1723+tier*47+m*149+(g.attempt or 0)*23)
      local orbit
      local tierRadius=1
      if tiered then
        local tierPhase=fract((tier+1)*SILVER+m*.213+(g.waveCode or 0)+morphPhase*.37+tierSeed*.19)
        local tierAngle=PI2*tierPhase
        local arc=.52+1.22*tierSeed2
        local slotOffset=((tierSlot/max(1,tierSize-1))-.5)*arc
        orbit=tierAngle+slotOffset
        tierRadius=.76+.48*tierSeed
      else
        -- Preserve the proven non-tiered humilis/mediocris routing exactly.
        -- Cauliflower clustering is a congestus grammar, not a global rewrite.
        orbit=PI2*fract((q+1)*SILVER+m*.213+(g.waveCode or 0))
      end
      local shoulderProfile=.68+.11*((structureClass+1)%6)
      local shoulder=(.07+.16*mr)*shoulderProfile*(1-(.32+.035*(structureClass%4))*t)*tierRadius
      if tiered then shoulder=shoulder*(1+.08*min(3,tierSize-1)) end
      -- Growth-profile class changes WHERE mass sits with height, so rotation or
      -- mirroring cannot turn it into fake uniqueness. All profiles remain a
      -- continuous child chain around the same persistent parent updraft.
      local tt=clamp(t/max(.08,sampleTop),0,1)
      local radialProfile=1
      if growthProfile==0 then radialProfile=.66+1.02*sin(tt*math.pi)          -- broad middle shoulder
      elseif growthProfile==1 then radialProfile=1.46-.68*tt                 -- broad lower / tapered crown
      elseif growthProfile==2 then radialProfile=.58+.96*tt                  -- compact lower / flared crown
      elseif growthProfile==3 then radialProfile=.78+.44*sin(tt*PI2)         -- stepped S-like radial cadence
      else radialProfile=.86+.42*sin(tt*math.pi)^2 end                      -- soft double shoulder
      radialProfile=radialProfile*(.88+.24*fract(morphPhase+.31*tt))
      radialProfile=clamp(radialProfile,.52,1.64)
      local singleBulge=(n==1) and (sin(min(1,tt)*math.pi)*((subtype=="humilis" and .040 or .030)+.016*growthProfile)) or 0
      shoulder=shoulder*radialProfile
      local tierBend=tiered and ((.018+.050*(g.asymmetry or .5))*sin(clamp(rawT,0,1)*math.pi)) or 0
      local bendAngle=PI2*fract((g.branchCode or 0)*.73+m*.137+tierSeed2*.31+tier*.071)
      along=mx*(1.08+.34*baseSpread)+lean+cos(orbit)*(shoulder+singleBulge)+cos(bendAngle)*tierBend+jitterX*(.075-.020*t)
      cross=mz*(1.04+.30*baseSpread)+sin(orbit)*(shoulder+singleBulge)+sin(bendAngle)*tierBend+jitterZ*(.085-.022*t)
      -- Keep the first rising lobe attached to the condensation body without
      -- shortening the mature cloud.  A linear base->crown ladder left sparse
      -- mediocris/congestus with a large empty shoulder gap; use a correlated
      -- smooth growth curve that compresses only the EARLY rise and reaches the
      -- exact same family crown at t=1.  This changes structural centres, not
      -- puff count/opacity/renderer scale, and is fully genome deterministic.
      local anchorDrop=(subtype=="humilis" and .045) or (subtype=="mediocris" and .085) or .105
      local riseT=t*t*(3-2*t)
      y=(-.10-anchorDrop)+riseT*(towerTop+anchorDrop)+(g.topBias or 0)*riseT+jitterY*(tiered and .024 or .060)
      hw=.22+.11*u+mr*.13-.018*t;hh=.26+.14*v+.060*t;alpha=.33+.18*w
      if subtype=="humilis" and (g.gapCode or 0)>.82 then
        local weakUpper=floor(fract((g.fragmentationSeed or 0)+(g.gapCode or 0)*.73)*max(1,upperCount))
        if q==weakUpper then alpha=alpha*.18;hw=hw*.61;hh=hh*.72 end
      end
      -- Persistent negative space cuts through a sector of the upper growth,
      -- producing an actual notch/channel.  It is tied to the genome and mass
      -- topology, so camera/LOD/reconstruction cannot move it.
      local px=along-(g.comX or 0);local pz=cross-(g.comZ or 0)
      local pa=math.atan(pz,px);local da=abs(math.atan(sin(pa-gapTheta),cos(pa-gapTheta)))
      local gapWidth=.20+.30*(g.holeEccentric or 1)
      if da<gapWidth and t>.18 then
        local cut=smooth(1-da/gapWidth)
        -- Every individual owns a mild notch/channel; dry/fragment-prone
        -- genomes deepen it.  Low-gap clouds remain connected and soft rather
        -- than acquiring an artificial punched hole.
        local structural=.10+.54*(g.gapCode or 0)*gapStrength
        alpha=alpha*(1-structural*.74*cut);hw=hw*(1-structural*.30*cut)
      end
      if m==activeDominant then y=y+.12*t;hw=hw*1.08;hh=hh*1.09;alpha=math.min(.76,alpha*1.07)
      elseif subtype=="humilis" and n>1 then
        -- Multiple humilis growth centres stay shallow but do not share one
        -- perfectly level shoulder shelf. Secondary centres sit at unequal
        -- condensation depths, changing real vertical mass distribution while
        -- remaining visibly attached to the same fair-weather body.
        hh=hh*(.70+.05*((growthProfile+m)%3));y=y-(.105+.026*growthProfile)*(1-t)
      end
      -- A weak secondary growth centre can erode into a real notch/channel;
      -- this changes negative space rather than painting noise over a clone.
      if m~=activeDominant and md<(.61+.12*(g.gapCode or 0)) and t>.48 then
        alpha=alpha*(.42+.32*md);hw=hw*(.76+.18*md)
      end
    end
    if subtype=="fractus" then y=y*.48+jitterY*.18;hw=hw*.70;hh=hh*.70;alpha=alpha*.72 end
    if floor((tonumber(mods) or 0)/2)%2>=1 and k==18 then
      -- Pileus inherits the individual's dominant tower instead of snapping to
      -- one centered dome. Offset/width/curvature remain bounded and tower-owned.
      local dm=activeDominant
      along=mget(g,dm,MX)*.72+(g.towerLean or 0)*.28
      cross=mget(g,dm,MZ)*.72+mget(g,dm,MS)*.09
      y=vert*(.82+.18*mget(g,dm,MH))+.10+(g.topBias or 0)*.16
      hw=.36+.17*(g.asymmetry or .5);hh=.055+.035*v;alpha=.18+.10*w
    end

  elseif family=="cumulonimbus" then
    role=tostring(role or "core")
    local dm=activeDominant
    local dmx,dmz=mget(g,dm,MX),mget(g,dm,MZ)
    local stormPhase=signed(fract((g.localA or 0)*.73+(g.localB or 0)*.41+(g.structuralSeed or 0)*.29))
    local stormWave=fract((g.waveCode or 0)*.67+(g.branchCode or 0)*.43+(g.localA or 0)*.31)
    if k<=11 then
      if role=="core" then
        -- Eleven lower samples form one coherent 3-D tower skeleton. Four
        -- persistent anchors own the vertical spine; intermediate samples wrap
        -- that spine instead of reconstructing repeated horizontal shelves.
        local t=CB_CORE_ANCHOR_T[k]
        local shell=0
        if t==nil then
          t=CB_CORE_SHELL_T[k] or ((k-1)/10);shell=1
        end
        local height=(subtype=="calvus" and 1.40 or 1.72)*(.78+.34*mget(g,dm,MH))
        local twist=(t-.5)*(stormPhase*.16)+sin((t+stormWave)*PI2)*.045
        local side=(shell==1) and (((k%2)==0) and -1 or 1) or 0
        local shellR=(.055+.075*(g.asymmetry or .5))*(.55+.45*sin(t*(PI2*.5)))
        along=dmx*.55+(g.towerLean or 0)*t+cos((g.axis or 0)+twist)*side*shellR+jitterX*.035
        cross=dmz*.55+mget(g,dm,MS)*.12*t+sin((g.axis or 0)+twist)*side*shellR+jitterZ*.040
        y=-.43+t*height+jitterY*.045
        hw=.22+.09*u+.045*sin(t*(PI2*.5));hh=.30+.16*v+.10*t;alpha=.38+.18*w
      elseif role=="feeder" then
        local t=(k-1)/10
        local side=signed(fract((g.branchCode or 0)+k*.271+stormWave))
        along=dmx*.72+(t-.38)*(.38+.20*(g.asymmetry or .5))+side*.055+jitterX*.045
        cross=dmz*.72+side*(.10+.07*t)+jitterZ*.050
        y=-.35+t*(.86+.27*mget(g,dm,MH))+jitterY*.045
        hw=.23+.11*u;hh=.22+.12*v+.035*t;alpha=.31+.16*w
      else
        -- Staggered 4x3 turbulent lower shield. Slots 1..11 occupy three
        -- vertical rows (the last row has three samples), with persistent row
        -- and column phase so neighboring outflow descriptors cannot share a
        -- flat stencil. Same slots / same budget.
        local z=k-1;local row=floor(z/4);local col=z%4
        local cols=(row==2) and 3 or 4
        if row==2 and col>2 then col=2 end
        local c=(cols<=1) and 0 or (col/(cols-1)-.5)
        local stagger=((row%2)==0 and -.5 or .5)*(.075+.025*stormWave)
        local rowPhase=stormPhase*(row-1)*.055
        along=dmx*.62+c*(.74+.20*(g.anvilSpread or 1))+stagger+rowPhase+jitterX*.040
        cross=dmz*.62+(row-1)*(.17+.035*(g.asymmetry or .5))+c*stormPhase*.08+jitterZ*.045
        y=-.31+row*(.105+.030*stormWave)+abs(c)*.025+jitterY*.035
        hw=.27+.11*u;hh=.17+.075*v;alpha=.24+.14*w
      end
    else
      local uk=k-12
      local station=floor(uk/2) -- four stations
      local lane=uk%2
      local t=station/3
      local side=(lane==0) and -1 or 1
      if role=="core" then
        if subtype=="calvus" then
          along=dmx*.48+(t-.5)*(.46+.12*(g.asymmetry or .5))+side*.075+jitterX*.035
          cross=dmz*.46+side*(.085+.035*t)+jitterZ*.040
          y=.86+.17*sin(t*(PI2*.5))+(g.topBias or 0)*.17+lane*.018+jitterY*.045
          hw=.25+.12*u;hh=.18+.070*v;alpha=.34+.16*w
        else
          local spread=.72+.34*(g.anvilSpread or 1)
          along=dmx*.46+(t-.42)*spread+(g.anvilBias or 0)*(.28+.50*t)+jitterX*.035
          cross=dmz*.46+side*(.12+.10*(g.asymmetry or .5))+(t-.5)*stormPhase*.10+jitterZ*.040
          y=1.01+(g.topBias or 0)*.18-.055*abs(t-.5)+lane*.020+jitterY*.042
          hw=.28+.13*u+.035*(g.anvilSpread or 1);hh=.13+.060*v;alpha=.33+.16*w
        end
      elseif role=="feeder" then
        along=dmx*.55+(t-.5)*(.68+.26*(g.anvilSpread or 1))+jitterX*.045
        cross=dmz*.55+side*(.10+.055*t)+stormPhase*(t-.5)*.09+jitterZ*.045
        y=.53+station*.035+lane*.022+jitterY*.045
        hw=.27+.12*u;hh=.145+.065*v;alpha=.27+.14*w
      else
        -- Upper outflow remains a real 4x2 canopy, not one seven-bead ruler.
        local spread=.82+.32*(g.anvilSpread or 1)
        along=dmx*.50+(t-.5)*spread+(g.anvilBias or 0)*.16*t+jitterX*.040
        cross=dmz*.50+side*(.11+.055*(g.asymmetry or .5))+(t-.5)*stormPhase*.10+jitterZ*.045
        y=.08+station*.028+lane*.030+sin((t+stormWave)*PI2)*.025+jitterY*.035
        hw=.29+.12*u;hh=.145+.060*v;alpha=.22+.13*w
      end
    end

  elseif family=="cirrus" then
    local routeClass=((g.localClassA or 0)+3*(g.localClassB or 0))%7
    local strands=n
    local strand=((k-1+(g.permutation or 0))%strands)+1
    local step=floor((k-1)/strands)
    local steps=max(1,floor(18/strands))
    local rawT=clamp(step/steps,0,1)
    -- Each strand owns a different persistent length/taper/curvature. Samples
    -- beyond its natural tail erode rather than forcing every cloud into equal
    -- parallel strokes.
    local routeGain=(subtype=="spissatus") and (.94+.018*routeClass) or (.86+.045*routeClass)
    local strandLen=(.58+.42*fract((g.forkBias or .4)+strand*.271+(g.structuralSeed or 0)*.37))*routeGain
    local t=clamp(rawT/max(.18,strandLen),0,1)
    local sOff=(strand-(strands+1)/2)*(.09+.09*(g.asymmetry or .5))
    local bendGain=(subtype=="spissatus") and (.90+.025*(routeClass%4)) or (.78+.08*routeClass)
    local bend=signed(fract((g.waveCode or 0)+strand*.417))* (.10+.17*(g.edgeRough or .4))*bendGain
    local routeFreq=(subtype=="spissatus" and (.72+.055*(routeClass%4)) or (.66+.13*(routeClass%5)))+(g.waveCode or 0)*1.25
    local curve=sin((t*routeFreq+strand*(.22+.018*routeClass))*math.pi)*(g.waveAmplitude or .1)*(.78+.07*routeClass)+bend*t*t
    along=(t-.5)*(1.08+.78*(g.width or 1))*strandLen+sOff*(g.lateralSkew or 0)+jitterX*.028
    cross=sOff+curve+(g.longitudinalSkew or 0)*(t-.5)+jitterZ*.035
    y=(g.verticalSkew or 0)*(t-.5)+jitterY*.040+mget(g,strand,MS)*.08*t
    -- Persistent fork: only selected strands bifurcate after their own branch
    -- point, creating true routing topology rather than a texture/noise change.
    local forkPoint=.28+.42*fract((g.branchCode or 0)+strand*.193+routeClass*.071)
    local forkEligible=fract((g.forkBias or 0)+strand*.347+routeClass*.113)>(.40+.04*(routeClass%3))
    if forkEligible and t>forkPoint then
      local fu=smooth((t-forkPoint)/max(.05,1-forkPoint));local side=(strand%2==0) and 1 or -1
      cross=cross+side*fu*(.055+.16*(g.forkBias or .4));y=y+fu*(.018+.055*mget(g,strand,MH))
    end
    if rawT>strandLen then alpha=(alpha or .2)*max(.05,1-(rawT-strandLen)/.28) end
    if subtype=="spissatus" then
      -- Spissatus is a dense fibrous patch, not the same thin strand set with a
      -- uniform thickness multiplier. One or two genome-owned core strands are
      -- materially denser/longer while weaker neighbours break and taper.
      local coreA=1+floor((g.localA or g.branchCode or 0)*strands)%math.max(1,strands)
      local coreB=1+floor((g.localB or g.gapCode or 0)*strands)%math.max(1,strands)
      local core=(strand==coreA or strand==coreB)
      local dense=.82+.42*fract((g.localB or 0)+strand*.271+(g.asymmetry or 0)*.31)
      local coreMode=((g.localClassA or 0)*2+(g.localClassB or 0))%4
      if core then
        along=along*(1.00+.10*dense+.045*coreMode);cross=cross*(.92-.035*coreMode);y=y+.025*signed(dense-.5)+.018*(coreMode-1.5)*sin(t*math.pi)
        hw=(.38+.22*u)*(1.00+.20*dense+.055*coreMode);hh=(.100+.070*v)*(1+.06*((coreMode+1)%3));alpha=.25+.18*w
      else
        hw=(.27+.17*u)*(.82+.18*dense);hh=.075+.060*v;alpha=.15+.14*w
        if fract((g.fragmentation or 0)+strand*.417)>.68 and t>.56 then alpha=alpha*(.38+.30*dense);hw=hw*.78 end
      end
    elseif subtype=="uncinus" then
      local hookStart=.36+.28*fract((g.gapCode or 0)+strand*.229)
      local hook=smooth((t-hookStart)/max(.12,1-hookStart))
      local hookDir=((g.hookBias or 0)>=0) and 1 or -1
      cross=cross+hookDir*(.06+.30*abs(g.hookBias or 0))*hook+sin(hook*math.pi)*(.09+.20*(g.asymmetry or .5))*hook
      y=y+.11*sin(hook*math.pi)-(.05+.17*(g.branchCode or .5))*hook
    elseif subtype=="floccus" then
      along=mget(g,strand,MX)+(t-.5)*(.18+.14*strandLen);cross=mget(g,strand,MZ)+jitterZ*.07;y=.09-t*(.13+.10*(g.fragmentation or .4))+jitterY*.05
    end
    if subtype~="spissatus" then hw=(.31+.22*u)*(.82+.28*strandLen);hh=.055+.045*v;alpha=(alpha or (.14+.14*w)) end

  elseif family=="cirrostratus" or family=="altostratus" or family=="stratus" or family=="nimbostratus" then
    local routeClass=((g.localClassA or 0)+3*(g.localClassB or 0))%7
    local coverageClass=(2*(g.localClassA or 0)+(g.localClassB or 0))%5
    local morphPhase=fract((g.ix or 0)*.7548776662466927+(g.iz or 0)*.5698402909980532)
    local m=mi0;local theta=PI2*fract((k*.381966)+(g.structuralSeed or 0)+m*.17)
    local radial=.12+.70*fract((k*.754877666)+(g.cellCode or 0))
    local coverageExp=({.76,.90,1.04,1.18,.84})[coverageClass+1]+.012*(routeClass%3)+.30*(morphPhase-.5)
    coverageExp=clamp(coverageExp,.62,1.32)
    radial=radial^coverageExp
    -- Broad layers need unique BOUNDARIES, not puffy noise.  Distort the deck
    -- footprint with two low-frequency genome-owned lobes and a local dense
    -- sector.  Nimbostratus gets the strongest irregular shield edge; thin
    -- cirrostratus remains much smoother and optically coherent.
    local waveN=2+((floor((g.localA or g.waveCode or 0)*3)+routeClass)%4)
    local boundary=1
    if family=="nimbostratus" then
      local edgeAmp=.15+.022*(routeClass%4)
      boundary=.88+edgeAmp*sin(theta*waveN+PI2*(g.localB or 0))+(.065+.010*((routeClass+2)%4))*sin(theta*(waveN+2)+PI2*(g.gapCode or 0))
      local notchN=1+((g.localClassA or 0)%3)
      local bulgeN=1+((g.localClassB or 0)%2)
      for ni=1,notchN do
        local notchTheta=PI2*fract((g.localA or 0)*.71+(g.gapCode or 0)*.37+ni*GOLD)
        local width=.52+.22*fract((g.localB or 0)+ni*.271)
        local dn=abs(math.atan(sin(theta-notchTheta),cos(theta-notchTheta)))
        if dn<width then boundary=boundary*(1-(.09+.11*(g.indent or .3))*smooth(1-dn/width)) end
      end
      for bi=1,bulgeN do
        local bulgeTheta=PI2*fract((g.localB or 0)*.83+(g.cellCode or 0)*.29+bi*SILVER)
        local width=.48+.20*fract((g.localA or 0)+bi*.193)
        local db=abs(math.atan(sin(theta-bulgeTheta),cos(theta-bulgeTheta)))
        if db<width then boundary=boundary*(1+(.06+.09*(g.asymmetry or .5))*smooth(1-db/width)) end
      end
    elseif family=="stratus" or family=="altostratus" then boundary=.92+(.10+.014*(routeClass%4))*sin(theta*waveN+PI2*(g.localB or 0))
    else boundary=.97+(.035+.012*(routeClass%5))*sin(theta*waveN+PI2*(g.localB or 0)) end
    radial=radial*boundary
    along=mx+cos(theta)*radial*(.38+mr)+jitterX*.06
    cross=mz+sin(theta)*radial*(.34+mr)+jitterZ*.06
    y=(family=="nimbostratus" and -.11 or family=="stratus" and -.10 or -.01)+(g.baseSlope or 0)*along+jitterY*((family=="cirrostratus") and .025 or .055)
    local postAlpha,postHH=1,1
    if family=="nimbostratus" then
      local denseTheta=PI2*fract((g.localA or 0)*.73+(g.localB or 0)*.41+routeClass*.097)
      local denseWidth=.48+.075*(routeClass%4)
      local da=abs(math.atan(sin(theta-denseTheta),cos(theta-denseTheta)))
      if da<denseWidth then
        local core=smooth(1-da/denseWidth);local lower=.045+.018*(routeClass%4)+.040*(g.asymmetry or .5)
        y=y-lower*core;mr=mr*(1.03+(.10+.025*(routeClass%3))*core)
        postAlpha=postAlpha*(1+.12*core);postHH=postHH*(1+.16*core)
      end
      -- Additional embedded lower shields are a coverage topology class,
      -- not random noise.  One/two broad regions create different underside
      -- histories while remaining one continuous nimbostratus rain shield.
      local embeddedN=1+(coverageClass%2)
      for ei=2,embeddedN do
        local theta2=denseTheta+PI2*(.25+.055*((coverageClass+ei)%4));local d2=abs(math.atan(sin(theta-theta2),cos(theta-theta2)))
        local w2=.40+.045*(coverageClass%3)
        if d2<w2 then local c2=smooth(1-d2/w2);y=y-(.070+.025*(g.indent or .3)+.012*coverageClass)*c2;mr=mr*(1+(.10+.018*coverageClass)*c2);postHH=postHH*(1+.18*c2);postAlpha=postAlpha*(1+.09*c2) end
      end
    elseif family=="cirrostratus" then
      -- Veils stay optically thin, but their coverage is not one repeated disk:
      -- one weak break and one overlapping streak band are tied to genome/world
      -- identity and remain stable through culling and camera rotation.
      local breakTheta=PI2*fract((g.gapCode or 0)*.61+(g.localA or 0)*.29+routeClass*.131+coverageClass*.073)
      local breakN=1+(coverageClass%2)
      for bi=1,breakN do
        local bt=breakTheta+(bi-1)*PI2*(.24+.031*coverageClass)
        local db=abs(math.atan(sin(theta-bt),cos(theta-bt)))
        local bw=.28+.045*((routeClass+coverageClass+bi)%4)
        if db<bw then
          local c=smooth(1-db/bw);local rf=1-(.075+.024*coverageClass)*c
          along=mx+(along-mx)*rf;cross=mz+(cross-mz)*rf
          postAlpha=postAlpha*(1-(.28+.060*coverageClass)*c)
        end
      end
      local bandN=1+((coverageClass>=3) and 1 or 0)
      for bi=1,bandN do
        local bandTheta=breakTheta+PI2*(.29+.027*(routeClass%3)+bi*.17);local dd=abs(math.atan(sin(theta-bandTheta),cos(theta-bandTheta)))
        local bw=.22+.025*(coverageClass%3)
        if dd<bw then local c=smooth(1-dd/bw);postAlpha=postAlpha*(1+(.16+.030*coverageClass)*c);postHH=postHH*(1+.12*c) end
      end
    end
    local broad=(family=="cirrostratus") and 1.18 or (family=="nimbostratus" and 1.04 or 1)
    hw=(.33+.20*u+mr*.16)*broad;hh=(family=="cirrostratus") and (.055+.035*v) or (.25+.12*v)
    alpha=(family=="cirrostratus") and (.10+.09*w) or (family=="altostratus" and .18+.10*w or .24+.13*w)
    alpha=alpha*postAlpha;hh=hh*postHH
    local hx=(along-(g.holeX or 0))* (g.holeEccentric or 1);local hz=cross-(g.holeZ or 0)
    local hd=sqrt(hx*hx+hz*hz)
    if hd<(g.holeRadius or .2) and (g.gapCode or 0)>.34 then alpha=alpha*(.08+.20*hd/max(.001,g.holeRadius or .2)) end
    if family=="cirrostratus" and (g.gapCode or 0)>.55 then
      local veilBreakClass=(coverageClass+n)%3
      if veilBreakClass>0 then
        -- Secondary fallstreak/erosion channel. It is eccentric, elongated and
        -- anchored to existing weak-density traits rather than punched randomly.
        local ca=PI2*fract((g.fragmentationSeed or 0)*.61+(g.localB or 0)*.39)
        local off=.20+.07*veilBreakClass
        local cx=(g.holeX or 0)+cos(ca)*off;local cz=(g.holeZ or 0)+sin(ca)*off
        local ex=.65+.22*(g.holeEccentric or 1);local ez=1.25-.12*veilBreakClass
        local dx=(along-cx)*ex;local dz=(cross-cz)*ez;local d=sqrt(dx*dx+dz*dz)
        local r=.130+.055*veilBreakClass+.050*(g.fragmentation or .3)
        if d<r then
          local cut=smooth(1-d/max(.001,r));alpha=alpha*(1-(.60+.15*veilBreakClass)*cut);hw=hw*(1-(.22+.09*veilBreakClass)*cut)
        end
      end
    end

  elseif family=="cirrocumulus" then
    local cells=familyMassCount(g,family,subtype)
    local m=((k-1+(g.permutation or 0))%cells)+1
    local q=floor((k-1)/cells)
    local ax,az=cos(g.axis or 0),sin(g.axis or 0)
    local sideX,sideZ=-az,ax
    -- V95 recovery note: keep the sealed V94 six-value packed mass layout.
    -- Floccus needs two mass-local phenotype scalars, but they must not extend
    -- STRIDE or reinterpret persisted mass slots. Density is a good stable
    -- condensation/merge proxy; the ragged-tail scalar is deterministically
    -- reconstructed from existing genome traits plus mass identity.
    local merge=clamp(mget(g,m,MD),0,1)
    local tail=fract((g.fragmentation or 0)*.61+(g.edgeRough or 0)*.29+m*.271+(g.fragmentationSeed or 0)*.17)
    local mx0,mz0=mget(g,m,MX),mget(g,m,MZ)
    if subtype=="floccus" then
      -- A complete element is one compact tuft with unequal shoulders and a
      -- short asymmetric descending ragged fan. The 19 catalogue slots are
      -- unchanged; only family-local structural ownership changes.
      local head=(q==0)
      local shoulder=(q==1 or q==2)
      local hand=signed(fract((g.asymmetry or 0)+m*.417+(g.localB or 0)*.73))
      if head then
        along=mx0+ax*hand*.010+jitterX*.014
        cross=mz0+az*hand*.010+jitterZ*.014
      elseif shoulder then
        local sgn=(q==1) and -1 or 1
        local unequal=1+hand*sgn*.22
        along=mx0+ax*(.020+.016*v)+sideX*sgn*(.043+.020*u)*unequal
        cross=mz0+az*(.020+.016*v)+sideZ*sgn*(.043+.020*u)*unequal
      else
        local ti=q-2
        local branch=((ti-1)%3)-1
        local level=floor((ti-1)/3)+1
        local wig=signed(fract((g.localA or 0)+m*.317+q*.271))
        local down=.042+min(3,level)*(.018+.007*(g.fragmentation or .4))
        local side=branch*(.038+.012*level)+hand*.015+wig*.010
        along=mx0+ax*down+sideX*side
        cross=mz0+az*down+sideZ*side
        y=y-(.070+level*(.105+.028*(g.fragmentation or .4))+abs(branch)*.018+.020*tail)
      end
      y=y+(head and (.060+.045*v) or shoulder and (.008+.022*v) or 0)
      if head then
        hw=.175+.082*u;hh=.145+.075*v;alpha=.31+.15*w
      elseif shoulder then
        local sgn=(q==1) and -1 or 1
        local unequal=1+hand*sgn*.16
        hw=(.125+.062*u)*unequal;hh=.100+.050*v;alpha=.245+.125*w
      else
        local ti=q-2;local level=floor((ti-1)/3)+1
        hw=(.026+.022*u)*max(.58,1-(level-1)*.13)
        hh=(.052+.032*v)*max(.62,1-(level-1)*.10)
        alpha=(.115+.075*w)*max(.44,1-(level-1)*.16)
      end
      if merge>.74 and shoulder then hw=hw*1.14;alpha=min(.55,alpha*1.08) end
      if tail>.80 and not head then alpha=alpha*.55;hw=hw*.72 end
    elseif subtype=="castellanus" then
      local lane=(q%2==0) and -1 or 1
      local level=floor(q/2)
      along=mx0+ax*(.025*level)+sideX*lane*(.055+.016*level)+jitterX*.018
      cross=mz0+az*(.025*level)+sideZ*lane*(.055+.016*level)+jitterZ*.018
      y=-.018+level*(.075+.030*v)+jitterY*.018
      hw=.095+.050*u;hh=.095+.052*v+.024*level;alpha=.22+.13*w
    elseif subtype=="lenticularis" then
      local t=clamp(q/6,0,1);local arc=(t-.5)
      along=mx0+ax*arc*(.23+.12*(g.asymmetry or .5))+jitterX*.015
      cross=mz0+az*arc*(.23+.12*(g.asymmetry or .5))+jitterZ*.015
      y=.015+sin(t*(PI2*.5))*(.025+.018*v);hw=.145+.075*u;hh=.050+.028*v;alpha=.19+.11*w
    else -- stratiformis / standard
      local theta=PI2*fract(q*.381966+m*.233+(g.waveCode or 0))
      local ring=.045+q*.055+mget(g,m,MR)*.07
      along=mx0+cos(theta)*ring+jitterX*.020
      cross=mz0+sin(theta)*ring+jitterZ*.020
      y=sin((along*ax+cross*az)/(g.waveLength or 1)*PI2+(g.structuralSeed or 0)*PI2)*(g.waveAmplitude or .1)*.45+jitterY*.022
      hw=.105+.060*u;hh=.065+.038*v;alpha=.20+.12*w
    end
    local open=floor((tonumber(pats) or 0)/256)%2>=1;local closed=floor((tonumber(pats) or 0)/512)%2>=1
    if open or closed then
      local hx=(along-(g.holeX or 0))*(g.holeEccentric or 1);local hz=cross-(g.holeZ or 0);local hd=sqrt(hx*hx+hz*hz)
      if open and hd<(g.holeRadius or .2)*1.7 then alpha=alpha*.08 elseif closed and hd<(g.holeRadius or .2)*1.15 then alpha=min(.70,alpha*1.22) end
    end

  elseif family=="altocumulus" or family=="stratocumulus" then
    local cells=familyMassCount(g,family,subtype)
    local m=((k-1+(g.permutation or 0))%cells)+1
    local q=floor((k-1)/cells)
    local theta=PI2*fract((q*.381966)+m*.233+(g.waveCode or 0))
    local ring=.08+q*.12+mr*.12
    along=mget(g,m,MX)+cos(theta)*ring+jitterX*.045
    cross=mget(g,m,MZ)+sin(theta)*ring+jitterZ*.045
    local wave=sin((along*cos(g.axis or 0)+cross*sin(g.axis or 0))/(g.waveLength or 1)*PI2+(g.structuralSeed or 0)*PI2)
    y=(family=="stratocumulus" and -.08 or 0)+wave*(g.waveAmplitude or .1)+jitterY*.055
    hw=.18+.085*u
    hh=(family=="stratocumulus" and .26+.11*v or .21+.09*v)
    alpha=.28+.15*w
    local open=floor((tonumber(pats) or 0)/256)%2>=1;local closed=floor((tonumber(pats) or 0)/512)%2>=1
    if open or closed then
      local hx=(along-(g.holeX or 0))*(g.holeEccentric or 1);local hz=cross-(g.holeZ or 0);local hd=sqrt(hx*hx+hz*hz)
      if open and hd<(g.holeRadius or .2)*1.7 then alpha=alpha*.08 elseif closed and hd<(g.holeRadius or .2)*1.15 then alpha=min(.78,alpha*1.26) end
    end
    if subtype=="castellanus" and k%max(3,cells)==0 then y=y+.24+.16*v;hh=hh*1.30 end

  elseif family=="scud" then
    along=mx*1.10+jitterX*(.12+.16*(g.torn or .3));cross=mz*1.06+jitterZ*(.12+.16*(g.fragmentation or .3))
    y=-.20+jitterY*.20;hw=.17+.14*u;hh=.10+.09*v;alpha=.18+.16*w
    if fract(k*.618+(g.gapCode or 0))>.68 then hw=hw*.58;hh=hh*.70;alpha=alpha*.56 end
  else
    along=mx+jitterX*.13;cross=mz+jitterZ*.13;y=jitterY*.12;hw=.24+.13*u;hh=.22+.11*v;alpha=.27+.15*w
  end

  -- S498 PRIVATE WMO-SPECIFIC STRUCTURAL VARIATION (opt-in). The same
  -- existing 19 support slots and immutable source genome drive the result.
  -- Cc grains remain thin/white and <Ac size, Ac becomes mixed mid-level
  -- laminae/rounded masses with unequal shallower centers, As keeps a coherent
  -- translucent veil with smoothly varying margins. No new puffs, RNG,
  -- sky actors, weather selection, or camera/distance inputs.
  if s498Trial==true and (family=='cirrocumulus' or family=='altocumulus' or family=='altostratus') then
    local u1=fract((g.localA or 0)*.677+(g.cellCode or 0)*.389+(k or 1)*GOLD)
    local u2=fract((g.localB or 0)*.537+(g.waveCode or 0)*.479+(k or 1)*SILVER)
    local u3=fract((g.edgeRough or 0)*.619+(g.gapCode or 0)*.311+(k or 1)*.27183)
    if family=='cirrocumulus' then
      -- A patch of tiny irregular grains and ripples, not equal-size cotton
      -- balls. Thin shear-linked groups and gently interrupted margins.
      local aspect=.69+1.19*u1
      local small=.64+.75*u2
      local crossDrift=sin((k or 1)*1.23+(g.axis or 0)*3+(g.waveCode or 0)*PI2)*.040
      along=along+.028*(u3-.5)+(g.waveAmplitude or .1)*crossDrift
      cross=cross+crossDrift+(.030+.021*u3)*(u2-.5)
      y=y*.73+.027*(u1-.5)
      hw=hw*small*aspect
      hh=hh*(.65+.53*u3)/max(.80,aspect^.37)
      alpha=alpha*(.66+.51*u1)
    elseif family=='altocumulus' then
      -- Mid-level shaded rolls/laminae and uneven partly-fused lobes.
      -- The unequal sheet shoulders are subordinate to patch interiors.
      local join=.45+.55*u2
      along=along+(.065*u1-.0325)*(.55+.45*(g.asymmetry or .5))
      cross=cross+(.057*u3-.0285)
      y=y*.70+.052*(u2-.5)+.038*sin((k or 1)*.93+(g.waveCode or 0)*PI2)
      hw=hw*(.72+.82*u1)*(1+.14*join)
      hh=hh*(.70+.45*u3)
      alpha=alpha*(.78+.38*join)
      if (k or 1)%4==0 then hw=hw*1.17;hh=hh*.91 end
    else -- altostratus: never introduce round puff balls to hide a squared veil
      local wave=sin(along*(2.7+.6*u1)+cross*(1.4+.5*u3)+(g.waveCode or 0)*PI2)
      y=y*.79+.027*wave
      along=along+.026*wave
      cross=cross+.032*sin(cross*2.6+(g.structuralSeed or 0)*PI2)
      hw=hw*(.98+.15*u1)
      hh=hh*(.80+.23*u2)
      local rim=sqrt((along*.70)^2+(cross*.73)^2)
      alpha=alpha*(1-.32*smooth((rim-.66)/.47))
    end
  end

  -- Shared macro phenotype deformation. It is bounded and applied after the
  -- family grammar so taxonomy wins over uniqueness. This changes centre-of-
  -- mass, skew and negative-space relationships; it is not a whole-object scale
  -- or rigid rotation substitute.
  along=along*(g.width or 1)+(g.comX or 0)+(g.lateralSkew or 0)*y*.34
  cross=cross*(g.depth or 1)+(g.comZ or 0)+(g.longitudinalSkew or 0)*y*.30
  y=y*(g.height or 1)+(g.comY or 0)+(g.verticalSkew or 0)*along*.18
  return along,y,cross,hw,hh,alpha
end


-- V94 native-silhouette LOD ordering.  This is a presentation priority only:
-- it never changes the genome, puff catalogue, persistent ID or puff budget.
-- The prior cumulus LOD selected a shared fixed index order, so genuinely unique
-- adult structures could collapse back into the same far-distance construction.
-- Build one compact nested order from the ACTUAL genome-reconstructed centres.
-- A greedy connected walk preserves a base-to-tower path first, then spends
-- remaining slots on silhouette-extending shoulders.  Because selection is
-- cached by the existing descriptor, this work occurs only when morphology
-- identity changes, never every frame.
function G.priority(g,family,subtype,spanX,spanY,spanZ)
  if not g then return nil end
  family=tostring(family or "cumulus");subtype=tostring(subtype or "standard")
  if family~="cumulus" then return nil end
  -- Attachment must be evaluated in the descriptor's WORLD aspect, not only
  -- normalized genome space. A 0.3 step in Y is very different from a 0.3 step
  -- across a 110x72 horizontal footprint. Quantize only the aspect ratios in
  -- the cache key; quality/camera state never participates.
  local sx=max(12,tonumber(spanX) or 70)
  local sy=max(8,tonumber(spanY) or 24)
  local sz=max(12,tonumber(spanZ) or 45)
  local aspectX=floor((sx/sy)*20+.5)
  local aspectZ=floor((sz/sy)*20+.5)
  local cacheKey=family.."|"..subtype.."|"..aspectX.."|"..aspectZ
  if g._lodPriorityKey==cacheKey and g._lodPriority then return g._lodPriority end

  local rec={}
  for k=1,19 do
    local x,y,z,hw,hh,a=G.remapPuff(g,family,subtype,k,0,0,0,.3,.3,.4,0,0,"",.5,.5,.5)
    rec[k]={k=k,x=tonumber(x) or 0,y=tonumber(y) or 0,z=tonumber(z) or 0,
      a=max(.01,tonumber(a) or .2),r=max(.05,tonumber(hw) or .2),h=max(.05,tonumber(hh) or .2)}
  end

  -- Root from the condensation-level/lower body, but evaluate centrality in
  -- world units so a shallow cloud cannot choose a laterally remote lobe simply
  -- because normalized coordinates happen to be small.
  local root=1;local bestRoot=1e9
  for k=1,19 do
    local q=rec[k]
    local central=sqrt((q.x*sx)*(q.x*sx)+(q.z*sz)*(q.z*sz))
    local score=(q.y*sy)+central*.10-(q.a*sy*.05)
    if score<bestRoot then bestRoot,root=score,k end
  end

  local out,used={},{}
  local function add(k) if k and not used[k] then used[k]=true;out[#out+1]=k end end
  add(root)

  while #out<19 do
    local minx,maxx,miny,maxy,minz,maxz=1e9,-1e9,1e9,-1e9,1e9,-1e9
    for _,k in ipairs(out) do
      local q=rec[k];local x,y,z=q.x*sx,q.y*sy,q.z*sz
      minx=min(minx,x);maxx=max(maxx,x);miny=min(miny,y);maxy=max(maxy,y);minz=min(minz,z);maxz=max(maxz,z)
    end

    -- For the defining far-LOD skeleton, connectivity is a hard prerequisite,
    -- not merely one weighted preference. Find the nearest available attachment
    -- distance first; the silhouette scorer below may choose only from a narrow
    -- band around that distance. This prevents a high-gain shoulder/turret from
    -- jumping across empty world space and turning sparse LOD into cotton beads.
    local minNear=1e9
    if #out<8 then
      for k=1,19 do if not used[k] then
        local q=rec[k];local qx,qy,qz=q.x*sx,q.y*sy,q.z*sz;local near=1e9
        for _,sk in ipairs(out) do
          local r=rec[sk];local dx,dy,dz=qx-r.x*sx,(qy-r.y*sy)*.76,qz-r.z*sz
          local d=sqrt(dx*dx+dy*dy+dz*dz);if d<near then near=d end
        end
        if near<minNear then minNear=near end
      end end
    end
    local attachLimit=(#out<8) and (minNear+.25) or 1e9

    local bestK,bestScore=nil,-1e9
    for k=1,19 do if not used[k] then
      local q=rec[k];local qx,qy,qz=q.x*sx,q.y*sy,q.z*sz;local near=1e9
      for _,sk in ipairs(out) do
        local r=rec[sk];local dx,dy,dz=qx-r.x*sx,(qy-r.y*sy)*.76,qz-r.z*sz
        local d=sqrt(dx*dx+dy*dy+dz*dz);if d<near then near=d end
      end
      if near<=attachLimit then
        local nx0,nx1=min(minx,qx),max(maxx,qx);local ny0,ny1=min(miny,qy),max(maxy,qy);local nz0,nz1=min(minz,qz),max(maxz,qz)
        local oldExtent=(maxx-minx)+(maxy-miny)*.78+(maxz-minz)
        local newExtent=(nx1-nx0)+(ny1-ny0)*.78+(nz1-nz0)
        local gain=max(0,newExtent-oldExtent)/max(1,max(sx,sz))
        local rise=max(0,qy-miny)/max(1,sy)
        local score=gain*1.10+rise*.20+q.a*.14+q.r*.09
        if #out<8 then
          score=score+(attachLimit-near)/max(1,attachLimit)*.72
        else
          local attach=1/(8+near)
          score=score+attach*70
          if near>42 then score=score-(near-42)*.04 end
        end
        if score>bestScore then bestScore,bestK=score,k end
      end
    end end
    if not bestK then break end
    add(bestK)
  end
  for k=1,19 do add(k) end
  g._lodPriorityKey,g._lodPriority=cacheKey,out
  return out
end


-- Build sparse-LOD priority from the renderer's ACTUAL cached 19-puff
-- catalogue. The latent genome remains the structural identity, but family
-- grammar and per-puff stable inputs also shape final centres; using a proxy
-- reconstruction here can therefore choose a lobe that is connected in latent
-- space yet tens of world units away in the rendered cloud. This helper is
-- creation/reconstruction-time only and never runs from camera state.
function G.priorityFromPuffs(data,family,subtype,spanX,spanY,spanZ,out)
  family=tostring(family or "cumulus");subtype=tostring(subtype or "standard")
  if family~="cumulus" or type(data)~="table" then return nil end
  local n=min(19,#data);if n<=0 then return nil end
  local sx,sy,sz=max(12,tonumber(spanX) or 70),max(8,tonumber(spanY) or 24),max(12,tonumber(spanZ) or 45)
  out=out or {};for i=#out,1,-1 do out[i]=nil end
  local used={}

  local root=1;local bestRoot=1e9
  for k=1,n do
    local q=data[k] or {};local x,y,z=(tonumber(q[1]) or 0)*sx,(tonumber(q[2]) or 0)*sy,(tonumber(q[3]) or 0)*sz
    local a=max(.01,tonumber(q[6]) or .2);local nearest=1e9
    for j=1,n do if j~=k then
      local r=data[j] or {};local dx,dy,dz=x-(tonumber(r[1]) or 0)*sx,(y-(tonumber(r[2]) or 0)*sy)*.76,z-(tonumber(r[3]) or 0)*sz
      nearest=min(nearest,sqrt(dx*dx+dy*dy+dz*dz))
    end end
    -- A condensation root must be low/central AND belong to a real local mass.
    -- Penalizing isolated low puffs prevents sparse LOD from starting on a
    -- detached bead while leaving the genome's actual coordinates untouched.
    local score=y+sqrt(x*x+z*z)*.07+nearest*.38-a*sy*.05
    if score<bestRoot then bestRoot,root=score,k end
  end
  used[root]=true;out[1]=root

  while #out<n do
    local minx,maxx,miny,maxy,minz,maxz=1e9,-1e9,1e9,-1e9,1e9,-1e9
    for _,k in ipairs(out) do local q=data[k];local x,y,z=(q[1] or 0)*sx,(q[2] or 0)*sy,(q[3] or 0)*sz;minx=min(minx,x);maxx=max(maxx,x);miny=min(miny,y);maxy=max(maxy,y);minz=min(minz,z);maxz=max(maxz,z) end

    local minNear=1e9
    if #out<8 then
      for k=1,n do if not used[k] then
        local q=data[k];local qx,qy,qz=(q[1] or 0)*sx,(q[2] or 0)*sy,(q[3] or 0)*sz;local near=1e9
        for _,sk in ipairs(out) do local r=data[sk];local dx,dy,dz=qx-(r[1] or 0)*sx,(qy-(r[2] or 0)*sy)*.76,qz-(r[3] or 0)*sz;near=min(near,sqrt(dx*dx+dy*dy+dz*dz)) end
        minNear=min(minNear,near)
      end end
    end
    local attachLimit=(#out<8) and (minNear+.25) or 1e9
    local bestK,bestScore=nil,-1e9
    for k=1,n do if not used[k] then
      local q=data[k];local qx,qy,qz=(q[1] or 0)*sx,(q[2] or 0)*sy,(q[3] or 0)*sz;local near=1e9
      for _,sk in ipairs(out) do local r=data[sk];local dx,dy,dz=qx-(r[1] or 0)*sx,(qy-(r[2] or 0)*sy)*.76,qz-(r[3] or 0)*sz;near=min(near,sqrt(dx*dx+dy*dy+dz*dz)) end
      if near<=attachLimit then
        local oldExtent=(maxx-minx)+(maxy-miny)*.78+(maxz-minz)
        local newExtent=(max(maxx,qx)-min(minx,qx))+(max(maxy,qy)-min(miny,qy))*.78+(max(maxz,qz)-min(minz,qz))
        local gain=max(0,newExtent-oldExtent)/max(1,max(sx,sz))
        local rise=max(0,qy-miny)/max(1,sy)
        local a=max(.01,tonumber(q[6]) or .2);local rsize=max(.02,tonumber(q[4]) or .2)
        local score=gain*1.10+rise*.20+a*.14+rsize*.09
        if #out<8 then score=score+(attachLimit-near)/max(1,attachLimit)*.72
        else
          score=score+(1/(8+near))*70
          if near>42 then score=score-(near-42)*.04 end
        end
        if score>bestScore then bestScore,bestK=score,k end
      end
    end end
    if not bestK then break end
    used[bestK]=true;out[#out+1]=bestK
  end
  for k=1,n do if not used[k] then out[#out+1]=k end end
  return out
end

function G.signature(g,family,subtype,out)
  out=out or {};family=tostring(family or "cumulus");subtype=tostring(subtype or "standard")
  local n=familyMassCount(g,family,subtype)
  out.family,out.subtype,out.massCount=family,subtype,n
  local dims=out.dims or {};out.dims=dims
  local d1,d2,d3=g.width or 1,g.height or 1,g.depth or 1
  -- Rotation-invariant macro dimensions: horizontal dimensions are sorted.
  dims[1],dims[2],dims[3]=min(d1,d3),max(d1,d3),d2
  dims[4],dims[5]=abs(g.comX or 0)+abs(g.comZ or 0),g.asymmetry or 0
  local radial=out.radial or {};out.radial=radial
  for i=1,5 do radial[i]=0 end
  for i=1,n do radial[i]=sqrt(mget(g,i,MX)^2+mget(g,i,MZ)^2)*.55+mget(g,i,MR)*.45+.15*mget(g,i,MH) end
  table.sort(radial,function(a,b) return a>b end)
  -- Creation-time topology descriptor from the compact major-mass graph.
  -- Pair distances are intrinsically translation/rotation/mirror invariant, so
  -- this catches repeated skeletons without crediting a rigidly transformed
  -- prefab as unique. It also keeps the latent QA metric consistent with the
  -- stronger reconstructed-puff signature used by native/debug acceptance.
  local pairs={}
  for i=1,n-1 do
    for j=i+1,n do
      local dx=(mget(g,i,MX)-mget(g,j,MX))*(g.width or 1)
      local dz=(mget(g,i,MZ)-mget(g,j,MZ))*(g.depth or 1)
      local dh=(mget(g,i,MH)-mget(g,j,MH))*(g.height or 1)*.38
      pairs[#pairs+1]=sqrt(dx*dx+dz*dz+dh*dh)
    end
  end
  table.sort(pairs)
  local topology=out.topology or {};out.topology=topology
  for qi=1,10 do
    if #pairs==0 then topology[qi]=0
    else
      local pos=1+(#pairs-1)*(qi-1)/9
      local lo=floor(pos);local hi=min(#pairs,lo+1);local ft=pos-lo
      topology[qi]=(pairs[lo] or 0)*(1-ft)+(pairs[hi] or 0)*ft
    end
  end
  local sil=out.silhouette or {};local top=out.top or {};out.silhouette,out.top=sil,top
  for a=0,7 do
    local th=a*PI2/8;local ca,sa=cos(th),sin(th);local lo,hi=1e9,-1e9;local thop=-1e9
    for i=1,n do
      local p=mget(g,i,MX)*ca+mget(g,i,MZ)*sa;local r=mget(g,i,MR)
      lo=min(lo,p-r);hi=max(hi,p+r);thop=max(thop,mget(g,i,MH)+r*.55+p*.08)
    end
    sil[a+1]=hi-lo;top[a+1]=thop
  end
  out.negative=(g.holeRadius or 0)*.65+abs((g.holeEccentric or 1)-1)*.18+(g.gapCode or 0)*.17
  out.meso=(g.branchCode or 0)*.34+(g.waveCode or 0)*.24+(g.cellCode or 0)*.22+(n/5)*.20
  out.micro=(g.edgeRough or 0)*.32+(g.fragmentation or 0)*.28+(g.wisp or 0)*.20+(g.torn or 0)*.20
  return out
end

-- Build the same compact signature from the ACTUAL reconstructed puff field.
-- This is QA/debug-only and intentionally works on the existing 19 records;
-- it does not rasterize, allocate a framebuffer or add a render pass.
function G.signatureFromPuffs(data,family,subtype,out)
  out=out or {};family=tostring(family or "cumulus");subtype=tostring(subtype or "standard")
  out.family,out.subtype=family,subtype
  local n=math.min(19,type(data)=="table" and #data or 0)
  if n<=0 then return out end
  local minx,maxx,miny,maxy,minz,maxz=1e9,-1e9,1e9,-1e9,1e9,-1e9
  local sx,sy,sz,sw=0,0,0,0
  local sizes={}
  for i=1,n do
    local d=data[i] or {};local x,y,z=tonumber(d[1]) or 0,tonumber(d[2]) or 0,tonumber(d[3]) or 0
    local rx,ry=tonumber(d[4]) or 0,tonumber(d[5]) or 0;local a=math.max(.001,tonumber(d[6]) or 0)
    minx,maxx=math.min(minx,x-rx),math.max(maxx,x+rx);miny,maxy=math.min(miny,y-ry),math.max(maxy,y+ry);minz,maxz=math.min(minz,z-rx),math.max(maxz,z+rx)
    local wt=a*(.15+rx+ry);sx=sx+x*wt;sy=sy+y*wt;sz=sz+z*wt;sw=sw+wt
    sizes[i]={score=rx*ry*a,x=x,y=y,z=z,r=rx,h=ry,a=a}
  end
  local cx,cy,cz=sx/math.max(.001,sw),sy/math.max(.001,sw),sz/math.max(.001,sw)
  local dx,dy,dz=math.max(.001,maxx-minx),math.max(.001,maxy-miny),math.max(.001,maxz-minz)
  local dims=out.dims or {};out.dims=dims
  dims[1],dims[2],dims[3]=math.min(dx,dz),math.max(dx,dz),dy
  dims[4],dims[5]=math.sqrt(cx*cx+cz*cz),math.min(1,math.abs((maxx+minx)*.5-cx)+math.abs((maxz+minz)*.5-cz))
  table.sort(sizes,function(a,b) return a.score>b.score end)
  local radial=out.radial or {};out.radial=radial
  local massVertical=out.massVertical or {};local massDensity=out.massDensity or {};out.massVertical,out.massDensity=massVertical,massDensity
  for i=1,5 do
    local q=sizes[i]
    radial[i]=q and (math.sqrt((q.x-cx)^2+(q.z-cz)^2)/math.max(dx,dz)*.55+q.r/math.max(dx,dz)*.30+q.h/dy*.15) or 0
    massVertical[i]=q and ((q.y-miny)/dy) or 0
    massDensity[i]=q and math.min(1,q.a*(.45+q.r/math.max(.001,math.max(dx,dz))+.35*q.h/dy)) or 0
  end
  -- Rotation/mirror-invariant internal topology. Envelope-only silhouettes can
  -- make two genuinely different lobe graphs look identical after rotation.
  -- The sorted pair-distance spectrum of the ten most prominent rendered
  -- structures preserves attachment/spacing history while remaining unchanged
  -- by translation, rigid rotation or mirroring. This is QA/debug metadata only.
  local pairDistances={}
  local topN=math.min(10,#sizes)
  local hscale=math.max(.001,math.max(dx,dz))
  for i=1,topN-1 do
    local a=sizes[i]
    for j=i+1,topN do
      local b=sizes[j]
      local hx=(a.x-b.x)/hscale;local hz=(a.z-b.z)/hscale
      local vy0=(a.y-b.y)/dy
      pairDistances[#pairDistances+1]=math.sqrt(hx*hx+hz*hz+(vy0*.72)^2)
    end
  end
  table.sort(pairDistances)
  local topology=out.topology or {};out.topology=topology
  for qi=1,10 do
    if #pairDistances==0 then topology[qi]=0
    else
      local pos=1+(#pairDistances-1)*(qi-1)/9
      local lo=math.floor(pos);local hi=math.min(#pairDistances,lo+1);local ft=pos-lo
      topology[qi]=(pairDistances[lo] or 0)*(1-ft)+(pairDistances[hi] or 0)*ft
    end
  end
  -- Puff clusters are a renderer representation, not literal meteorological
  -- masses. Count only prominent separated supports for the QA descriptor.
  local count=0;local picked={}
  for i=1,math.min(10,#sizes) do
    local q=sizes[i];local distinct=true
    for j=1,#picked do local p=picked[j];if math.sqrt((q.x-p.x)^2+(q.z-p.z)^2)<(q.r+p.r)*.48 then distinct=false;break end end
    if distinct then count=count+1;picked[#picked+1]=q end
    if count>=5 then break end
  end
  out.massCount=math.max(1,count)
  local sil=out.silhouette or {};local top=out.top or {};out.silhouette,out.top=sil,top
  for ai=0,7 do
    local th=ai*PI2/8;local ca,sa=cos(th),sin(th);local lo,hi=1e9,-1e9;local thop=-1e9
    for i=1,n do
      local d=data[i] or {};local x,z=tonumber(d[1]) or 0,tonumber(d[3]) or 0;local r=tonumber(d[4]) or 0
      local p=x*ca+z*sa;lo=math.min(lo,p-r);hi=math.max(hi,p+r)
      thop=math.max(thop,(tonumber(d[2]) or 0)+(tonumber(d[5]) or 0)+p*.035)
    end
    sil[ai+1]=(hi-lo)/math.max(.001,math.max(dx,dz));top[ai+1]=(thop-miny)/dy
  end
  -- Negative-space proxy: central low-opacity/low-coverage puffs contribute a
  -- hole score, while spatial/vertical variance captures meso organization.
  local central,centralAlpha=0,0;local vy,vxz,ma,m2a=0,0,0,0
  local angular=out.angular or {};local vertical=out.vertical or {};local radialHist=out.radialHist or {};out.angular,out.vertical,out.radialHist=angular,vertical,radialHist
  for i=1,8 do angular[i]=0 end;for i=1,4 do vertical[i]=0;radialHist[i]=0 end
  local totalW,maxAngular=0,0
  for i=1,n do
    local d=data[i] or {};local x,y,z=tonumber(d[1]) or 0,tonumber(d[2]) or 0,tonumber(d[3]) or 0;local a=tonumber(d[6]) or 0
    local rx,ry=math.max(.001,tonumber(d[4]) or 0),math.max(.001,tonumber(d[5]) or 0)
    local nx,nz=(x-cx)/dx,(z-cz)/dz;local rr=math.sqrt(nx*nx+nz*nz)
    if rr<.24 then central=central+1;centralAlpha=centralAlpha+a end
    vy=vy+((y-cy)/dy)^2;vxz=vxz+nx*nx+nz*nz;ma=ma+a;m2a=m2a+a*a
    local wt=math.max(.001,a)*rx*ry;totalW=totalW+wt
    local ang=math.atan(nz,nx);if ang<0 then ang=ang+PI2 end
    local ai=1+math.min(7,math.floor(ang/PI2*8));angular[ai]=angular[ai]+wt
    local yi=1+math.min(3,math.max(0,math.floor(((y-miny)/dy)*4)));vertical[yi]=vertical[yi]+wt
    local ri=1+math.min(3,math.max(0,math.floor(math.min(.999,rr/.72)*4)));radialHist[ri]=radialHist[ri]+wt
  end
  for i=1,8 do maxAngular=math.max(maxAngular,angular[i]) end
  for i=1,8 do angular[i]=angular[i]/math.max(.001,maxAngular) end
  for i=1,4 do vertical[i]=vertical[i]/math.max(.001,totalW);radialHist[i]=radialHist[i]/math.max(.001,totalW) end
  out.negative=(central>0) and math.max(0,1-(centralAlpha/central)/.45) or 1
  out.meso=math.min(1,(vy/n)*2.6+(vxz/n)*1.4)
  local av=ma/n;out.micro=math.min(1,math.sqrt(math.max(0,m2a/n-av*av))/.28)
  return out
end

local function arrayDiff(a,b,n,shift,mirror)
  local sum=0
  for i=1,n do
    local j
    if mirror then j=((shift-(i-1))%n)+1 else j=((i-1+shift)%n)+1 end
    local av,bv=tonumber(a[i]) or 0,tonumber(b[j]) or 0
    sum=sum+abs(av-bv)/max(.25,max(abs(av),abs(bv)))
  end
  return sum/n
end

function G.similarity(a,b)
  if not (a and b) then return 0 end
  local dd=0
  for i=1,5 do dd=dd+abs((a.dims and a.dims[i] or 0)-(b.dims and b.dims[i] or 0))/max(.25,max(abs(a.dims and a.dims[i] or 0),abs(b.dims and b.dims[i] or 0))) end
  dd=dd/5
  local mass=abs((a.massCount or 0)-(b.massCount or 0))/5
  for i=1,5 do
    mass=mass+abs((a.radial and a.radial[i] or 0)-(b.radial and b.radial[i] or 0))/max(.25,max(abs(a.radial and a.radial[i] or 0),abs(b.radial and b.radial[i] or 0)))
    mass=mass+.70*abs((a.massVertical and a.massVertical[i] or 0)-(b.massVertical and b.massVertical[i] or 0))
    mass=mass+.45*abs((a.massDensity and a.massDensity[i] or 0)-(b.massDensity and b.massDensity[i] or 0))
  end
  mass=mass/(6+5*.70+5*.45)
  -- Test all 8 rotations and both mirror directions. A rotated/mirrored prefab
  -- therefore remains highly similar instead of being credited as a new cloud.
  -- One physical rotation/mirror alignment must explain BOTH the outer
  -- silhouette and the internal occupancy. Choosing independent best
  -- alignments for each lets unrelated structures borrow two different
  -- rotations and falsely appear duplicate-like.
  local best,bestInternal,bestCombined=1e9,1e9,1e9
  for shift=0,7 do
    for _,mirror in ipairs({false,true}) do
      local sd=arrayDiff(a.silhouette or {},b.silhouette or {},8,shift,mirror)*.65+arrayDiff(a.top or {},b.top or {},8,shift,mirror)*.35
      local internal=arrayDiff(a.angular or {},b.angular or {},8,shift,mirror)
      local combined=sd*.68+internal*.32
      if combined<bestCombined then bestCombined,best,bestInternal=combined,sd,internal end
    end
  end
  local neg=abs((a.negative or 0)-(b.negative or 0))
  local hist=0
  for i=1,4 do hist=hist+abs((a.vertical and a.vertical[i] or 0)-(b.vertical and b.vertical[i] or 0))+abs((a.radialHist and a.radialHist[i] or 0)-(b.radialHist and b.radialHist[i] or 0)) end
  hist=hist/8
  local topo=0
  if a.topology and b.topology then
    for i=1,10 do
      local av,bv=tonumber(a.topology[i]) or 0,tonumber(b.topology[i]) or 0
      topo=topo+abs(av-bv)/max(.18,max(abs(av),abs(bv)))
    end
    topo=topo/10
  end
  local meso=abs((a.meso or 0)-(b.meso or 0))*.28+bestInternal*.27+hist*.20+topo*.25
  local micro=abs((a.micro or 0)-(b.micro or 0))
  local distance=.40*((dd+best)*.5)+.25*mass+.20*meso+.10*neg+.05*micro
  -- Calibrated against V94 stress populations (500 cumulus / 200 storm/high
  -- cloud samples). The raw normalized L1 distance is intentionally expanded:
  -- otherwise unrelated same-family structures bunch around 0.90 simply
  -- because taxonomy correctly constrains them to similar proportions. Exact
  -- identity remains 1.0, while natural within-family diversity spreads into a
  -- useful warning/inspection range. This scale is QA-only; it never changes
  -- runtime cloud morphology.
  return clamp(1-distance*2.35,0,1)
end

function G.key(g)
  if not g then return "" end
  return string.format("%d:%d:%d:%d",tonumber(g.ix) or 0,tonumber(g.iz) or 0,tonumber(g.formationSeed) or 0,tonumber(g.attempt) or 0)
end

return G
