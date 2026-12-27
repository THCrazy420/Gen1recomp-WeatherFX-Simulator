local V = ...
-- S420 PRIVATE: persistent source-key/world-sector, regional-scale storm
-- footprints. No camera/player-local cloud owner, no duplicate rain simulation,
-- no new GPU texture or extra StormCells. Controlled by StormCells trial flag.
local M={}
local organizedWeather={STORM=true,THUNDERSNOW=true,HEAVY_RAIN=true,DRAGONSTORM=true}
function M.organizedWeather(weather)
  return organizedWeather[weather]==true
end
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
local function unit(key,salt)
  -- Avalanche source-key suffixes (front:REGION:1 / front:REGION:2); Lua doubles
  -- remain integer exact in the operations below. No render-frame RNG.
  local h=(104729+salt*8191)%2147483629
  key=tostring(key or '')
  for i=1,#key do h=(h*131+key:byte(i)+17)%2147483629 end
  h=(h*48271+salt*2539+17)%2147483629
  h=(h*69621+34567)%2147483629
  return h/2147483629
end
function M.profile(sourceKey,cloudSeed,weatherChannels)
  if type(sourceKey)~='string' or sourceKey=='' then return nil end
  local ch=weatherChannels or {}
  if math.max(tonumber(ch.rain) or 0,tonumber(ch.snow) or 0,tonumber(ch.hail) or 0)<=0 then return nil end
  local key=sourceKey..':'..tostring(math.floor(tonumber(cloudSeed) or 0))
  local u=function(i) return unit(key,i) end
  local roll=u(1)
  -- Detached showers remain possible, but broad connected weather systems
  -- dominate. Values are GAME WORLD UNITS, not claimed physical kilometers.
  if roll<.10 then return {kind='embedded-cell',legacy=true,settled=false} end
  if roll<.34 then
    return {kind='frontal-line',sizeClass='broad',settled=false,
      rx=1850+1550*u(2),rz=3700+2450*u(3),
      speed=.52+.48*u(4),life=1750+1100*u(5),
      cloudOverhang=1.18,cellCenters=3}
  end
  if roll<.81 then
    return {kind='regional-canopy',sizeClass='broad',settled=true,
      rx=2800+2100*u(2),rz=4200+2700*u(3),
      speed=.07+.22*u(4),life=2250+1650*u(5),
      cloudOverhang=1.25,cellCenters=4}
  end
  return {kind='synoptic-shield',sizeClass='synoptic',settled=true,
    rx=5400+2200*u(2),rz=6800+3600*u(3),
    speed=.035+.11*u(4),life=3200+2000*u(5),
    cloudOverhang=1.36,cellCenters=5}
end
function M.position(p,sectorX,sectorZ,sectorSize,vx,vz,sourceKey)
  if not p or p.legacy then return nil end
  local key=sourceKey or ''
  local r,s=unit(key,41),unit(key,42)
  local crossX,crossZ=-vz,vx
  local crossOffset=(r-.5)*sectorSize*(p.settled and .55 or .38)
  local alongOffset=(s-.5)*sectorSize*(p.settled and .42 or .22)
  local tx=sectorX+crossX*crossOffset+vx*alongOffset
  local tz=sectorZ+crossZ*crossOffset+vz*alongOffset
  local sx,sz=tx,tz
  if not p.settled then
    local enter=p.rx*(.95+.15*unit(key,43))
    sx,sz=tx-vx*enter,tz-vz*enter
  end
  return sx,sz,tx,tz
end
local function roots(c,p)
  -- Retain the source's original centers exactly, including on a live toggle.
  if not p.cores then
    local key=tostring(c.sourceKey or c.id or '')
    local count=p.cellCenters or 3
    p.cores={}
    for i=1,count do
      local u=unit(key,500+i*11)
      local v=unit(key,505+i*13)
      p.cores[i]={x=-.62+(i-.5)*1.24/count+(u-.5)*.17,z=(v-.5)*1.20,
        rx=.22+.05*u,rz=.20+.07*v,u=u,v=v}
    end
  end
  return p.cores
end

