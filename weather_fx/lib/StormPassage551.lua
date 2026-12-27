-- Phase partition of a persistent Dragon Storm. The existing StormCell owns
-- water flux, lifecycle, motion, radii and the outflow footprint. Local
-- channels and distant optics ask this same field which material occupies it.
local V = ...
local Cells = V.require("StormCells")
local Settings = V.require("Settings")
local P = {}
local min, max, abs, sin = math.min, math.max, math.abs, math.sin
local physical = {}

local function smooth(a,b,x)
  local t=max(0,min(1,(x-a)/(b-a)))
  return t*t*(3-2*t)
end

local function owns(c)
  return c and c.worldOwned==true and c.sourceKey and c.weather=="DRAGONSTORM"
end

function P.enabledFor(c)
  return owns(c) and Settings.get("stormPassage551")=="on"
    and Settings.get("stormAppearance550")=="on"
    and Settings.frontStyleEnabled and Settings.frontStyleEnabled()
    and (not Settings.allowSevereWeather or Settings.allowSevereWeather())
end

-- Weights are proportions; *Flux fields include the physical owner amplitude.
-- Coordinates and height-independent phase partition translate with the cell.
-- Optional influence is from this same point (never a forecast or cloud-only owner).
function P.sampleInto(c,x,z,out,influence)
  if not owns(c) then return nil end
  local q=influence or Cells.influenceInto(c,x,z,physical)
  local dx,dz=x-c.x,z-c.z
  local along=(dx*c.vx+dz*c.vz)/q.rx
  local across=(-dx*c.vz+dz*c.vx)/q.rz
  local phase=c.phase or 0
  local nose=.58-.52*(across+.045)^2+.033*sin(phase+4.6*across)
  local retreat=smooth(-.88,-.42,along-.075*sin(3.5*across+phase))
  local wetInterior=(1-smooth(nose-.17,nose+.035,along))*retreat
  -- A sloping transition keeps the ice and rain in contact. Downdrafts can
  -- bend the boundary without turning every embedded updraft into the same
  -- circular phase island. The clear slot weakens existing deposition.
  local boundary=.015-.22*along+.048*sin(phase+along*3.4)+.04*(q.downdraft or 0)
  local iceShare=smooth(boundary-.16,boundary+.16,across)
  wetInterior=wetInterior*(1-.52*(q.clearSlot or 0))
  local liquid=(1-iceShare)*wetInterior
  local ice=iceShare*wetInterior
  local leadingBand=1-smooth(.065,.235,abs(along-nose))
  local grit=leadingBand*(1-smooth(.48,.90,abs(across+.04)))
  local wet=q.precip or 0
  local outflow=(q.outflowFootprint or 0)*Cells.precipMaturity(c)*(1-smooth(1.02,1.18,q.distance))
  local dynamic=max(wet,outflow)
  local wind=max(.34*wetInterior,grit,.31*smooth(nose-.1,nose+.25,along))
  local section
  if q.distance>=1.18 then section="outside"
  elseif along>nose+.16 then section="inflow"
  elseif grit>.40 and along>nose-.19 then section="gust-edge"
  elseif retreat<.42 or wet<.008 then section="clearing"
  elseif iceShare>.5 then section="ice-flank"
  else section="liquid-core" end
  out=out or {}
  out.section,out.sourceKey,out.cellId=section,c.sourceKey,c.id
  out.along,out.across=along,across
  -- World-space normal of along - nose(across) = 0, including the aspect
  -- ratio of this particular storm. This rotates the actual local wind front.
  local crossSlope=(1.04*(across+.045)-.1518*math.cos(phase+4.6*across))*q.rx/q.rz
  local len=math.sqrt(1+crossSlope*crossSlope)
  out.normalX,out.normalZ=(c.vx-c.vz*crossSlope)/len,(c.vz+c.vx*crossSlope)/len
  out.liquid,out.ice,out.grit,out.wind=liquid,ice,grit,wind
  out.rainFlux,out.snowFlux=wet*liquid,wet*ice
  out.gritFlux,out.windFlux=dynamic*grit,dynamic*wind
  return out
end

-- Rain at the listener and distant sound from three points along the actual
-- liquid corridor. The sparse samples represent a continuous noise bed. They
-- are gated by source maturity and liquid support and add no thunder events.
local audioProbes={{-.40,-.12},{.02,-.20},{.34,-.16}}
local audioPoint={}
function P.rainGain(c,x,z,q,listener,hearingRange,lifeGain)
  local distant=0
  for i=1,#audioProbes do
    local a=audioProbes[i][1]*q.rx
    local b=audioProbes[i][2]*q.rz
    local px,pz=c.x+c.vx*a-c.vz*b,c.z+c.vz*a+c.vx*b
    local dist=math.sqrt((px-x)^2+(pz-z)^2)
    if dist<hearingRange then
      local probe=P.sampleInto(c,px,pz,audioPoint)
      distant=max(distant,.24*(1-smooth(0,hearingRange,dist))*probe.rainFlux)
    end
  end
  return max(distant,smooth(.01,.63,listener.rainFlux))*lifeGain
end

return P
