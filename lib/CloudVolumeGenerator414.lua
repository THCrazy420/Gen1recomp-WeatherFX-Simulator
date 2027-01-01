local V=...
-- S414 PRIVATE, OFF by default: world-owned per-cloud R16F 3D source producer.
-- The SAME S413 genus grammar drives actual voxel density; NO fixed sample
-- atlas, no new StormCell/population/weather clock, and no screen-space cloud.
-- 128 x 96 x 24 original VDB registration is intentionally maintained.
-- Incremental slice construction and transactional A/B GPU uploads prevent
-- a half-ready cloud or an owner mismatch from reaching the ray marcher.
-- S676. The game loads the full recipe builder. A worker has already
-- received a completed recipe and only imports its sampling dependencies.
local samplerImport=V.samplerImport or V.require
local Grammar=samplerImport('CloudFormationSystem413')
-- S419 source anatomy is optional and only affects two ordinary-family
-- generated R16F recipes. Original S414 and physical front routes unchanged.
local Anatomy
local Anatomy531
local Ice564=samplerImport('IceAnatomy564')
local Morph575=samplerImport('CloudMorphology575')
local Layer672=samplerImport('LayerAnatomy672')
local Sc640=samplerImport('ScOwnerMaterial640')
local Sc641=samplerImport('ScRollMaterial641')
local Plumes658=samplerImport('CloudCondensate658')
local Sc643=samplerImport('ScMorphMaterial643')
local function getAnatomy531()
  if not Anatomy531 then Anatomy531=V.require('CloudAnatomy531') end
  return Anatomy531
end
local Regional541
local function getRegional541()
  if not Regional541 then Regional541=V.require('RegionalStratocumulus541') end
  return Regional541
end
local Regional542
local function getRegional542()
  if not Regional542 then Regional542=V.require('RegionalScBank542') end
  return Regional542
end
local Regional545
local function getRegional545()
  if not Regional545 then Regional545=V.require('RegionalScRoll545') end
  return Regional545
end
local Envelope483
local function getEnvelope483()
  if not Envelope483 then Envelope483=V.require('CloudVolumeEnvelope483') end
  return Envelope483
end
local function getAnatomy()
  if not Anatomy then Anatomy=V.require('CloudAnatomy419') end
  return Anatomy
end
local M={WIDTH=128,HEIGHT=96,DEPTH=24,MAX_OWNERS=12,SLICES_PER_FRAME=4,
  enabled=false,anatomyTrial=false,frame=0,entries={},loads=0,evictions=0,failures=0,
  completed=0,slicesBuilt=0,emptySlicesPacked=0,emptySlicesByGenus={},fallbacks=0,peakOwners=0,frameSlices=0,maxFrameSlices=0,
  _s439UploadBudgetActive=false,_s439UploadsFrame=0,_s439DeferredUploads=0,
  _S446MaterialQualificationTrial=false,_S456ConnectedCirrusFiberTrial=false,
  _S457CirrusHorizontalCoverageTrial=false,_S458ConnectedCirrusVeilTrial=false,
  _S460BridgedCirrusTissueTrial=false,_S483SourceEnvelopeAuditTrial=false,
  _S484ConservativeGeneratedIntervalTrial=false,
  _S531AllGenusSourceAnatomyTrial=false,
  _S640ScOwnerTrial=false,_S658SeededCondensateTrial=false,
  _S668CloudAnatomyTrial=false,_S669BackgroundVolumesTrial=false,_S671BoundaryTrial=false,
  _S672LayerAnatomyTrial=false,
  _S643ScMorphTrial=false,
  _S645ScMoistureTrial=false,
  _S590AcVolumeTrial=false,
  _S584ColumnFieldTrial=false,
  -- S537 PRIVATE/OFF: source-owned, roll-registered 3-D Stratocumulus underside.
  _S537RootedStratocumulusTrial=false,
  -- S538 PRIVATE/OFF: connected wind-sheared Sc decks + 3-D edge erosion,
  -- explicitly replacing the S537 stack of independent ellipsoidal puffs.
  _S538ShearedStratocumulusDeckTrial=false,
  -- Opt-in only on the existing S531/S538 connected Sc source.
  _S540StratocumulusFoldTrial=false,
  _S541RegionalStratocumulusTrial=false,
  _S542RegionalScBankTrial=false,
  _S545ScRollReliefTrial=false,_S546ShearedFoldsTrial=false,
  -- Source-birth wind and footprint survive GPU eviction or trial A/B.
  _s540Formation={},
  -- S532 PRIVATE/OFF: retain a visible READY source while a replacement
  -- revision is built/uploaded, with only two additional temporary pairs.
  _S532AtomicRevisionHandoffTrial=false,S532_EXTRA_STAGING=2,
  _s532Desired={},_s532Fallbacks=0,_s532Promotions=0,_s532Retired=0}
local floor,ceil,min,max,abs,sqrt,sin,cos=math.floor,math.ceil,math.min,math.max,math.abs,math.sqrt,math.sin,math.cos
local PI=math.pi
local function clamp(x,a,b) if x<a then return a elseif x>b then return b else return x end end
local function smooth(x) x=clamp(x,0,1);return x*x*(3-2*x) end
local function mix(a,b,t) return a+(b-a)*t end
local function finite(x,d) return type(x)=='number' and x==x and x>-1e12 and x<1e12 and x or d end
-- Half precision (little-endian) prequantization for positive optical density.
-- A 1025-entry lookup makes the hot voxel loop avoid expensive packing, FFI,
-- host APIs and massive per-voxel string.char allocations.
local LUT={[0]=string.char(0,0)}
-- A managed worker rebuilds this table on every launch. The input grid
-- i/1024 is exactly representable. Each octave starts at 2^exponent
-- and advances by a fixed number of half-precision mantissa units.
for exponent=-10,0 do
  local first=2^(10+exponent)
  local step=1024/first
  local bits=(15+exponent)*1024
  for i=first,min(2*first-1,1024) do
    LUT[i]=string.char(bits%256,floor(bits/256))
    bits=bits+step
  end
end
-- Each family's parameters produce different ellipsoids, limbs and depth.
-- Not a set of silhouette images: recipe centres and 3D erosion are a pure
-- function of immutable storm identity, formation environment and age phase.
local FAMILY={
 cirrus={.14,.28,.09,.45,.48},cirrocumulus={.24,.29,.12,.71,.45},
 cirrostratus={.82,.65,.10,.20,.62},altocumulus={.35,.33,.19,.69,.58},
 altostratus={.83,.67,.22,.24,.75},cumulus={.32,.35,.40,.78,.80},
 stratocumulus={.50,.42,.21,.59,.72},stratus={.84,.76,.12,.26,.73},
 nimbostratus={.84,.72,.30,.42,.88},cumulonimbus={.31,.35,.47,.91,.99},
}
-- A source-space continuous field (UVW). A rooted trunk bridges the lower
-- condensate to branch lobes while true 3D noise varies every surface; Y-only
-- horizontal shelves and camera-distance-dependent displacements are absent.
local function rise(r,x,y,z,phase)
  -- Keep the physical base and registration fixed. B grows from A along
  -- the immutable parcel's lean, with maximum lift near the upper lobes.
  local h=clamp((y+.88)/1.88,0,1)
  local ascent=clamp(phase,0,1)*4*h*(1-h)
  -- S576: growth deforms the interior, but cannot move a storage face
  -- into occupied material. At the domain boundary the mapping is identity
  -- along its normal, preserving the physical zero-density boundary.
  x=x-ascent*h*.15*r.leanX*max(0,1-x*x)
  z=z-ascent*h*.15*r.leanZ*max(0,1-z*z)
  y=y-ascent*(.10+.10*r.ascent)*max(0,1-y*y)
  return x,y,z
end
local function parcelSource(r,w,n,phase,rowWidth)
  if r._s555RisingTower and phase>0 then
    for i=1,n do w.x[i],w.y[i],w.z[i]=rise(r,w.x[i],w.y[i],w.z[i],phase) end
  end
  getAnatomy531().parcels(r,w,n,phase,rowWidth)