-- S667. Reconstruct at most five feeder locations from the owner's saved age
-- and the source-keyed S549 tower cycles. The mature part of each cycle travels
-- toward the rear of the storm. A weak feeder recovers on the inflow side.
-- No observer position, sample order, global RNG or extra save clock.
local function evolve(c,p)
  local age=c.age or 0
  if p._s667Age==age then return p.cores end
  if not p._s667Rest then
    p._s667Rest=roots(c,p)
    p._s667Moving={}
    for i,r in ipairs(p._s667Rest) do
      p._s667Moving[i]={u=r.u,v=r.v}
    end
  end
  local moving=p._s667Moving
  local charge=0
  for i,r in ipairs(p._s667Rest) do
    local k=moving[i]
    -- Same phase as RegionalCoreTowers549.describe. Conversion of lofted
    -- condensate to falling water lags maximum ascent by 24 to 40 seconds.
    local period=440+420*r.v+150*r.u
    local phase=2*math.pi*(age/period+(i-1)/#moving+.69*r.u+.17*r.v)
    local rise=math.sin(phase)
    local pulse=.5-.5*math.cos(phase)
    local precip=.5-.5*math.cos(phase-(24+16*r.u)*2*math.pi/period)
    local shift=(.085+.045*r.v)*rise
    k.x=r.x+shift
    k.z=r.z+shift*(r.u-.5)*.76
    k.rx=r.rx*(.74+.36*pulse)
    k.rz=r.rz*(.78+.32*pulse)
    k.lift=.32+.68*pulse
    k.flux=.25+.91*precip
    k.charge=k.lift*k.lift
    charge=charge+k.charge
    -- A trailing precipitation strip connects neighboring feeder roots.
    -- Cache its normalized projection once per owner tick, not per pixel.
    local prev=moving[i-1]
    if prev then
      local dx,dz=prev.x-k.x,prev.z-k.z
      k.dx,k.dz=dx,dz
      k.invLen=1/math.max(1e-6,dx*dx+dz*dz)
      local width=.29*(k.rz+prev.rz)
      k.invWidth=1/(width*width)
      k.sheet=.53*math.min(k.flux,prev.flux)
    end
  end
  p.cores,p._s667Age,p._s667Charge=moving,age,charge
  return moving
end

-- Weighted by feeder activity. Call only for an actual scheduled strike.
function M.strike667(c,roll)
  local p=c._s420Regime
  local cores=evolve(c,p)
  local target=roll*p._s667Charge
  for _,k in ipairs(cores) do
    target=target-k.charge
    if target<=0 then return k end
  end
  return cores[#cores]
end

-- Read-only regional anatomy. All samplers and S549 use the same core array.
function M.regionalStructure(c,nx,nz,amp,up,rain,blob,bands)
  local p=c and c._s420Regime
  if not p or p.legacy then return up,rain end
  if bands then
    evolve(c,p)
  elseif p._s667Age then
    p.cores,p._s667Age=p._s667Rest,nil
  elseif not p.cores then
    roots(c,p)
  end
  local top=up
  local wet=rain*.38
  local stagger=0
  for _,core in ipairs(p.cores) do
    local u,v=core.u,core.v
    local lobe=blob(nx,nz,core.x,core.z,core.rx,core.rz)*amp
    if bands then
      top=math.max(top,lobe*core.lift*(.80+.15*u))
      lobe=lobe*core.flux
      if core.dx then
        local x,z=nx-core.x+.055,nz-core.z
        local t=clamp((x*core.dx+z*core.dz)*core.invLen,0,1)
        x,z=x-t*core.dx,z-t*core.dz
        local q=1-(x*x+z*z)*core.invWidth
        if q>0 then wet=math.max(wet,amp*core.sheet*q*q*(3-2*q)) end
      end
    else
      top=math.max(top,lobe*(.80+.15*u))
    end
    wet=math.max(wet,lobe*(.62+.20*v))
    stagger=stagger+math.max(0,lobe-.12)*(.13+.05*v)
  end
  -- Broad stratiform rain under the common cloud shield, connected to but
  -- distinguishable from independent embedded convective updraft cores.
  local sheet=blob(nx,nz,0,0,.95,.95)*amp
  return clamp(top,0,1),clamp(math.max(wet,.22*sheet+stagger),0,1)
end
function M.cloudAnchor(p,c)
  if p and p.settled then return c.x,c.z end
  local vx,vz=c.vx,c.vz
  return c.x+vx*c.rx,c.z+vz*c.rx
end
return M
