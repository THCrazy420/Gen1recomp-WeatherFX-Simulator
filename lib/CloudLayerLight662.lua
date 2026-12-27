-- S662. One low-frequency spatial index for both incident beams. No density
-- readback, renderer visibility, observer position or generator writes.
local V=...
local M={}
local min,max,floor,exp,sqrt=math.min,math.max,math.floor,math.exp,math.sqrt
local function unit(x) return min(1,max(0,tonumber(x) or 0)) end

local function beam(body,atmos,airLimit,airFallback)
  local alt=tonumber(body.altitudeDeg) or -90
  -- Bound a horizon ray to the finite populated neighbourhood. Keep the
  -- geometric slope and the distance through material consistent.
  local path=1/max(1/3.4,math.sin(math.rad(alt)))
  local x,z=body.dx or 0,body.dz or 0
  local slope=sqrt(max(0,path*path-1))/max(1e-8,sqrt(x*x+z*z))
  -- AtmosphereModel's cloud-free Mie factor at THIS body's elevation.
  -- A black ground observation cannot determine air above a sealed deck.
  local mie=tonumber(atmos.mie)
  local air=mie and exp(-max(0,mie)*(.35+1.8*(1-unit(alt/18)))) or airFallback
  return {x=x*slope,z=z*slope,path=path,air=min(airLimit,air),ground=1,upper=1,visible=alt>=-4}
end

local function class(band)
  local role=band and band[3]
  if role=='high' then return 3 end
  if role=='mid' or role=='deep' then return 2 end
  return 1
end

-- Regional fallback for the world receiver and renderers without an owner
-- coordinate. Fractional cover leaves the uncovered part fully transmitting.
local function deck(b,layers,n,bands,receiver)
  local t=1
  for i=1,n do
    local o=layers[i]
    if o and class(bands[o.name])>receiver then
      t=t*(1-unit(o.coverage)*(1-exp(-unit(o.opticalDepth or o.density)*1.35*b.path)))
    end
  end
  return t
end

-- Match the renderer's vertical placement within each altitude band.
local function hash(o,salt)
  local v=math.sin(o.ix*127.1+o.iz*311.7+salt*74.7)*43758.5453123
  return v-floor(v)
end

local function index(paths,pop,old)
  local F=V.require('AmbientFootprint563')
  local C=V.require('CloudCondensate580')
  local cell=pop.cell
  -- Include the maximum horizontal half-span, layer jitter and slanted
  -- travel at the selected cloud height. Nine bins suffice for either ray.
  paths.bin=cell*1.6+3.25*50*paths.height
  paths.map={[2]={},[3]={}}
  paths.rows=old and old.rows or {}
  local n=0
  for _,o in pairs(pop.records) do
    local layer=o.layer
    if paths.map[layer] and o.topY>o.baseY then
      local w,d=F.span(o,cell)
      local beta=C.coefficient(o)
      local opacity=pop.envelope(o)
      if w and beta and opacity>0 then
        -- Include the same generation-specific Ac patch as its visible owner.
        local x,z=F.center(pop,o)
        local ix,iz=floor(x/paths.bin),floor(z/paths.bin)
        local bins=paths.map[layer]
        local col=bins[ix] or {}
        bins[ix]=col
        n=n+1
        local r=paths.rows[n] or {}
        r.x,r.z,r.layer=x,z,layer
        -- The middle and high persistent genera use the two corresponding
        -- placement ranges in CinematicAtmos._cloudLayerCenter. The common
        -- landscape offset cancels in the vertical separation.
        local u=.5+(hash(o,734)-.5)*(o.family=='altostratus' and .16 or .40)
        local thickness=(o.topY-o.baseY)*paths.height
        r.y=o.baseY*paths.height+thickness*u
        r.rx,r.rz,r.ry=4/(w*w),4/(d*d),4/(thickness*thickness)
        r.beta=beta*opacity
        r.next=col[iz]
        col[iz],paths.rows[n]=r,r
      end
    end
  end
  for i=#paths.rows,n+1,-1 do paths.rows[i]=nil end
end

-- Closed integral of a tapered ellipsoid (density = max(0,1-r²)) along a
-- slanted line. Only distinctly higher layers are queried, so the full chord
-- is ahead of the receiver. The local R16F march still owns self-shadow.
local function depth(r,b,x,z,y)
  local dx=x+b.x*(r.y-y)-r.x
  local dz=z+b.z*(r.y-y)-r.z
  local a=b.x*b.x*r.rx+b.z*b.z*r.rz+r.ry
  local k=dx*b.x*r.rx+dz*b.z*r.rz
  local peak=1-dx*dx*r.rx-dz*dz*r.rz+k*k/a
  if peak<=0 then return 0 end
  return (4/3)*r.beta*b.path*peak*sqrt(peak/a)
end

local function trace(p,b,receiver,x,z,y)
  local tau=0
  for layer=receiver+1,3 do
    local h=(layer==2 and 195 or 273)*p.height-y
    local ix,iz=floor((x+h*b.x)/p.bin),floor((z+h*b.z)/p.bin)
    for i=ix-1,ix+1 do
      local col=p.map[layer][i]
      if col then
        for j=iz-1,iz+1 do
          local r=col[j]
          while r do
            tau=tau+depth(r,b,x,z,y)
            r=r.next
          end
        end
      end
    end
  end
  return exp(-tau)
end

local function sample(p,family,center)
  local band=p.bands[family] or p.bands.cumulus
  local receiver=class(band)
  if receiver==3 then return 1,1 end
  if not (p.map and p.toWorld and band and center and center[1] and center[3]) then
    return p.sun[receiver],p.moon[receiver]
  end
  local x,z=p.toWorld(center[1],center[3])
  if not (x and z) then return p.sun[receiver],p.moon[receiver] end
  local y=band[2]*p.height
  return trace(p,p.sun,receiver,x,z,y),trace(p,p.moon,receiver,x,z,y)
end

function M.build(cel,atmos,aerosol,old)
  local CA=V.require('CloudArchitecture')
  local layers,n=CA.layers()
  local bands=CA.DECK_BANDS
  local limit=1-.62*unit(cel.optics and (cel.optics.physicalAerosol or cel.optics.aerosol))
  local sunAir=unit(atmos.cloudTransmission)>0 and unit((atmos.sunTransmission or 1)/atmos.cloudTransmission) or 1
  local p={bands=bands,sample=sample,
    sun=beam(cel.sim.sun,atmos,limit,sunAir),
    moon=beam(cel.sim.moon,atmos,limit,1-.42*aerosol)}
  for _,b in ipairs({p.sun,p.moon}) do
    for level=0,2 do b[level]=deck(b,layers,n or #layers,bands,level) end
    b[3]=1
    b.ground=b[0]
    b.upper=b[class(layers[1] and bands[layers[1].name])]
  end
  local pop=V.require('AmbientPopulation559')
  if pop.ready() then
    local settings=V.require('Settings')
    p.height=settings.cloudHeightScale and settings.cloudHeightScale() or 1
    p.toWorld=V.require('WeatherWorldSpace').toWorld
    index(p,pop,old)
  end
  return p
end
return M
