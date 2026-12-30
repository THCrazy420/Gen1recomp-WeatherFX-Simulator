-- Weather FX S531 experimental 3D WMO genus architecture, PRIVATE/OFF BY DEFAULT.
-- Real source-space R16F condensate, NEVER a camera-facing card. The existing
-- immutable CloudFormationSystem413 owner/formation recipe supplies identity.
-- Built by the existing bounded/atomic CloudVolumeGenerator414 scheduler.
-- This is a MATERIAL source experiment, not a claim of approved game art.
local M = {}
M.SUPPORTED={cirrus=true,cirrocumulus=true,cirrostratus=true,
  altocumulus=true,altostratus=true,cumulus=true,stratocumulus=true,
  stratus=true,nimbostratus=true,cumulonimbus=true}
local floor,min,max,abs,sqrt,sin,cos=math.floor,math.min,math.max,math.abs,math.sqrt,math.sin,math.cos
local function clamp(x,a,b) return max(a,min(b,x)) end
local function smooth(x) x=max(0,min(1,x)); return x*x*(3-2*x) end
local N=32
-- Fixed 32^3 seeded control lattice: trilinear smooth value noise, no shader
-- texture fetches, no live camera or time queries and no jittered frames.
-- The same immutable lattice is sampled by both captured cloud ages.
local function stencil(r,x,y,z)
  local i,j,k=floor(x),floor(y),floor(z)
  -- These fractions already lie in [0,1). Reuse one linear index for
  -- all eight neighbours, preserving the original interpolation order.
  local a,b,c=x-i,y-j,z-k
  a,b,c=a*a*(3-2*a),b*b*(3-2*b),c*c*(3-2*c)
  local g,t=r._s531Noise,1+i+N*(j+N*k)
  -- This stencil executes up to fourteen times per Cu sample. Keep the
  -- identical interpolation order without seven small helper calls.
  local q00,q10,q01,q11=g[t],g[t+32],g[t+1024],g[t+1056]
  q00=q00+(g[t+1]-q00)*a
  q10=q10+(g[t+33]-q10)*a
  q01=q01+(g[t+1025]-q01)*a
  q11=q11+(g[t+1057]-q11)*a
  local lo,hi=q00+(q10-q00)*b,q01+(q11-q01)*b
  return lo+(hi-lo)*c
end
local function noise(r,x,y,z,f)
  x=max(1,min(30.99,15.5+x*f))
  y=max(1,min(30.99,15.5+y*f))
  z=max(1,min(30.99,15.5+z*f))
  return stencil(r,x,y,z)
end
-- S572: independent mid-level condensate cells, derived from the immutable
-- formation key. No fixed 5x4 sprite grid; vary count, orientation and radius.
local function prepareCells572(r)
  local seed=floor(abs(r.hash))%2147483647
  local function unit() seed=(seed*48271+181)%2147483647;return seed/2147483647 end
  local cells={}
  local m=r._s575Morph
  local count=18+floor(unit()*10)
  if m then count=math.floor(15+9*m.mound+5*unit()) end
  local angle=r._s531Angle
  local ca,sa=cos(angle),sin(angle)
  -- Spiral dispersion with variable radii/azimuth, locally clustered along
  -- the source's shear axis. Shapes are actual 3-D density supports.
  for i=1,count do
    local rad=.72*sqrt((i-.5)/count)*(.80+.28*unit())
    local a=i*2.399963229728653+angle+.48*(unit()-.5)
    local u,w=rad*cos(a),rad*sin(a)*(.73+.20*unit())
    local cx,cz=u*ca-w*sa,u*sa+w*ca
    local rx=.22+.15*unit();local rz=.19+.16*unit()
    local ry=.19+.14*unit()
    if m then
      local join=.82+.31*m.merge
      rx,rz=rx*join,rz*join
      ry=ry*m.vertical
      -- Upper turrets share the low condensation layer; keep support within
      -- the conservative .53/.40 altitude interval in cellular572.
      ry=clamp(ry,.15,.35)
    end
    local cy=-.075+.16*(unit()-.5);local lean=.09*(unit()-.5);local weight=.64+.31*unit()
    -- Account for the outer q/noise support and the small vertical lean.
    local fit=min(1,(.955-abs(cx))/(1.20*rx+.04),( .955-abs(cz))/(1.20*rz))
    cells[i]={x=cx,z=cz,y=cy,rx=rx*fit,rz=rz*fit,ry=ry,
      lean=lean,weight=weight}
  end
  r._s572Cells=cells
