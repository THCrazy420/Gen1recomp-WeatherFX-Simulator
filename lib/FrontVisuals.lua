local V = ...

-- Derived 3D+Fronts presentation metadata.
--
-- This module deliberately owns NO weather, cloud, wind, temperature or
-- precipitation simulation.  StormCells remains the front authority and
-- DistantWeather calls this once per bounded visible front to derive cheap,
-- deterministic visual suitability from state Weather FX already computed.
-- Renderers then consume these scalars without re-running meteorology per puff.
local Types = V.require("Types")
local F = {}

local floor,sin,abs,max,min = math.floor,math.sin,math.abs,math.max,math.min
local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end return v end
local function smooth01(v) v=clamp(v,0,1);return v*v*(3-2*v) end
local function hash01(id,salt,phase)
  local n=sin((tonumber(id) or 1)*12.9898 + (tonumber(salt) or 0)*78.233 + (tonumber(phase) or 0)*37.719)*43758.5453123
  return n-floor(n)
end

local function channels(id)
  local d=Types.get(id);local c=d and d.ch or {}
  return tonumber(c.rain) or 0,tonumber(c.snow) or 0,tonumber(c.hail) or 0,
    tonumber(c.fog) or 0,tonumber(c.gust) or 0,tonumber(c.strike) or 0,
    tonumber(c.sand) or 0,tonumber(c.ash) or 0,tonumber(c.debris) or 0,
    tonumber(c.dim) or 0
end

function F.classify(weather,temp)
  local rain,snow,hail,_,_,_,sand,ash=channels(weather)
  temp=tonumber(temp) or 10
  if sand>0 or ash>0 then return "dry" end
  if snow>0 or hail>0 or tostring(weather or ""):upper():find("FREEZ",1,true) or temp<=5 then return "cold" end
  if rain>0 then return temp>=8 and "warm" or "cold" end
  return temp>=12 and "warm" or "cold"
end

function F.seedFor(cell)
  return hash01(cell and cell.id or 1,911,cell and cell.phase or 0)
end

-- One front-passage timeline shared by distant precipitation, electrical build,
-- cloud morphology and atmospheric presentation. Returning scalars avoids any
-- per-front allocation and prevents each renderer from inventing a second clock.
function F.phases(lifeU)
  lifeU=clamp(lifeU or 0,0,1)
  local growth=smooth01(clamp((lifeU-.05)/.28,0,1))*(1-smooth01(clamp((lifeU-.84)/.16,0,1)))
  local arrival=smooth01(clamp((lifeU-.10)/.24,0,1))*(1-smooth01(clamp((lifeU-.58)/.22,0,1)))
  local mature=smooth01(clamp((lifeU-.18)/.18,0,1))*(1-smooth01(clamp((lifeU-.72)/.22,0,1)))
  local clearing=smooth01(clamp((lifeU-.68)/.25,0,1))
  return growth,arrival,mature,clearing
end

