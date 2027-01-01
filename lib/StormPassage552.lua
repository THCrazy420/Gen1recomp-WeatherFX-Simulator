-- Ground passage of an ordinary thunderstorm in its own moving coordinate system.
-- The physical StormCell supplies water, cloud maturity, downdraft, rain lobes,
-- outflow and the rain-free updraft slot. This module only locates the local
-- share of its rain and wind. It never changes the cell or schedules lightning.
local V=...
local Cells=V.require('StormCells')
local Settings=V.require('Settings')
local Config=V.require('Config')
local P={}
local max,min,abs,sqrt=math.max,math.min,math.abs,math.sqrt
local physical,probePhysical,probeSection={},{},{}
local function smooth(lo,hi,x)
  local t=max(0,min(1,(x-lo)/(hi-lo)))
  return t*t*(3-2*t)
end
local function owns(c)
  return c and c.weather=='STORM' and c.worldOwned==true and c.sourceKey
end
function P.enabledFor(c)
  return owns(c) and Settings.get('stormPassage552')=='on'
    and Settings.get('stormAppearance550')=='on' and Settings.frontStyleEnabled and Settings.frontStyleEnabled()
    and Settings.get('fronts')~='off' and Config.get().fronts.enabled~=false and Cells.enabled()
    and (not Settings.allowSevereWeather or Settings.allowSevereWeather())
end

function P.sampleInto(c,x,z,out,influence,rainOnly723)
  if not owns(c) then return nil end
  local q=influence or Cells.influenceInto(c,x,z,physical)
  local dx,dz=x-c.x,z-c.z
  local along=(dx*c.vx+dz*c.vz)/q.rx
  local across=(-dx*c.vz+dz*c.vx)/q.rz
  -- Bow the published precipitation edge (.70,.08) across the travel
  -- direction. The gradient below gives the true local normal even for a
  -- broad line oblique to the route. The wind samples the cell's outflow.
  local offset=across-.08
  local nose=.70-.48*offset*offset
  local ahead=along-nose
  local wet=q.precip or 0
  local core=max(q.rainFootprint or 0,q.downdraft or 0)
  -- Keep a weaker trailing rain sheet behind the narrow downdraft and any
  -- secondary parent rain lobes. Release the rear progressively. The existing
  -- forward-offset rain-free updraft slot can also cut through this pattern.
  local rear=smooth(-.72,-.34,along+.06*offset)
  local arrival=1-smooth(-.24,-.08,ahead)
  local sheet=.30*(1-smooth(-.22,.28,along))*(1-smooth(.18,.65,abs(offset)))
  local water=rear*arrival*(1-.90*(q.clearSlot or 0))*max(sheet,smooth(.045,.82,core))
  -- Atlas and contact callers consume only rainFlux, never wind,
  -- section names or normals. The physical liquid equation stays shared.
  if rainOnly723 then return wet*water end
  local width=1-smooth(.48,.88,abs(offset))
  local edge=width*(1-smooth(.035,.19,abs(ahead)))
  local outflow=(q.outflowFootprint or 0)*Cells.precipMaturity(c)*(1-smooth(1.02,1.18,q.distance))
  local inflow=width*smooth(.01,.17,ahead)*(1-smooth(.27,.47,ahead))
  local edgeFlux=outflow*edge
  local windFlux=max(edgeFlux,.42*outflow*inflow,.60*wet*core*rear)
  local slope=.96*offset*q.rx/q.rz
  local length=sqrt(1+slope*slope)
  out=out or {}
  out.normalX,out.normalZ=(c.vx-c.vz*slope)/length,(c.vz+c.vx*slope)/length
  out.along,out.across=along,across
  out.cellId,out.sourceKey,out.weather=c.id,c.sourceKey,c.weather
  out.liquid,out.rainFlux=water,wet*water
  out.wind,out.windFlux,out.edgeFlux=max(edge,.42*inflow,.60*core*rear),windFlux,edgeFlux
  if q.distance>1.18 then out.section='outside'
  elseif ahead>.11 and width>.2 then out.section='inflow'
  elseif edge>.40 and ahead>-.16 then out.section='gust-edge'
  elseif along<-.48 or ((q.clearSlot or 0)>.55 and water<.12) then out.section='clearing'
  elseif water>.34 then out.section='rain-core'
  elseif out.rainFlux>.014 then out.section='trailing-rain'
  else out.section='dry-flank' end
  return out
end

-- Rain sound carries out of the shaft. Probe the established central foot
-- and any embedded regional cores, so a listener beside a secondary shaft
-- can hear that source even with dry ground underfoot.
function P.rainGain(c,x,z,q,listener,range,lifeGain)
  local gain=smooth(.009,.73,listener.rainFlux)
  if gain>=1 or range<=0 then return gain*lifeGain end
  local cores=c._s547RegionalSize and c._s420Regime and c._s420Regime.cores
  for i=0,cores and #cores or 0 do
    local a,b=.10,.08
    if i>0 then a,b=cores[i].x,cores[i].z end
    local ax,bz=a*q.rx,b*q.rz
    local px,pz=c.x+c.vx*ax-c.vz*bz,c.z+c.vz*ax+c.vx*bz
    local d2=(x-px)^2+(z-pz)^2
    if d2<range*range then
      Cells.influenceInto(c,px,pz,probePhysical)
      P.sampleInto(c,px,pz,probeSection,probePhysical)
      gain=max(gain,.27*(1-smooth(0,range,sqrt(d2)))*probeSection.rainFlux)
    end
  end
  return gain*lifeGain
end
return P
