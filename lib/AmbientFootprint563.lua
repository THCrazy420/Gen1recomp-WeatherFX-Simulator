-- S563 world-owned horizontal source support. Full widths are in lattice-cell
-- units, not projected pixels. Birth humidity/coverage and seed are immutable.
-- Cirrus ribbons and cellular high decks have distinct horizontal wavelengths;
-- no alpha boost, view dependence or regional Sc geometry replacement.
local M={}
local min,max,floor,sqrt=math.min,math.max,math.floor,math.sqrt
local scales={
  cumulus={.82,1.28,.72,1.10}, stratus={1.45,2.20,1.15,1.80},
  altocumulus={1.10,1.72,1.00,1.58}, altostratus={1.65,2.45,1.35,2.05},
  cirrus={1.65,2.65,1.02,1.68}, cirrocumulus={1.30,2.10,1.22,1.88},
  cirrostratus={1.80,2.65,1.48,2.18},
}
local function clamp(x,a,b) return max(a,min(b,tonumber(x) or a)) end
local function seedPart(seed,salt)
  local v=(floor(tonumber(seed) or 1)+salt*104729)%2147483647
  v=(v*48271)%2147483647;v=(v*48271)%2147483647
  return v/2147483647
end
function M.span(owner,cell)
  local q=owner and scales[owner.family]
  if not q then return nil end
  cell=clamp(cell,48,240)
  local a,b=seedPart(owner.seed,19),seedPart(owner.seed,43)
  local supply=.85+.20*clamp(owner.humidity,0,1)+.12*clamp(owner.coverage,0,1)
  return cell*(q[1]+(q[2]-q[1])*a)*supply,
         cell*(q[3]+(q[4]-q[3])*b)*supply
end
function M.radius(owner,cell)
  local x,z=M.span(owner,cell)
  if not x then return 0 end
  -- renderer's non-Cu region support uses .62*1.08 per axis; retain margin
  -- for the legacy cell's sub-cell centroid displacement in scheduling.
  return .78*sqrt(x*x+z*z)
end
-- Share the renderer's exact patch displacement, axis and connectivity.
-- Only the fractional position within the cell is fixed at birth. Layer
-- advection and each owner's local displacement remain live every frame.
local sin,cos,PI2=math.sin,math.cos,math.pi*2
local function hash2(x,z,salt)
  local v=sin(x*127.1+z*311.7+salt*74.7)*43758.5453123
  return v-floor(v)
end
-- V10R44: Stratocumulus organization is a LOW-FREQUENCY FIELD, not a
-- repeating 2x2 pair grid. Real Sc alternates between locally joined rolls,
-- irregular patches and broken gaps over mesoscale distance. Keep every
-- persistent world cell and the same cloud/puff budget, but replace the old
-- independent in-cell jitter with a bounded world-lattice displacement whose
-- axis/phase change only every several cells. Adjacent centres therefore have
-- unequal spacing without the old tight-pair / huge-gap cadence. Camera,
-- player, frustum and frame order are deliberately absent.
function M.ambientStratocumulusPatchOffset(c,generationSerial,cell)
  local ix,iz=tonumber(c and c.ix) or 0,tonumber(c and c.iz) or 0
  local gs=floor(tonumber(generationSerial) or 0)
  local mx,mz=floor(ix/4),floor(iz/4)
  local axis=hash2(mx,mz,2927+gs*17)*PI2
  local phase=hash2(mx,mz,2939+gs*19)*PI2
  local phase2=hash2(mx,mz,2953+gs*23)*PI2
  local ca,sa=cos(axis),sin(axis)
  local along=ix*ca+iz*sa
  local cross=-ix*sa+iz*ca
  -- V10R52 / research 786 + 319: organization must be geometric, not only
  -- optical. A stronger but still bounded low-frequency warp lets adjacent
  -- world cells compress into real cloud walls/patches and expand into open
  -- gaps. All centres remain inside their own persistent lattice cell, so
  -- identity/order is stable and no camera/player term can cause a jump.
  local rollAmp=.19+.065*hash2(mx,mz,2969+gs*29)
  local weaveAmp=.125+.050*hash2(mx,mz,2971+gs*31)
  local rollPhase=along*.93+phase
  local weavePhase=cross*.61+phase2
  local roll=sin(rollPhase)*rollAmp
  local weave=sin(weavePhase)*weaveAmp
  local fineX=(hash2(ix,iz,2981+gs*37)-.5)*.060
  local fineZ=(hash2(ix,iz,2999+gs*41)-.5)*.060
  local desiredX=max(.14,min(.86,.50+roll*ca-weave*sa+fineX))
  local desiredZ=max(.14,min(.86,.50+roll*sa+weave*ca+fineZ))
  local originalX=.12+hash2(ix,iz,232)*.76
  local originalZ=.12+hash2(ix,iz,233)*.76
  -- Connectivity now includes the actual local compression of this same
  -- warp. Negative divergence means neighbouring centres are converging,
  -- so those regions retain richer overlapping supports. Positive divergence
  -- naturally produces broken cells/clear openings. A slower topology term
  -- prevents one pure sine wave from becoming a visible procedural pattern.
  local divergence=rollAmp*.93*cos(rollPhase)+weaveAmp*.61*cos(weavePhase)
  local compression=max(0,min(1,.50-divergence*1.55))
  local topology=.5+.5*sin(along*.37+phase*.73)*cos(cross*.27+phase2*.61)
  local connect=max(0,min(1,.10+.52*topology+.48*compression))
  return (desiredX-originalX)*cell,(desiredZ-originalZ)*cell,axis,connect