-- `env` is the shared WeatherSimulation state sampled ONCE by DistantWeather.
-- `cel` is the shared CelestialEngine state sampled ONCE by DistantWeather.
function F.apply(q,cell,env,cel)
  if not (q and cell) then return q end
  env=env or {};cel=cel or {}
  local rain,snow,hail,fog,gust,strike,sand,ash,debris,dim=channels(cell.weather)
  local temp=tonumber(env.temperature) or 10
  local humid=clamp(env.humidity or .45,0,1)
  local storm=clamp(max(env.storm or 0,env.stormPotential or 0,strike/22),0,1)
  local aerosol=clamp(env.aerosol or 0,0,1)
  local visibility=clamp(env.visibility or 1,0,1)
  local sun=cel.sun or {};local moon=cel.moon or {}
  local sunAlt=tonumber(sun.altitudeDeg) or -90
  local moonAlt=tonumber(moon.altitudeDeg) or -90
  local sunVisible=clamp(cel.solarDiscVisibility or cel.directLight or 0,0,1)
  local moonVisible=clamp((cel.moonLight or 0)*1.8,0,1)
  local light=max(sunVisible,moonVisible*.72)
  local lifeU=clamp(q.lifeU or 0,0,1)
  -- One continuous front-passage timeline. Distant precipitation/electrical
  -- sequencing and every front renderer consume these exact same envelopes.
  local growth,arrival,mature,clearing=F.phases(lifeU)
  local outside=(tonumber(q.edge) or 0)>0
  local approach=outside and (1-smooth01(clamp((q.edge or 0)/3400,0,1))) or (1-smooth01(clamp((q.insideDepth or 0)/max(1,(q.radius or 1)*.58),0,1)))
  local cloud=clamp(q.cloud or 0,0,1)
  local seed=F.seedFor(cell)
  local ftype=cell.frontType or F.classify(cell.weather,temp)
  cell.frontType=ftype

  q.frontType=ftype;q.visualSeed=seed
  q.vGrowthPhase,q.vArrivalPhase,q.vMaturePhase,q.vClearingPhase=growth,arrival,mature,clearing
  q.visualSunAlt=sunAlt;q.visualMoonAlt=moonAlt;q.visualSunVisible=sunVisible;q.visualMoonVisible=moonVisible
  q.visualSunX,q.visualSunY,q.visualSunZ=tonumber(sun.dx) or 0,tonumber(sun.dy) or 0,tonumber(sun.dz) or 0
  q.visualMoonX,q.visualMoonY,q.visualMoonZ=tonumber(moon.dx) or 0,tonumber(moon.dy) or 0,tonumber(moon.dz) or 0
  q.visualHumidity=humid;q.visualTemperature=temp;q.visualStorm=storm

  -- Front-edge colour is an atmospheric cue, never a neon outline.  Thick cloud
  -- reduces it; low directional light strengthens it; deep penetration erases it.
  local lowLight=clamp(1-abs(sunAlt-8)/52,0,1)
  local rim=approach*cloud*(.24+.48*lowLight)*(.74-.30*clamp(dim,0,1))*(.34+.66*max(growth,arrival))
  q.vWarmRim=(ftype=="warm") and rim or 0
  q.vColdRim=(ftype=="cold") and rim or 0
  q.vClearing=clearing*cloud*light*(.35+.65*approach)

  -- Dry sector is a coherent portion of the same storm/front.  It is deterministic
  -- per front and does not move with the camera/player.
  local dryEligible=(rain>0 or strike>0 or gust>.45) and cloud>.15
  local drySuit=smooth01(clamp((.95-humid)/.28,0,1))
  q.vDrySector=dryEligible and mature*drySuit*(.24+.54*hash01(cell.id,31,cell.phase)) or 0
  q.vDrySide=(hash01(cell.id,32,cell.phase)<.5) and -1 or 1

  -- Virga is visual-only by construction.  It never calls EnvironmentSurface,
  -- Hydrology or precipitation accumulation code and therefore cannot wet/snow
  -- the ground.  Drier air strengthens evaporation before the ground.
  local dryAir=clamp((.72-humid)/.48,0,1)
  local virgaRange=outside and smooth01(clamp((q.edge or 0)/240,0,1))*(1-smooth01(clamp(((q.edge or 0)-2900)/700,0,1))) or 0
  q.vRainVirga=(rain>0 and snow<=rain and hash01(cell.id,41,cell.phase)<.62) and clamp(q.precip or 0,0,1)*dryAir*virgaRange*max(.25,growth) or 0
  q.vSnowVirga=(snow>0 and snow>rain and hash01(cell.id,42,cell.phase)<.58) and clamp(q.precip or 0,0,1)*clamp(dryAir+.18,0,1)*virgaRange*max(.25,growth) or 0

  -- Advanced cloud morphology suitability.  Values are continuous envelopes;
  -- the renderer alters the existing front-cloud descriptors rather than making
  -- a second cloud simulation.
  local severe=clamp(max(storm,strike/18,gust*.82),0,1)
  local shear=clamp(gust*.72+storm*.34+hash01(cell.id,50,cell.phase)*.18,0,1)
  q.vShear=shear
  local fallHum=smooth01(clamp((humid-.24)/.18,0,1))*(1-smooth01(clamp((humid-.76)/.18,0,1)))
  q.vFallstreak=(cloud>.24 and hash01(cell.id,51,cell.phase)<.15) and growth*fallHum*(.35+.45*dryAir) or 0
  q.vKelvin=(hash01(cell.id,52,cell.phase)<.12) and mature*smooth01(clamp((shear-.52)/.32,0,1)) or 0
  q.vAsperitas=(cloud>.38) and mature*smooth01(clamp((severe-.32)/.46,0,1)) or 0
  local pileusLife=growth*(1-smooth01(clamp((lifeU-.32)/.12,0,1)))
  q.vPileus=(hash01(cell.id,53,cell.phase)<.30) and pileusLife*smooth01(clamp((severe-.40)/.38,0,1)) or 0
  -- V42 / WMO velum: CloudArchitecture already owns rarity + convective
  -- eligibility.  This scalar is only the live formation/absorption envelope
  -- for the broad laminar veil, so it cannot independently reroll at seams.
  local velumLife=growth*(1-smooth01(clamp((lifeU-.40)/.08,0,1)))
  q.vVelum=(cloud>.24) and velumLife*smooth01(clamp((cloud-.18)/.46,0,1)) or 0
  q.vRollCloud=(cloud>.25) and approach*mature*smooth01(clamp((gust-.34)/.42,0,1)) or 0
  q.vHorseshoe=(hash01(cell.id,55,cell.phase)<.075) and mature*smooth01(clamp((shear-.44)/.38,0,1)) or 0
  q.vOvershoot=(strike>0) and mature*smooth01(clamp((severe-.48)/.36,0,1)) or 0
  q.vBackShear=mature*smooth01(clamp((severe-.36)/.44,0,1))*smooth01(clamp((gust-.28)/.46,0,1))
  q.vFlanking=(strike>0) and growth*smooth01(clamp((severe-.38)/.42,0,1)) or 0
  q.vInflow=mature*smooth01(clamp((severe-.34)/.44,0,1))*smooth01(clamp((gust-.22)/.52,0,1))

  -- Rare sky optics use actual celestial altitude/visibility and cold/high-ice
  -- suitability.  Deterministic rarity prevents map-boundary rerolls/popping.
  -- High-cloud ice optics belong to the actual Front cloud state, not to the
  -- SURFACE thermometer.  A warm day can still have a cold cirrostratus shield
  -- several kilometres overhead (research 1043/1055/1759).  Every rendered
  -- Front already carries the high-ice row owned by the same cloud lifecycle,
  -- so derive a bounded presentation proxy from that existing cloud envelope.
  -- Dense precipitation reduces celestial transmission, while genuinely cold
  -- near-surface air can still contribute crystal suitability.  This remains
  -- presentation metadata only: it cannot create or select weather/clouds.
  local passage=max(growth,arrival,mature*.88)
  local highIceCoverage=clamp(cloud*(.58+.42*passage)*(.72+.28*humid),0,1)
  local precipMask=clamp(tonumber(q.precip) or 0,0,1)
  local highIceTransmission=clamp(1-precipMask*.58,0,1)
  local upperIce=highIceCoverage*(.38+.62*highIceTransmission)
  local surfaceCrystal=clamp((-temp+3)/15,0,1)*clamp((cloud+.30*humid),0,1)
  local iceSuit=smooth01(clamp((max(upperIce,surfaceCrystal)-.12)/.54,0,1))
  local haloIceSuit=iceSuit*clamp(.42+.58*highIceTransmission,.18,1)
  local fogCond=clamp(fog*.45+(1-visibility)*.55+humid*.18,0,1)
  local sunLow=clamp(1-abs(sunAlt-18)/24,0,1)*sunVisible
  local sunMid=clamp(1-abs(sunAlt-22)/22,0,1)*sunVisible
  local fogBowSuit=smooth01(clamp((fogCond-.30)/.42,0,1))
  q.vFogbow=(sunAlt>2 and sunAlt<42 and hash01(cell.id,61,cell.phase)<.18) and fogBowSuit*sunLow or 0
  q.vSundog=(sunAlt>2 and sunAlt<40 and hash01(cell.id,62,cell.phase)<.16) and iceSuit*sunMid or 0
  local sunPillar=(sunAlt>-3 and sunAlt<18) and clamp(1-abs(sunAlt-5)/13,0,1)*sunVisible or 0
  local moonPillar=(moonAlt>-3 and moonAlt<24) and clamp(1-abs(moonAlt-7)/17,0,1)*moonVisible or 0
  q.vLightPillar=(hash01(cell.id,63,cell.phase)<.14) and iceSuit*max(sunPillar,moonPillar*.72) or 0
  q.vCircumzenithal=(sunAlt>8 and sunAlt<34 and hash01(cell.id,64,cell.phase)<.10) and iceSuit*sunVisible or 0
  q.vCircumhorizontal=(sunAlt>55 and sunAlt<76 and hash01(cell.id,65,cell.phase)<.10) and iceSuit*sunVisible or 0
  q.vCrystalGlitter=(hash01(cell.id,66,cell.phase)<.34) and iceSuit*max(sunVisible,moonVisible*.62) or 0
  -- Additional physically conditioned optics share the SAME slow front seed and
  -- real celestial ray. They are deliberately rarer than the common atmosphere.
  local thinCloud=clamp(cloud*(1-cloud*.58),0,1)
  q.vSunHalo=(sunAlt>4 and sunAlt<62 and hash01(cell.id,67,cell.phase)<.11) and haloIceSuit*sunVisible or 0
  q.vMoonHalo=(moonAlt>4 and moonAlt<62 and hash01(cell.id,68,cell.phase)<.09) and haloIceSuit*moonVisible or 0
  q.vMoondog=(moonAlt>4 and moonAlt<48 and hash01(cell.id,69,cell.phase)<.07) and iceSuit*moonVisible or 0
  q.vCorona=(hash01(cell.id,70,cell.phase)<.12) and thinCloud*max(sunVisible,moonVisible*.72) or 0
  q.vGlory=(sunAlt>4 and hash01(cell.id,73,cell.phase)<.055) and fogBowSuit*sunVisible or 0

  q.vWarmHaze=(ftype=="warm") and approach*clamp(.20+humid*.45+aerosol*.20,0,1) or 0
  q.vColdHaze=(ftype=="cold") and approach*clamp(.24+(1-humid)*.24+visibility*.16,0,1) or 0
  local sunset=clamp(1-abs(sunAlt)/14,0,1)*sunVisible
  q.vDustBands=((sand>0 or ash>0 or debris>0) and hash01(cell.id,71,cell.phase)<.78) and sunset*clamp(.35+aerosol*.65,0,1)*mature or 0
  return q
end

function F.hash01(id,salt,phase) return hash01(id,salt,phase) end
return F