end
local function sourceAt(r,x,y,z,phase)
  if r and r._s672 then return Layer672.sample(r,x,y,z,phase) end
  if r and r._s640Sc then return (r._s640Sc.is643 and Sc643 or r._s640Sc.is641 and Sc641 or Sc640).sample(r._s640Sc,x,y,z,phase) end
  if r and r._s564Ice then return Ice564.sample(r,x,y,z,phase) end
  if r and r._s545RollRelief then return Regional545.sample(r._s541Tile,x,y,z,phase or 0) end
  if r and r._s542Bank then return Regional542.sample(r._s541Tile,x,y,z,phase or 0) end
  if r and r._s541Tile then return Regional541.sample(r._s541Tile,x,y,z,phase or 0) end
  if r and r._s531Anatomy==true and getAnatomy531().SUPPORTED[r.family] then
    if r._s555RisingTower and phase and phase>0 then
      x,y,z=rise(r,x,y,z,phase)
    end
    local value=getAnatomy531().sample(r,x,y,z,phase)
    if value~=nil then return value end
  end
  if r and r._s419Anatomy==true and getAnatomy().SUPPORTED[r.family] then
    local value=Anatomy.sample(r,x,y,z,phase)
    if value~=nil then return value end
  end
  local shape=FAMILY[r.family]
  if not shape then return 0 end
  local rx,rz,ry,erosion,gain=shape[1],shape[2],shape[3],shape[4],shape[5]
  -- S497: the persistent formation recipe modifies TRUE 3D source anatomy
  -- as well as the 19-puff silhouette. The default path is EXACTLY unchanged.
  if r._s497Variation then
    rx=rx*r.aspectX;rz=rz*r.aspectZ;ry=ry*r.aspectY
  end
  phase=finite(phase,0)
  local shift=phase*.13
  local wave=sin(4.3*x+2.1*y+3.7*z+r.hash*.000031+shift)*
             sin(2.3*x-3.9*y+4.9*z+r.hash*.000023-shift*.75)
  local shear=smooth((y+.84)/1.55)
  local ux=x-(r.leanX or 0)*shear*.17
  local uz=z-(r.leanZ or 0)*shear*.17
  local base=0
  if r.mode=='tower' then
    local rootX,rootZ=ux/.62,uz/.65
    local rootY=(y+.72)/.40
    base=max(0,1-(rootX*rootX+rootZ*rootZ+rootY*rootY))*.68
  elseif r.mode=='shield' or r.mode=='veil' or r.mode=='roll' then
    local v=1-(ux/(rx*1.02))^2-(uz/(rz*1.02))^2-((y+.22)/(ry*1.35))^2
    base=max(0,v)*(r.mode=='shield' and .51 or .42)
  end
  local body=base
  for i=1,r.count do
    local l=r.lobes[i]
    local lx=l.x*(.94+.09*sin(l.phase))
    local lz=l.z*(.94+.10*cos(l.phase))
    local ly=l.y*.78+(r.mode=='tower' and .06 or -.10)
    if r.mode=='fiber' then
      lx=lx+(y+.25)*(r.leanX or 0)*.22
      lz=lz+(y+.25)*(r.leanZ or 0)*.20
      ly=.22+l.y*.16
    elseif r.mode=='shield' or r.mode=='veil' then
      ly=-.22+l.y*.19
    end
    local invx=1/(rx*(.77+.61*l.radius))
    local invz=1/(rz*(.78+.63*l.radius))
    local invy=1/(ry*(.80+.73*l.height))
    local bx=(ux-lx)*invx;local bz=(uz-lz)*invz;local by=(y-ly)*invy
    local q=1-(bx*bx+bz*bz+by*by)
    if q>0 then
      local v=q*q*(.78+.23*l.radius)
      -- Soft union maintains varied peaks and avoids identical stacked discs.
      if v>body then body=v else body=body+.19*v*(1-body) end
    end
    if r.mode=='tower' then
      -- A continuous tapered 3D feeder from the root to every upper cell.
      local t=clamp((y+.73)/(ly+.83),0,1)
      local cx=lx*t*.85;local cz=lz*t*.85
      local sr=.25*(1-t)+.135*t
      local reach=(ux-cx)^2+(uz-cz)^2
      if y>=-.88 and y<ly+.05 and reach<sr*sr then
        local conn=(1-reach/(sr*sr))*.26*smooth((y+.88)/.23)
        if conn>body then body=conn end
      end
    end
  end
  -- S456 private generated-source cirrus repair (OFF by default). The
  -- original fiber recipe only unions scattered small ellipsoids; unlike the
  -- tower generator it has no shared trunk, leaving sparse and sometimes
  -- disconnected R16F material. Build connected STREAMLINES within the same
  -- existing owner/UVW. All paths begin on the original first-lobe root and
  -- taper into wind-sheared high-ice ends. Do not create clouds, world IDs,
  -- sprites, cards, off-owner voxels, or time-/camera-dependent new anchors.
  if M._S456ConnectedCirrusFiberTrial==true and r.family=='cirrus' and r.mode=='fiber' then
    local theta=2*PI*((r.hash%16381)/16381)
    local npaths=min(4,max(2,r.count))
    local root=r.lobes[1]
    local fx=root.x*(.94+.09*sin(root.phase))
    local fz=root.z*(.94+.10*cos(root.phase))
    local fy=.22+root.y*.16
    local branchBody=0
    for j=1,npaths do
      local l=r.lobes[j]
      -- Distinct directions but a common physical condensation root.
      local az=theta+(j-1.0-(npaths-1.0)*.5)*.38+.12*sin(l.phase)
      local dx,dz=cos(az),sin(az)
      local along=(ux-fx)*dx+(uz-fz)*dz
      local cross=-(ux-fx)*dz+(uz-fz)*dx
      local reach=(.46+.23*(r.fiber or .8))*(.82+.27*l.radius)
      local t=clamp(along/max(.15,reach),0,1)
      local bend=.09*sin(t*3.1+l.phase)*t+.022*(j-2)*t
      local shearBend=.07*(r.leanX or 0)*t*t
      local height=fy+(.06*(l.y-root.y)+.025*sin(t*4.2+l.phase))*t+.035*(r.tilt or 0)*t
      local halfWidth=(.135+.027*l.radius)*(.96-.25*t)
      local halfHeight=(.165+.030*l.height)*(.98-.20*t)
      local lateral=(cross-bend-shearBend)/max(.035,halfWidth)
      local vertical=(y-height)/max(.035,halfHeight)
      local tube=smooth(1-(lateral*lateral+vertical*vertical))
      local fore=smooth((along+.10)/.17)
      local aft=1-smooth((along-reach*.68)/max(.10,reach*.35))
      local ice=(.65+.27*sin(6.1*t+l.phase+phase*.13))
      branchBody=max(branchBody,.82*tube*fore*aft*ice)
    end
    -- A single generation source and one physical wet root. Keep a 20%
    -- original-lobe contribution while replacing its scattered silhouette
    -- with source-connected ice-fiber tissue. This removes disconnected
    -- leftover ellipsoid impostors without deleting the connected root.
    local rootDist=((ux-fx)/.18)^2+((uz-fz)/.19)^2+((y-fy)/.16)^2
    local commonRoot=.72*smooth(1-rootDist)
    body=max(body*.20,branchBody,commonRoot)
  end
  -- S458 PRIVATE OPT-IN. Reconnect the original seeded high-ice generator
  -- through three volumetric, forked wind-sheared bands. This is material in
  -- persistent world UVW (no screen quad, no new cloud owner or 2D texture).
  -- Bands taper in every dimension; their centre altitude curls separately
  -- along their lengths and cross-section, so this is not a planar sheet.
  if M._S458ConnectedCirrusVeilTrial==true and r.family=='cirrus' and r.mode=='fiber' then
    local root=r.lobes[1]
    local rx0=root.x*(.94+.09*sin(root.phase))
    local rz0=root.z*(.94+.10*cos(root.phase))
    local theta=2*PI*((r.hash%16381)/16381)
    local dirx,dirz=cos(theta),sin(theta)
    local along=(ux-rx0)*dirx+(uz-rz0)*dirz
    local cross=-(ux-rx0)*dirz+(uz-rz0)*dirx
    local weave=0
    for j=1,3 do
      local l=r.lobes[j]
      local offset=(j-2)*.285
      local swept=.055*sin(along*3.7+l.phase)+.025*(r.tilt or 0)*along*along
      local breadth=(.175+.022*l.radius)*(1-.18*smooth((abs(along)-.47)/.4))
      local edge=smooth(1-((cross-offset-swept)/breadth)^2)
      local progress=smooth((along+.94)/.24)*(1-smooth((along-.73)/.23))
      local midY=.20+.045*sin(along*3.4+l.phase)+.031*sin(cross*5.5+l.phase)
        +.026*(r.leanX or 0)*along
      local halfY=.135+.033*l.height
      local volume=smooth(1-((y-midY)/halfY)^2)
      local wisps=.78+.12*sin(8.1*along-3.7*cross+l.phase+phase*.11)
      weave=max(weave,.89*edge*progress*volume*wisps)
    end
    body=max(body,weave)
  end
  -- S460 PRIVATE OPT-IN. Root-registered high-ice filament junctions,
  -- NOT a sky overlay or extra cloud. S459 native pixel evidence showed
  -- sparse R16F hits inside the correctly projected, ray-hit S458 owner.
  -- Add interconnected but perforated 3D branch tissue to that SAME
  -- original world owner: three wind-sheared high-ice spines, with
  -- alternating altitude and two curved transversal joins. All coordinates
  -- derive from its fixed formation recipe. No camera, time, new identity,
  -- fake alpha or storm-family changes; generator cache gets a new revision.
  if M._S460BridgedCirrusTissueTrial==true and
      M._S458ConnectedCirrusVeilTrial==true and
      M._S456ConnectedCirrusFiberTrial==true and
      r.family=='cirrus' and r.mode=='fiber' then
    local root=r.lobes[1]
    local rx0=root.x*(.94+.09*sin(root.phase))
    local rz0=root.z*(.94+.10*cos(root.phase))
    local theta=2*PI*((r.hash%16381)/16381)
    local dx,dz=cos(theta),sin(theta)
    local along=(ux-rx0)*dx+(uz-rz0)*dz
    local cross=-(ux-rx0)*dz+(uz-rz0)*dx
    local gain460=0
    local longitudinal=smooth((along+.965)/.31)*(1-smooth((along-.735)/.28))
    for j=1,3 do
      local l=r.lobes[j]
      local lateralOffset=(j-2)*.285
      local eddy=.078*sin(along*2.9+l.phase)+.037*sin(along*6.1-l.phase)
      local centerCross=lateralOffset+eddy+.036*(r.leanZ or 0)*along
      local width=(.215+.022*l.radius)*(.91-.12*smooth((abs(along)-.53)/.36))
      local across=smooth(1-((cross-centerCross)/width)^2)
      local midY=.165+(j-2)*.070+.092*sin(along*2.65+l.phase)+
        .041*sin(cross*4.7+l.phase)+.033*(r.leanX or 0)*along
      local halfY=.155+.040*l.height
      local thick=smooth(1-((y-midY)/halfY)^2)
      local erosion=.79+.21*sin(along*7.2-cross*4.3+l.phase+phase*.10)*
                               sin(y*9.1+along*3.9-l.phase)
      gain460=max(gain460,.91*longitudinal*across*thick*erosion)
    end
    -- Each junction bends through actual XYZ to meet adjacent seeded spines.
    -- Different start/end positions prevent an unphysical even-height slab.
    for j=1,2 do
      local l=r.lobes[j]
      local position=-.40+j*.47+.07*sin(l.phase)
      local path=smooth(1-((along-position)/.37)^2)
      local t=smooth((along-position+.37)/.74)
      local offset=((j-2)*.285)*(1-t)+((j-1)*.285)*t
      local curve=offset+.038*sin(7.7*along+l.phase)
      local across=smooth(1-((cross-curve)/.145)^2)
      local midY=.165+.04*sin(along*5.1+l.phase)+.06*sin(cross*4.2+l.phase)
      local thick=smooth(1-((y-midY)/.17)^2)
      gain460=max(gain460,.67*path*across*thick)
    end
    -- Soft union: retain genuine S458 gaps, but new parent-rooted junctions
    -- are dense 3D material, not a shader extinction multiplier.
    body=max(body,gain460)
  end
  -- 3-axis erosion preserves macro anatomy but opens asymmetric valleys.
  -- Its domain travels coherently during the two-age morph, not independently
  -- randomized frames (which would produce shimmering/teleporting lobes).
  local n=wave*.50 + sin(7.7*x-4.6*z+5.3*y+r.hash*.000019+phase*.27)*.25
  local mask=smooth((body-(.052+.10*erosion*n))/.55)
  local density=body*mask*(.82+.17*n)*gain*(.76+.24*r.saturation)
  if r.mode=='tower' and y<-.75 then density=density*max(0,smooth((y+1)/.22)) end
  if abs(x)>.995 or abs(z)>.995 or abs(y)>.995 then density=0 end
  return clamp(density,0,1)
end
local function scSource658(r)
  if r._s640Sc then return r._s640Sc.is643 and Sc643 or r._s640Sc.is641 and Sc641 or Sc640 end
end
function M.sample(r,x,y,z,phase)
  if not (r and r._s658) then return sourceAt(r,x,y,z,phase) end
  local p,sc=r._s658,scSource658(r)
  local c=Plumes658.column(p,x,z,phase or 0)
  if sc and c then c.sc=sc.column(p.roll,c[1],c[2],phase or 0) end
  return Plumes658.sample(p,r,c,y,sourceAt,sc)
end
-- Scratch is bounded by the largest single layer. Every element is a
-- permanent LUT string. The packed slice returned below is independent.
local packedCells={}
-- S674/S675. For seeded bank, parcel and layer sources. Traverse the exact
-- supported columns in the original row-major order, counting empty
-- cells without repeatedly dispatching the sampler. A zero sample
-- affects only samples, never mass, peak, occupancy or the column sum.
-- The envelope observer still visits every voxel through the full path.
local function compactColumnSlice(recipe,layer,width,height,depth,y,m,columns,sc,work,count)
  local k=width*height
  local p=recipe._s658
  m.samples=m.samples+k
  if layer==depth then
    if p then p.columns=nil elseif sc then recipe._s640Columns=nil else recipe._s564Columns=nil end
  end
  if (p and abs(y)>=.948) or (recipe._s672 and abs(y)>=.953)
      or (recipe._s564Ice and not p and not sc and abs(y)>=.96) then return string.rep(LUT[0],k) end
  local cells=packedCells
  for i=1,k do cells[i]=LUT[0] end
  local occupied,peak,mass,cm=m.occupied,m.peak,m.mass,m.columnMass
  -- Cu and Ac already have a dense row-major slab. Only the first
  -- count indices belong to this layer in the reusable workspace.
  local indices=work and work.index or columns.indices
  local simple=not work and not p and (sc or (recipe._s672 and Layer672 or Ice564))
  for i=1,count or #indices do
    local j=indices[i]
    local value
    if work then value=work.rho[i]
    elseif simple then value=simple.sampleColumn(columns[j],y)
    else value=Plumes658.sample(p,recipe,columns[j],y,sourceAt,sc) end
    if value>0 then
      local packedIndex=min(1024,floor(value*1024+.5))
      cells[j]=LUT[packedIndex]
      occupied=occupied+(value>.035 and 1 or 0)
      peak=max(peak,value)
      mass=mass+value
      cm[j]=(cm[j] or 0)+value
    end
  end
  m.occupied,m.peak,m.mass=occupied,peak,mass
  return table.concat(cells,"",1,k)
