-- Spatial condensation provinces. Advisory only: StormCells retains all
-- precipitation, lightning and local-weather authority. Coordinates belong
-- to the advecting lower-air reservoir, not the camera or current map.
-- Dimensionless procedural moisture/stability proxies, not a fluid solver.
local R={}
local floor,min,max=math.floor,math.min,math.max
local function clamp(x)return max(0,min(1,x))end
local function ease(x)x=clamp(x);return x*x*(3-2*x)end
local function mix(a,b,u)return a+(b-a)*u end
local function unit(x,z,seed,salt)
 local n=(x*73856093+z*19349663+(seed%1000003)*83492791+salt*104729)%2147483647
 n=(n*48271)%2147483647;n=(n*48271)%2147483647
 return n/2147483647
end
local function field(x,z,seed,salt)
 local ix,iz=floor(x),floor(z);local u,v=ease(x-ix),ease(z-iz)
 return mix(mix(unit(ix,iz,seed,salt),unit(ix+1,iz,seed,salt),u),mix(unit(ix,iz+1,seed,salt),unit(ix+1,iz+1,seed,salt),u),v)
end
local regimes={cumulus=1,stratus=2,stratocumulus=3,altocumulus=4,altostratus=5,cirrus=6,cirrocumulus=7,cirrostratus=8}
-- S671. Optical history needs only the moisture component. Keep one
-- implementation for both full weather sampling and pressure recovery.
function R.moisture(x,z,seed)
 local moisture=field(x/18,z/18,seed,579)
 local mesoscale=field(x/4.8,z/5.7,seed,585)
 return .78*moisture+.22*mesoscale,mesoscale,moisture
end
local function humidity(arch,m)
 return clamp((arch.humidity or .55)+.50*(m-.5))
end
-- Optical refreshes need only moisture. Skip the stability, elevation
-- and species fields and do not materialize a disposable weather table.
function R.humidityAt(x,z,arch)
 local m=R.moisture(x,z,tonumber(arch._ambientSalt) or 570)
 return humidity(arch,m)
end
-- S693. The supply sweep needs these values for every candidate cell.
-- Return scalars so consecutive and nested queries cannot share scratch.
function R.values(x,z,arch)
 local seed=tonumber(arch._ambientSalt) or 570
 -- Correlated fields span many cloud slots. No per-slot genus lottery.
 -- The broad field follows actual wind advection; smaller moisture texture
 -- produces gaps inside a province, not extra independent altitude regimes.
 local m,mesoscale,moisture=R.moisture(x,z,seed)
 local stability=field(x/22+.37,z/22-.21,seed,581)
 local elevation=field(x/26-.61,z/26+.43,seed,583)
 local h=humidity(arch,m)
 local cover=clamp(arch.ambientCoverage or 0)
 local target=clamp(arch.ambientTarget or cover)
 -- Proportional modulation preserves zero condensation in explicitly dry
 -- global intervals; does not add independent cloud-cover quotas.
 local gain=.52+.78*ease((m-.10)/.80)
 local localCover=clamp(cover*gain)
 local localTarget=clamp(target*gain)
 local family=arch.ambientFamily
 local preview=arch._ambientPreviewFamily or (arch._naturalAmbientFamily and family~=arch._naturalAmbientFamily)
 if not preview then
  -- A broad intermediate band respects the Director's prevailing genus.
  -- At extremes, physical organization follows the local proxies instead.
  if elevation>.67 then
   if stability>.60 and h>.56 then family='cirrostratus'
   elseif stability<.40 then family='cirrocumulus' else family='cirrus' end
  elseif stability>.66 then
   if elevation>.48 then family='altostratus'
   elseif h>.70 and localCover>.43 then family='stratus'
   else family='stratocumulus' end
  elseif stability<.34 then
   family=elevation>.46 and 'altocumulus' or 'cumulus'
  end
 end
 -- Cohort choices are stable within a regime, not rolled per slot or on
 -- renderer requests. Existing owners keep their birth profile and identity.
 return family,localCover,localTarget,h,clamp(arch.wind or .3),seed,regimes[family] or 1,
   mesoscale,stability,moisture,elevation
end
-- Callers requesting a weather record retain their own mutable table.
function R.at(x,z,arch)
 local family,cover,target,h,wind,seed,serial,mesoscale,stability,moisture,elevation=R.values(x,z,arch)
 local localArch={ambientFamily=family,ambientCoverage=cover,ambientTarget=target,
  humidity=h,wind=wind,_ambientSalt=seed,_ambientSerial=serial}
 return localArch,mesoscale,stability,moisture,elevation
end
return R