end

-- V10R54 / research 319 + 342: Altocumulus organization lives on a
-- mesoscale mid-level field. Individual cloudlets remain persistent, but
-- neighboring world cells compress into irregular patches/bands and relax
-- into clear gaps. The offset is bounded inside each original lattice cell,
-- so this changes organization without camera-relative spawning/teleporting.
function M.ambientAltocumulusPatchOffset(c,generationSerial,cell)
  local ix,iz=tonumber(c and c.ix) or 0,tonumber(c and c.iz) or 0
  local gs=floor(tonumber(generationSerial) or 0)
  local mx,mz=floor(ix/5),floor(iz/5)
  local axis=hash2(mx,mz,3613+gs*17)*PI2
  local phase=hash2(mx,mz,3623+gs*19)*PI2
  local phase2=hash2(mx,mz,3631+gs*23)*PI2
  local ca,sa=cos(axis),sin(axis)
  local along=ix*ca+iz*sa
  local cross=-ix*sa+iz*ca
  local band=.145+.050*hash2(mx,mz,3643+gs*29)
  local weave=.095+.040*hash2(mx,mz,3659+gs*31)
  local bp=along*.71+phase;local wp=cross*.53+phase2
  local compress=sin(bp)*band;local meander=sin(wp)*weave
  local fineX=(hash2(ix,iz,3671+gs*37)-.5)*.055
  local fineZ=(hash2(ix,iz,3677+gs*41)-.5)*.055
  local desiredX=max(.18,min(.82,.50+compress*ca-meander*sa+fineX))
  local desiredZ=max(.18,min(.82,.50+compress*sa+meander*ca+fineZ))
  local originalX=.12+hash2(ix,iz,232)*.76
  local originalZ=.12+hash2(ix,iz,233)*.76
  local divergence=band*.71*cos(bp)+weave*.53*cos(wp)
  local localJoin=max(0,min(1,.50-divergence*1.70))
  local patch=.5+.5*sin(along*.31+phase*.61)*cos(cross*.23+phase2*.67)
  local connect=max(0,min(1,.16+.46*patch+.44*localJoin))
  return (desiredX-originalX)*cell,(desiredZ-originalZ)*cell,axis,connect
end

local offsets=setmetatable({},{__mode='k'})
function M.center(pop,o)
  local x,z=pop.position(o)
  if not (o.ix and o.iz) then return x,z end
  local p=offsets[o]
  if not p or p.ix~=o.ix or p.iz~=o.iz or p.family~=o.family or p.generation~=o.generation then
    local dx,dz=.76*(hash2(o.ix,o.iz,232)-.5),.76*(hash2(o.ix,o.iz,233)-.5)
    local patch=o.family=='stratocumulus' and M.ambientStratocumulusPatchOffset or
      o.family=='altocumulus' and M.ambientAltocumulusPatchOffset
    if patch then
      local a,b=patch(o,o.generation,1)
      dx,dz=dx+a,dz+b
    end
    p={ix=o.ix,iz=o.iz,family=o.family,generation=o.generation,dx=dx,dz=dz}
    offsets[o]=p
  end
  return x+pop.cell*p.dx,z+pop.cell*p.dz
end
return M