end
-- S576: detached layer perimeters are unions of unequal, rotated ovals.
-- Fit each analytic support before sampling: the storage cuboid never defines
-- an outline. Stable layers retain a continuous smooth core; rougher species
-- acquire asymmetric attached lobes and local edge erosion. Tiled Sc uses
-- the original continuous world chart, NOT this detached-owner outline.
local function prepareOutline576(r)
  local seed=floor(abs(r.hash))%2147483647
  local function unit() seed=(seed*48271+181)%2147483647;return seed/2147483647 end
  local m=r._s575Morph or {rough=.3,mound=.35,soft=.6,merge=.5}
  local a=r._s531Angle
  local parts={}
  local function add(x,z,rx,rz,ang,weight)
    local ca,sa=cos(ang),sin(ang)
    local hx=sqrt((rx*ca)^2+(rz*sa)^2)
    local hz=sqrt((rx*sa)^2+(rz*ca)^2)
    local f=min(1,(.965-abs(x))/hx,(.965-abs(z))/hz)
    if f>0 then parts[#parts+1]={x=x,z=z,ix=1/(rx*f),iz=1/(rz*f),ca=ca,sa=sa,w=weight} end
  end
  local fractus=m.subtype=='fractus'
  local rx=.91+.10*unit()
  local rz=(r.family=='stratus' and .78 or .84)+.15*unit()
  if fractus then rx=rx*.64;rz=rz*.63 end
  add(.09*(unit()-.5),.09*(unit()-.5),rx,rz,a,1)
  local n=2+floor(2*m.mound+2*unit())+(fractus and 2 or 0)
  for i=1,n do
    local ang=a+i*2.39996323+.65*(unit()-.5)
    local dist=(fractus and .31 or .29)+.24*unit()+.08*m.rough
    local cx,cz=dist*cos(ang),dist*sin(ang)
    local sx=.46+.25*unit()+.08*m.mound
    local sz=.34+.25*unit()+.08*m.mound
    add(cx,cz,sx,sz,ang+.70*(unit()-.5),.81+.19*unit())
  end
  r._s576Outline=parts
end
local function outline576(r,x,z,macro,meso)
  local m=r._s575Morph or {rough=.3,soft=.6,merge=.5}
  local best=0
  for _,l in ipairs(r._s576Outline) do
    local u,w=x-l.x,z-l.z
    local a=(u*l.ca+w*l.sa)*l.ix
    local b=(-u*l.sa+w*l.ca)*l.iz
    local q=1-a*a-b*b
    if q>0 then
      -- Subtractive erosion only. Even rough clouds cannot grow through a
      -- source face. Interior moisture can bridge genuinely overlapping lobes.
      local erosion=(.025+.12*m.rough)*(1-macro)*(.6+.4*meso)
      local v=smooth((q-erosion)/(.15+.19*m.soft))*l.w
      best=max(best,v)+.19*m.merge*min(best,v)*(1-max(best,v))
    end
  end
  return clamp(best,0,1)
end
-- Three of the folded parcel's fields keep x fixed across both ages.
-- Reuse just the first interpolation of the same eight-corner stencil.
-- Each plane belongs to its own lattice and is released with it.
local function plane697(g,x,f)
  x=15.5+x*f
  local i=floor(x)
  local a=x-i
  a=a*a*(3-2*a)
  local out={}
  for n=1,N*N do
    local t=1+i+N*(n-1)
    out[n]=g[t]+(g[t+1]-g[t])*a
  end
  return out
end
local function planeLookup697(g,y,z,f)
  y=max(1,min(30.99,15.5+y*f))
  z=max(1,min(30.99,15.5+z*f))
  local j,k=floor(y),floor(z)
  local b,c=y-j,z-k
  b,c=b*b*(3-2*b),c*c*(3-2*c)
  local t=1+j+N*k
  local lo,hi=g[t],g[t+32]
  lo=lo+(g[t+1]-lo)*b
  hi=hi+(g[t+33]-hi)*b
  return lo+(hi-lo)*c
end
function M.prepare(r)
  if type(r)~='table' or not M.SUPPORTED[r.family] or
     type(r.hash)~='number' or type(r.lobes)~='table' or
     type(r.count)~='number' then return nil end
  if r._s531Prepared then
    if not r._s673Cos then r._s673Cos,r._s673Sin=cos(r._s531Angle),sin(r._s531Angle) end
    return r
  end
  local v=floor(abs(r.hash))%2147483647
  if v<1 then v=1299709 end
  local gridVals={}
  for i=1,N*N*N do
    v=(v*48271+181)%2147483647
    gridVals[i]=v/2147483647
  end
  if r._s625Folds then
    gridVals.large=plane697(gridVals,0,4.6)
    gridVals.small=plane697(gridVals,.29,9.2)
    gridVals.fold=plane697(gridVals,-.38,10.5)
  end
  r._s531Noise=gridVals
  r._s531Angle=(r.hash%62831)/10000
  r._s673Cos,r._s673Sin=cos(r._s531Angle),sin(r._s531Angle)
  if r.family=="altocumulus" and r._s587SpatialCluster then
    -- S587R: persistent species-dependent 2-D condensation neighbourhoods.
    -- All coordinates are local to the same immutable world owner.
    local v=floor(abs(r.hash))%2147483647
    local function unit() v=(v*48271+181)%2147483647;return v/2147483647 end
    local m=r._s575Morph;local cells={}
    local floccus=m.subtype=='floccus';local turret=m.subtype=='castellanus'
    local function add(cx,cz,rx,rz,angle,lift)
      local ca,sa=cos(angle),sin(angle)
      local hx=sqrt((rx*ca)^2+(rz*sa)^2);local hz=sqrt((rx*sa)^2+(rz*ca)^2)
      local fit=min(1,(.91-abs(cx))/hx,(.91-abs(cz))/hz)
      if fit>.30 then cells[#cells+1]={x=cx,z=cz,ix=1/(rx*fit),iz=1/(rz*fit),ca=ca,sa=sa,lift=lift} end
    end
    local n=(turret and 4 or 5)+floor(2*unit())
    local spin=unit()*6.28318530718;local sx,sz=.15*(unit()-.5),.15*(unit()-.5)
    local breadth=.72+.28*unit();local skew=.16*(unit()-.5)
    for i=1,n do
      local az=spin+i*2.39996323+.95*(unit()-.5)
      local rad=.64*sqrt((i-.63)/n)*(.74+.43*unit())
      local cx,cz=sx+rad*cos(az),sz+rad*sin(az)*breadth+skew*rad*cos(az)
      -- Castellanus may share a directional base; do not impose this on other species.
      if turret then cx=.82*(2*(i-.5)/n-1)+.13*(unit()-.5);cz=.35*(unit()-.5)+.12*sin(i*1.7+spin) end
      local major=(floccus and .24 or .27)+.15*unit()
      local minor=major*(.68+.31*unit())
      local ang=az+(unit()-.5)*1.9+.32*m.shear
      add(cx,cz,major,minor,ang,.70+.30*unit())
      for j=1,1+floor(2*unit()+m.mound) do
        local a=unit()*6.28318530718;local off=.13+.20*unit()
        local rx=.11+.15*unit()
        add(cx+off*cos(a),cz+off*sin(a),rx,rx*(.67+.33*unit()),ang+(unit()-.5)*2.1,.57+.43*unit())
      end
    end
    r._s587Clusters=cells
    if r._s590AcVolume then
      -- One immutable condensate neighbourhood, different vertical parcels.
      -- Store independent height, tilt and entrainment, not a flat density map
      -- extruded through a common profile. Preserve the S587 spatial anchors.
      -- S590 exact broad phase. The width factor is bounded by 1.12.
      -- Cover the whole tilted parcel with a conservatively padded box and
      -- preserve source order within each 1/8-unit bin. This handles every
      -- height in both phases and the additional S658 coordinate deformation.
      local bins={}
      r._s590Bins=bins
      for _,c in ipairs(cells) do
        c.root=turret and (-.40+.035*(unit()-.5)) or
          (-.38+(floccus and .23 or .10)*(unit()-.5))
        c.height=clamp((.49+.24*c.lift+.16*unit())*m.vertical,.22,1.02)
        c.tiltX=(unit()-.5)*.19+.10*(r.leanX or 0)*m.shear
        c.tiltZ=(unit()-.5)*.19+.10*(r.leanZ or 0)*m.shear
        c.uplift=.05+.13*unit()
        c.entrain=.65+.35*unit()
        -- Shorter secondary cells become attached relief rather than flat roofs.
        c.height=c.height*(.77+.23*c.lift)
        local radius=1.121/min(c.ix,c.iz)
        c.radius2=radius*radius
        local x0=floor(8*(c.x+min(0,c.tiltX)-radius))
        local x1=floor(8*(c.x+max(0,c.tiltX)+radius))
        local z0=floor(8*(c.z+min(0,c.tiltZ)-radius))
        local z1=floor(8*(c.z+max(0,c.tiltZ)+radius))
        for z=z0,z1 do for x=x0,x1 do
          local i=1+(z+16)*32+(x+16)
          local list=bins[i]
          if not list then list={};bins[i]=list end
          list[#list+1]=c
        end end
      end
    end
  elseif r.family=="altocumulus" and r._s586MidCluster then
    -- Unequal overlapping condensation regions, not uniformly spaced beads.
    local v=floor(abs(r.hash))%2147483647
    local function unit() v=(v*48271+181)%2147483647;return v/2147483647 end
    local m=r._s575Morph;local cells={}
    local function add(cx,cz,rx,rz,angle,lift)
      local ca,sa=cos(angle),sin(angle)
      local hx=sqrt((rx*ca)^2+(rz*sa)^2);local hz=sqrt((rx*sa)^2+(rz*ca)^2)
      local fit=min(1,(.94-abs(cx))/hx,(.94-abs(cz))/hz)
      if fit>.20 then cells[#cells+1]={x=cx,z=cz,ix=1/(rx*fit),iz=1/(rz*fit),ca=ca,sa=sa,lift=lift} end
    end
    local n=3+floor(2*unit()+m.mound)
    local span=.76+.18*unit();local bias=.34*(unit()-.5)
    for i=1,n do
      local cx=span*(2*(i-.5)/n-1)+.14*(unit()-.5)
      local cz=bias+.58*(unit()-.5)+.13*sin(i*1.9+v%7)
      local major=.30+.24*unit();local minor=(.52+.38*unit())*major
      local ang=(unit()-.5)*1.40+.42*m.shear
      if m.subtype=='floccus' then major=major*.90;minor=minor*.91 end
      add(cx,cz,major,minor,ang,.72+.28*unit())
      for j=1,1+floor(3*unit()+m.mound) do
        local az=unit()*6.28318530718;local off=.16+.23*unit()
        local dx,dz=cx+cos(az)*off,cz+sin(az)*off
        local rx=.12+.22*unit();local rz=rx*(.46+.54*unit())
        add(dx,dz,rx,rz,ang+(unit()-.5)*1.60,.52+.44*unit())
      end
    end
    r._s586Clusters=cells
  elseif r.family=="altocumulus" and r._s585MidUpdraft then
    -- Seeded unequal updraft footprints, not separate spherical cloudlets.
    local v=floor(abs(r.hash))%2147483647
    local function unit() v=(v*48271+181)%2147483647;return v/2147483647 end
    local m=r._s575Morph
    local n=8+floor(5*unit()+3*m.mound)
    local cells={};local spin=unit()*6.28318530718
    for i=1,n do
      local angle=spin+i*2.3999632297+.80*(unit()-.5)
      local rad=.70*sqrt((i-.7)/n)*(.78+.28*unit())
      local cx,cz=rad*cos(angle),rad*sin(angle)*(.68+.25*unit())
      local rx=.23+.19*unit();local rz=rx*(.65+.42*unit())
      local stretch=.80+.24*m.merge
      rx,rz=rx*stretch,rz*stretch
      local fit=min(1,(.92-abs(cx))/rx,(.92-abs(cz))/rz)
      cells[i]={x=cx,z=cz,ix=1/(rx*fit),iz=1/(rz*fit),lift=.67+.33*unit()}
    end
    r._s585Updrafts=cells
  elseif r.family=="altocumulus" and not r._s581CoherentBody then prepareCells572(r) end
  -- S699. Only detached rolls and fractus scraps consume the oval list.
  if r.family=='stratocumulus' or (r._s575Morph and r._s575Morph.subtype=='fractus' and
      (r.family=='stratus' or r.family=='altostratus' or r.family=='nimbostratus' or r.family=='cirrostratus')) then
    prepareOutline576(r)
  end
  r._s531Prepared=true
  return r
end
-- These are outward-rounded limits of bank()'s lower/upper profiles
-- over the full [0,1] noise range. Cirrus ice also has a fixed thin sheet.
-- Ice tubes use each actual lobe's height, not a bound inferred from samples.
local bankSupport={cirrostratus={.13,.46},altostratus={-.48,.24},
  stratus={-.73,-.13},nimbostratus={-.83,.38},altocumulus={-.53,.40}}
function M.emptyLayer(r,y)
  -- Finite ice uses a different conservative vertical extent.
  if r._s562FiniteIce then return y<-.48 or y>.82 end
  if r._s590AcVolume then return y<-.495000001 or y>.860000001 end
  if r._s585MidUpdraft or r._s586MidCluster or r._s587SpatialCluster then return y<-.68 or y>.72 end
  local bounds=bankSupport[r.family]
  if bounds then return y<bounds[1] or y>bounds[2] end
  if r.family~='cirrus' and r.family~='cirrocumulus' then return false end
  local low,high=r._s556IceLow,r._s556IceHigh
  if not low then
    low,high=.119,.441
    local radius=r.family=='cirrus' and .075 or .105
    for i=1,max(1,min(r.count or 1,13)) do
      local l=r.lobes[i]
      if l then
        local center=.28+(l.y or 0)*.12
        local half=max(.03,radius*(.80+.50*(l.height or .7)))+.023
        low=min(low,center-half);high=max(high,center+half)
      end
    end
    r._s556IceLow,r._s556IceHigh=low,high
  end
  return y<low or y>high
end
local function profile(y,base,roof,softBase,softTop)
  if roof<=base then return 0 end
  return smooth((y-base)/softBase)*smooth((roof-y)/softTop)
end
-- S538: physically continuous, shear-organized Sc rolls.  The S413 source
-- lobes influence the local *moisture/shear field*, never appear as a max()
-- union of disconnected ellipsoidal balls.  The result is a single bank with
-- unequal elongated folds and 3-D boundary erosion. No camera/time sampling.
local function scShearedDeck(r,u,y,w,macro,meso,micro,planar)
  local angle=r._s531Angle+0.20*(r.shearScale or .45)
  local ca,sa=cos(angle),sin(angle)
  local along=u*ca+w*sa
  local across=-u*sa+w*ca
  -- Immutable source-centre information controls local humidity and fold
  -- width, but cannot independently create a sphere or detached cloud puff.
  local wetSum,wetWeight,localShear=0,0,0
  local n=min(10,r.count or 0)
  for i=1,n do
    local l=r.lobes[i]
    if l then
      local dx=u-(l.x or 0)*.91
      local dz=w-(l.z or 0)*.91
      local aa=dx*ca+dz*sa
      local ac=-dx*sa+dz*ca
      local span=.42+.24*(l.radius or .5)
      local band=.24+.16*(l.radius or .5)
      local footprint=smooth((1-abs(aa)/span)/.52)*
        smooth((1-abs(ac)/band)/.65)
      wetSum=wetSum+footprint*(l.height or .5)
      wetWeight=wetWeight+footprint
      localShear=localShear+footprint*sin((l.phase or 0)+1.9*along)
    end
  end
  local localWet=wetWeight>.0001 and wetSum/wetWeight or .5
  local shearBias=wetWeight>.0001 and localShear/wetWeight or 0
  local phaseSeed=r._s531Angle*1.63
  -- Broad advected roll bands carry the silhouette, with small wavelength
  -- shifts from 2-D humidity structure; a second, less parallel frequency
  -- breaks exact repetition without breaking the connected cloud bank.
  local meander=(macro-.5)*.18+(meso-.5)*.074+
    .040*sin(along*3.1+phaseSeed)
  local a=across+meander+.045*shearBias
  local wave=sin((7.1+1.8*(r.shearScale or .4))*a +
    .26*sin(along*4.1+phaseSeed))
  local crossWave=sin(3.8*along+2.2*across+phaseSeed*.61)
  local fold=smooth(.50+.31*wave+.17*crossWave)
  local lowNoise=noise(r,u+.08*w,-.27,w-.12*u,5.4)
  local highNoise=noise(r,u-.06*y,y+.08*u,w+.04*y,12.4)
  -- Fold depth is a connected boundary deformation (not extra ball density).
  -- Limited excursion preserves a thick shared Sc sheet and the 24-slice
  -- altitude lattice; S537's protruding isolated blobs do not survive.
  local lower=-.43-.29*fold+.29*(lowNoise-.5)+
    .09*(meso-.5)-.07*(localWet-.5)
  local upper=.29+.17*(meso-.5)+.06*(micro-.5)
  local edge=.090
  local base=profile(y,lower,upper,edge,edge*1.35)
  local interior=.74+.29*macro+.17*meso
  local source=planar*base*interior*.82*(.8+.25*(r.saturation or .65))
  -- Three-dimensional entrainment, strictly strongest in the thinner
  -- underside and exposed contours, never a density-creating 2-D overlay.
  local edgeProximity=1-smooth((source-.12)/.30)
  local underside=1-smooth((y-lower-.08)/.27)
  local cellular=smooth((.60-(.57*highNoise+.43*micro))/.37)
  local erosion=(.08+.15*underside)*edgeProximity*cellular
  local veilNoise=noise(r,u+.05*y,y+.09*w,w-.04*u,10.7)
  local sideShred=.11*edgeProximity*smooth((.40-veilNoise)/.25)
  return clamp(source*(1-erosion-sideShred),0,1)
end
-- S540: break up the interior of a shallow Sc layer with finite clearings
-- between rolls. Sample a three-dimensional column between two deformed
-- interfaces. The narrow windward slope, longer downwind slope and localized
-- breaks in the elevated connecting layer all belong to this owner's volume.
local function scFiniteFolds(r,u,y,w,macro,meso,micro,planar)
  local f=r._s540Formation
  -- Work in an isotropic horizontal metric, so the wind direction remains
  -- correct even when the volume's X and Z half extents differ.
  local x,z=u*f.scaleX,w*f.scaleZ
  local along=x*f.windX+z*f.windZ
  local across=-x*f.windZ+z*f.windX
  local seed=r._s531Angle
  local spacing=.43+.09*r.shearScale
  local turn=.083*sin(2.4*along+seed)+.041*sin(4.1*along+1.2*across-seed)
  local laneCoord=(across+turn+.065*(macro-.5)+.040*y*r.shearScale)/spacing
  local lane=floor(laneCoord+.5)
  local l=r.lobes[1+(lane%r.count)]
  -- Each source lobe describes one finite lane. Smooth to zero before the
  -- next lane boundary; a change of branch cannot leave a planar seam.
  local offset=.055*sin(l.phase+2.1*along)
  local localCross=laneCoord-lane-offset
  local side=localCross<0 and (.275+.045*l.gap) or (.37+.025*l.gap)
  local trough=smooth(1-abs(localCross)/side)
  local axialCenter=.57*sin(l.phase)+.20*l.x
  local axialDistance=abs(along-axialCenter)
  local axialSpan=.59+.72*l.gap
  local ends=smooth((axialSpan-axialDistance)/(.25+.22*l.radius))
  trough=trough*ends
  local edgeDetail=.12*(meso-.5)+.06*(micro-.5)
  local lower=-.79+.82*trough+.16*(macro-.5)+edgeDetail
  -- Water displaced by a long active clearing collects in its two
  -- neighboring rising shoulders. Ended channels do not thicken every roof.
  local shoulder=ends*(1-trough)*smooth((.5-abs(laneCoord-lane))/.10)
  local upper=.35+.29*shoulder-.15*trough+.13*(meso-.5)
  local column=profile(y,lower,upper,.10,.12)
  -- A portion of the deepest dry lanes passes through the thin cap. Moist
  -- sections on either side still meet above shallower creases.
  local dryCore=smooth((trough-.67)/.29)*
    smooth((.43+.22*sin(3.8*along+l.phase)-macro)/.23)
  local interior=(.74+.29*macro+.17*meso)*.82*(.8+.25*r.saturation)
  return clamp(planar*column*interior*(1-.60*trough)*(1-dryCore),0,1)
end

local function cellular572(r,x,y,z,phase)
  if y<-.53 or y>.40 then return 0 end
  local macro=noise(r,x+.035*phase,y*.9,z,4.3)
  local meso=noise(r,x+.11*y,y,z-.09*y,8.9)
  local micro=noise(r,x,y+.045*phase,z,13.5)
  local best,near=0,0
  local m=r._s575Morph
  local detail=m and (.40+1.25*m.rough) or 1
  local softness=m and (.34+.41*m.soft) or .54
  for _,l in ipairs(r._s572Cells) do
    local dx=x-l.x-(y-l.y)*l.lean
    local dz=z-l.z
    local horizontal=(dx/l.rx)^2+(dz/l.rz)^2
    if horizontal<1.44 then
      near=max(near,smooth((1.30-horizontal)/.80))
      local q=horizontal+((y-l.y-.025*phase)/l.ry)^2
      local edge=1-q+detail*(.23*(macro-.5)+.14*(meso-.5)+.06*(micro-.5))
      local cell=smooth(edge/softness)*l.weight
      if m then best=max(best,cell)+.20*m.merge*min(best,cell)*(1-max(best,cell))
      else best=max(best,cell) end
    end
  end
  -- Thin, discontinuous moisture bridges are allowed between close cells;
  -- do not paint an opaque rectangular carrier behind the cell field.
  local bridge=(m and (.06+.18*m.merge) or .16)*smooth((macro-.39)/.27)*profile(y,-.24,.07,.085,.09)
  if m and m.subtype=='castellanus' then
    bridge=max(bridge,.18*smooth((macro-.34)/.24)*profile(y,-.30,-.08,.085,.09))
  end
  return clamp(max(best,bridge*near)*(.85+.25*(r.saturation or .65)),0,1)
end
-- S581: shared condensation body. Individual cell centres are not rendered
-- as a max-union of spheres. A correlated horizontal moisture field establishes
-- the footprint and vertical interfaces; 3D entrainment erodes that body.
-- Species can retain gaps (floccus), a merged layer (stratiformis), or local
-- rising turrets on a common base (castellanus). All coordinates belong to the
-- immutable volume. This is a procedural condensation approximation, not CFD.
local function midColumn(r,x,z)
  local m=r._s575Morph
  local ca,sa=r._s673Cos,r._s673Sin
  local u,w=x*ca+z*sa,-x*sa+z*ca
  local macro=noise(r,u,.21,w,3.4)
  local meso=noise(r,u+.13*w,-.29,w-.09*u,6.9)
  local fine=noise(r,u-.06*w,.38,w+.10*u,11.3)
  -- Unequal shear-organized widths and broad edge undulations. A finite
  -- condensation domain (not the storage box) determines the silhouette.
  local ux=u+.15*(macro-.5)+.09*(meso-.5)
  local wz=w+.20*(macro-.5)-.11*(meso-.5)
  local rx=.87+.08*(r.aspectX or 1);local rz=.71+.12*(r.aspectZ or 1)
  local radial=sqrt((ux/rx)^2+(wz/rz)^2)
  local reach=1-radial+.31*(macro-.5)+.17*(meso-.5)
  local support=smooth(reach/.29)*smooth((.97-abs(x))/.15)*smooth((.97-abs(z))/.15)
  if support<=0 then return end
  local floccus=m.subtype=='floccus';local turret=m.subtype=='castellanus'
  local wet=.46*macro+.43*meso+.11*fine
  local threshold=floccus and (.35-.08*m.merge) or (.28-.065*m.merge)
  if turret then threshold=.24-.08*m.merge end
  local wetness=smooth((wet-threshold)/(floccus and .23 or .30))
  if wetness<=0 then return end
  local base=-.27+.15*(macro-.5)+.065*(fine-.5)*m.rough
  local roof=.075+.14*wetness+.15*(meso-.5)+.055*(fine-.5)
  if floccus then
    base=base+.07+.16*(meso-.5)+.11*(fine-.5)
    roof=roof+.075+.04*(m.vertical-1)
  elseif turret then
    base=-.31+.055*(macro-.5)
    local crest=smooth((meso-.42)/.38)
    roof=.11+.29*crest*(.82+.20*m.vertical)+.045*(macro-.5)
  end
  -- Weak locations are thinner rather than opaque ball-shaped overlaps.
  roof=base+(roof-base)*(.55+.45*wetness)
  base=clamp(base,-.49,.04);roof=clamp(roof,base+.065,.395)
  return u,w,base,roof,support,wetness,wet
end
local function midAt(r,y,phase,u,w,base,roof,support,wetness,wet)
  if not u or y<=base or y>=roof then return 0 end
  local m=r._s575Morph
  local edge=.06+.045*m.soft
  local v=profile(y,base,roof,edge,edge*1.18)
  if v<=0 then return 0 end
  local detail=noise(r,u+.08*y,y+.055*phase,w-.06*y,12.6)
  local erosion=(.13+.24*m.rough)*smooth((.46-detail)/.33)
  local outer=1-smooth((v*support-.2)/.60)
  return clamp(support*wetness*v*(.72+.18*wet+.12*detail)*(1-erosion*outer)*(.85+.25*(r.saturation or .65)),0,1)
end
local function midBody581(r,x,y,z,phase)
  -- midColumn clamps its lower and upper interfaces to these limits.
  -- Test after parcel deformation so every rising wisp remains eligible.
  if y<=-.49 or y>=.395 or max(abs(x),abs(z))>=.97 then return 0 end
  return midAt(r,y,phase,midColumn(r,x,z))
end
-- S585: mid-level condensation columns; broad updraft support controls
-- thickness. Fine noise erodes surfaces rather than perforating the core.
-- Moist neighbours may share a condensation level; no opaque carrier slab.
local function midUpdraft585(r,x,y,z,phase)
  local m=r._s575Morph
  local ca,sa=r._s673Cos,r._s673Sin
  local h=smooth((y+.68)/1.40)
  local xx=x-(r.leanX or 0)*.13*h;local zz=z-(r.leanZ or 0)*.13*h
  local u,w=xx*ca+zz*sa,-xx*sa+zz*ca
  local moist=noise(r,u,.22,w,2.7)
  local detail=noise(r,u+.14*w,-.27,w-.09*u,5.0)
  local uu=u+.11*(moist-.5)+.08*(detail-.5)
  local ww=w+.13*(detail-.5)-.07*(moist-.5)
  local strongest,second,lift=0,0,0
  for _,c in ipairs(r._s585Updrafts) do
    local a,b=(uu-c.x)*c.ix,(ww-c.z)*c.iz
    local q=1-a*a-b*b
    if q>0 then
      local v=smooth(q/.82)*c.lift
      if v>strongest then second=strongest;strongest=v
      elseif v>second then second=v end
      lift=max(lift,v*c.lift)
    end
  end
  local floccus=m.subtype=='floccus';local turret=m.subtype=='castellanus'
  local join=floccus and .12 or (.24+.46*m.merge)
  local body=clamp(strongest+join*second*(1-strongest),0,1)
  local wet=smooth((moist-.20)/.49)
  local support=smooth((.97-abs(x))/.18)*smooth((.97-abs(z))/.18)
  local edge=smooth((body-.035)/.29)*support
  if edge<=0 then return 0 end
  local base=-.34+.10*(moist-.5)
  if floccus then base=base+.10+.20*(detail-.5) end
  if turret then base=-.40+.06*(moist-.5) end
  local height=(turret and .99 or (floccus and .72 or .66))*m.vertical
  local roof=base+height*(.28+.72*body)*(.79+.21*wet)
  if turret then roof=roof+.11*lift*lift end
  base=clamp(base,-.59,.04);roof=clamp(roof,base+.05,.64)
  local v=profile(y,base,roof,.075+.045*m.soft,.08+.055*m.soft)
  if v<=0 then return 0 end
  local fine=noise(r,u+.10*y,y+.035*phase,w-.06*y,10.0)
  local surface=1-smooth((edge*v-.12)/.70)
  local erosion=(.11+.26*m.erosion)*smooth((.47-fine)/.31)*surface
  return clamp(edge*v*(.56+.30*body+.14*wet)*(1-erosion)*(.82+.22*(r.saturation or .65)),0,1)
end
-- S586: macro condensation regions and unequal embedded updrafts.
-- Fine erosion acts on the boundary, not on the saturated interior.
local function midCluster586(r,x,y,z,phase)
  local m=r._s575Morph
  local ca,sa=r._s673Cos,r._s673Sin
  local h=smooth((y+.68)/1.40)
  local xx=x-(r.leanX or 0)*(.11+.08*m.shear)*h
  local zz=z-(r.leanZ or 0)*(.11+.08*m.shear)*h
  local u,w=xx*ca+zz*sa,-xx*sa+zz*ca
  local moist=noise(r,u,.22,w,2.2)
  local meso=noise(r,u+.17*w,-.32,w-.12*u,4.9)
  local fine=noise(r,u+.11*y,y+.035*phase,w-.07*y,10.0)
  local warp=.13+.13*m.rough
  local uu=u+warp*(moist-.5)+.10*(meso-.5)
  local ww=w+warp*(meso-.5)-.08*(moist-.5)
  local strongest,second,lift=0,0,0
  for _,c in ipairs(r._s586Clusters) do
    local a,b=uu-c.x,ww-c.z
    local p,q=(a*c.ca+b*c.sa)*c.ix,(-a*c.sa+b*c.ca)*c.iz
    local v=1-p*p-q*q
    if v>0 then
      v=smooth(v/.78)*c.lift
      if v>strongest then second=strongest;strongest=v elseif v>second then second=v end
      lift=max(lift,v*c.lift)
    end
  end
  local floccus=m.subtype=='floccus';local turret=m.subtype=='castellanus'
  local wet=smooth((moist-.16)/.60)
  local join=(floccus and .14 or (.28+.39*m.merge))*wet
  local body=clamp(strongest+join*second*(1-strongest),0,1)
  local support=smooth((.97-abs(x))/.19)*smooth((.97-abs(z))/.19)
  local edge=smooth((body-.028)/(.24+.11*m.soft))*support
  if edge<=0 then return 0 end
  local base=-.34+.10*(moist-.5)
  if floccus then base=base+.075+.20*(meso-.5)+.05*(fine-.5) end
  if turret then base=-.37+.06*(moist-.5) end
  local height=(turret and .77 or (floccus and .76 or .69))*m.vertical
  local crown=(.33+.67*body)*(.76+.24*wet)
  local roof=base+height*crown+(.055+.12*m.rough)*(meso-.5)*body
  if turret then roof=roof+.10*lift*lift end
  base=clamp(base,-.59,.04);roof=clamp(roof,base+.05,.64)
  local v=profile(y,base,roof,.061+.043*m.soft,.065+.055*m.soft)
  if v<=0 then return 0 end
  local surface=1-smooth((edge*v-.13)/.67)
  local erosion=(.14+.29*m.erosion)*smooth((.49-fine)/.33)*surface
  return clamp(edge*v*(.58+.28*body+.14*wet)*(1-erosion)*(.82+.22*(r.saturation or .65)),0,1)
end
local function midSpatial587R(r,x,y,z,phase)
  local m=r._s575Morph
  local ca,sa=r._s673Cos,r._s673Sin
  local h=smooth((y+.68)/1.40)
  local xx=x-(r.leanX or 0)*(.11+.08*m.shear)*h
  local zz=z-(r.leanZ or 0)*(.11+.08*m.shear)*h
  local u,w=xx*ca+zz*sa,-xx*sa+zz*ca
  local moist=noise(r,u,.22,w,2.2)
  local meso=noise(r,u+.17*w,-.32,w-.12*u,4.9)
  local fine=noise(r,u+.11*y,y+.035*phase,w-.07*y,10.0)
  local warp=.13+.13*m.rough
  local uu=u+warp*(moist-.5)+.10*(meso-.5)
  local ww=w+warp*(meso-.5)-.08*(moist-.5)
  local strongest,second,lift=0,0,0
  for _,c in ipairs(r._s587Clusters) do
    local a,b=uu-c.x,ww-c.z
    local p,q=(a*c.ca+b*c.sa)*c.ix,(-a*c.sa+b*c.ca)*c.iz
    local v=1-p*p-q*q
    if v>0 then
      v=smooth(v/.78)*c.lift
      if v>strongest then second=strongest;strongest=v elseif v>second then second=v end
      lift=max(lift,v*c.lift)
    end
  end
  local floccus=m.subtype=='floccus';local turret=m.subtype=='castellanus'
  local wet=smooth((moist-.16)/.60)
  local join=(floccus and .09 or (turret and .19 or .19+.28*m.merge))*wet
  local body=clamp(strongest+join*second*(1-strongest),0,1)
  local support=smooth((.97-abs(x))/.19)*smooth((.97-abs(z))/.19)
  local edge=smooth((body-.055)/(.24+.09*m.soft))*support
  if edge<=0 then return 0 end
  local base=-.34+.10*(moist-.5)
  if floccus then base=base+.075+.20*(meso-.5)+.05*(fine-.5) end
  if turret then base=-.37+.06*(moist-.5) end
  local height=(turret and .77 or (floccus and .76 or .69))*m.vertical
  local crown=(.27+.73*body)*(.72+.28*wet)
  -- Correlated uplift along the crown, with 3-D relief concentrated in
  -- shallow boundary layers. Smooth stratiformis and rough floccus differ.
  local topRelief=noise(r,u+.09*y,.39+.14*y,w-.12*y,7.1)
  local roof=base+height*crown+(.055+.16*m.rough)*(meso-.5)*body
  roof=roof+(.025+.095*m.rough)*(topRelief-.5)*body
  if turret then roof=roof+.10*lift*lift end
  base=clamp(base,-.59,.04);roof=clamp(roof,base+.05,.64)
  local v=profile(y,base,roof,.061+.043*m.soft,.065+.055*m.soft)
  if v<=0 then return 0 end
  local surface=1-smooth((edge*v-.13)/.67)
  local erosion=(.12+.35*m.erosion)*smooth((.50-fine)/.35)*surface
  return clamp(edge*v*(.58+.28*body+.14*wet)*(1-erosion)*(.82+.22*(r.saturation or .65)),0,1)
end
-- S590: finite, genuinely height-dependent moist updraft volumes.
-- A and B are phases of the SAME source. No per-frame noise, camera, light,
-- density gain, or opacity remapping. Use a bounded smooth union in 3D.
local function cellHeight697(c,y,p)
  local base=c.root
  local roof=min(.86,base+c.height+p*c.uplift)
  return (y-base)/max(.01,roof-base)
end
local function cellWidth697(h,turret,floccus)
  local width=(turret and .81 or .71)+.31*sin(math.pi*h)
  local cap=sqrt(max(0,1-smooth((h-.49)/.51)))
  width=width*cap
  if floccus then width=width*(.62+.38*smooth(h/.24)) end
  return width
end
local function midVolume590(r,x,y,z,phase,uniform)
  -- Lowest floccus root is -.495. Even a fully lifted cell stops at
  -- .86. The boundary at .98 is independent of the tilted cell hull.
  if y<-.495000001 or y>.860000001 or max(abs(x),abs(z))>=.98 then return 0 end
  local m=r._s575Morph
  local floccus=m.subtype=='floccus';local turret=m.subtype=='castellanus'
  local ca,sa=r._s673Cos,r._s673Sin
  local u,w=x*ca+z*sa,-x*sa+z*ca
  local wet=noise(r,u,y,w,3.1)
  local eddy=noise(r,u+.13*y,y,w-.11*y,6.2)
  local detail
  local p=max(0,min(1,phase))
  -- Correlated displacement and erosion in XYZ. Noise cannot create material
  -- outside the analytic support or bridge disjoint cells through empty air.
  local uu=u+(.10+.11*m.rough)*(wet-.5)
  local ww=w+(.10+.11*m.rough)*(eddy-.5)
  local active=r._s590Bins[1+(floor(ww*8)+16)*32+(floor(uu*8)+16)]
  if not active then return 0 end
  local body=0
  for _,c in ipairs(active) do
    local h=uniform and c.h697 or cellHeight697(c,y,p)
    if h>0 and h<1 then
      local a,b=uu-c.x-c.tiltX*h,ww-c.z-c.tiltZ*h
      -- The bin also includes empty corners and all possible tilts.
      -- Check the widest enclosing circle at this actual tilt first.
      if a*a+b*b<c.radius2 then
        -- Wide, nearly common condensation base for castellanus. Floccus has
        -- ragged separate roots. The radius changes at every height; variable
        -- crown relief emerges from neighbouring rising parcels.
        local width=uniform and c.width697 or cellWidth697(h,turret,floccus)
        if width>.001 then
          local q=(a*c.ca+b*c.sa)*c.ix/width
          local v=(-a*c.sa+b*c.ca)*c.iz/width
          local support=1-q*q-v*v
          if support>0 then
            detail=detail or noise(r,u+.09*y,y+.02*phase,w-.07*y,10.2)
            local root=smooth(h/(floccus and .23 or .105))
            local crown=smooth((1-h)/(.13+.08*m.soft))
            local edge=smooth(support/(.42+.18*m.soft))
            local boundary=1-smooth((support-.14)/.66)
            local erosion=(.11+.32*m.erosion)*c.entrain*boundary*smooth((.51-detail)/.36)
            local rho=root*crown*edge*(1-erosion)*(.64+.36*c.lift)
            -- Positive smooth union. Shared condensate joins only at physical
            -- overlap; the species controls overlap, not a rendered alpha cap.
            local j=(floccus and .10 or (turret and .55 or .38+.22*m.merge))
            body=max(body,rho)+j*min(body,rho)*(1-max(body,rho))
          end
        end
      end
    end
  end
  local boundary=smooth((.98-abs(x))/.15)*smooth((.98-abs(z))/.15)
  return max(0,min(1,body*boundary*(.82+.18*wet)*(.82+.22*(r.saturation or .65))))
end
local function convectiveBody581(r,x,y,z,phase)
  local m=r._s575Morph
  -- Lower edge is bounded by -.70 - .065/2 - .05*rough/2.
  -- The smallest fractus offset is positive. The XYZ taper dies at .97.
  if y<=-.732500001-.025*m.rough or max(abs(x),abs(y),abs(z))>=.97 then return 0 end
  local h=smooth((y+.87)/1.78)
  local u=x-(r.leanX or 0)*h*.27
  local w=z-(r.leanZ or 0)*h*.27
  local ca,sa=r._s673Cos,r._s673Sin
  local a,b=u*ca+w*sa,-u*sa+w*ca
  local macro=noise(r,a,.19,b,3.6)
  local meso=noise(r,a+.11*b,-.17,b,7.4)
  local rough=m.rough
  -- Continuous ascending body with a nearly level condensation base. The
  -- horizontal radii and the local lift field control multiple broad domes
  -- without assigning independent density to spheres.
  local scale=m.subtype=='fractus' and .94 or .72
  local rx=scale*(.61+.12*(r.aspectX or 1));local rz=scale*(.51+.12*(r.aspectZ or 1))
  local ux=a+.19*(macro-.5)+.06*(meso-.5)
  local wz=b+.20*(macro-.5)-.12*(meso-.5)
  local radial=sqrt((ux/rx)^2+(wz/rz)^2)
  local reach=1-radial+.22*(macro-.5)+.17*(meso-.5)
  -- The final noise can expand this edge by at most .06*rough.
  if reach+.06*rough< -1e-9 then return 0 end
  local micro=noise(r,a+.10*y,y+.045*phase,b-.08*y,12.0)
  local edge=reach+.12*rough*(micro-.5)
  if edge<=0 then return 0 end
  local root=-.70+.065*(macro-.5)+.05*rough*(micro-.5)
  local peak=clamp(root+1.28*m.vertical,-.20,.83)
  local lift=.73+.25*macro+.28*(meso-.5)+.09*rough*(micro-.5)
  local crown
  if r._s582Crown then
    -- Broad connected updraft relief, without discrete spherical lobes.
    -- Humilis stays shallow; local lift varies the crown within its envelope.
    local ridge=noise(r,a+.17*b,.43,b-.14*a,5.2)
    local valley=noise(r,a-.12*b,-.36,b+.13*a,9.6)
    local relief=(.44+.30*m.mound)*(.69*(ridge-.5)+.31*(valley-.5))
    lift=clamp(lift+relief,.42,1.15)
    crown=clamp(edge/(.60+.22*macro),0,1)^(.46+.16*(1-m.mound))
  else
    crown=clamp(edge/.72,0,1)^.52
  end
  local roof=root+(peak-root)*lift*crown
  if m.subtype=='fractus' then
    root=root+.16*(meso-.5)+.085
    local dry=smooth((macro-.25)/.24)
    roof=root+(roof-root)*dry
  end
  local v=profile(y,root,roof,.085+.06*m.soft,.11+.065*m.soft)
  if v<=0 then return 0 end
  local side=smooth(edge/(.18+.08*m.soft))
  local surface=1-smooth((v*side-.12)/.61)
  local erosion=(.12+.43*m.erosion)*smooth((.45-micro)/.30)*surface
  local support=smooth((.97-abs(x))/.12)*smooth((.97-abs(y))/.11)*smooth((.97-abs(z))/.12)
  return clamp(v*side*support*(.77+.20*macro+.10*meso)*(1-erosion)*(.79+.22*(r.saturation or .75)),0,1)
end
-- S621: connected, irregular convective condensate. A continuous rooted
-- body with height-dependent moisture, several broad asymmetric updraft
-- crests, and resolved edge entrainment. No independent puff sprites,
-- screen-space noise, camera inputs or optical gain. Species controls relief.
local function reliefInputs(r,x,y,z)
  local h=smooth((y+.72)/1.48)
  local ux=x-(r.leanX or 0)*.32*h;local uz=z-(r.leanZ or 0)*.32*h
  local ca,sa=r._s673Cos,r._s673Sin
  local a,b=ux*ca+uz*sa,-ux*sa+uz*ca
  local broad=noise(r,a,.17,b,2.7)
  local lift=noise(r,a+.19*b,.39,b-.13*a,4.8)
  -- Reject only outside the largest possible reliefEdge footprint.
  -- Eddy and fine each vary by ±.5, shifting u,w by at most .065,.080
  -- times roughness and expanding the perimeter by at most .185*rough.
  local rough=.28+.72*r._s575Morph.rough
  local u=max(0,abs(a+.24*(broad-.5)+.16*(lift-.5))-.065*rough)
  local w=max(0,abs(b+.25*(lift-.5)-.14*(broad-.5))-.080*rough)
  local reach=1+.35*(broad-.5)+.24*(lift-.5)+.185*rough+1e-9
  local rx=.62+.11*(r.aspectX or 1);local rz=.53+.13*(r.aspectZ or 1)
  if (u/rx)^2+(w/rz)^2 > reach*reach then return false end
  return a,b,broad,lift
end
local function reliefDetail(r,y,phase,a,b)
  local eddy=noise(r,a+.13*y,y+.037*phase,b-.16*y,5.6)
  local fine=noise(r,a-.08*y,y+.024*phase,b+.08*y,10.5)
  return eddy,fine
end
local function reliefEdge(r,a,b,broad,lift,eddy,fine)
  local rough=.28+.72*r._s575Morph.rough
  -- Coherent broad domain; edges at upper levels are less circular and
  -- substantially more irregular than the flat radial dome in S582.
  local rx=.62+.11*(r.aspectX or 1);local rz=.53+.13*(r.aspectZ or 1)
  local u=a+.24*(broad-.5)+.16*(lift-.5)+.13*rough*(eddy-.5)
  local w=b+.25*(lift-.5)-.14*(broad-.5)+.16*rough*(fine-.5)
  local radial=sqrt((u/rx)^2+(w/rz)^2)
  local perimeter=1-radial+.35*(broad-.5)+.24*(lift-.5)+rough*(.25*(eddy-.5)+.12*(fine-.5))
  if perimeter<=0 then return 0,0 end
  return perimeter,noise(r,a-.16*b,-.31,b+.12*a,7.2)
end
local function reliefAt(r,x,y,z,broad,lift,eddy,fine,perimeter,saddle)
  if perimeter<=0 then return 0 end
  local m=r._s575Morph
  local fractus=m.subtype=='fractus';local shallow=m.subtype=='humilis'
  local rough=.28+.72*m.rough
  local base=-.74+.045*(broad-.5)+.028*rough*(eddy-.5)
  -- A common moist base carries the individual rising regions. The updraft
  -- field is a correlated height map with saddles, not an ellipsoid union.
  local crest=smooth((.61*lift+.26*broad+.13*saddle-.20)/.63)
  local turret=smooth((lift-.37)/.40)
  local crown=max(0,min(1,perimeter/(.43+.22*broad)))^.52
  local height=(shallow and .77 or 1.32)*m.vertical
  if fractus then base=base+.13+.18*(saddle-.5);height=.94*m.vertical end
  local relief=.40+.54*crest+.30*m.mound*turret+.16*rough*(saddle-.5)
  local roof=max(base+.025,min(.87,base+height*relief*crown))
  -- A 3D corrugated condensation boundary, not grain added to colour.
  roof=roof+(.11+.12*m.rough)*crown*(eddy-.5)+.065*rough*(fine-.5)
  if fractus then roof=base+(roof-base)*smooth((broad-.22)/.39) end
  local skin=.042+.042*m.soft
  -- Same compact support as profile(). A reversed interval cannot have
  -- both positive factors. Keep the hot relief loop on a single trace.
  local v=smooth((y-base)/(skin*.9))*smooth((roof-y)/(skin*1.25))
  local side=smooth(perimeter/(.105+.07*m.soft))
  local boundary=1-smooth((v*side-.22)/.68)
  local entrain=(.12+.32*m.erosion)*smooth((.48-fine)/.32)*boundary
  local support=smooth((.975-abs(x))/.10)*smooth((.975-abs(y))/.085)*smooth((.975-abs(z))/.10)
  return max(0,min(1,v*side*support*(.83+.15*broad+.09*lift)*(1-entrain)*(.79+.22*(r.saturation or .75))))
end
local function convectiveRelief621(r,x,y,z,phase)
  local a,b,broad,lift=reliefInputs(r,x,y,z)
  if not a then return 0 end
  local eddy,fine=reliefDetail(r,y,phase,a,b)
  return reliefAt(r,x,y,z,broad,lift,eddy,fine,reliefEdge(r,a,b,broad,lift,eddy,fine))
end
-- S625: three-dimensional folded condensation interface. The rooted S621
-- field is sampled at persistent, coherently deformed material coordinates.
-- Horizontal displacement varies with height: overhangs and recesses are
-- possible, unlike a single-valued roof. No extra spheres or screen noise.
-- Fold inputs lie inside .995. At roughness <=1, strength <=1.4 and
-- the rim tends to zero from .76 to .97. Even without its taper the
-- first displacements are <=.301 in x/y and <=.329 in z, the last
-- x shift <=.084. The largest sampled coordinate is therefore inside
-- [-14.5,15.49] at all eight frequencies. Clamp arbitrary debug phases.
local function foldNoise697(r,x,y,z,f)
  return stencil(r,15.5+x*f,15.5+y*f,15.5+z*f)
end
local function offset625(r,y,z,phase)
  local g=r._s531Noise
  return .31*(planeLookup697(g.large,y+.018*phase,z,4.6)-.5)+.12*(planeLookup697(g.small,y,z,9.2)-.5)
end
local function deform625(r,x,y,z,phase,offset)
  local m=r._s575Morph
  local shallow=m.subtype=='humilis'
  local broken=m.subtype=='fractus'
  local strength=(shallow and .46 or (broken and 1.12 or 1))*(.70+.55*m.rough)
  -- Protect the level condensation base and the finite source boundary.
  local rise=smooth((y+.71)/.42)
  local rim=smooth((.97-abs(x))/.21)*smooth((.97-abs(z))/.21)*smooth((.96-abs(y))/.17)
  local a=strength*rise*rim
  if a==0 then return x,y,z,0 end
  local qx=x+a*(offset or offset625(r,y,z,phase))
  local qz=z+a*(.34*(foldNoise697(r,qx,y,-.25,4.1)-.5)+.13*(noise(r,qx,y+.021*phase,.43,8.8)-.5))
  return qx,y,qz,a
end
local function verticalFold(r,qx,y,qz,a)
  local qy=y+a*(.31*(foldNoise697(r,qx,.33,qz,5.0)-.5)+.12*(foldNoise697(r,qx,-.27,qz,9.5)-.5))
  -- A second, smaller transverse fold forms attached ridges and concave
  -- pockets instead of a globally roughened oval. Bound every displacement.
  qx=qx+a*.12*(planeLookup697(r._s531Noise.fold,qy,qz,10.5)-.5)
  qz=qz+a*.12*(foldNoise697(r,qx,qy,.38,10.0)-.5)
  return qx,qy,qz,a
end
local function erode625(r,qx,qy,qz,a,d)
  -- Finite dry-air channels near the interface, not opaque interior holes.
  -- Retain the dense connected core; the effect vanishes at the flat base.
  if d<=0 or d>=.73 then return d end
  local skin=smooth(d/.10)*(1-smooth((d-.16)/.56))
  local eddy=noise(r,qx+.06*qy,qy,qz,11.2)
  return max(0,min(1,d*(1-.35*a*skin*smooth((.44-eddy)/.25))))
end
local function convectiveFolds625(r,x,y,z,phase)
  local qx,qy,qz,a=deform625(r,x,y,z,phase)
  if a~=0 then qx,qy,qz=verticalFold(r,qx,qy,qz,a) end
  if max(abs(qx),abs(qy),abs(qz))>=.995 then return 0 end
  local d=convectiveRelief621(r,qx,qy,qz,phase)
  if a==0 then return d end
  return erode625(r,qx,qy,qz,a,d)
end

-- S673. Break the folded updraft into independent numeric passes so each
-- hot loop can compile on its own. Use exactly the point sampler's domain
-- and pre/post-fold boundary checks, including the unperturbed base.
local weights,ax,az,broad,lift,eddy,fine={},{},{},{},{},{},{}
-- The plain Ac cache below borrows these arrays. Invalidate before any
-- other parcel pass (including a different owner on a later frame).
local active697={}
local acOwner=setmetatable({},{__mode='v'})
function M.parcels(r,w,n,phase,rowWidth)
  acOwner[1]=nil
  if not r._s531Prepared or not r._s673Cos then assert(M.prepare(r)) end
  local x,y,z,d=w.x,w.y,w.z,w.rho
  local folds=r._s625Folds
  if folds then
    -- A plain row has common y and z after the S555 rise. Seeded
    -- deformations move all three axes, so keep pointwise offsets there.
    if rowWidth then
      for j=1,n,rowWidth do
        local offset=offset625(r,y[j],z[j],phase)
        for i=j,j+rowWidth-1 do
          if max(abs(x[i]),abs(y[i]),abs(z[i]))<.995 then
            x[i],y[i],z[i],weights[i]=deform625(r,x[i],y[i],z[i],phase,offset)
          else weights[i]=0 end
        end
      end
    else
      for i=1,n do
        if max(abs(x[i]),abs(y[i]),abs(z[i]))<.995 then
          x[i],y[i],z[i],weights[i]=deform625(r,x[i],y[i],z[i],phase)
        else weights[i]=0 end
      end
    end
    for i=1,n do
      if weights[i]~=0 then x[i],y[i],z[i]=verticalFold(r,x[i],y[i],z[i],weights[i]) end
    end
  end
  if r._s621Relief then
    -- S621 reaches zero outside .975 and its lowest possible base is
    -- -.7765. Test after both folds and the S555 displacement. Record
    -- sparse survivors in order for all detail passes, including erosion.
    local active,count=active697,0
    for i=1,n do
      d[i]=0
      if y[i]>-.777 and max(abs(x[i]),abs(y[i]),abs(z[i]))<.975 then
        local u,v,b,l=reliefInputs(r,x[i],y[i],z[i])
        if u then
          count=count+1
          active[count],ax[count],az[count],broad[count],lift[count]=i,u,v,b,l
        end
      end
    end
    for j=1,count do
      eddy[j],fine[j]=reliefDetail(r,y[active[j]],phase,ax[j],az[j])
    end
    -- Coordinates are no longer needed after the saddle evaluation.
    local edge,saddle=ax,az
    for j=1,count do
      edge[j],saddle[j]=reliefEdge(r,ax[j],az[j],broad[j],lift[j],eddy[j],fine[j])
    end
    for j=1,count do
      if edge[j]>0 then
        local i=active[j]
        d[i]=reliefAt(r,x[i],y[i],z[i],broad[j],lift[j],eddy[j],fine[j],edge[j],saddle[j])
      end
    end
    if folds then
      for j=1,count do
        local i=active[j]
        if d[i]>0 and d[i]<.73 and weights[i]~=0 then
          d[i]=erode625(r,x[i],y[i],z[i],weights[i],d[i])
        end
      end
    end
    return
  else
    local sample=r.family=='cumulus' and convectiveBody581 or (r._s590AcVolume and midVolume590 or midBody581)
    for i=1,n do
      if max(abs(x[i]),abs(y[i]),abs(z[i]))<.995 then
        d[i]=sample(r,x[i],y[i],z[i],phase)
      else d[i]=0 end
    end
  end
end
local function bankFields(r,x,y,z,phase)
  local yshear=smooth((y+.80)/1.6)
  local dx=(r.leanX or 0)*yshear*.24
  local dz=(r.leanZ or 0)*yshear*.24
  local u,w=x-dx,z-dz
  -- For these interior samples, the largest stencil offset is
  -- (1.16+.12)*11.2 = 14.336 around 15.5. All coordinates are inside
  -- [1,30.99]. Preserve the evaluation order and clamp other samples.
  if abs(u)<1.16 and abs(w)<1.16 and abs(y)<=1 and abs(x)<=1 and abs(phase)<=1 then
    local macro=stencil(r,15.5+(u+.11*phase)*3.5,15.5+y*.74*3.5,15.5+w*3.5)
    local meso=stencil(r,15.5+(u-.09*y)*7.3,15.5+(y-.10*phase)*7.3,15.5+(w+.11*x)*7.3)
    local micro=stencil(r,15.5+(u+.12*y)*11.2,15.5+(y+.09*x)*11.2,15.5+(w-.06*y)*11.2)
    return u,w,macro,meso,micro
  end
  local macro=noise(r,u+.11*phase,y*.74,w,3.5)
  local meso=noise(r,u-.09*y,y-.10*phase,w+.11*x,7.3)
  local micro=noise(r,u+.12*y,y+.09*x,w-.06*y,11.2)
  return u,w,macro,meso,micro
end
local function bankAt(r,x,y,z,phase,kind,u,w,macro,meso,micro)
  local morph=r._s575Morph
  local detail=morph and (.36+1.50*morph.rough) or 1
  local offset=detail*((macro-.5)*.18+(meso-.5)*.065)
  local shear=(r.shearScale or .4)*.16
  u=u+offset*(.8+.2*shear)
  w=w+offset*.68
  -- S576: no high-power box-like outline and no per-axis trimming. The
  -- outline is in original material coordinates, with coherent erosion.
  local planar,feed
  if kind=='stratocumulus' or (morph and morph.subtype=='fractus') then
    -- Detached scraps and the older roll chart own their own supports.
    planar=outline576(r,x,z,macro,meso)
  else
    -- Advected air sheets. A persistent moisture trough can enter from
    -- either flank and cut well inside the outline. Keep a connected wet
    -- interior, with entrainment following a sheared, non-axis-aligned
    -- humidity field through the full depth of the bank. Both ages sample
    -- the same source lattice. There is no view or screen-space input.
    local along=x*r._s673Cos+z*r._s673Sin
    local across=z*r._s673Cos-x*r._s673Sin
    local shelter=(1-x*x)*(1-z*z)
    if shelter<=.065 then return 0 end
    -- S714. A dry channel in a thick layer should remain visible through
    -- its full depth. Keep the same lattice and slow its crosswind drift
    -- slightly so the sharper boundary moves smoothly between ages.
    local lowSheet=kind=='stratus' or kind=='altostratus'
    local ribbon=noise(r,along*.74+.22*across,-.93+(lowSheet and .04 or .12)*y,
      across+(lowSheet and .049 or .055)*phase,4.7)-.5
    local fetch=along+.32*ribbon+.13*(meso-.5)
    local cross=across-.18*along*along+.19*(macro-.5)
    local reach=.84-.73*fetch*fetch-1.17*cross*cross
    local access,rim
    if lowSheet then
      -- The bank opens on one end of its seeded shear axis. Wet lobes
      -- keep their core while drier ribbons cut the opposite shoulder.
      -- Preserve the .068 cap used to reject empty columns in plainSlab696.
      feed=1.96*ribbon+.50*(macro-.5)+.32*(meso-.5)+.17*(micro-.5)
      access=reach+.142+feed*(2.85-2.45*shelter)-.86*along*across*across
      local guard=shelter-.64*x*x*z*z
      rim=smooth((guard-.138+min(.068,1.08*ribbon+.10*(meso-.5)+.04*(micro-.5)+.065))/.148)
    else
      local mix=.81*ribbon+.45*(macro-.5)+.28*(meso-.5)+.16*(micro-.5)
      access=reach+mix*(.39+.61*smooth((.68-reach)*2))
      rim=smooth((shelter-.153+.095*ribbon+.060*(micro-.5))/.24)
    end
    -- Thick rain layers saturate through multiple altitude slices. Keep
    -- persistent dry inlets through the column so a lens cannot reform
    -- when the wet interior is integrated from below.
    if kind=='nimbostratus' then
      local notch=noise(r,along-.26*across,1.11,across+.07*phase,8.2)-.5
      local confluence=along+.23*across*across-.09
      local shore=.805-.75*confluence*confluence-1.09*across*across+1.07*ribbon+.54*notch
      rim=rim*smooth((shore+.055)/.24)
      access=access+.33*notch+.245
    end
    planar=rim*smooth((access+.125)/.39)
  end
  if planar<.0001 then return 0 end
  local lower,upper,edge,density
  if kind=='cirrostratus' then
    lower=.21+.11*(macro-.5)+.035*(meso-.5)
    upper=lower+.15+.040*(meso-.5)
    edge=.065;density=.50
  elseif kind=='altostratus' then
    lower=-.33+.20*(macro-.5)+.09*(meso-.5)
    upper=.12+.15*(meso-.5)+.065*(micro-.5)
    -- Independent coherent moisture troughs preserve a broad veil but
    -- vary thickness through the actual volume, within the old slice bounds.
    local trough=noise(r,u+.18*w,-.31,w-.12*u,5.5)
    lower=clamp(lower+.11*(trough-.5),-.48,.06)
    upper=clamp(upper-.065*(trough-.5),-.08,.24)
    edge=.12;density=.83
  elseif kind=='stratus' then
    lower=-.66+.075*(macro-.5)+.04*(meso-.5)
    upper=-.18+.09*(meso-.5)
    edge=.11;density=.70
  elseif kind=='nimbostratus' then
    lower=-.65+.22*(macro-.5)+.12*(meso-.5)
    upper=.28+.11*(macro-.5)+.07*(micro-.5)
    edge=.10;density=.95
  elseif kind=='stratocumulus' then
    if r._s540Fold then
      return scFiniteFolds(r,u,y,w,macro,meso,micro,planar)
    elseif r._s538ShearedDeck==true then
      return scShearedDeck(r,u,y,w,macro,meso,micro,planar)
    elseif r._s537RootedRoll==true then
      -- The original S531 base varied by only ~0.15 UVY (one or two of
      -- the 24 actual R16F altitude slices). Sample a stable 2-D moisture
      -- foundation instead of a Y-dependent self-moving base surface.
      -- Lower relief occupies multiple *physical volume* slices, not a
      -- 2-D texture displacement nor a camera-facing impostor.
      local trough=noise(r,u+.30*w,-.37,w-.14*u,5.4)
      local pocket=noise(r,u-.16*w,-.17,w+.11*u,9.0)
      lower=-.45+.52*(trough-.5)+.16*(pocket-.5)
      upper=.31+.19*(meso-.5)+.07*(micro-.5)
      edge=.085;density=.81
    else
      local trough=noise(r,u+.30*w,y*.61,w-.14*u,5.4)
      lower=-.52+.29*(trough-.5)+.105*(macro-.5)
      upper=.31+.19*(meso-.5)+.07*(micro-.5)
      edge=.10;density=.81
    end
  else -- altocumulus: mid-level dissimilar connected rolls, not a sheet.
    local trough=noise(r,u-.21*w,y,w+.14*u,6.8)
    lower=-.31+.30*(trough-.5)+.13*(macro-.5)
    upper=.27+.15*(meso-.5)+.09*(micro-.5)
    edge=.085;density=.72
    planar=planar*(.42+.58*smooth((meso+macro-.54)/.48))
  end
  if morph and (kind=='stratus' or kind=='altostratus' or kind=='nimbostratus') then
    -- Vary surface height and diffuseness independently. Stable layers
    -- retain smooth surfaces; turbulent layers carry broad mounds and
    -- fine edge relief. Keep the same finite bounds used by emptyLayer.
    local lo,hi=bankSupport[kind][1],bankSupport[kind][2]
    local lift=(noise(r,u+.16*w,-.38,w-.09*u,5.4)-.5)*morph.mound
    local rough=(micro-.5)*morph.rough
    local expand=kind=='altostratus' and (.015+.015*morph.merge) or (.04+.035*morph.merge)
    lower=clamp(lower+.19*lift+.085*rough-expand,lo,hi-.15)
    upper=clamp(upper+.22*lift+.075*rough+expand,lower+.15,hi)
    edge=edge*(.70+.66*morph.soft)
  end
  if feed then
    -- S712. Dry air eats into both faces of St and As. Follow the
    -- advecting moisture trough so gaps in the rim continue under the
    -- deck. Contract inside the slice bounds, retaining a .15 core.
    local loss=max(0,upper-lower-.15)*smooth(-feed/.66)
    lower=lower+.34*loss
    upper=upper-.23*loss
  end
  local localBase=profile(y,lower,upper,edge,edge*1.25)
  local interior=.72+.31*macro+.19*meso
  -- Erosion follows source-coherent 3D humidity; bounded away from a hard
  -- binary micro-voxel threshold. One wet bank remains connected.
  local valley=smooth((.36-(.59*meso+.41*micro))/.26)
  local erode=(kind=='nimbostratus' or kind=='altocumulus') and .47 or .28
  if morph then erode=erode*(.60+.90*morph.erosion) end
  local bankDensity=clamp(planar*localBase*interior*density*(1-erode*valley)*
    (.8+.25*(r.saturation or .65)),0,1)
  if kind~='stratocumulus' or r._s537RootedRoll~=true then
    return bankDensity
  end
  -- S537: attach uneven, lens-shaped wet rolls UNDER the shared cloud bank.
  -- Source-lobe centres and directions come solely from immutable S413
  -- formation data. True XYZ ellipsoidal falloff is evaluated for each
  -- voxel by the SAME existing R16F generator used by eye and sun rays.
  -- The continuous bank above preserves a connected weather deck even
  -- between unequal lobes; no extra cloud owners or fixed roll grid.
  local roll=0
  local n=min(8,r.count or 0)
  for i=1,n do
    local l=r.lobes[i]
    if l then
      local phaseL=l.phase or 0
      local angle=r._s531Angle+.42*sin(phaseL)
      local ca,sa=cos(angle),sin(angle)
      local cx=clamp((l.x or 0)*1.25+.18*cos(phaseL),-.76,.76)
      local cz=clamp((l.z or 0)*1.25+.18*sin(phaseL),-.76,.76)
      local dx,dz=u-cx,w-cz
      local along=dx*ca+dz*sa
      local across=-dx*sa+dz*ca
      local longR=.32+.30*(l.radius or .40)
      local crossR=.21+.19*(l.radius or .40)
      local verticalR=.18+.18*(l.height or .40)
      local cy=-.55+.13*(l.y or 0)+.045*(macro-.5)
      -- 3-D, source-coherent erosion, bounded to avoid splitting the wet
      -- bank into disconnected holes at low ray/sample resolutions.
      local iso=1-(along/longR)^2-(across/crossR)^2-
        ((y-cy)/verticalR)^2+.15*(meso-.5)+.06*(micro-.5)
      local cell=smooth(iso/.57)*(.77+.18*macro+.10*meso)
      if cell>roll then roll=cell end
    end
  end
  roll=roll*planar*profile(y,-.97,-.17,.065,.14)*(.75+.18*(r.saturation or .65))
  -- Physical union, not a screen-space alpha addition: no source density
  -- can exceed 1, while all baseline Sc and every other genus stay intact
  -- when the source revision switch is OFF.
  return clamp(max(bankDensity,roll),0,1)
end
local function bank(r,x,y,z,phase,kind)
  return bankAt(r,x,y,z,phase,kind,bankFields(r,x,y,z,phase))
end
-- S696. Plain compact updrafts share the same row-major parcel pass as
-- their deformed counterparts. Scratch contains numbers only. A weak recipe
-- reference lets the ordinary Ac support survive across heights and both
-- ages without keeping any recipe or its noise lattice alive after use.
local slab696={x={},y={},z={},rho={},index={}}
local acWidth,acHeight,acCount
function M.plainSlab696(r,w,h,y,phase,sampleParcels)
  if not r._s531Prepared or not r._s673Cos then assert(M.prepare(r)) end
  local out=slab696
  local d,indices=out.rho,out.index
  if r._s590AcVolume then
    -- Without seeded displacement, one slab sees exactly one height per
    -- moving cell. Recompute for each age and height, including retries.
    -- The irregular parcel path keeps evaluating each individual height.
    acOwner[1]=nil
    local kind=r._s575Morph.subtype
    local p=max(0,min(1,phase))
    for _,c in ipairs(r._s587Clusters) do
      local q=cellHeight697(c,y,p)
      c.h697=q
      if q>0 and q<1 then c.width697=cellWidth697(q,kind=='castellanus',kind=='floccus') end
    end
    local n=0
    for iz=1,h do
      local z=-1+2*(iz-.5)/h
      for ix=1,w do
        local x=-1+2*(ix-.5)/w
        n=n+1
        indices[n]=n
        d[n]=midVolume590(r,x,y,z,phase,true)
      end
    end
    return out,n
  end
  if r.family=='altocumulus' then
    if acOwner[1]~=r or acWidth~=w or acHeight~=h then
      acOwner[1]=nil
      local n=0
      for iz=1,h do
        local z=-1+2*(iz-.5)/h
        for ix=1,w do
          local x=-1+2*(ix-.5)/w
          local u,v,base,roof,support,wetness,wet=midColumn(r,x,z)
          if u then
            n=n+1
            indices[n]=(iz-1)*w+ix
            ax[n],az[n],broad[n],lift[n],eddy[n],fine[n],weights[n]=u,v,base,roof,support,wetness,wet
          end
        end
      end
      acCount,acOwner[1],acWidth,acHeight=n,r,w,h
    end
    for i=1,acCount do
      d[i]=midAt(r,y,phase,ax[i],az[i],broad[i],lift[i],eddy[i],fine[i],weights[i])
    end
    return out,acCount
  end
  acOwner[1]=nil
  local sheets=r.family=='stratus' or r.family=='altostratus'
  local taper=sheets and r._s575Morph.subtype~='fractus'
  local n=0
  for iz=1,h do
    local z=-1+2*(iz-.5)/h
    for ix=1,w do
      local x=-1+2*(ix-.5)/w
      -- The dry sheet's outer guard is zero at or below .138-.068.
      if not taper or 1-x*x-z*z+.36*x*x*z*z>.070-1e-9 then
        n=n+1
        out.x[n],out.y[n],out.z[n],indices[n]=x,y,z,(iz-1)*w+ix
      end
    end
  end
  if sheets then
    -- Keep independent noise and profile passes small enough to compile.
    for i=1,n do
      ax[i],az[i],broad[i],lift[i],fine[i]=bankFields(r,out.x[i],y,out.z[i],phase)
    end
    for i=1,n do
      d[i]=bankAt(r,out.x[i],y,out.z[i],phase,r.family,ax[i],az[i],broad[i],lift[i],fine[i])
    end
    return out,n
  end
  sampleParcels(r,out,n,phase,w)
  return out,n
end
-- S663. Lobe placement and radii depend only on the immutable source,
-- never on phase, sample position or camera. Keep the original divisors
-- so both interpolated and packed densities retain their rounding.
local function prepareTowerLobes(r,cb,m,vertical,rootY)
  local lobes={}
  for i=1,max(1,min(r.count or 1,12)) do
    local l=r.lobes[i]
    if l then
      local yy=(l.y or 0)*.78+(cb and .11 or -.05)
      local radius=(.20+.11*(l.radius or .55))*(cb and 1 or .96)
      if m then
        yy=clamp(rootY+(yy-rootY)*vertical,-.74,.66)
        radius=radius*(.91+.22*m.mound)
      end
      lobes[#lobes+1]={x=l.x*.93,y=yy,z=l.z*.93,rx=radius,
        rz=max(.12,radius*(.90+.10*(l.height or 0))),
        ry=max(.13,radius*(1.07+.4*(l.height or 0))*(m and (.80+.20*vertical) or 1))}
    end
  end
  r._s663Towers=lobes
  return lobes
end
local function towers(r,x,y,z,phase,cb)
  -- Connected updraft trunk and unequally sized source-registered lobes.
  -- The roots never move with camera or frame time; phase modifies only
  -- internal coherent 3D entrainment, sampled in both age volumes.
  local shear=smooth((y+.85)/1.72)
  local u=x-(r.leanX or 0)*shear*.24
  local w=z-(r.leanZ or 0)*shear*.24
  local macro=noise(r,u,y,w,3.9)
  local meso=noise(r,u+.12*y,y+.06*w,w-.08*u,7.4)
  local micro=noise(r,u-.07*y,y+.11*w,w+.07*y,11.0)
  local body=0
  local rootY=-.73
  local m=r._s575Morph
  local vertical=m and m.vertical or 1
  local detail=m and (.32+1.34*m.rough) or 1
  local edge=m and (.34+.43*m.soft) or .54
  local h=smooth((y+.79)/1.70)
  local feederRadius=(cb and .37 or .42)*(1-.24*h)
  local taper=((u-.06*(macro-.5))/feederRadius)^2+((w+.08*(meso-.5))/feederRadius)^2
  local roof=(cb and .48 or .05)
  if m then roof=clamp(rootY+(roof-rootY)*vertical,-.38,.72) end
  local feeder=(1-smooth((taper-.42)/.83))*profile(y,-.94,roof,.14,.25)
  body=max(body,feeder*.69)
  local lobes=r._s663Towers or prepareTowerLobes(r,cb,m,vertical,rootY)
  local irregular=detail*(.20*(macro-.5)+.11*(meso-.5)+.042*(micro-.5))
  local gain=.81+.17*meso
  for i=1,#lobes do
    local l=lobes[i]
    local ux,uz,uy=(u-l.x)/l.rx,(w-l.z)/l.rz,(y-l.y)/l.ry
    local iso=1-(ux*ux+uz*uz+uy*uy)+irregular
    if iso>0 then body=max(body,smooth(iso/edge)*gain) end
  end
  local wet=.83+.19*macro+.15*meso
  local entrainment=(m and (.14+.40*m.erosion) or .40)*smooth((.44-(.46*macro+.54*micro))/.20)*
    smooth((y+.55)/.43)
  body=body*wet*(1-entrainment)
  if cb then
    -- Strong-source convective top transitions into an attached, sheared,
    -- genuinely volumetric ice anvil; no independent flat card or VDB owner.
    local cap=smooth((y-.29)/.21)*(1-smooth((y-.88)/.13))
    local anvilRadius=.45+.45*smooth((y-.20)/.55)
    local ring=((u-(r.leanX or 0)*.15)/anvilRadius)^2+
      ((w-(r.leanZ or 0)*.13)/(.79*anvilRadius))^2
    local anvil=(1-smooth((ring-.61)/.49))*cap*(.63+.17*macro)
    body=max(body,anvil)
  end
  local support=m and (smooth((.985-abs(x))/.11)*smooth((.985-abs(y))/.09)*smooth((.985-abs(z))/.11)) or 1
  return clamp(body*support*(.79+.22*(r.saturation or .75)),0,1)
end
local function ice(r,x,y,z,phase,cellular)
  local sh=r._s531Angle
  local dirx,dirz=cos(sh),sin(sh)
  local ax=x*dirx+z*dirz
  local az=-x*dirz+z*dirx
  local macro=noise(r,x,y,z,3.2)
  local meso=noise(r,x-.13*y,y,z+.17*x,7.9)
  local micro=noise(r,x+.08*phase,y,z-.08*phase,11.0)
  local body=0
  local n=max(1,min(r.count or 1,13))
  for i=1,n do
    local l=r.lobes[i]
    if l then
      local along=(ax-(l.x or 0)*.60)
      local lateral=(az-(l.z or 0)*.65)
      local centerY=.28+(l.y or 0)*.12+(macro-.5)*.045
      local width=(cellular and .105 or .075)*(.70+.55*(l.radius or .7))
      local thick=(cellular and .105 or .075)*(.80+.50*(l.height or .7))
      local bend=.08*(meso-.5)+.11*(r.leanX or 0)*along*along
      local f=1-smooth((abs(along)-(.31+.13*(l.radius or .6)))/.27)
      local v=(lateral-bend)/max(.03,width)
      local s=(y-centerY)/max(.03,thick)
      local tube=smooth((1-v*v-s*s)/.61)*f
      body=max(body,tube*(.80+.18*micro))
    end
  end
  if cellular then
    -- Cirrocumulus is a *field* of small separated source-ice cells,
    -- not a fixed 5x4 array or repeated 2D decals.
    local clusters=smooth((macro-.28)/.42)
    body=body*(.61+.39*clusters)
  else
    -- Cirrus filaments retain wind-sheared longitudinal continuity.
    local sheet=smooth((abs(az+.12*(macro-.5))-.17)/-.10)*
      smooth((abs(y-.28-.08*(meso-.5))-.12)/-.08)
    body=max(body,.32*sheet*(.57+.43*macro))
  end
  return clamp(body*(.80+.19*(r.saturation or .7)),0,1)
end
-- S562 persistent compact ice: finite wind-curved volumetric ribbons and
-- discrete ice cells. No longitudinally infinite sheet; every contribution
-- has a continuous zero-density boundary *inside* the source volume.
local function finiteIce(r,x,y,z,phase,cellular)
  local sh=r._s531Angle
  local ax,az=x*cos(sh)+z*sin(sh),-x*sin(sh)+z*cos(sh)
  local macro=noise(r,x,y,z,3.2)
  local meso=noise(r,x-.13*y,y,z+.17*x,7.9)
  local micro=noise(r,x+.08*phase,y,z-.08*phase,11.0)
  local n=max(1,min(r.count or 1,13));local body=0
  for i=1,n do
    local l=r.lobes[i]
    if l then
      local a=ax-(l.x or 0)*(cellular and 1.45 or .75)
      local b=az-(l.z or 0)*(cellular and 1.45 or .95)
      local cy=.20+(l.y or 0)*.30+.04*(macro-.5)
      local radius=l.radius or .45;local height=l.height or .45
      if cellular then
        local sx=.12+.15*radius;local sz=sx*(.72+.35*(l.gap or .5))
        local sy=.095+.14*height
        local q=(a/sx)^2+(b/sz)^2+((y-cy)/sy)^2
        body=max(body,smooth((1-q+.16*(meso-.5))/.63)*(.72+.28*micro))
      else
        local length=.46+.43*radius+.07*sin(l.phase or 0)
        local t=a/length
        local taper=smooth((1-abs(t))/.38)
        if taper>0 then
          local bend=.14*sin(2.6*a+(l.phase or 0))+.17*(r.leanX or 0)*a*a+.10*(meso-.5)
          local width=(.11+.18*radius)*(.50+.50*taper)
          local thick=(.10+.12*height)*(.60+.40*taper)
          local ridge=cy+.095*sin(2.4*a+(l.phase or 0))+.045*(micro-.5)
          local q=((b-bend)/width)^2+((y-ridge)/thick)^2
          body=max(body,smooth((1-q+.13*(meso-.5))/.64)*taper*(.76+.24*micro))
        end
      end
    end
  end
  -- Smooth compact support avoids an opaque straight cross-section where a
  -- rotated ribbon intersects the finite UVW domain, at either material age.
  local boundary=smooth((.96-abs(x))/.23)*smooth((.96-abs(z))/.23)*smooth((.96-abs(y))/.23)
  return clamp(body*boundary*(.80+.19*(r.saturation or .7)),0,1)
end
function M.sample(r,x,y,z,phase)
  if not M.SUPPORTED[r and r.family] then return nil end
  if (not r._s531Prepared or not r._s673Cos) and not M.prepare(r) then return nil end
  phase=tonumber(phase) or 0
  if abs(x)>=.995 or abs(y)>=.995 or abs(z)>=.995 then return 0 end
  local fam=r.family
  if fam=='stratus' or fam=='altostratus' then
    -- The scalar 128 x 96 path has no compact slab rejection. Keep
    -- S483 accounting intact by returning the known zero to the caller.
    local b=bankSupport[fam]
    if y<b[1] or y>b[2] then return 0 end
    if not (r._s575Morph and r._s575Morph.subtype=='fractus') and
        1-x*x-z*z+.36*x*x*z*z<.070-1e-9 then return 0 end
    return bank(r,x,y,z,phase,fam)
  end
  if r._s562FiniteIce and (fam=='cirrus' or fam=='cirrocumulus') then return finiteIce(r,x,y,z,phase,fam=='cirrocumulus') end
  if fam=='cirrus' then return ice(r,x,y,z,phase,false) end
  if fam=='cirrocumulus' then return ice(r,x,y,z,phase,true) end
  if fam=='altocumulus' and r._s590AcVolume then return midVolume590(r,x,y,z,phase) end
  if fam=='altocumulus' and r._s587SpatialCluster then return midSpatial587R(r,x,y,z,phase) end
  if fam=='altocumulus' and r._s586MidCluster then return midCluster586(r,x,y,z,phase) end
  if fam=='altocumulus' and r._s585MidUpdraft then return midUpdraft585(r,x,y,z,phase) end
  if r._s581CoherentBody and r._s575Morph then
    if fam=='altocumulus' then return midBody581(r,x,y,z,phase) end
    if fam=='cumulus' then
      if r._s625Folds then return convectiveFolds625(r,x,y,z,phase) end
      if r._s621Relief then return convectiveRelief621(r,x,y,z,phase) end
      return convectiveBody581(r,x,y,z,phase)
    end
  end
  if fam=='altocumulus' then return cellular572(r,x,y,z,phase) end
  if fam=='cumulus' then return towers(r,x,y,z,phase,false) end
  if fam=='cumulonimbus' then return towers(r,x,y,z,phase,true) end
  return bank(r,x,y,z,phase,fam)
end
return M