end
function M.makeSlice(recipe,layer,phase,width,height,depth,sourceEvidence)
  width=width or M.WIDTH;height=height or M.HEIGHT;depth=depth or M.DEPTH
  local y=-1+2*(layer-.5)/depth
  -- Fill a mathematically empty slice directly. Preserve the existing four
  -- scheduled slices, exactly the R16F zero bits and the original grid sizes.
  -- Audited envelope captures still visit every voxel with their observer.
  if recipe._s531Anatomy and not recipe._s541Tile and not recipe._s640Sc and not recipe._s658 and not recipe._s672 and
      not (sourceEvidence and sourceEvidence._s483) and
      not recipe._s564Ice and getAnatomy531().emptyLayer(recipe,y) then
    if sourceEvidence then sourceEvidence.samples=sourceEvidence.samples+width*height end
    M.emptySlicesPacked=M.emptySlicesPacked+1
    M.emptySlicesByGenus[recipe.family]=(M.emptySlicesByGenus[recipe.family] or 0)+1
    return string.rep(LUT[0],width*height)
  end
  -- S457: optional CPU-only horizontal column-integrated density evidence.
  -- This does not modify source sample or R16F output.
  local columnMass=sourceEvidence and sourceEvidence.columnMass or nil
  local tile=recipe._s541Tile
  local source=recipe._s545RollRelief and Regional545 or (recipe._s542Bank and Regional542 or Regional541)
  local columns=tile and source.columns(tile,width,height,phase) or nil
  local iceColumns
  local layerSource=recipe._s672 and Layer672 or Ice564
  if recipe._s564Ice or recipe._s672 then
    local cached=recipe._s564Columns
    if not cached or cached.phase~=phase or cached.width~=width or cached.height~=height then
      cached={phase=phase,width=width,height=height,values=layerSource.columns(recipe,width,height,phase)}
      recipe._s564Columns=cached
    end
    iceColumns=cached.values
    if not recipe._s658 and not recipe._s640Sc and columnMass and not sourceEvidence._s483 then
      if not iceColumns.indices then
        local indices={}
        for i=1,width*height do if iceColumns[i] then indices[#indices+1]=i end end
        iceColumns.indices=indices
      end
      return compactColumnSlice(recipe,layer,width,height,depth,y,sourceEvidence,iceColumns)
    end
  end
  local scColumns,scSource,condensate
  if recipe._s658 then
    local p=recipe._s658
    scSource=scSource658(recipe)
    if not p.columns or p.phase~=phase or p.width~=width or p.height~=height then
      p.phase,p.width,p.height=phase,width,height
      p.columns=Plumes658.columns(p,width,height,phase,scSource)
    end
    condensate=p.columns
    if (condensate.indices or abs(y)>=.948) and columnMass and not sourceEvidence._s483 then
      return compactColumnSlice(recipe,layer,width,height,depth,y,sourceEvidence,condensate,scSource)
    end
  elseif recipe._s640Sc then
    scSource=recipe._s640Sc.is643 and Sc643 or recipe._s640Sc.is641 and Sc641 or Sc640
    local cached=recipe._s640Columns
    if not cached or cached.phase~=phase or cached.width~=width or cached.height~=height then
      cached={phase=phase,width=width,height=height,values=scSource.columns(recipe._s640Sc,width,height,phase)}
      -- Workers may reuse age A's grid. Its support list is age-specific.
      cached.values.indices=nil
      recipe._s640Columns=cached
    end
    scColumns=cached.values
    if columnMass and not sourceEvidence._s483 then
      if not scColumns.indices then
        local indices={}
        local coverage=recipe._s640Sc.is641 and 1 or 3
        for i=1,width*height do
          if scColumns[i][coverage]>0 then indices[#indices+1]=i end
        end
        scColumns.indices=indices
      end
      return compactColumnSlice(recipe,layer,width,height,depth,y,sourceEvidence,scColumns,scSource)
    end
  end
  -- S696. Cu has a common condensation base above -.777. Below
  -- -.800 the seeded development term is zero for intact towers and
  -- the residual root offset is bounded by .04*(.7+.42)*.5=.0224.
  -- Rising towers can only shift this sample lower. Fractus retains
  -- its original variable lift and therefore uses the ordinary path.
  if columnMass and not sourceEvidence._s483 and y<=-.801 and
      recipe._s531Anatomy and recipe._s581CoherentBody and recipe.family=='cumulus' and
      recipe._s575Morph and recipe._s575Morph.rough<=1 and
      (not recipe._s658 or (recipe._s658.cu and not recipe._s658.broken)) then
    sourceEvidence.samples=sourceEvidence.samples+width*height
    return string.rep(LUT[0],width*height)
  end
  local work,count
  if not (condensate or columns or scColumns or iceColumns)
      and recipe._s531Anatomy and recipe._s575Morph and columnMass and not sourceEvidence._s483
      and ((recipe._s581CoherentBody and (recipe.family=='cumulus' or recipe.family=='altocumulus'))
        or recipe.family=='stratus' or recipe.family=='altostratus')
      and width<=64 and height<=48 and not (recipe._s585MidUpdraft or recipe._s586MidCluster
        or (recipe._s587SpatialCluster and not recipe._s590AcVolume)) then
    work,count=getAnatomy531().plainSlab696(recipe,width,height,y,phase,parcelSource)
    return compactColumnSlice(recipe,layer,width,height,depth,y,sourceEvidence,nil,nil,work,count)
  end
  if condensate and not scSource and recipe._s581CoherentBody and recipe._s531Anatomy
      and recipe._s575Morph and abs(y)<.948 then
    work,count=Plumes658.slab(recipe._s658,recipe,condensate,y,phase,parcelSource,columnMass and not sourceEvidence._s483)
    if columnMass and not sourceEvidence._s483 then
      return compactColumnSlice(recipe,layer,width,height,depth,y,sourceEvidence,condensate,nil,work,count)
    end
  end
  local cells=packedCells;local k=0
  local parcel=0
  for z=1,height do
    local vz=-1+2*(z-.5)/height
    for x=1,width do
      local vx=-1+2*(x-.5)/width
      local sample
      if work then
        if condensate[k+1] then parcel=parcel+1;sample=work.rho[parcel] else sample=0 end
      elseif condensate then sample=Plumes658.sample(recipe._s658,recipe,condensate[k+1],y,sourceAt,scSource)
      elseif scColumns then sample=scSource.sampleColumn(scColumns[k+1],y)
      elseif iceColumns then sample=layerSource.sampleColumn(iceColumns[k+1],y)
      elseif columns then sample=source.sampleColumn(tile,columns,k+1,y)
      else sample=M.sample(recipe,vx,y,vz,phase) end
      local packedIndex=clamp(floor(sample*1024+.5),0,1024)
      -- S446: reuse ORIGINAL 3D generator density before R16F packing. Only
      -- collect evidence on explicitly opted-in private samples; NEVER modify
      -- a single voxel, its procedural grammar, packing or upload schedule.
      if sourceEvidence then
        -- S483: observe the ACTUAL unmodified source value about to be
        -- quantized into R16F; only private audit mode pays this cost.
        if sourceEvidence._s483 then
          getEnvelope483().observe(sourceEvidence._s483,x,layer,z,sample,packedIndex)
        end
        sourceEvidence.samples=sourceEvidence.samples+1
        sourceEvidence.occupied=sourceEvidence.occupied+(sample>0.035 and 1 or 0)
        if sample>sourceEvidence.peak then sourceEvidence.peak=sample end
        sourceEvidence.mass=sourceEvidence.mass+sample
        if columnMass and sample>0 then
          local ci=(z-1)*width+x
          columnMass[ci]=(columnMass[ci] or 0)+sample
        end
      end
      k=k+1;cells[k]=LUT[packedIndex]
    end
  end
  if columns and layer==depth then tile.columns=nil end
  if iceColumns and layer==depth then recipe._s564Columns=nil end
  if scColumns and layer==depth then recipe._s640Columns=nil end
  if condensate and layer==depth then recipe._s658.columns=nil end
  return table.concat(cells,"",1,k)
end
-- S690. Fold only complete compact ages. Keep the original optical-depth
-- reduction order and the separate row-major Ci coverage diagnostic. Raw
-- makeSlice callers and the full-size inspection path retain every column.
function M.finishColumns690(m,w,h,family,layers)
  local columns,count,sum,total=m.columnMass,0,0,0
  for _,v in pairs(columns) do
    total=total+v
    if v>=.12 then count=count+1;sum=sum+v end
  end
  if family=='cirrus' then
    total=0
    for i=1,w*h do total=total+(columns[i] or 0) end
  end
  m.columnCount690,m.columnSum690,m.columnTotal690=count,sum,total
  m.columnMass=nil
  -- Test actual packed bytes, including all nonzero density below the
  -- occupancy cutoff. Keep interior gaps and union the two ages on upload.
  local empty=string.rep(LUT[0],w*h)
  local first,last=0,0
  for i=1,#layers do
    if layers[i]~=empty then
      if first==0 then first=i end
      last=i
    end
  end
  m.firstLayer690,m.lastLayer690=first,last
end
-- S678_END_CPU_SAMPLER
-- Managed workers only consume the module above this point. Texture
-- ownership, cache policy and request scheduling stay with the renderer.
-- S695. Managed jobs receive a complete immutable birth recipe. Only
-- the foreground constructs or revises it. Keep the builder outside
-- the sampler bytes sent to and compiled in every new worker VM.
local function ownerSignature(key,family)
  if type(key)~='string' or #key==0 or #key>192 or FAMILY[family]==nil then return nil end
  return family..':'..key
end
function M.recipe(ownerKey,family,environment)
  local key=ownerSignature(ownerKey,family)
  if not key then return nil,'invalid-owner-or-family' end
  local env=environment or {}
  -- Formation conditions are captured when first created; drawing, panning,
  -- culling and changes to weather *after formation* cannot reseed the volume.
  -- This producer also runs after GPU eviction. Current projected coverage,
  -- optical depth and drift are presentation inputs, not saved birth data.
  -- The world formation key and its genus select the intrinsic water field.
  -- The existing atmospheric envelope still drives the live cloud outside it.
  local birth=M._S555OwnerMaterial and {} or env
  local saved
  if ownerKey:match('^ambient:') then
    local id=ownerKey:match('(s559:%d+)$')
    if id then
      local ok,pop=pcall(V.require,'AmbientPopulation559')
      if ok and pop and pop.findOwner then saved=pop.findOwner(id,family) end
    end
  end
  local seedKey=ownerKey
  if saved then
    birth={humidity=saved.humidity,shear=saved.wind,convection=({humilis=.22,mediocris=.52,congestus=.83,castellanus=.66})[saved.subtype] or .36}
    seedKey=ownerKey..':birth:'..tostring(saved.seed)
  end
  local recipe=Grammar.derive({
    _frontVolumeOwnerKey=seedKey,genomeFormationSeed=1,
    visualHumidity=clamp(finite(birth.humidity,.65),0,1),
    vShear=clamp(finite(birth.shear,.45),0,1),
    convectiveEnergy=clamp(finite(birth.convection,.72),0,1),
  },family,nil)
  if recipe and saved then recipe._s617BirthSeed=saved.seed end
  if recipe and env._s564Compact then
    -- Keep a direct compact recipe identical to its registered ice source.
    recipe._s562FiniteIce=family=='cirrus' or family=='cirrocumulus'
  end
  if recipe and M._S531AllGenusSourceAnatomyTrial==true and
      getAnatomy531().SUPPORTED[family] then
    recipe._s531Anatomy=true
    recipe._s590AcVolume=family=='altocumulus' and M._S590AcVolumeTrial==true
    -- S590 uses the S587 spatial anchors. S584 reuses the S582 ice coordinates.
    -- Neither lower-level structure selects a separate source revision.
    recipe._s587SpatialCluster=recipe._s590AcVolume
    recipe._s581CoherentBody=env._s564Compact==true and (family=='altocumulus' or family=='cumulus')
    recipe._s584ColumnField=family=='cirrocumulus' and M._S584ColumnFieldTrial==true
    recipe._s582CellField=recipe._s584ColumnField
    recipe._s564Ice=recipe._s584ColumnField or
      (env._s564Compact==true and (recipe._s562FiniteIce or family=='cirrostratus'))
    recipe._s582Crown=env._s564Compact==true and family=='cumulus'
    recipe._s621Relief=recipe._s582Crown and M._S621ConvectiveReliefTrial==true
    recipe._s625Folds=recipe._s621Relief and M._S624HighDetailTrial==true and M._S625FoldedCondensateTrial==true
    recipe._s575Morph=Morph575.profile(family,saved or {humidity=recipe.humidity,shear=recipe.shear},recipe.hash)
    if M._S672LayerAnatomyTrial and saved and env._s564Compact and Layer672.supported[family] then
      recipe._s672=Layer672.prepare(recipe,saved,V.require('CloudArchitecture'))
    end
    if M._S658SeededCondensateTrial and saved and env._s564Compact and
        (family=='cumulus' or family=='altocumulus' or (family=='stratocumulus' and M._S640ScOwnerTrial)) then
      recipe._s658=Plumes658.prepare(saved,recipe,M._S668CloudAnatomyTrial==true)
      recipe._s658.edge671=recipe._s658.anatomy and M._S671BoundaryTrial==true or false
    end
    if family=='stratocumulus' and saved and env._s564Compact and M._S640ScOwnerTrial then
      recipe._s640Sc=(M._S643ScMorphTrial and Sc643 or Sc640).prepare(saved,recipe._s575Morph,M._S643ScMorphTrial and M._S645ScMoistureTrial)
      if recipe._s658 then recipe._s658.roll=recipe._s640Sc end
      return recipe
    end
    recipe._s555RisingTower=M._S555OwnerMaterial and
      (family=='cumulus' or family=='cumulonimbus')
    -- Reuse the ORIGINAL owner/genome; revision changes only the R16F material.
    recipe._s538ShearedDeck=(family=='stratocumulus' and M._S538ShearedStratocumulusDeckTrial==true)
    recipe._s537RootedRoll=(family=='stratocumulus' and not recipe._s538ShearedDeck and M._S537RootedStratocumulusTrial==true)
    recipe._s540Fold=recipe._s538ShearedDeck and M._S540StratocumulusFoldTrial==true
    if recipe._s540Fold and M._S541RegionalStratocumulusTrial==true and
        getRegional541().parse(ownerKey) then
      if M._S542RegionalScBankTrial==true then
        recipe._s541Tile=getRegional542().prepare(ownerKey,V.require('WindEngine'),V.require('CloudArchitecture').peek())
        recipe._s542Bank=true
        recipe._s542Anchored=true
        if M._S545ScRollReliefTrial==true then
          getRegional545()
          recipe._s545RollRelief=true
          recipe._s541Tile._s546ShearedFolds=M._S546ShearedFoldsTrial==true
        end
      else
        recipe._s541Tile=Regional541.prepare(ownerKey,V.require('WindEngine'))
      end
      recipe._s541Regional=true
    elseif recipe._s540Fold then
      local formation=M._s540Formation[ownerKey]
      if not formation then
        local wind=V.require('WindEngine')
        local wx,wz=wind.direction()
        local hx=max(1,finite(env.halfX,1))
        local hz=max(1,finite(env.halfZ,1))
        local unit=sqrt(hx*hz)
        formation={windX=wx,windZ=wz,scaleX=hx/unit,scaleZ=hz/unit}
        M._s540Formation[ownerKey]=formation
      end
      recipe._s540Formation=formation
    end
    if not recipe._s541Regional and not env._s564Compact and not recipe._s564Ice then getAnatomy531().prepare(recipe) end
  end
  if recipe and not recipe._s531Anatomy and M.anatomyTrial==true and getAnatomy().SUPPORTED[family] then
    recipe._s419Anatomy=true
    Anatomy.prepare(recipe)
  end
  return recipe
end
local function releaseOne(entry)
  if not entry then return end
  local a,b=entry.textureA,entry.textureB
  if a and a.release then pcall(a.release,a) end
  if b and b~=a and b.release then pcall(b.release,b) end
  entry.backup699=nil
  entry.pair692=nil
  entry._first697,entry._grid697=nil,nil
  entry.textureA=nil;entry.textureB=nil;entry.partsA=nil;entry.partsB=nil
end
-- Keep physical identity in the world population, independently of this GPU cache.
M.compactEntries={};M.compactCompleted=0;M.compactPeak=0;M.compactEvictions=0
M.COMPACT_WIDTH=48;M.COMPACT_HEIGHT=36;M.COMPACT_DEPTH=24;M.COMPACT_LIMIT=160
M.HI_WIDTH=64;M.HI_HEIGHT=48;M.HI_DEPTH=32
local BASE_PAIR_BYTES=48*36*24*4
local function pairBytes(e)return e.dims[1]*e.dims[2]*e.dims[3]*4 end
local function highKey(key)return key and (key:sub(-#':compact-s624-relief-hi')==':compact-s624-relief-hi' or key:sub(-#':compact-s625-folds-hi')==':compact-s625-folds-hi') end
local function keyBytes(key)return highKey(key) and 64*48*32*4 or BASE_PAIR_BYTES end
-- Retain immutable CPU pairs independently of short GPU residency. A camera
-- turn or range reentry can upload exact bytes without regenerating density.
M.cpuPairs={};M.CPU_PAIR_LIMIT=192;M.cpuHits=0;M.cpuEvictions=0
M.cpuReuploads=0
-- The admission limit stays in logical bytes even on drivers that can store
-- fewer slices. A full pair must always fit if a shader needs the old layout.
local restores691,failures691=0,0
function M.gpuPairStats691()
  local n,c,logical,stored=0,0,0,0
  for _,e in pairs(M.compactEntries) do
    if e.state=='ready' and e.textureA and e.textureB then
      n=n+1;logical=logical+pairBytes(e)
      if e.crop691 then c=c+1 end
      stored=stored+e.dims[1]*e.dims[3]*4*(e.crop691 and e.crop691.depth or e.dims[2])
    end
  end
  return {pairs=n,cropped=c,logicalBytes=logical,storedBytes=stored,restores=restores691,failures=failures691}
end
-- Compress immutable CPU replicas. An ordinary draw never decodes a pair.
-- S692 keeps new Cu/Sc sources raw while their simulation readers are on.
-- Earlier compressed pairs are restored on the first actual simulation read,
-- never in bulk on a settings change. No file or save input reaches LZ4.
local packed690={}
local sampleRestores692,sampleFailures692=0,0
local compressible690={cirrus=true,cirrocumulus=true,cirrostratus=true,
  stratus=true,altostratus=true,altocumulus=true}
local function canPack692(family)
  if compressible690[family] then return true end
  if not V.peek then return false end
  if family=='stratocumulus' then
    local f=V.peek('CloudFragment646')
    return not (f and f._S646FragmentRegistryTrial)
  elseif family=='cumulus' then
    local pop=V.peek('AmbientPopulation559')
    return not (pop and pop._S617ResidentContactTrial)
  end
  return false
end
-- LÖVE 11.5 LZ4 strings begin with the original length (little-endian).
local function size690(s)
  if #s<=4 then return 0 end
  local a,b,c,d=s:byte(1,4)
  return a+256*(b+256*(c+256*d))
end
function packed690.__index(p,k)
  -- Preserve read access to either original age for source inspection.
  if k=='a' or k=='b' then
    local data=p[k=='a' and 'za' or 'zb']
    assert(type(data)=='string' and size690(data)==p.ageBytes690,'invalid cloud cache header')
    local raw=love.data.decompress('string','lz4',data)
    assert(type(raw)=='string' and #raw==p.ageBytes690,'invalid cloud cache length')
    return raw
  end
end
local function pack690(a,b)
  local f=love.data.compress
  return f('string','lz4',a),f('string','lz4',b)
end
local function store690(p,family)
  if not canPack692(family) or
     not (love and love.data and love.data.compress and love.data.decompress) then return end
  local ok,a,b=pcall(pack690,p.a,p.b)
  if ok and type(a)=='string' and type(b)=='string' and
     size690(a)==#p.a and size690(b)==#p.b and
     #a+#b < (#p.a+#p.b)*.875 then
    p.ageBytes690,p.za,p.zb=#p.a,a,b
    p.a,p.b=nil,nil
    setmetatable(p,packed690)
  end
end
local function logical690(p)
  return p.ageBytes690 and 2*p.ageBytes690 or #p.a+#p.b
end
local function read690(p)return p.a,p.b end
local function restoreSample692(p,d)
  -- Publish both ages or neither. On a codec failure keep the immutable
  -- pair available for retry and let the existing source-unready path run.
  if d and p.ageBytes690==d[1]*d[2]*d[3]*2 then
    local ok,a,b=pcall(read690,p)
    if ok and type(a)=='string' and type(b)=='string' and #a==p.ageBytes690 and #b==#a then
      p.a,p.b=a,b
      p.za,p.zb,p.ageBytes690=nil,nil,nil
      setmetatable(p,nil)
      sampleRestores692=sampleRestores692+1
      return true
    end
  end
  sampleFailures692=sampleFailures692+1
  return false
end
function M.cpuPairStats()
  local n,bytes,stored,packed=0,0,0,0
  for _,v in pairs(M.cpuPairs) do
    local size=logical690(v)
    n=n+1;bytes=bytes+size
    if v.ageBytes690 then stored=stored+#(v.za or '')+#(v.zb or '');packed=packed+1
    else stored=stored+size end
  end
  return {pairs=n,bytes=bytes,hits=M.cpuHits,evictions=M.cpuEvictions,reuploads=M.cpuReuploads,
    storedBytes690=stored,compressed690=packed,
    sampleRestores692=sampleRestores692,sampleFailures692=sampleFailures692}
end
local function retainCPU(e,a,b)
  -- Reuse the immutable packed record, including on upload retry.
  local prior=M.cpuPairs[e.key]
  if e._s563CPUHit and prior and prior.material==e._s446Material then prior.used=M.frame;return end
  if not M.cpuPairs[e.key] then
    local n,bytes=0,0
    for _,v in pairs(M.cpuPairs)do n=n+1;bytes=bytes+logical690(v) end
    while n>=M.CPU_PAIR_LIMIT or bytes+#a+#b>M.CPU_PAIR_LIMIT*BASE_PAIR_BYTES do
      -- Protect current GPU sources used for contact and fragmentation.
      -- Keep their CPU bytes available. An old, nonresident pair takes
      -- precedence for eviction even if it was admitted more recently.
      local oldest,age,best=nil,math.huge,2
      for k,v in pairs(M.cpuPairs) do
        local live=M.compactEntries[k]
        local rank=(live and live.state=='ready') and 1 or 0
        if rank<best or (rank==best and (v.used<age or (v.used==age and (not oldest or k<oldest)))) then
          oldest,age,best=k,v.used,rank
        end
      end
      if not oldest then break end
      local v=M.cpuPairs[oldest];bytes=bytes-logical690(v);n=n-1;M.cpuPairs[oldest]=nil;M.cpuEvictions=M.cpuEvictions+1
    end
  end
  local r=e.recipe
  -- Only the immutable metadata required to sample the actual uploaded source.
  -- Do not retain the prepared procedural noise/lattice for contact research.
  local source
  if r and e.family=='cumulus' and r._s531Anatomy and r._s581CoherentBody and r._s617BirthSeed~=nil then
    source={key=r.key,family=r.family,hash=r.hash,leanX=r.leanX,leanZ=r.leanZ,gap=r.gap,
      birthSeed=r._s617BirthSeed,owner=e.owner,relief=r._s621Relief==true,folds=r._s625Folds==true,hires=highKey(e.key)==true,dims={e.dims[1],e.dims[3],e.dims[2]}}
  end
  M.cpuPairs[e.key]={a=a,b=b,material=e._s446Material,used=M.frame,contactSource=source,
    owner692=e.owner,fragmentSeed=r and r._s617BirthSeed,fragmentDims={e.dims[1],e.dims[3],e.dims[2]}}
  store690(M.cpuPairs[e.key],e.family)
end
-- S669 only dispatches untouched ingress jobs. Visible demand never waits
-- for a thread. The original foreground generator remains the fallback.
local background
-- Remember only the key of the texture actually supplied for this world
-- birth. A changed recipe can keep its predecessor visible while it builds.
-- No second texture reference or owner survives normal eviction or restore.
local shown688=setmetatable({},{__mode='k'})
function M.stop669()
  if background then background.close() end
end
function M.releaseAll()
  M._boot676=nil
  M._visible685=nil
  M._admissions688=0
  shown688=setmetatable({},{__mode='k'})
  M.stop669()
  M.cpuPairs={}
  sampleRestores692,sampleFailures692=0,0
  restores691,failures691=0,0
  M.skipCrop692,M.pair692,M.unsupported692=nil,nil,nil
  M._s563AnchorHistory=nil;M._s562PrewarmPending=false;M._s663Reserve=nil
  for key,entry in pairs(M.compactEntries) do releaseOne(entry);M.compactEntries[key]=nil end
  for key,entry in pairs(M.entries) do releaseOne(entry);M.entries[key]=nil end
  M._s532Desired={}
  M._s540Formation={}
  if Regional541 then Regional541.reset() end
  if Regional542 then Regional542.reset() end
  M.enabled=false
end
local function s532Signature(ownerKey,family)
  return ownerSignature(ownerKey,family)
end
-- Revision keys differ, but a cloud's physical world owner does NOT.
-- Only an already-complete, paired GPU source may bridge a revision switch.
local function s532ReadyAncestor(ownerKey,family,wantedKey)
  if M._S532AtomicRevisionHandoffTrial~=true then return nil end
  local best
  for key,e in pairs(M.entries) do
    if key~=wantedKey and e.owner==ownerKey and e.family==family and
       e.state=='ready' and e.textureA and e.textureB and
       (not best or (e.used or 0)>(best.used or 0) or
        ((e.used or 0)==(best.used or 0) and e.key<best.key)) then
      best=e
    end
  end
  return best
end
-- Retire a superseded pair only after its successor has been observed READY
-- on two frame boundaries. Do not release any in-flight shader binding.
local function s532RetireOldReady()
  if M._S532AtomicRevisionHandoffTrial~=true then return end
  for sig,intent in pairs(M._s532Desired) do
    if M.frame-(intent.frame or 0)>240 then
      M._s532Desired[sig]=nil
    else
      local nextReady=M.entries[intent.key]
      if nextReady and nextReady.state=='ready' and
          nextReady.textureA and nextReady.textureB and
          M.frame-(nextReady._s532ReadyFrame or M.frame)>=2 then
        for k,e in pairs(M.entries) do
          if k~=intent.key and e.owner==nextReady.owner and
             e.family==nextReady.family and
             M.frame-(e.used or M.frame)>=2 and
             e.state=='ready' then
            releaseOne(e)
            M.entries[k]=nil
            M._s532Retired=M._s532Retired+1
          end
        end
      end
    end
  end
end
-- S415: GLOBAL production budget, never four slices PER owner. The offline
-- creator and all actual 3D render paths share one scheduler; new owners are
-- registered by getPair and subsequently advanced independent of visibility.
-- Sort ready-to-build owners by last service and stable key, rather than draw
-- order / camera heading; a 10-cloud scene cannot starve later cloud IDs.
-- S697. Full regional and high-ice grids contain 12,288 columns. Build
-- at most four rows per available work unit, keeping the partly filled
-- table private. No sampler sees a partial grid, even on age changes.
local function prepareRows697(e,slots)
  if e.layer~=1 then return false end
  local r,phase=e.recipe,e.phase-1
  local tile=r._s541Tile
  local src
  if tile then
    if tile.columns and tile.columns.phase==phase then return false end
    src=r._s545RollRelief and Regional545 or (r._s542Bank and Regional542 or Regional541)
  elseif r._s564Ice and not r._s672 then
    if r._s564Columns and r._s564Columns.phase==phase then return false end
    src=Ice564
  else return false end
  local first=e._first697 or 1
  local last=min(M.HEIGHT,first+4*slots-1)
  local q=src.columns(tile or r,M.WIDTH,M.HEIGHT,phase,first,last,e._grid697)
  if last==M.HEIGHT then
    if not tile then
      r._s564Columns={phase=phase,width=M.WIDTH,height=M.HEIGHT,values=q}
    end
    e._first697,e._grid697=nil,nil
  else
    e._first697,e._grid697=last+1,q
  end
  return true
end
function M.nextFrame()
  M._boot676=nil
  M._admissions688=0
  M.frame=M.frame+1
  -- Do not evict a pair that is currently visible, even under pressure. GPU
  -- eviction does not retire its source owner, and regeneration is deterministic.
  for k,e in pairs(M.compactEntries) do
    if M.frame-e.used>180 then
      releaseOne(e);M.compactEntries[k]=nil;M.compactEvictions=M.compactEvictions+1
    end
  end
  if background then
    if M._S669BackgroundVolumesTrial and M._S561CompactAmbientTrial then
      background.poll(M.compactEntries)
    else M.stop669() end
  end
  s532RetireOldReady()
  M._s439UploadsFrame=0
  local waiting,fullBank
  for k,e in pairs(M.entries) do
    if e.state=='building' and e.phase<=2 then
      -- Disabling persistent Sc moves those births to the 128x96 fallback.
      -- A return to compact Sc must not keep sampling unused full-size
      -- volumes. Preserve already-resident pairs for fast option rollback.
      local bank=M._S561CompactAmbientTrial and e.family=='stratocumulus' and
        e.owner and e.owner:match('^ambient:.*:s559:%d+$')
      if bank and M._S640ScOwnerTrial then
        M.entries[k]=nil
        releaseOne(e)
      else
        if bank then fullBank=true end
        waiting=waiting or {};waiting[#waiting+1]=e
      end
    end
  end
  if waiting and #waiting>1 then table.sort(waiting,function(a,b)
    -- S560: finish the oldest admitted pair rather than interleaving a slice
    -- from every owner. The first complete volume is available in 12 draws
    -- rather than 144 when all twelve slots start together. Same work budget.
    if M._S560CompletePairPriority==true then
      if a.admitted~=b.admitted then return (a.admitted or 0)<(b.admitted or 0) end
      return a.key<b.key
    end
    if (a.served or -1)~=(b.served or -1) then return (a.served or -1)<(b.served or -1) end
    return a.key<b.key
  end) end
  -- S663. A seeded high-detail layer costs the entire four-unit frame.
  -- Reserving only two units every frame could starve it indefinitely.
  -- Grant one full turn to a blocked pair, then resume the shared budget.
  -- A stale or completed reservation cannot renew itself.
  local reserved=M._s663Reserve and M.compactEntries[M._s663Reserve]
  M._s663Reserve=nil
  local limit=M.SLICES_PER_FRAME
  -- One full bank slice already visits over seven compact layers' worth of
  -- voxels. Do not sample four of these in one frame after a setting edit.
  if fullBank then limit=min(limit,1) end
  if M._S561CompactAmbientTrial and M._s562PrewarmPending then
    if reserved and reserved.state=='building' and reserved.phase<=2 then
      limit=0
    else limit=math.min(2,limit) end
  end
  local built=0
  if waiting then
    for i=1,limit do
      local e=waiting[1+((i-1)%#waiting)]
      if M._S560CompletePairPriority==true then
        for j=1,#waiting do if waiting[j].phase<=2 then e=waiting[j];break end end
      end
      if e.phase<=2 then
        if prepareRows697(e,limit-i+1) then
          e.served=M.frame
          built=limit
          break
        end
        local ph=e.phase
        if ph==1 and e.layer==M.DEPTH then
          -- makeSlice drops the public age cache after packing. Preserve
          -- this exact entry's array privately for the next age only.
          local r=e.recipe
          if r._s541Tile then e._grid697=r._s541Tile.columns
          elseif r._s564Ice and not r._s672 and r._s564Columns then e._grid697=r._s564Columns.values end
        end
        local rows=ph==1 and e.partsA or e.partsB
        rows[e.layer]=M.makeSlice(e.recipe,e.layer,ph==1 and 0 or 1,
          nil,nil,nil,e._s446Material and e._s446Material[ph] or nil)
        M.slicesBuilt=M.slicesBuilt+1;built=built+1
        e.layer=e.layer+1
        if e.layer>M.DEPTH then e.phase=e.phase+1;e.layer=1 end
        e.served=M.frame
      end
    end
  end
  M.frameSlices=built
  if built>M.maxFrameSlices then M.maxFrameSlices=built end
end
function M.stats()
  local n,building,resident=0,0,0
  for _,e in pairs(M.entries) do n=n+1;if e.state=='ready' then resident=resident+1 else building=building+1 end end
  local compact,compactBytes,pending,failures=0,0,0,0
  for _,e in pairs(M.compactEntries) do
    if e.state=='ready' then compact=compact+1;compactBytes=compactBytes+pairBytes(e)
    elseif e.state=='building' then pending=pending+1
    else failures=failures+1 end
  end
  return {entries=n+compact+pending+failures,building=building+pending,resident=resident+compact,loads=M.loads,evictions=M.evictions,
    compactBuilding=pending,compactFailed=failures,
    deferred685=M.deferred685 or 0,admitted685=M.admitted685 or 0,
    background=background and background.stats() or nil,
    compactResident=compact,compactCompleted=M.compactCompleted,compactPeak=M.compactPeak,
    s562WarmCompleted=M.s562WarmCompleted,s562EmergencyPairs=M.s562EmergencyPairs,s562EmergencySlices=M.s562EmergencySlices,s562WarmSlices=M.s562WarmSlices,
    compactEvictions=M.compactEvictions,compactBytes=compactBytes,
    failures=M.failures,completed=M.completed,slices=M.slicesBuilt,fallbacks=M.fallbacks,
    frameSlices=M.frameSlices,maxFrameSlices=M.maxFrameSlices,maximumOwners=M.MAX_OWNERS,
    emptySlicesPacked=M.emptySlicesPacked,
    s439UploadsFrame=M._s439UploadsFrame,s439DeferredUploads=M._s439DeferredUploads,
    s532Fallbacks=M._s532Fallbacks,s532Promotions=M._s532Promotions,
    s532Retired=M._s532Retired,s532ExtraLimit=M._S532AtomicRevisionHandoffTrial==true and
      M.S532_EXTRA_STAGING or 0}
end
local function acquire(key,ownerKey,family,env)
  local existing=M.entries[key]
  if existing then existing.used=M.frame;return existing end
  local count,oldest,oldAge=0,nil,math.huge
  for k,e in pairs(M.entries) do
    count=count+1
    if e.used<M.frame and e.used<oldAge then oldest,oldAge=k,e.used end
  end
  local staging=M._S532AtomicRevisionHandoffTrial==true and
    max(0,min(2,M.S532_EXTRA_STAGING or 0)) or 0
  local limit=M.MAX_OWNERS
  -- A visible old revision cannot be evicted to make its own replacement.
  -- Reserve a bounded two-pair transition pool and advance it in turns.
  if staging>0 and s532ReadyAncestor(ownerKey,family,key) then
    limit=limit+staging
  end
  if count>=limit then
    -- Do not replace one of twelve *visible* owners every frame when a
    -- thirteenth is requested. Keep the stable set; fall back to the proven
    -- procedural source for oversubscription. Old culled pairs can retire.
    if not oldest or M.frame-oldAge<8 then M.fallbacks=M.fallbacks+1;return nil end
    releaseOne(M.entries[oldest]);M.entries[oldest]=nil;M.evictions=M.evictions+1
  end
  local recipe=M.recipe(ownerKey,family,env)
  if not recipe then return nil end
  local entry={key=key,recipe=recipe,used=M.frame,admitted=M.frame,advanced=-1,phase=1,layer=1,
    partsA={},partsB={},state='building',owner=ownerKey,family=family}
  if M._S446MaterialQualificationTrial==true or M._S483SourceEnvelopeAuditTrial==true or
      M._S484ConservativeGeneratedIntervalTrial==true or
      (M._S457CirrusHorizontalCoverageTrial==true and family=='cirrus') then
    entry._s446Material={
      {samples=0,occupied=0,mass=0,peak=0},
      {samples=0,occupied=0,mass=0,peak=0}}
    entry._s446ExpectedCells=M.WIDTH*M.HEIGHT*M.DEPTH
    if M._S483SourceEnvelopeAuditTrial==true or
        M._S484ConservativeGeneratedIntervalTrial==true then
      for age=1,2 do
        entry._s446Material[age]._s483=getEnvelope483().newObserver(M.WIDTH,M.HEIGHT,M.DEPTH)
      end
    end
    if M._S457CirrusHorizontalCoverageTrial==true and family=='cirrus' then
      -- Only original Ci.  The same two ages are measured independently.
      entry._s446Material[1].columnMass={}
      entry._s446Material[2].columnMass={}
    end
  end
  M.entries[key]=entry
  if count+1>M.peakOwners then M.peakOwners=count+1 end
  return entry
end
-- S439: pre-register existing world-owned regions BEFORE frustum culling.
-- This does no GPU work, cannot change source recipe on camera changes, and
-- is also the standard getPair registration path when prewarm is OFF.
local function registryKey(ownerKey,family,revisions,suffixOnly)
  -- A public S559 lookup can compare the live revision with the ingress
  -- memo without building all of the long prefixed intermediate strings.
  local key=suffixOnly and '' or ownerSignature(ownerKey,family)
  -- S675. A compact prewarm scan contains only S559 births. The one
  -- owner-dependent revision below is strictly S415 and cannot match.
  -- Scope the memo to this scan so toggles take effect immediately.
  if key and revisions and revisions[family] then return key..revisions[family] end
  local prefix=key
  -- The GPU source revision is separate; the WORLD owner key is identical.
  -- Prevent switching S497 ON/OFF from silently reusing the other 3D VDB.
  if key and M._S555OwnerMaterial then key=key..':world-formation-s555' end
  if key and Grammar._S497IndependentGenusVariationTrial==true then
    key=key..':s497-independent-phenotype'
  end
  if key and family=='cirrus' and M._S457CirrusHorizontalCoverageTrial==true then
    -- Separate source-evidence revision; toggling ON cannot re-use an
    -- already-ready, unmeasured cache and accidentally suppress cards.
    key=key..':support-s457-horizontal-columns'
  end
  if key and family=='cirrus' and M._S460BridgedCirrusTissueTrial==true and
      M._S458ConnectedCirrusVeilTrial==true then
    key=key..':source-s460-rooted-ice-junctions'
  end
  if key and family=='cirrus' and M._S458ConnectedCirrusVeilTrial==true then
    key=key..':source-s458-world-veil'
  end
  if key and family=='cirrus' and M._S456ConnectedCirrusFiberTrial==true then
    -- Keep original and experimental R16F cache entries apart. The world
    -- OWNER remains the original ownerKey; only GPU source revision changes.
    key=key..':source-s456-connected-fiber'
  end
  if key and M._S531AllGenusSourceAnatomyTrial==true and
       getAnatomy531().SUPPORTED[family] then
    -- Reuse the SAME world owner, never reuse a stale R16F pair when the
    -- new real 3D genus grammar is enabled or disabled.
    key=key..':s531-all-wmo-source-3d:s577-ice-veil'
    if family=='altocumulus' and M._S590AcVolumeTrial==true then
      key=key..':s590-ac-3d-condensate'
    end
    if family=='cirrocumulus' and M._S584ColumnFieldTrial==true then
      key=key..':s584-cc-column-field'
    end
    if family=='stratocumulus' and M._S538ShearedStratocumulusDeckTrial==true then
      key=key..':s538-sheared-erosive-stratocumulus-3d'
      if M._S540StratocumulusFoldTrial==true then
        key=key..':s540-finite-sc-folds-3d'
        if M._S541RegionalStratocumulusTrial==true and getRegional541().parse(ownerKey) then
          key=key..':s541-regional-sc-3d'
          if M._S542RegionalScBankTrial==true then
            key=key..':s542-regional-sc-bank:anchored-support'
            if M._S545ScRollReliefTrial==true then
              key=key..(M._S546ShearedFoldsTrial==true and ':s546-sheared-folds' or ':s545-roll-relief')
            end
          end
        end
      end
    elseif family=='stratocumulus' and M._S537RootedStratocumulusTrial==true then
      key=key..':s537-rooted-stratocumulus-3d'
    end
  end
  if key and M.anatomyTrial==true and getAnatomy().SUPPORTED[family] then
    key=key..':a419'
  end
  if key and M._S484ConservativeGeneratedIntervalTrial==true then
    -- Isolate source evidence caches. World owner and recipe stay unchanged.
    key=key..':s484-conservative-r16f-ray-interval'
  end
  if key and M._S483SourceEnvelopeAuditTrial==true then
    -- Rebuild the exact same R16F density in a distinct diagnostic cache
    -- revision rather than silently reusing a ready unobserved old owner.
    -- World owner and structural recipe seed are deliberately unchanged.
    key=key..':audit-s483-source-envelope'
  end
  if key and revisions then revisions[family]=key:sub(#prefix+1) end
  return key
end
-- Read-only pre-cull lookup. During S532 staging either the predecessor
-- or the newly uploadable source may draw later in this same frame.
-- This query does not register, advance, upload, touch or retire a source.
function M.s541CullTile(ownerKey)
  local wantedRegional=M._S541RegionalStratocumulusTrial==true and
    M._S540StratocumulusFoldTrial==true and M._S531AllGenusSourceAnatomyTrial==true and
    M._S538ShearedStratocumulusDeckTrial==true
  if not (wantedRegional or Regional541) then return nil,true end
  local ix,iz=getRegional541().parse(ownerKey)
  if not ix then return nil,true end
  local key=registryKey(ownerKey,'stratocumulus')
  local entry=M.entries[key]
  if entry and entry.state=='ready' and entry.textureA and entry.textureB then
    return entry.recipe._s541Tile,not entry.recipe._s541Regional
  end
  local old=s532ReadyAncestor(ownerKey,'stratocumulus',key)
  if wantedRegional then
    local tile=entry and entry.recipe._s541Tile or {ix=ix,iz=iz}
    return tile,not (old and old.recipe._s541Regional)
  end
  return old and old.recipe._s541Tile,true
end
-- S561: deterministic, compact fixed-resolution source for ordinary persistent
-- ambient owners. Never show a different procedural shape while waiting for a
-- higher-resolution pair; use the same material for the entire owner lifetime.
-- The separately authored regional Sc bank remains on its original path.
-- A slot can reuse generation numbers. Cache both the immutable seed and
-- the actual source inputs, so same-id loads cannot inherit another shape.
-- Never include pose, current optical depth, drift or chronological age.
local function birthKey(o)
  if not o._s658BirthKey then
    o._s658BirthKey=string.format(':birth:%s:%s:%.17g:%.17g:%.17g',tostring(o.seed),o.subtype or '',
      o.humidity or .65,o.wind or .45,o.coverage or .5)
  end
  return o._s658BirthKey
end
local function compactRevision(family)
  local key=''
  if M._S658SeededCondensateTrial and M._S531AllGenusSourceAnatomyTrial and
      (family=='cumulus' or family=='altocumulus' or family=='stratocumulus') then
    key=key..':s658'
    if M._S668CloudAnatomyTrial then key=key..':s668'..(M._S671BoundaryTrial and ':s671' or '') end
  end
  if family=='stratocumulus' then
    return key..(M._S643ScMorphTrial and (M._S645ScMoistureTrial and ':compact-s645-sc:' or ':compact-s643-sc:') or ':compact-s640-sc:')
  end
  local revision=family=='cumulus' and (M._S621ConvectiveReliefTrial==true and (M._S624HighDetailTrial==true and (M._S625FoldedCondensateTrial==true and ':compact-s625-folds-hi' or ':compact-s624-relief-hi') or ':compact-s621-relief') or ':compact-s582-crown') or
    (family=='cirrocumulus' and M._S584ColumnFieldTrial and ':compact-s584-cell' or ':compact-s581')
  return key..revision
end
-- Weak owner keys cannot retain old saves. Values contain no owner,
-- geometry, GPU entry, scheduling priority or visibility decision.
local ingressKeys=setmetatable({},{__mode='k'})
-- Exact owner strings imply a fixed S559 slot, never a fixed occupant.
-- A weak reverse index avoids rescanning the string on each visible draw.
-- Values remain reachable only while the corresponding scan memo is live.
local ingressSlots=setmetatable({},{__mode='v'})
local function compactKey(ownerKey,family,revisions,memo)
  if M._S561CompactAmbientTrial~=true or (family=='stratocumulus' and not M._S640ScOwnerTrial) or
      type(ownerKey)~='string' or ownerKey:sub(1,8)~='ambient:' then return nil end
  if not memo and (#ownerKey>192 or not FAMILY[family]) then return nil end
  local prior=memo or ingressSlots[ownerKey]
  local id=prior and prior.slot or ownerKey:match(':(s559:%d+)$')
  if not id then return nil end
  local key
  if memo and (not memo.key or not revisions[family]) then
    key=registryKey(ownerKey,family,revisions)
    if not key then return nil end
  end
  local owner=V.require('AmbientPopulation559').findOwner(id,family)
  if not owner then return nil end
  local layers=M._S672LayerAnatomyTrial and M._S531AllGenusSourceAnatomyTrial and Layer672.supported[family]
  local pattern=layers and tostring(owner.patternMask or 0)
  local modifier=layers and tostring(owner.modifierMask or 0)
  local seed=family=='stratocumulus' and tostring(owner.seed) or ''
  -- The recipe suffix is common to a family within one synchronous scan.
  -- Keep all birth, lifetime and mask checks live, even on a memo hit.
  local revision=revisions and revisions.compact[family]
  if not revision then
    revision=compactRevision(family)
    if revisions then revisions.compact[family]=revision end
  end
  local birth=birthKey(owner)
  -- S677. Only reuse a validated owner string. The first owner of each
  -- family still establishes this scan's registry revision. Lifetime,
  -- birth, layer masks and the compact source version stay live.
  if prior and prior.key and prior.owner==ownerKey and prior.family==family and prior.birth==birth and
      prior.revision==revision and prior.seed==seed and prior.pattern==pattern and prior.modifier==modifier then
    local live=revisions and revisions[family] or registryKey(ownerKey,family,nil,true)
    if live==prior.registry then return prior.key,owner end
  end
  key=key or registryKey(ownerKey,family,revisions)
  if not key then return nil end
  if layers then
    key=key..birth..':layers672:'..pattern..':'..modifier..revision..seed
  else
    key=key..birth..revision..seed
  end
  if memo then
    memo.key,memo.slot,memo.registry,memo.birth=key,id,revisions[family],birth
    memo.revision,memo.seed,memo.pattern,memo.modifier=revision,seed,pattern,modifier
    memo.bytes=keyBytes(key)
  end
  return key,owner
end
-- One deterministic source recipe and one transactional pair, regardless of
-- whether it was prepared by the world ingress queue or a cold visible miss.
local function compactAcquire(key,ownerKey,family,env)
  local old=M.compactEntries[key]
  if old then
    old.used=M.frame
    local cpu=M.cpuPairs[key];if cpu then cpu.used=M.frame end
    if old.state~='failed' or M.frame<(old.retryAt or math.huge) then return old end
    -- The entire CPU pair survived the failed upload. Retry it atomically.
    old.state='building'
    return old
  end
  local n,bytes=0,0
  for _,e in pairs(M.compactEntries)do n=n+1;bytes=bytes+pairBytes(e) end
  local incoming=keyBytes(key)
  -- Keep the original raw pair byte budget even with mixed resolutions.
  while n>=M.COMPACT_LIMIT or bytes+incoming>M.COMPACT_LIMIT*BASE_PAIR_BYTES do
    local oldest,oldAge=nil,math.huge
    for k,e in pairs(M.compactEntries)do
      if M.frame-e.used>8 and (e.used<oldAge or (e.used==oldAge and (not oldest or k<oldest))) then
        oldest,oldAge=k,e.used
      end
    end
    if not oldest then M.fallbacks=M.fallbacks+1;return nil end
    local e=M.compactEntries[oldest];bytes=bytes-pairBytes(e);releaseOne(e);M.compactEntries[oldest]=nil
    M.compactEvictions=M.compactEvictions+1;n=n-1
  end
  local w,h,d=M.COMPACT_WIDTH,M.COMPACT_HEIGHT,M.COMPACT_DEPTH
  if highKey(key) then w,h,d=M.HI_WIDTH,M.HI_HEIGHT,M.HI_DEPTH end
  local compactEnv={}
  for k,v in pairs(env or {}) do compactEnv[k]=v end
  compactEnv._s564Compact=true
  local recipe=M.recipe(ownerKey,family,compactEnv)
  if not recipe then return nil end
  local entry={key=key,owner=ownerKey,family=family,recipe=recipe,used=M.frame,
    admitted=M.frame,state='building',phase=1,layer=1,partsA={},partsB={},dims={w,d,h},_s561Compact=true,
    _s446ExpectedCells=w*h*d,_s446Material={{samples=0,occupied=0,mass=0,peak=0,columnMass={}},
      {samples=0,occupied=0,mass=0,peak=0,columnMass={}}}}
  local retained=M.cpuPairs[key]
  -- A reused registry id after a save restore is not proof of the same birth.
  if retained and (retained.owner692~=ownerKey or retained.fragmentSeed~=recipe._s617BirthSeed or
      (retained.contactSource and recipe._s617BirthSeed~=retained.contactSource.birthSeed)) then
    M.cpuPairs[key]=nil;retained=nil
  end
  if retained then
    local ok,a,b=pcall(read690,retained)
    if ok and type(a)=='string' and type(b)=='string' and #a==incoming/2 and #b==incoming/2 then
      retained.used=M.frame;M.cpuHits=M.cpuHits+1
      entry.partsA,entry.partsB={a},{b}
      entry._s446Material=retained.material;entry.phase=3;entry._s563CPUHit=true
    else
      -- Lost codec or incomplete pair. Leave the normal generator in charge.
      M.cpuPairs[key]=nil
    end
  end
  M.compactEntries[key]=entry;M.enabled=true
  M.compactPeak=math.max(M.compactPeak,n+1)
  return entry
end
local function compactSlice(e)
  local phase=e.phase
  local rows=phase==1 and e.partsA or e.partsB
  rows[e.layer]=M.makeSlice(e.recipe,e.layer,phase-1,e.dims[1],e.dims[3],e.dims[2],e._s446Material[phase])
  e.layer=e.layer+1
  if e.layer>e.dims[2] then
    M.finishColumns690(e._s446Material[phase],e.dims[1],e.dims[3],e.family,rows)
    e.layer=1;e.phase=phase+1
  end
  M.slicesBuilt=M.slicesBuilt+1
end
-- Protect complete full-resolution CPU pairs and their simulation transforms.
-- Only layers with a single verified X/Z/Y fetch site can use a smaller GPU
-- depth. Cu, Sc and Ac can reach other texture consumers.
local layers691={stratus=true,altostratus=true,cirrus=true,cirrocumulus=true,cirrostratus=true}
local function support691(e)
  local d=e.dims[2]
  local first,last=d+1,0
  for i=1,2 do
    local age=e._s446Material[i]
    local a,b=age.firstLayer690,age.lastLayer690
    if type(a)~='number' or type(b)~='number' or a%1~=0 or b%1~=0 or
        a<0 or b<a or b>d or (a==0)~=(b==0) then return end
    if a>0 then first=min(first,a);last=max(last,b) end
  end
  if first<=last then e.firstLayer690,e.lastLayer690=first,last end
end
local function window691(e,rawA,rawB,w,h,d)
  if not (layers691[e.family] and e.firstLayer690) then return end
  local prior=M.cpuPairs[e.key]
  if prior and prior.full691 then return end
  -- Keep one all-zero plane on either side for trilinear filtering. Clamping
  -- at the new texture boundary then samples zero even after edge deformation.
  local start=max(0,e.firstLayer690-2)
  local stop=min(d,e.lastLayer690+1)
  if d-(stop-start)<3 or #rawA~=w*h*d*2 or #rawB~=#rawA then return end
  -- Verify discarded bytes AND retained borders, even for worker replies.
  -- Bad bounds must also disable the shader's early rejection.
  local stride=w*h*2
  if start>0 then
    local n=(start+1)*stride
    local zero=string.rep(string.char(0),n)
    if rawA:sub(1,n)~=zero or rawB:sub(1,n)~=zero then
      e.firstLayer690,e.lastLayer690=nil,nil;return
    end
  end
  if stop<d then
    local n=(d-stop+1)*stride
    local zero=string.rep(string.char(0),n)
    if rawA:sub(-n)~=zero or rawB:sub(-n)~=zero then
      e.firstLayer690,e.lastLayer690=nil,nil;return
    end
  end
  -- Avoid a new power-of-two sampler class for a single short layer.
  -- Keep one extra original plane. This never extends beyond the source.
  local kept=stop-start
  if kept==4 or kept==8 or kept==16 then
    if stop<d then stop=stop+1 else start=start-1 end
  end
  return {offset=start,depth=stop-start}
end
local function allocate691(catalog,rawA,rawB,w,h,d,window)
  local a,b
  local ok,why=pcall(function()
    if type(rawA)=='table' then
      a=assert(catalog.unpackLayers699(rawA,w,h,d,window))
      b=assert(catalog.unpackLayers699(rawB,w,h,d,window))
      return
    elseif window and catalog.unpackWindow691==catalog.unpackVolume then
      a=assert(catalog.unpackVolume(rawA,w,h,d,window))
      b=assert(catalog.unpackVolume(rawB,w,h,d,window))
      return
    elseif window then
      local lo=window.offset*w*h*2+1
      local hi=(window.offset+window.depth)*w*h*2
      d=window.depth
      rawA,rawB=rawA:sub(lo,hi),rawB:sub(lo,hi)
    end
    a=assert(catalog.unpackVolume(rawA,w,h,d))
    b=assert(catalog.unpackVolume(rawB,w,h,d))
  end)
  if ok then return a,b end
  if a and a.release then pcall(a.release,a) end
  if b and b.release then pcall(b.release,b) end
  return nil,nil,why
end
-- A debug probe, full shader fallback or missing remap uniform needs both
-- original textures. Never expose one cropped age and one full age.
function M.restore691(catalog,e)
  if not (e and e.state=='ready' and e.textureA and e.textureB) then return end
  if not (e.crop691 or e.pair692) then return e.textureA,e.textureB end
  if M.frame<(e.restoreAt691 or 0) then return end
  if e.backup699 and M.entries[e.key]==e then
    local ok,x,y=pcall(V.require('CloudLayerStorage699').restore,e.backup699)
    local a,b
    if ok then
      if catalog.unpackWindow691~=catalog.unpackVolume or not catalog.unpackLayers699 then
        x,y=table.concat(x),table.concat(y)
      end
      a,b=allocate691(catalog,x,y,M.WIDTH,M.HEIGHT,M.DEPTH)
    end
    if not a then
      failures691=failures691+1
      e.retry691=min(120,2*(e.retry691 or 1));e.restoreAt691=M.frame+e.retry691
      return
    end
    local oldA,oldB=e.textureA,e.textureB
    e.textureA,e.textureB,e.crop691,e.backup699=a,b,nil,nil
    e.retry691,e.restoreAt691=nil,nil
    restores691=restores691+1;M.loads=M.loads+2
    if oldA.release then pcall(oldA.release,oldA) end
    if oldB~=oldA and oldB.release then pcall(oldB.release,oldB) end
    return a,b
  end
  if M.compactEntries[e.key]~=e then return end
  local p=M.cpuPairs[e.key]
  if not p or p.material~=e._s446Material then return end
  local ok,rawA,rawB=pcall(read690,p)
  local w,h,d=e.dims[1],e.dims[3],e.dims[2]
  local a,b
  if ok and type(rawA)=='string' and type(rawB)=='string' and
     #rawA==w*h*d*2 and #rawB==#rawA then
    a,b=allocate691(catalog,rawA,rawB,w,h,d)
  end
  if not a then
    failures691=failures691+1
    e.retry691=min(120,2*(e.retry691 or 1));e.restoreAt691=M.frame+e.retry691
    return
  end
  local oldA,oldB=e.textureA,e.textureB
  e.textureA,e.textureB,e.crop691,e.pair692=a,b,nil,nil
  e.retry691,e.restoreAt691=nil,nil
  p.full691=true;restores691=restores691+1
  M.loads=M.loads+2
  if oldA.release then pcall(oldA.release,oldA) end
  if oldB~=oldA and oldB.release then pcall(oldB.release,oldB) end
  return a,b
end
-- Both material sizes publish only a complete pair. Retain the original
-- bytes across any transient driver failure, including the full-size retry.
local function uploadPair(catalog,e,rawA,rawB,w,h,d)
  local r=e.recipe
  r._s531Prepared=nil;r._s531Noise=nil;r._s590Bins=nil;r._s663Towers=nil
  if r._s658 then r._s658.columns=nil;r._s658.lattice=nil end
  if r._s672 then r._s672.field=nil end
  r._s564Columns=nil;r._s564Structure=nil;r._s640Columns=nil
  local window
  if not e._s561Compact and M._S561CompactAmbientTrial and catalog.crop691==true
      and not e.full691 and type(rawA)=='table' and w==128 and h==96 and d==24
      and (e.family=='altostratus' or e.family=='stratus') and e.owner:match('^ambient:.*:s415:')
      and r._s531Anatomy and not r._s541Tile then
    window=V.require('CloudLayerStorage699').prepare(e,rawA,rawB)
  elseif e._s561Compact and catalog.crop691==true and not e.full691 then
    if M.pair692 and not M.unsupported692 and e.family=='stratocumulus' and
       catalog.unpackWindow691==catalog.unpackVolume and
       not (M.cpuPairs[e.key] and M.cpuPairs[e.key].full691) then
      local texture=M.pair692.upload(rawA,rawB,w,h,d)
      if texture then
        e.pair692=true
        e.partsA,e.partsB=nil,nil;e.retryAt,e.retryDelay=nil,nil
        return texture,texture
      end
      -- Unsupported format, filtering or upload. Stay on separate ages
      -- until the next graphics lifecycle rather than retrying each owner.
      M.unsupported692=true
    end
    if not M.skipCrop692 then window=window691(e,rawA,rawB,w,h,d) end
  end
  local a,b,why=allocate691(catalog,rawA,rawB,w,h,d,window)
  if not a and window then
    failures691=failures691+1
    e.full691=true;e.backup699=nil;window=nil
    a,b,why=allocate691(catalog,rawA,rawB,w,h,d)
  end
  if not a then
    M.failures=M.failures+1
    e.retryDelay=min(180,2*(e.retryDelay or 1));e.retryAt=M.frame+e.retryDelay
    if type(rawA)=='table' then e.partsA,e.partsB=rawA,rawB
    else e.partsA,e.partsB={rawA},{rawB} end
    return nil,nil,why
  end
  e.crop691=window
  e.partsA,e.partsB=nil,nil;e.retryAt,e.retryDelay=nil,nil
  return a,b
end
local function compactUpload(catalog,e)
  if e.state=='ready' then return e.textureA,e.textureB,e.dims,e end
  if e.state~='building' or e.phase<=2 then return nil end
  local rawA,rawB=table.concat(e.partsA),table.concat(e.partsB)
  support691(e)
  local a,b,why=uploadPair(catalog,e,rawA,rawB,e.dims[1],e.dims[3],e.dims[2])
  if not a then
    e.state='failed'
    print('[WX-S562-COMPACT-FAIL] '..e.owner..' '..tostring(why));return nil
  end
  e.textureA,e.textureB=a,b;e.state='ready';e._rows688=nil
  if e._wanted685 then
    e._fade685=M.frame
    M.admitted685=(M.admitted685 or 0)+1
  end
  retainCPU(e,rawA,rawB)
  if e.full691 then M.cpuPairs[e.key].full691=true end
  if e._s563CPUHit then M.cpuReuploads=M.cpuReuploads+1 end
  M.loads=M.loads+2;M.completed=M.completed+1;M.compactCompleted=M.compactCompleted+1
  print('[WX-S562-COMPACT-R16F] '..e.owner..' paired ages')
  return a,b,e.dims,e
end
M.s562WarmCompleted=0;M.s562EmergencyPairs=0;M.s562EmergencySlices=0;M.s562WarmSlices=0
function M.occupiedColumn(e,halfY)
  if not e or not e._s561Compact or e.state~='ready' then return nil end
  if not e._s562Column then
    local total=0
    for age=1,2 do
      local m=e._s446Material[age]
      if m.columnCount690==0 then return nil end
      total=total+m.columnSum690/m.columnCount690
    end
    e._s562Column=total/(2*e.dims[2])
  end
  return e._s562Column*2*math.max(1,halfY)
end
-- An age starts with an expensive horizontal field. Budget those rows
-- separately on the foreground path. Never expose a partial field to
-- makeSlice, a worker or a resident texture.
local function seedRows688(e)
  if e.layer~=1 then return false end
  local r=e.recipe
  local p,sc=r._s658,scSource658(r)
  local w,h,t=e.dims[1],e.dims[3],e.phase-1
  local source
  if p then
    if p.columns then return false end
  elseif r._s672 or r._s564Ice then
    if r._s564Columns and r._s564Columns.phase==t then return false end
    source=r._s672 and Layer672 or Ice564
  elseif sc then
    if r._s640Columns and r._s640Columns.phase==t then return false end
  else return false end
  local left=M.SLICES_PER_FRAME-M.frameSlices
  if left<=0 then return true end
  local task=e._rows688
  if not task then task={first=1,columns={}};e._rows688=task end
  -- Seeded towers and cirrus strands have more work per column. Every
  -- available turn completes at least one row even under a shared budget.
  local cost=(p or r.family=='cirrus') and 96 or 192
  local first,grid=task.first,task.columns
  local last=min(h,first+max(1,floor(cost*left/w))-1)
  if p then
    Plumes658.columnRows(p,w,h,t,sc,grid,first,last)
  elseif source then
    source.columns(r,w,h,t,first,last,grid)
  else
    -- Same row-major coordinates as Sc640/641/643.columns. Reuse each
    -- age A slot for age B exactly as the background sampler does.
    for z=first,last do for x=1,w do
      local i=(z-1)*w+x
      grid[i]=sc.column(r._s640Sc,-1+2*(x-.5)/w,-1+2*(z-.5)/h,t,grid[i])
    end end
  end
  task.first=last+1
  if last==h then
    if p then
      p.phase,p.width,p.height,p.columns=t,w,h,grid
    else
      grid.indices=nil
      local cache={phase=t,width=w,height=h,values=grid}
      if source then r._s564Columns=cache else r._s640Columns=cache end
      -- Only non-seeded age A needs its grid again. Keep no references
      -- once the second age is complete, including on a deferred upload.
      if t==0 then task.first=1 else e._rows688=nil end
    end
  end
  M.frameSlices=M.SLICES_PER_FRAME
  M.maxFrameSlices=max(M.maxFrameSlices,M.frameSlices)
  return true
end
-- Both prefetch and a visible miss spend the same weighted CPU allowance.
-- Only the renderer advances the frame serial. An owner can be requested
-- more than once by a pass without receiving a second allowance.
local function advance685(catalog,e)
  if e._s669Ticket then return end
  local sliceCost=math.ceil(e.dims[1]*e.dims[3]/(M.COMPACT_WIDTH*M.COMPACT_HEIGHT))
  -- The high-detail seeded hot path evaluates both turbulent transport
  -- and density folds. Reserve its whole frame budget for one slab. Keep
  -- texture resolution and the identical atomic pair on a visible miss.
  if e.recipe._s658 and e.dims[1]==M.HI_WIDTH then
    sliceCost=M.SLICES_PER_FRAME
    if e.phase<=2 and M.frameSlices>0 then M._s663Reserve=e.key end
  end
  while M.frameSlices+sliceCost<=M.SLICES_PER_FRAME and e.phase<=2 do
    if seedRows688(e) then break end
    if e.recipe._s658 then e._rows688=nil end
    compactSlice(e);M.frameSlices=M.frameSlices+sliceCost;M.s562WarmSlices=M.s562WarmSlices+1
  end
  M.maxFrameSlices=math.max(M.maxFrameSlices,M.frameSlices)
  if e.phase>2 and M._s439UploadsFrame<1 then
    M._s439UploadsFrame=M._s439UploadsFrame+1
    local a,b=compactUpload(catalog,e)
    if a and b then M.s562WarmCompleted=M.s562WarmCompleted+1 end
  end
end

-- Keep a weak indication on the entry itself, never a second queue of
-- references into an old world. A change of heading expires the request.
local function visible685()
  if M._visible685~=M.frame-1 then return end
  local best
  for _,e in pairs(M.compactEntries) do
    if e._seen685==M.frame-1 and e.state=='building' and not e._s669Ticket then
      -- Rank before resolving the live key. Only an entry that could
      -- replace the current, validated winner needs a recipe lookup.
      if (not best or (e.phase>2 and best.phase<=2) or
          ((e.phase>2)==(best.phase>2) and (e._wanted685<best._wanted685 or
          (e._wanted685==best._wanted685 and e.key<best.key)))) and
          compactKey(e.owner,e.family)==e.key then best=e end
    end
  end
  return best
end

local function compactPair(catalog,key,ownerKey,family,env)
  local e=compactAcquire(key,ownerKey,family,env)
  if not e or e.state=='failed' then return nil end
  if e.state=='ready' then return e.textureA,e.textureB,e.dims,e end
  if env and env.live685 then
    -- No synchronous whole volume in a live world. A healthy worker keeps
    -- both tickets. If a visible owner never receives its reply, take over
    -- just that ticket after 90 frames and finish within the normal budget.
    if e._seen685==nil or M.frame-e._seen685>1 then e._wanted685=M.frame end
    M._visible685,e._seen685=M.frame,M.frame
    if e._s669Ticket and background and M.frame-e._wanted685>=90 then
      background.supersede(e)
    end
    if not e._s669Ticket and (e.phase>2 or M._warmFrame685~=M.frame) then
      advance685(catalog,e)
      if e.state=='ready' then return e.textureA,e.textureB,e.dims,e end
    end
    M.deferred685=(M.deferred685 or 0)+1
    M._s562PrewarmPending=true
    return nil,nil,nil,nil,true
  end
  if e._s669Ticket and background then
    background.poll(M.compactEntries)
    if e._s669Ticket then background.supersede(e) end
  end
  -- Explicit synchronous sampling for non-render callers (offline tools
  -- and direct source inspection). Live ambient draws opt in above.
  if e.phase<=2 then M.s562EmergencyPairs=M.s562EmergencyPairs+1 end
  while e.phase<=2 do compactSlice(e);M.s562EmergencySlices=M.s562EmergencySlices+1 end
  return compactUpload(catalog,e)
end
local function livePair688(catalog,key,ownerKey,family,env,owner)
  local prior=M._S532AtomicRevisionHandoffTrial and M.compactEntries[shown688[owner]]
  if prior and (prior.state~='ready' or not prior.textureA or not prior.textureB or
      prior.family~=family or prior.owner~=ownerKey or prior.recipe._s617BirthSeed~=owner.seed) then
    prior=nil
  end
  -- Reserve new visible recipes gradually. A CPU cache hit still has to
  -- rebuild the birth recipe. Leave it packed until an upload is available.
  local a,b,d,e,pending
  if not M.compactEntries[key] then
    if M.cpuPairs[key] then
      if M._s439UploadsFrame>=1 then pending=true end
    elseif (M._admissions688 or 0)>=2 then
      pending=true
    else
      M._admissions688=(M._admissions688 or 0)+1
    end
    if pending then M.deferred685=(M.deferred685 or 0)+1 end
  end
  if not pending then a,b,d,e,pending=compactPair(catalog,key,ownerKey,family,env) end
  if a and b then
    if prior and prior~=e then
      -- The previous cloud was already visible. Fading its replacement
      -- from zero would cause an opacity flash at the handoff.
      e._fade685=nil
      M._s532Promotions=M._s532Promotions+1
    end
    shown688[owner]=key
    return a,b,d,e
  end
  -- Admission can evict the predecessor under byte pressure. Only serve
  -- an intact resident pair, and avoid pinning all available cache slots
  -- if the replacement has not yet been admitted.
  if prior and M.compactEntries[prior.key]==prior then
    if M.compactEntries[key] then prior.used=M.frame end
    M._s532Fallbacks=M._s532Fallbacks+1
    return prior.textureA,prior.textureB,prior.dims,prior
  end
  return nil,nil,nil,nil,pending
end
local spareRows,spareOrder,spareRevisions
local function ingressBefore(a,b)
  if a.score~=b.score then return a.score<b.score end
  return a.key<b.key
end
local function ingressQueue(pop,anchor,boot,serve,catalog,urgent)
  -- Private scratch is relinquished until this scan ends. A nested scan
  -- can never see a previous family's revision or overwrite this one.
  local list,revisions=spareOrder or {},spareRevisions or {compact={}}
  spareRevisions=nil
  spareOrder=nil
  local rows,bytes,count=spareRows or {},0,0
  spareRows=nil
  local footprint=V.require('AmbientFootprint563')
  -- Include player translation in the predicted ingress deadline. Clamp the
  -- estimated velocity; map warps reset it instead of poisoning priorities.
  local last=not boot and M._s563AnchorHistory
  local t=tonumber(pop.time) or M.frame/60
  local pvx,pvz=0,0
  if last and t>last.t and t-last.t<10 then
    local dx,dz=anchor[1]-last.x,anchor[2]-last.z
    local dt=t-last.t
    if dx*dx+dz*dz<pop.cell*pop.cell then
      pvx,pvz=dx/dt,dz/dt
      local speed=math.sqrt(pvx*pvx+pvz*pvz)
      if speed>32 then pvx,pvz=pvx*32/speed,pvz*32/speed end
    end
  end
  if boot then pvx,pvz=0,0
  elseif not last or t>last.t then
    local history=last or {}
    history.t,history.x,history.z,history.vx,history.vz=t,anchor[1],anchor[2],pvx,pvz
    M._s563AnchorHistory=history
  else pvx,pvz=last.vx or 0,last.vz or 0 end
  for _,o in pairs(pop.records) do
    if o.family~='stratocumulus' or M._S640ScOwnerTrial then
      local x,z=footprint.center(pop,o)
      local dx,dz=x-anchor[1],z-anchor[2]
      local distance=math.sqrt(dx*dx+dz*dz)/pop.cell
      -- Broad world-space guard, independent of camera yaw/pitch. Conservative
      -- margin accounts for descriptor centroid offsets and player movement.
      if distance<=pop.OUTER+2.25 then
        local memo=ingressKeys[o]
        if not memo or memo.id~=o.id or memo.family~=o.family then
          memo={id=o.id,family=o.family,
            owner='ambient:'..o.family..':'..(o.family=='cumulus' and o.id or o.family..':s561:'..o.id)}
          ingressKeys[o]=memo
          ingressSlots[memo.owner]=memo
        end
        local owner=memo.owner
        local key=compactKey(owner,o.family,revisions,memo)
        if key then
          local e=M.compactEntries[key]
          local vx,vz=pop.velocity(o)
          local closing=distance>0 and -(dx*(vx-pvx)+dz*(vz-pvz))/(distance*pop.cell) or 0
          -- The support radius depends on birth inputs and cell size only.
          -- Never memoize the changing position, velocity or arrival score.
          if memo.cell~=pop.cell or memo.radiusSeed~=o.seed or memo.humidity~=o.humidity or memo.coverage~=o.coverage then
            memo.radius=footprint.radius(o,pop.cell)
            memo.cell,memo.radiusSeed,memo.humidity,memo.coverage=pop.cell,o.seed,o.humidity,o.coverage
          end
          local edge=math.max(0,distance-memo.radius/pop.cell)
          local score=edge-(math.max(0,closing)*35/pop.cell)
          count=count+1
          local row=rows[count]
          if not row then row={};rows[count]=row end
          row.owner,row.key,row.family,row.score,row.entry=owner,key,o.family,score,e
          row.bytes=memo.bytes
          bytes=bytes+row.bytes
        end
      end
    end
  end
  -- Never pin the entire cache with guard-only owners: reserve room for
  -- current visible demand and unexpected travel.
  -- If every eligible candidate fits, all receive the same frame stamp.
  -- Only pending entries can affect work order. Under pressure sort the
  -- full set first and retain the original prefix and byte cutoff.
  local reserve=M.COMPACT_LIMIT-32
  local limited=count>reserve or bytes>reserve*BASE_PAIR_BYTES
  local order=rows
  if limited then
    for i=1,count do list[i]=rows[i] end
    table.sort(list,ingressBefore)
    order=list
  end
  -- Live prewarm consumes this scan synchronously. Compact its sorted
  -- prefix in place, or use the idle sort buffer when everything fits.
  -- The startup plan escapes the scan, so it still owns distinct rows.
  local pending=serve and list or {}
  local selected,pinnedBytes=0,0
  for i=1,min(count,max(1,reserve)) do
    local v=order[i]
    pinnedBytes=pinnedBytes+v.bytes
    if pinnedBytes>reserve*BASE_PAIR_BYTES then break end
    if v.entry then v.entry.used=M.frame end
    if not v.entry or v.entry.state=='building' or (v.entry.retryAt and M.frame>=v.entry.retryAt) then
      selected=selected+1
      pending[selected]=serve and v or {owner=v.owner,key=v.key,family=v.family,score=v.score,entry=v.entry}
    end
  end
  if serve and limited then
    for i=count,selected+1,-1 do pending[i]=nil end
  end
  -- A visible build owns foreground slices. With the worker busy or
  -- disabled nobody reads the remaining order. Budget-constrained pinning
  -- above still uses the full priority sort, including offscreen entries.
  if not limited and selected>1 and not (urgent and (not M._S669BackgroundVolumesTrial
      or background and not background.available())) then
    table.sort(pending,ingressBefore)
  end
  if serve and (selected>0 or urgent) then serve(pending,catalog,urgent) end
  -- Never keep owners, textures or stale source keys in scratch storage.
  for i=1,count do
    local v=rows[i]
    v.entry,v.owner,v.key,v.family=nil,nil,nil,nil
  end
  for i=#list,1,-1 do list[i]=nil end
  for family in pairs(revisions) do if family~='compact' then revisions[family]=nil end end
  for family in pairs(revisions.compact) do revisions.compact[family]=nil end
  spareRows,spareOrder,spareRevisions=rows,list,revisions
  if not serve then return pending end
end

-- Use the existing single worker during the first covered outdoor load.
-- No GPU access, additional worker, synchronous slices, waiting or frame
-- advances. Only an immutable world birth can supply a future exact key.
function M.prepareCovered676(pop,x,z)
  if M.frame~=(M._coveredStart685 or 0) or not (M._S669BackgroundVolumesTrial and M._S561CompactAmbientTrial
      and M._S531AllGenusSourceAnatomyTrial and pop and pop.ready()) then return end
  background=background or V.require('CloudBackground669')
  background.poll(M.compactEntries)
  if not background.available() then return end
  local plan=M._boot676
  if not plan then
    plan={pending=ingressQueue(pop,{x,z},true),index=1,bytes=0}
    M._boot676=plan
  end
  -- Keep the queue bounded even if a warp or a settings change occurs
  -- behind the card. Never occupy the normal visible-demand reserve.
  while plan.index<=#plan.pending do
    local v=plan.pending[plan.index]
    local size=keyBytes(v.key)
    if plan.bytes+size>32*BASE_PAIR_BYTES then return end
    plan.index=plan.index+1
    if not M.cpuPairs[v.key] and not M.compactEntries[v.key]
        and compactKey(v.owner,v.family)==v.key then
      local e=compactAcquire(v.key,v.owner,v.family,{})
      if e then
        plan.bytes=plan.bytes+size
        -- Managed jobs create a fresh VM on every launch. Share that cost
        -- with the immediate next owner only. Keep high-resolution sources
        -- separate so even a double packet stays below their raw byte cost.
        local other
        local nextOwner=plan.pending[plan.index]
        if nextOwner and size==BASE_PAIR_BYTES and plan.bytes+BASE_PAIR_BYTES<=32*BASE_PAIR_BYTES
            and keyBytes(nextOwner.key)==BASE_PAIR_BYTES and background.pairing684 and background.pairing684()
            and not M.cpuPairs[nextOwner.key] and not M.compactEntries[nextOwner.key]
            and compactKey(nextOwner.owner,nextOwner.family)==nextOwner.key then
          other=compactAcquire(nextOwner.key,nextOwner.owner,nextOwner.family,{})
          if other then
            plan.index=plan.index+1
            plan.bytes=plan.bytes+BASE_PAIR_BYTES
          end
        end
        if not background.offer(e,other) then
          -- Capacity/permission failure must leave main-thread demand free.
          M.compactEntries[v.key]=nil
          if other then M.compactEntries[other.key]=nil end
          plan.index=#plan.pending+1
        end
      end
      return
    end
  end
end
local function servePending695(list,catalog,urgent)
  if M._S669BackgroundVolumesTrial and #list>0 then
    background=background or V.require('CloudBackground669')
    -- Keep the most urgent pending owner on the existing four-unit path
    -- when others also need service. No extra slot for a CPU cache hit.
    if background.available() then
      for i=(#list>1 and 2 or 1),#list do
        local v=list[i]
        local e=v.entry
        if (not urgent or urgent~=e) and not M.cpuPairs[v.key] and (not e or
            (not e._rows688 and e.phase==1 and e.layer==1 and e.state=='building')) then
          e=e or compactAcquire(v.key,v.owner,v.family,{})
          if e then
            v.entry=e
            background.offer(e)
          end
          break
        end
      end
    end
    -- Skip only the exact in-flight pair. New revisions, retryable failures
    -- and foreground stages stay eligible even when the worker is busy.
    if not urgent then
      for i=#list,1,-1 do
        if list[i].entry and list[i].entry._s669Ticket then table.remove(list,i) end
      end
    end
  end
  M._s562PrewarmPending=urgent~=nil or #list>0
  -- Visible demand also works outside the ingress radius. A worker can
  -- still accept another untouched pair while this one progresses.
  if urgent then
    urgent.used=M.frame
    advance685(catalog,urgent)
    return
  end
  if #list==0 then return end
  -- Finish the in-progress pair before admitting the next candidate, unless
  -- an on-screen request already completed it. Spend only leftover slices.
  local item=list[1]
  for _,v in ipairs(list) do if v.entry and v.entry.state=='building' and v.score<=item.score+.35 then item=v;break end end
  -- A resident CPU pair requires no regeneration. If the current build
  -- still needs slices, spend its remaining slice budget while independently
  -- restoring the most urgent already-packed pair under the upload budget.
  if M._s439UploadsFrame<1 and (not item.entry or item.entry.phase<=2) then
    for _,v in ipairs(list) do
      if v.key~=item.key and (v.entry and v.entry.state=='building' and v.entry.phase>2 or not v.entry and M.cpuPairs[v.key]) then
        local ready=compactAcquire(v.key,v.owner,v.family,{})
        if ready and ready.state=='building' and ready.phase>2 then
          M._s439UploadsFrame=M._s439UploadsFrame+1
          local a,b=compactUpload(catalog,ready)
          if a and b then M.s562WarmCompleted=M.s562WarmCompleted+1 end
        end
        break
      end
    end
  end
  local e=compactAcquire(item.key,item.owner,item.family,{})
  if not e or e.state~='building' then return end
  advance685(catalog,e)
end
function M.prewarmWorld(catalog,pop,anchor)
  M._s562PrewarmPending=false
  if not (M._S561CompactAmbientTrial and pop and pop.ready() and anchor and catalog) then return end
  M._warmFrame685=M.frame
  ingressQueue(pop,anchor,false,servePending695,catalog,visible685())
end
local function registerFull(key,ownerKey,family,env)
  if not key then return nil end
  M.enabled=true
  if M._S532AtomicRevisionHandoffTrial==true then
    local sig=s532Signature(ownerKey,family)
    local intent=M._s532Desired[sig]
    if intent then intent.key,intent.frame=key,M.frame
    else M._s532Desired[sig]={key=key,frame=M.frame} end
  end
  return acquire(key,ownerKey,family,env)
end
function M.register(ownerKey,family,env)
  -- Prewarm registration must not schedule a second high-resolution source.
  -- The visible renderer requests compact owners through the live budget.
  local ck=compactKey(ownerKey,family)
  if ck then return M.compactEntries[ck] end
  return registerFull(registryKey(ownerKey,family),ownerKey,family,env)
end
-- S446 material-to-presentation qualification. A ready GPU pair by itself
-- only proves upload success, NOT that enough of the actual source's physical
-- field is present to replace the player's original cloud cards. Both ages
-- must have at least a small non-degenerate 3-D support. A thin but meaningful
-- cirrus source can remain 3D; near-empty fields retain the original cloud
-- presentation instead of erasing it with an almost transparent box.
-- The receipt is a CPU material diagnostic, not native pixel proof. No recipe,
-- actual R16F bytes or GPU draw changes are made by this function.
function M.transferReady(entry)
  if type(entry)~='table' or entry.state~='ready' then
    return false,{reason='source-not-ready',nativePixelProof=false}
  end
  local both=entry._s446Material
  local expected=entry._s446ExpectedCells
  if type(both)~='table' or not expected or expected<1 or
      type(both[1])~='table' or type(both[2])~='table' or
      both[1].samples~=expected or both[2].samples~=expected then
    return false,{reason='missing-actual-generator-material-evidence',nativePixelProof=false}
  end
  local minimumOccupancy=math.min(both[1].occupied,both[2].occupied)/expected
  local minimumPeak=math.min(both[1].peak,both[2].peak)
  local mean=math.min(both[1].mass,both[2].mass)/expected
  local pass=minimumOccupancy>=0.004 and minimumPeak>=0.10
  local supportFraction,supportMean=nil,nil
  if M._S457CirrusHorizontalCoverageTrial==true and entry.family=='cirrus' then
    -- S457: a volume filled by a few narrow dense strands can pass S446's
    -- voxel count yet be almost invisible. Demand real 3D SOURCE HORIZONTAL
    -- FOOTPRINT support before it is permitted to own rendering. This is
    -- intentionally NOT a claim about actual camera-projected screen pixels.
    local columns=entry._s561Compact and M.COMPACT_WIDTH*M.COMPACT_HEIGHT or M.WIDTH*M.HEIGHT
    local integratedDepthCutoff=0.12 -- sum of every depth sample in one age
    local minCoverage=1
    local minMean=math.huge
    for age=1,2 do
      local m=both[age]
      local count,total=m.columnCount690,m.columnTotal690
      if type(m.columnMass)=='table' then
        count,total=0,0
        for i=1,columns do
          local depthMass=m.columnMass[i] or 0
          if depthMass>=integratedDepthCutoff then count=count+1 end
          total=total+depthMass
        end
      elseif not count or not total then
        return false,{reason='missing-s457-actual-column-evidence',nativePixelProof=false}
      end
      minCoverage=math.min(minCoverage,count/columns)
      minMean=math.min(minMean,total/columns)
    end
    supportFraction,supportMean=minCoverage,minMean
    if minCoverage<0.12 then pass=false end
  end
  local reason=pass and 'material-and-horizontal-source-support-qualified' or
    (M._S457CirrusHorizontalCoverageTrial==true and entry.family=='cirrus' and
      supportFraction~=nil and supportFraction<0.12 and
      'insufficient-horizontal-source-footprint-original-card-fallback' or
      'low-material-original-card-fallback')
  return pass,{reason=reason,
    minimumOccupancy=minimumOccupancy,minimumPeak=minimumPeak,minimumMean=mean,
    minimumHorizontalColumnCoverage=supportFraction,
    minimumColumnIntegratedDensity=supportMean,
    horizontalColumnDepthCutoff=(supportFraction~=nil and 0.12 or nil),
    horizontalCoverageThreshold=(supportFraction~=nil and 0.12 or nil),
    actualVoxelSamples=expected*2,nativePixelProof=false}
end
-- Immutable material. No generation, LRU touch, GPU allocation or owner change.
-- Remains valid after GPU eviction, while the immutable CPU pair is retained.
function M.contactPackedPair(ownerKey,family,birthSeed)
  local k,owner=compactKey(ownerKey,family)
  if not owner or birthSeed==nil or owner.seed~=birthSeed then return nil end
  local p=k and M.cpuPairs[k];local r=p and p.contactSource
  if not r or r.owner~=ownerKey or r.family~=family or r.birthSeed~=birthSeed then return nil end
  if p.ageBytes690 and not restoreSample692(p,r.dims) then return nil end
  return p.a,p.b,r
end
-- S646: exact packed pair for the registered current Sc revision. Read only.
function M.fragmentPackedPair(key,ownerKey,family,birthSeed)
  if family~='stratocumulus' or not key or birthSeed==nil then return nil end
  local k,owner=compactKey(ownerKey,family)
  if k~=key or not owner or owner.seed~=birthSeed then return nil end
  local p=M.cpuPairs[key];if not p or p.owner692~=ownerKey or p.fragmentSeed~=birthSeed then return nil end
  if p.ageBytes690 and not restoreSample692(p,p.fragmentDims) then return nil end
  return p.a,p.b,p.fragmentDims
end
function M.peek(ownerKey,family)
  local ck=compactKey(ownerKey,family)
  if ck then return M.compactEntries[ck] end
  local key=registryKey(ownerKey,family)
  return key and M.entries[key] or nil
end
-- Forensic SOURCE-ONLY physical bounds; never marks a cloud visibly
-- rendered. Optional world transform comes from the EXACT draw uniform.
function M.inspectSourceEnvelope(entry,center,extent)
  if not entry or not entry._s446Material or
      not entry._s446Material[1] or not entry._s446Material[1]._s483 then
    return nil,'S483-envelope-observer-not-ready'
  end
  return getEnvelope483().report(entry,center,extent)
end
-- A/B upload is atomic. At most SLICES_PER_FRAME new R16F slices are
-- processed for ALL owners together each graphics frame. Rendering falls back to the
-- protected original source until BOTH volumes are resident and complete.
function M.conservativeRayBounds(entry,center,extent)
  if not entry or not entry._s446Material or not entry._s446Material[1] or
      not entry._s446Material[1]._s483 then return nil,'S484-no-source-observer' end
  return getEnvelope483().conservativeRayBounds(entry,center,extent)
end
local function previousReady(ownerKey,family,wantedKey)
  local old=s532ReadyAncestor(ownerKey,family,wantedKey)
  if not old then return nil end
  old.used=M.frame
  M._s532Fallbacks=M._s532Fallbacks+1
  return old.textureA,old.textureB,{M.WIDTH,M.DEPTH,M.HEIGHT},old
end
-- Validate both phases before allocating either image. A failed upload
-- from the older catalog can leave a single complete byte string.
local function layerCount699(parts)
  if type(parts)~='table' then return end
  local count=#parts
  if count~=1 and count~=M.DEPTH then return end
  local bytes=M.WIDTH*M.HEIGHT*2*(count==1 and M.DEPTH or 1)
  for i=1,count do
    if type(parts[i])~='string' or #parts[i]~=bytes then return end
  end
  for k in pairs(parts) do
    if type(k)~='number' or k<1 or k>count or k%1~=0 then return end
  end
  return count
end
function M.getPair(catalog,ownerKey,family,env)
  if not catalog or not catalog.unpackVolume then return nil end
  local ck,owner=compactKey(ownerKey,family)
  if ck and env and env.live685 then return livePair688(catalog,ck,ownerKey,family,env,owner) end
  if ck then return compactPair(catalog,ck,ownerKey,family,env) end
  local wantedKey=registryKey(ownerKey,family)
  if not wantedKey then return nil end
  -- The compact lookup and revision were already resolved for this request.
  local entry=registerFull(wantedKey,ownerKey,family,env)
  if not entry then return previousReady(ownerKey,family,wantedKey) end
  if entry.state=='ready' and entry.textureA and entry.textureB then
    return entry.textureA,entry.textureB,{M.WIDTH,M.DEPTH,M.HEIGHT},entry
  end
  if entry.state=='failed' then return previousReady(ownerKey,family,wantedKey) end
  if entry.phase<=2 or (entry.retryAt and M.frame<entry.retryAt) then return previousReady(ownerKey,family,wantedKey) end
  if M._s439UploadBudgetActive==true and M._s439UploadsFrame>=1 then
    -- Preserve BOTH CPU arrays for an eventual atomic GPU upload; legacy
    -- procedural material stays visible in the meantime.
    M._s439DeferredUploads=M._s439DeferredUploads+1
    return previousReady(ownerKey,family,wantedKey)
  end
  local rawA,rawB=entry.partsA,entry.partsB
  local count=layerCount699(rawA)
  entry.partsA=nil;entry.partsB=nil
  if not count or layerCount699(rawB)~=count then
    M.failures=M.failures+1;entry.state='failed';return previousReady(ownerKey,family,wantedKey)
  end
  if count==1 then rawA,rawB=rawA[1],rawB[1]
  elseif catalog.unpackWindow691~=catalog.unpackVolume or type(catalog.unpackLayers699)~='function' then
    rawA,rawB=table.concat(rawA),table.concat(rawB)
  end
  local texA,texB,why=uploadPair(catalog,entry,rawA,rawB,M.WIDTH,M.HEIGHT,M.DEPTH)
  if not texA then
    -- Remain queued at phase 3 for the regular S439 upload pass. No new
    -- slices, no extra transfer attempts this frame, no lost predecessor.
    if M._s439UploadBudgetActive then M._s439UploadsFrame=M._s439UploadsFrame+1 end
    print('[WX-S414-3D-RETRY] owner='..tostring(ownerKey)..' reason='..tostring(why))
    return previousReady(ownerKey,family,wantedKey)
  end
  entry.textureA,entry.textureB=texA,texB
  if M._s439UploadBudgetActive==true then
    M._s439UploadsFrame=M._s439UploadsFrame+1
  end
  entry.state='ready';M.loads=M.loads+2;M.completed=M.completed+1
  if M._S532AtomicRevisionHandoffTrial==true then
    entry._s532ReadyFrame=M.frame
    if s532ReadyAncestor(ownerKey,family,wantedKey) then
      M._s532Promotions=M._s532Promotions+1
    end
  end
  local r=entry.recipe
  local anatomy=(r._s545RollRelief and 'S545-regional-rolls') or
    (r._s542Bank and 'S542-regional-bank') or (r._s541Tile and 'S541-regional') or
    (r._s531Anatomy and 'S531-genus') or (r._s419Anatomy and 'S419-source') or 'legacy'
  print('[WX-S414-GENERATED-3D] owner='..tostring(ownerKey)..' genus='..family..
    ' structuralSeed='..entry.recipe.hash..' '..M.WIDTH..'x'..M.HEIGHT..'x'..M.DEPTH..' 2 true R16F volumes'..
    ' anatomy='..anatomy)
  return texA,texB,{M.WIDTH,M.DEPTH,M.HEIGHT},entry
end
return M
