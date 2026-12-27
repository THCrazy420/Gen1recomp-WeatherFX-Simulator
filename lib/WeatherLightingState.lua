local V = ...

-- WeatherLightingState — shared physical-looking atmosphere/light descriptor.
--
-- This module is deliberately analytical and low-frequency. It does not own
-- weather, time, clouds, surfaces, lightning, or exposure. Those existing
-- Weather FX authorities remain authoritative; this service composes their
-- outputs into one coherent state so renderers stop inventing independent
-- "sunset orange", "storm dark", and "fog blue" decisions.
--
-- Research contract: 1371 / 1394 / 1425 / 1441 in
-- /Weather FX Builds/Research. Camera orientation never mutates the state;
-- renderers only SAMPLE this world-directional field.

local L={_S662DirectionalDeckTrial=false,_S666ProjectedCloudLightTrial=false}
local projection
local lastDeckHour
local exp,sqrt,max,min,abs=math.exp,math.sqrt,math.max,math.min,math.abs
local state={
  serial=0,time=0,
  sunDirection={0,1,0}, moonDirection={0,-1,0},
  directSunColor={1,.97,.90}, moonlightColor={.62,.70,.84},
  zenithColor={.24,.48,.86}, horizonColor={.66,.73,.82},
  sunwardColor={.78,.76,.72}, antisolarColor={.26,.45,.78},
  skyAmbientColor={.46,.58,.75}, fogColor={.72,.77,.84}, aerosolColor={.74,.72,.68},
  lowerBounceColor={.34,.36,.38}, precipitationColor={.82,.86,.92},
  sunAltitude=45,sunIntensity=1,moonIntensity=0,directLight=1,ambientIntensity=.6,solarSlantPath=1,
  directSunTransmittance=1,directMoonTransmittance=1,cloudAttenuation=0,
  upperDeckTransmission=1,groundDeckTransmission=1,
  cloudOpticalDepth=.1,highCloudDirectFraction=1,cloudDirectFraction=1,highCloudMoonFraction=1,cloudMoonDirectFraction=1,cloudMultipleScatter=.08,
  cloudShadowFactor=0,lowerBounceStrength=0,precipitationIllumination=.7,
  aerosolConcentration=.05,aerosolType="clean",humidity=.45,fogDensity=0,
  atmosphericVisibility=1,stormDarkness=0,skyExposure=1,cloudIllumination=1,
  lightningEnergy=0,postStormRecovery=0,postRainCleanliness=0,
  sunwardScatter=.1,antisolarStrength=0,twilightShadowLine=0,
  frontDirectionX=0,frontDirectionZ=0,frontDarkness=0,frontPrecip=0,frontClearing=0,frontPenumbra=0,
  receiverDirectLight=1,receiverSunIntensity=1,receiverMoonIntensity=0,receiverAmbientIntensity=.6,
  cloudIncidentSunIntensity=1,cloudIncidentMoonIntensity=0,
  -- S166 private: at-ground direct irradiance decomposes cloud and air only once.
  receiverOpticalUnified=false,receiverCloudTransmission=1,receiverAtmosphereTransmission=1,
  receiverSunTransmission=1,receiverMoonTransmission=1,
  skySunDirectionalWeight=1,skyMoonDirectionalWeight=0,moonAltitude=-90,
  moonwardColor={.38,.49,.66},
}

local target={
  sunDirection={0,1,0},moonDirection={0,-1,0},directSunColor={1,.97,.90},moonlightColor={.62,.70,.84},
  zenithColor={.24,.48,.86},horizonColor={.66,.73,.82},sunwardColor={.78,.76,.72},antisolarColor={.26,.45,.78},
  skyAmbientColor={.46,.58,.75},fogColor={.72,.77,.84},aerosolColor={.74,.72,.68},lowerBounceColor={.34,.36,.38},precipitationColor={.82,.86,.92},
  moonwardColor={.38,.49,.66},
}
local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end return v end
local function clamp01(v) return clamp(v,0,1) end
local function smooth01(v) v=clamp01(v);return v*v*(3-2*v) end
-- A cloud deck is not crossed vertically by a low Sun. Use a bounded secant-like
-- path only where the Sun is low enough for the extra optical distance to matter;
-- this prevents horizon light from behaving like noon while avoiding unbounded
-- extinction as the source touches/below the horizon.
local function solarSlantPath(altitudeDeg)
  local alt=tonumber(altitudeDeg) or -90
  if alt>=32 then return 1 end
  local sampleAlt=clamp(alt,5,90)
  local secant=1/max(.22,math.sin(sampleAlt*math.pi/180))
  secant=min(3.4,secant)
  local low=1-smooth01((alt-8)/24)
  return clamp(1+(secant-1)*low,1,3.4)
end
L.solarSlantPath=solarSlantPath
local function lerp(a,b,t) return a+(b-a)*t end
local function set3(dst,a,b,c) dst[1],dst[2],dst[3]=a or 0,b or 0,c or 0 end
local function copy3(dst,src,dr,dg,db)
  if type(src)=="table" then set3(dst,tonumber(src[1] or src.r) or dr,tonumber(src[2] or src.g) or dg,tonumber(src[3] or src.b) or db)
  else set3(dst,dr,dg,db) end
end
local function mix3(dst,a,b,t)
  t=clamp01(t);dst[1]=lerp(a[1],b[1],t);dst[2]=lerp(a[2],b[2],t);dst[3]=lerp(a[3],b[3],t);return dst
end
local function scale3(dst,src,s)
  dst[1],dst[2],dst[3]=clamp(src[1]*s,0,1.5),clamp(src[2]*s,0,1.5),clamp(src[3]*s,0,1.5)
end
local function root(name) local ok,m=pcall(V.require,name);if ok then return m end end

local function weatherId()
  local W=root("WeatherState");local q=W and W.current and W.current() or W and W.peek and W.peek() or W
  return tostring(q and q.id or "CLEAR"):upper()
end

local function classifyAerosol(id,base)
  base=clamp01(base)
  if id=="SANDSTORM" or id=="DUSTSTORM" then return "dust",clamp01(base+.48),.83,.58,.30 end
  if id=="ASHFALL" then return "ash",clamp01(base+.58),.34,.31,.29 end
  if id=="SMOG" then return "smoke",clamp01(base+.42),.42,.40,.34 end
  return "clean",base,.74,.76,.78
end

local function frontStyleEnabled()
  local S=root("Settings")
  if S and S.frontStyleEnabled then
    local ok,v=pcall(S.frontStyleEnabled); if ok then return v==true end
  end
  -- Legacy/unit harnesses that do not provide the new style API represent the
  -- pre-tier Fronts runtime. Fail open only for those harnesses.
  return true
end

function L.directionalDeckActive()
  return L._S662DirectionalDeckTrial==true and frontStyleEnabled()
end

-- During Fronts re-entry a dual-light receiver can be ready a few ticks
-- before the world map. Register its neutral sampler with the same owner
-- so leaving the mode, disabling S666 or tearing down releases it too.
function L.holdProjection683()
  if not L._S666ProjectedCloudLightTrial then return false end
  projection=projection or V.require("CloudProjectedLight666")
  return not projection.error
end

function L.release666()
  if state._s662Cloud then state._s662Cloud.projected=nil end
  if projection then projection.release();projection=nil end
end

local function cloudDeckTransmission(pathScale)
  if not frontStyleEnabled() then return 1,1 end
  pathScale=clamp(tonumber(pathScale) or 1,1,3.4)
  -- Research 329/1180/1267: explicit cloud decks share one light path.  A thin
  -- upper deck can soften the direct beam reaching a lower cloud while all
  -- decks contribute to the ground receiver.  CloudArchitecture remains the
  -- owner of deck geometry/lifecycle; this compositor only samples its already
  -- smoothed records and performs an analytical Beer-like coverage estimate.
  local CA=root("CloudArchitecture")
  if not(CA and CA.layers) then return 1,1 end
  local ok,layers,n=pcall(CA.layers)
  if not(ok and type(layers)=="table" and layers[1]) then return 1,1 end
  n=tonumber(n) or #layers
  local primaryY=tonumber(layers[1].baseY) or 0
  local upperT,groundT=1,1
  for i=1,n do
    local q=layers[i]
    if q then
      local coverage=clamp01(q.coverage or 0)
      local optical=clamp01(q.opticalDepth or q.density or 0)
      -- Fractional cover: the uncovered fraction transmits fully while the
      -- covered fraction follows a bounded exponential extinction curve.
      local coveredT=exp(-optical*1.35*pathScale)
      local layerT=clamp01(1-coverage*(1-coveredT))
      groundT=groundT*layerT
      if i~=1 and (tonumber(q.baseY) or -1e9)>primaryY+4 then
        upperT=upperT*layerT
      end
    end
  end
  return clamp(upperT,.06,1),clamp(groundT,.025,1)
end

local function nearestFront(worldX,worldZ)
  if not frontStyleEnabled() then return 0,0,0,0,0,0 end
  local D=root("DistantWeather");if not(D and D.items) then return 0,0,0,0,0,0 end
  local ok,pool,count=pcall(D.items);if not(ok and type(pool)=="table") then return 0,0,0,0,0,0 end
  count=tonumber(count) or #pool; local bestScore,bx,bz,bd,bp,bc,bprox=-1,0,0,0,0,0,0
  for i=1,count do
    local q=pool[i]
    if q then
      local dx=(tonumber(q.bankX or q.x) or worldX)-worldX
      local dz=(tonumber(q.bankZ or q.z) or worldZ)-worldZ
      local len=sqrt(dx*dx+dz*dz)
      local dark=clamp01(q.darkness or 0);local precip=clamp01(q.precip or 0)
      -- Receiver recovery follows the physical Front lifecycle. `vClearing`
      -- is stricter visual shaft/readability suitability and can stay low even
      -- after the precipitation core has departed.
      local clearing=clamp01(max(tonumber(q.vClearingPhase) or 0,tonumber(q.vClearing) or 0))
      local edge=tonumber(q.edge);if edge==nil then edge=len end
      -- Outside the front, the penumbra grows over roughly a map-scale-plus
      -- approach band. Inside, it is fully spatially eligible; event/lifecycle
      -- envelopes still bound `dark` and `clearing`.
      local proximity
      if edge<=0 then proximity=1
      else proximity=1-smooth01(clamp((edge-120)/1500,0,1)) end
      local score=max(dark,precip*.75,clearing*.55)*(.32+.68*proximity)
      if score>bestScore and (len>1 or L._S662DirectionalDeckTrial) then
        -- Inside the core the obstruction is still present. Only the
        -- direction becomes undefined at the precise centre.
        local scale=max(len,1)
        bestScore=score;bx,bz=dx/scale,dz/scale;bd,bp,bc,bprox=dark,precip,clearing,proximity
      end
    end
  end
  return bx,bz,bd,bp,bc,bprox
end

local function deriveColors(micro,atmos,cel,surface,post,id)
  local sim=cel and cel.sim or {};local sun=cel and cel.sun or sim.sun or {};local moon=cel and cel.moon or sim.moon or {}
  copy3(target.sunDirection,sun and {sun.dx,sun.dy,sun.dz} or nil,0,1,0)
  copy3(target.moonDirection,moon and {moon.dx,moon.dy,moon.dz} or nil,0,-1,0)
  copy3(target.directSunColor,sun and sun.color or (cel and cel.rayColor),1,.97,.90)
  copy3(target.moonlightColor,moon and moon.color,.62,.70,.84)
  local bands=nil
  local CE=root("CelestialEngine");if CE and CE.skyBands then local ok,v=pcall(CE.skyBands,5);if ok then bands=v end end
  if type(bands)=="table" and bands[1] then
    copy3(target.zenithColor,bands[1],.24,.48,.86);copy3(target.horizonColor,bands[#bands],.66,.73,.82)
  else
    set3(target.zenithColor,atmos.skyR or .24,atmos.skyG or .48,atmos.skyB or .86)
    set3(target.horizonColor,atmos.horizonR or .66,atmos.horizonG or .73,atmos.horizonB or .82)
  end

  local humidity=clamp01(micro.humidity or .45);local aerosol=target.aerosolConcentration
  local sunAlt=target.sunAltitude;local lowSun=1-smooth01(clamp((sunAlt-4)/30,0,1))
  local solarPresence=clamp01((target.sunIntensity or 0)*1.45+clamp((sunAlt+10)/14,0,1)*.22)
  local broad=clamp01(.14+humidity*.44+aerosol*.62+lowSun*.22)*solarPresence
  target.sunwardScatter=broad
  local warm=target.directSunColor
  local nearWhite={1,1,.98}
  local aerosolC=target.aerosolColor
  local sunwardBase={0,0,0}
  mix3(sunwardBase,nearWhite,warm,clamp01(.18+lowSun*.62))
  mix3(target.sunwardColor,sunwardBase,aerosolC,clamp01(aerosol*(.30+.55*lowSun)))

  local anti=clamp01((cel and cel.antiTwilight or 0)+(cel and cel.blueHour or 0)*.15)
  target.antisolarStrength=anti
  local richer={clamp(target.zenithColor[1]*.80,0,1),clamp(target.zenithColor[2]*.90,0,1),clamp(target.zenithColor[3]*1.06,0,1)}
  mix3(target.antisolarColor,richer,{.67,.38,.57},clamp01(anti*.46))

  local ambient={0,0,0};mix3(ambient,target.zenithColor,target.horizonColor,.40+.22*humidity)
  local ambScale=clamp(.32+(target.ambientIntensity or .5)*.92,0,1.25);scale3(target.skyAmbientColor,ambient,ambScale)

  -- S165: Moon glow is reflected cold sky light, never a second white Sun.
  mix3(target.moonwardColor,target.skyAmbientColor,target.moonlightColor,.58)
  local fogBase=cel and cel.fogColor or target.horizonColor
  copy3(target.fogColor,fogBase,target.horizonColor[1],target.horizonColor[2],target.horizonColor[3])
  -- Fog is lit by the same field: global value is neutral/diffuse. Directional
  -- sunward/antisolar variation is applied by consumers from gradeVolumeColor().
  mix3(target.fogColor,target.fogColor,target.aerosolColor,clamp01(aerosol*.28))

  local snow=clamp01(surface.snow or 0);local wet=clamp01(surface.wet or 0);local water=clamp01(micro.water or 0)
  local bounceBase={.32,.35,.39};
  if snow>.03 then bounceBase={.78,.84,.91} elseif water>.08 then bounceBase={.28,.39,.51} elseif wet>.08 then bounceBase={.25,.28,.30} end
  mix3(target.lowerBounceColor,bounceBase,target.skyAmbientColor,.25)
  target.lowerBounceStrength=clamp01(snow*.24+water*.07+wet*.035)

  local precipBase={.80,.84,.89};mix3(target.precipitationColor,precipBase,target.skyAmbientColor,.26)
  mix3(target.precipitationColor,target.precipitationColor,target.directSunColor,clamp01((cel and cel.forwardScatter or 0)*.22))
end

local function easeScalar(k,v,dt,tau)
  local old=tonumber(state[k]);if old==nil then state[k]=v;return end
  local f=1-exp(-max(0,dt)/max(.02,tau));state[k]=old+(v-old)*f
end
local function ease3(dst,src,dt,tau)
  local f=1-exp(-max(0,dt)/max(.02,tau))
  dst[1]=dst[1]+(src[1]-dst[1])*f;dst[2]=dst[2]+(src[2]-dst[2])*f;dst[3]=dst[3]+(src[3]-dst[3])*f
end

-- A pin or slot change is a cut in astronomical time, not a six-second
-- sunset. Seed the light channels from the current bodies before smoothing.
-- Keep the existing tables and all independent storm/front history intact.
local cutScalars={
  "sunAltitude","moonAltitude","sunIntensity","moonIntensity","solarSlantPath",
  "skySunDirectionalWeight","skyMoonDirectionalWeight","sunwardScatter","antisolarStrength",
  "directLight","ambientIntensity","directSunTransmittance","directMoonTransmittance",
  "receiverSunIntensity","receiverMoonIntensity","receiverDirectLight","receiverAmbientIntensity",
  "receiverSunTransmission","receiverMoonTransmission","receiverCloudTransmission","receiverAtmosphereTransmission",
  "upperDeckTransmission","groundDeckTransmission","highCloudDirectFraction","cloudDirectFraction",
  "highCloudMoonFraction","cloudMoonDirectFraction","cloudIncidentSunIntensity","cloudIncidentMoonIntensity",
  "cloudIllumination","precipitationIllumination","skyExposure","twilightShadowLine","lowerBounceStrength"
}
local function clockCut(hour)
  return hour and lastDeckHour and abs((hour-lastDeckHour+12)%24-12)>=2
end

-- Both shaft emitters already include CelestialEngine.optics.direct. Only
-- add any residual extinction needed to reach the source-specific receiver
-- path. The local cloud/terrain shaft mask remains a spatial calculation.
function L.shaftTransmission(cel,source)
  local regional=tonumber(cel and cel.optics and cel.optics.direct)
  if not regional or regional<=0 or not state._s662Cloud or clockCut(tonumber(cel.rawHour)) then return 1 end
  local transmission=source=="moon" and target.receiverMoonTransmission or target.receiverSunTransmission
  return clamp01(transmission/regional)
end

function L.update(dt,worldX,worldZ,micro,atmos,cel,cloud,surface,volume,unified,post)
  dt=clamp(dt,0,.5);worldX,worldZ=tonumber(worldX) or 0,tonumber(worldZ) or 0
  micro=micro or {};atmos=atmos or {};cel=cel or {};cloud=cloud or {};surface=surface or {};volume=volume or {};unified=unified or {};post=post or {}
  local id=weatherId();local atype,acon,ar,ag,ab=classifyAerosol(id,micro.aerosol or atmos.haze or .05)
  local clean=clamp01(post.strength or 0)*clamp01(surface.wet or 0)
  acon=clamp01(acon*(1-clean*.32))
  target.aerosolType=atype;target.aerosolConcentration=acon;set3(target.aerosolColor,ar,ag,ab)
  target.humidity=clamp01(micro.humidity or .45)
  target.atmosphericVisibility=clamp01(max(micro.visibility or 1,clean*.18+(micro.visibility or 1)))
  target.postStormRecovery=clamp01(post.strength or 0);target.postRainCleanliness=clean
  target.sunAltitude=tonumber(cel.sun and cel.sun.altitudeDeg) or tonumber(atmos.sunElevation) or -90
  target.moonAltitude=tonumber(cel.moon and cel.moon.altitudeDeg) or
    tonumber(cel.sim and cel.sim.moon and cel.sim.moon.altitudeDeg) or -90
  -- S165: the directional SKY gate uses astronomical source presence and
  -- horizon altitude, never the camera or the primary cloud shadow twice.
  -- S164 cloud/surface incoming irradiance remains unchanged. A Sun below
  -- astronomical twilight cannot paint a warm sunward/antisolar night band.
  local rawSun=clamp01(cel.sim and cel.sim.sun and cel.sim.sun.intensity or cel.sunLight or 0)
  local rawMoon=clamp01(cel.sim and cel.sim.moon and cel.sim.moon.intensity or cel.moonLight or 0)
  target.skySunDirectionalWeight=clamp01(smooth01((target.sunAltitude+12)/15)*(.30+.70*rawSun))
  local moonAbove=smooth01((target.moonAltitude+2)/12)
  local nightGate=1-smooth01((target.sunAltitude+5)/13)
  target.skyMoonDirectionalWeight=clamp01(rawMoon*3.0*moonAbove*nightGate)
  target.sunIntensity=clamp01(cel.sunLight or 0);target.moonIntensity=clamp01(cel.moonLight or 0)
  target.directLight=clamp01(cel.directLight or max(target.sunIntensity,target.moonIntensity))
  target.ambientIntensity=clamp(cel.ambient or unified.finalAmbient or .4,0,1.5)
  target.cloudOpticalDepth=clamp01((cloud.density or 0)*(.55+(cloud.thickness or .2)*.90))
  local aggregateCloudT=clamp(cloud.transmission or 1,.02,1)
  target.solarSlantPath=solarSlantPath(target.sunAltitude)
  local verticalUpperDeckT,verticalGroundDeckT=cloudDeckTransmission(1)
  target.upperDeckTransmission,target.groundDeckTransmission=cloudDeckTransmission(target.solarSlantPath)
  local paths
  if L.directionalDeckActive() and cel.sim and cel.sim.sun and cel.sim.moon then
    paths=V.require("CloudLayerLight662").build(cel,atmos,acon,state._s662Cloud)
  end
  if L._S666ProjectedCloudLightTrial and paths and paths.map then
    projection=projection or V.require("CloudProjectedLight666")
    paths.projected=projection.field(paths,worldX,worldZ,V.require("AmbientPopulation559").cell)
  elseif projection then L.release666() end
  local hour=paths and tonumber(cel.rawHour or cel.hour)
  local cut=paths and (not state._s662Cloud or clockCut(hour) or abs(target.sunAltitude-state.sunAltitude)>25)
  lastDeckHour=hour
  state._s662Cloud=paths
  -- AtmosphereModel and CelestialEngine already contain overlapping coarse
  -- cloud/aerosol attenuation. Taking the more restrictive path avoids
  -- multiplying the same aggregate cloud field twice. The explicit deck stack
  -- only adds a correction when it is optically deeper than CloudField.
  local atmosSunT=clamp01(atmos.sunTransmission or 1)
  -- The opening sky can be clear while a saved storm still shades the
  -- simulated surface. Keep melt and evaporation on the actual solar path.
  local physicalDirect=cel.optics and cel.optics.physicalDirect
  local celestialT=clamp01(physicalDirect or cel.optics and cel.optics.direct or 1)
  local detailedCorrection=min(1,target.groundDeckTransmission/aggregateCloudT)
  target.directSunTransmittance=clamp01(min(atmosSunT,celestialT)*detailedCorrection)
  target.directMoonTransmittance=clamp01(min(aggregateCloudT,celestialT,verticalGroundDeckT)*(1-acon*.42))
  target.cloudAttenuation=clamp01(1-min(aggregateCloudT,verticalGroundDeckT))
  -- Direct light at the PRIMARY cloud first crosses the non-cloud atmosphere
  -- and any decks above it, but must not be extinguished by that primary deck
  -- a second time. Self-shadowing inside the primary volume remains renderer-
  -- local and optical-depth driven.
  local clearAtmosPath=clamp01(atmosSunT/aggregateCloudT)
  -- Research 329/1180/1186: high ice can remain directly illuminated while
  -- the lower primary deck sits under a broad upper-deck shadow. Publish the
  -- incident path at high-cloud altitude separately from the path that reaches
  -- the primary/lower cloud; neither path reuses ground receiver extinction.
  target.highCloudDirectFraction=clamp01(clearAtmosPath)
  target.cloudDirectFraction=clamp01(target.highCloudDirectFraction*target.upperDeckTransmission*(1-target.cloudOpticalDepth*.10))
  target.highCloudMoonFraction=clamp01(1-acon*.42)
  target.cloudMoonDirectFraction=clamp01(target.highCloudMoonFraction*verticalUpperDeckT*(1-target.cloudOpticalDepth*.08))
  target.cloudMultipleScatter=clamp01(.06+target.cloudOpticalDepth*.20+target.humidity*.06)
  target.cloudShadowFactor=clamp01(unified.cloudShadow or cel.cloudShadowStrength or 0)
  target.stormDarkness=clamp01((micro.storm or 0)*.62+target.cloudOpticalDepth*.24+(1-target.atmosphericVisibility)*.22)
  target.fogDensity=clamp01(max(atmos.fogDensity or 0,(1-target.atmosphericVisibility)*.72))
  target.lightningEnergy=clamp(unified.lightning or 0,0,1.5)
  -- At twilight, the Earth's shadow climbs through cloud altitude. This is a
  -- normalized threshold consumed by cloud renderers: 0 = all decks can still
  -- receive direct low-angle light, 1 = only the highest deck can.
  target.twilightShadowLine=clamp01((-target.sunAltitude-.5)/8.5)
  local fdx,fdz,fdark,fprecip,fclear,fproximity=nearestFront(worldX,worldZ)
  target.frontDirectionX,target.frontDirectionZ=fdx,fdz;target.frontDarkness=fdark;target.frontPrecip=fprecip;target.frontClearing=fclear
  -- Research 75/1578: approaching weather enters a PENUMBRA before local rain.
  -- This receiver term changes the quality/directionality of light without
  -- selecting weather or mutating the Director/front. Clearing reopens direct
  -- light progressively while surface wetness/post-storm state can persist.
  target.frontPenumbra=clamp01(fdark*(.18+.82*(fproximity or 0))*(1-fclear*.68))
  -- Receiver-specific directional irradiance.  Keep the Sun and Moon split so
  -- material systems (evaporation/melt vs night glint) do not mistake weak
  -- moonlight for solar heating.  The moving front only attenuates what the
  -- existing celestial/atmosphere/cloud stack already transmitted; it never
  -- selects weather or edits the front.
  local frontSunScale=clamp01(1-target.frontPenumbra*.46)
  local frontMoonScale=clamp01(1-target.frontPenumbra*.34)
  local receiverSun,receiverMoon=target.sunIntensity,target.moonIntensity
  if physicalDirect and cel.sim then
    receiverSun=clamp01((cel.sim.sun.intensity or 0)*physicalDirect)
    receiverMoon=clamp01((cel.sim.moon.intensity or 0)*physicalDirect)
  end
  local transmittedSun=clamp01(receiverSun*target.directSunTransmittance)
  local transmittedMoon=clamp01(receiverMoon*target.directMoonTransmittance)
  target.receiverOpticalUnified=false
  target.receiverCloudTransmission=1
  target.receiverAtmosphereTransmission=1
  target.receiverSunTransmission=target.directSunTransmittance
  target.receiverMoonTransmission=target.directMoonTransmittance
  -- S166: CelestialEngine.sunLight already includes optics.direct, whose
  -- cloud and aerosol terms are published separately in cel.optics. The
  -- legacy ground receiver multiplied that value by AtmosphereModel's
  -- *cloud-inclusive* sunTransmission again. Factor each known source into
  -- CLOUD and NON-CLOUD extinction, choose a conservative aggregate within
  -- each family, and compose the two DIFFERENT media only once. No new
  -- weather/light authority or per-pixel tracing. This is a private trial.
  if (paths or L._S166ReceiverOpticalTrial==true) and type(cel.sim)=="table"
    and type(cel.optics)=="table" and type(cel.sim.sun)=="table"
    and type(cel.sim.moon)=="table" then
    local optics=cel.optics
    local airmassCel=clamp01(1-clamp01(optics.physicalAerosol or optics.aerosol or 0)*.62)
    local sunCelCloud=clamp01((tonumber(physicalDirect or optics.direct) or 1)/max(.01,airmassCel))
    -- AtmosphereModel.sunTransmission = cloudTransmission * Mie attenuation.
    -- Safe division never infers extra light from an opaque cloud field.
    local atmCloud=clamp01(atmos.cloudTransmission or aggregateCloudT)
    local atmSun=clamp01(atmos.sunTransmission or (atmCloud*airmassCel))
    local airmassAtmos=atmCloud>.0001 and clamp01(atmSun/atmCloud) or 0
    local airmass=min(airmassCel,airmassAtmos)
    local cloudT=min(sunCelCloud,aggregateCloudT,target.groundDeckTransmission)
    -- Moonlight must not reuse AtmosphereModel's SUN-altitude optical path.
    -- CelestialSim.moon.intensity already carries Moon elevation/phase; using
    -- the solar horizon here would falsely extinguish a high Moon at midnight.
    local moonAir=min(airmassCel,clamp01(1-acon*.42))
    target.receiverOpticalUnified=true
    target.receiverCloudTransmission=clamp01(cloudT)
    target.receiverAtmosphereTransmission=clamp01(airmass)
    target.receiverSunTransmission=clamp01(cloudT*airmass)
    target.receiverMoonTransmission=clamp01(cloudT*moonAir)
    if paths then
      -- The ground descriptor is regional. Projected owner shadows apply
      -- locally at individual clouds, never across the whole map.
      local common=min(sunCelCloud,clamp01(cloud.transmission or 1),atmCloud)
      target.receiverCloudTransmission=min(common,paths.sun.ground)
      target.receiverAtmosphereTransmission=paths.sun.air
      target.receiverSunTransmission=target.receiverCloudTransmission*paths.sun.air
      target.receiverMoonTransmission=min(common,paths.moon.ground)*paths.moon.air
    end
    transmittedSun=clamp01((tonumber(cel.sim.sun.intensity) or 0)*target.receiverSunTransmission)
    transmittedMoon=clamp01((tonumber(cel.sim.moon.intensity) or 0)*target.receiverMoonTransmission)
  end
  -- S164: cloud incident irradiance is NOT ground receiver illumination.
  -- It reaches the cloud from the real Sun/Moon via atmosphere and upper
  -- decks, never through the primary cloud a second time. Publish both
  -- channels; only the explicit QA flag changes existing rendering.
  if paths then
    target.cloudIncidentSunIntensity=rawSun*paths.sun.air*paths.sun.upper*frontSunScale
    target.cloudIncidentMoonIntensity=rawMoon*paths.moon.air*paths.moon.upper*frontMoonScale
  elseif L._S164CelestialEnergyTrial==true and type(cel.sim)=="table" then
    -- CelestialEngine.sunLight/moonLight already contain REGION-level cloud
    -- occlusion. Applying primary cloud cover a second time to its own sunlit
    -- upper surface makes a mature tower gray even with a clear upper sky.
    -- Preserve the raw astronomical Sun/Moon (including lunar phase, elevation
    -- and eclipse) and apply only the physically separate non-cloud atmosphere
    -- and UPSTREAM upper-cloud stack before this primary cloud's self-shadow.
    local sunRaw=clamp01(cel.sim.sun and cel.sim.sun.intensity or 0)
    local moonRaw=clamp01(cel.sim.moon and cel.sim.moon.intensity or 0)
    local clearSunT=min(target.highCloudDirectFraction,clamp01(1-acon*.62))
    target.cloudIncidentSunIntensity=clamp01(sunRaw*clearSunT*target.upperDeckTransmission*frontSunScale)
    target.cloudIncidentMoonIntensity=clamp01(moonRaw*target.cloudMoonDirectFraction*frontMoonScale)
  else
    target.cloudIncidentSunIntensity=clamp01(target.sunIntensity*target.cloudDirectFraction*frontSunScale)
    target.cloudIncidentMoonIntensity=clamp01(target.moonIntensity*target.cloudMoonDirectFraction*frontMoonScale)
  end
  target.receiverSunIntensity=clamp01(transmittedSun*frontSunScale)
  target.receiverMoonIntensity=clamp01(transmittedMoon*frontMoonScale)
  target.receiverDirectLight=max(target.receiverSunIntensity,target.receiverMoonIntensity)
  local unshadowedReceiver=max(transmittedSun,transmittedMoon)
  local lostDirect=max(0,unshadowedReceiver-target.receiverDirectLight)
  target.receiverAmbientIntensity=clamp(target.ambientIntensity*(1-target.frontPenumbra*.10)+lostDirect*.22,0,1.5)
  target.skyExposure=clamp(.56+target.receiverAmbientIntensity*.50+target.receiverDirectLight*.35-target.stormDarkness*.20,0.32,1.25)
  if paths or L._S164CelestialEnergyTrial==true then
    -- The legacy cloudDirectFraction is transmission, not a light source.
    -- Multiplying it by zero-Sun still gave a large direct-light term at night.
    -- Use the actual celestial irradiance, preserving a bounded sky-ambient
    -- and weather-owned ground-bounce fill (no camera-relative brightening).
    target.cloudIllumination=clamp((paths and 0 or .065)+target.receiverAmbientIntensity*.52
      +target.cloudIncidentSunIntensity*.65+target.cloudIncidentMoonIntensity*.48
      +max(target.cloudIncidentSunIntensity,target.cloudIncidentMoonIntensity)*target.cloudMultipleScatter*.045,0,1.35)
  else
    target.cloudIllumination=clamp(.15+target.receiverAmbientIntensity*.52+target.cloudDirectFraction*.62,0,1.35)
  end
  target.precipitationIllumination=clamp(.12+target.receiverAmbientIntensity*.56+target.receiverDirectLight*.24,0,1.2)

  deriveColors(micro,atmos,cel,surface,post,id)

  state.time=state.time+dt;state.serial=state.serial+1;state.aerosolType=target.aerosolType
  state.receiverOpticalUnified=target.receiverOpticalUnified
  -- Physical geometry/direct channels react relatively quickly; diffuse air and
  -- exposure evolve more slowly. This prevents weather-type snap and exposure pumping.
  local fronts=frontStyleEnabled()
  if cut then
    for _,k in ipairs(cutScalars) do state[k]=target[k] end
    for k,v in pairs(target) do
      if type(v)=="table" and k~="aerosolColor" then copy3(state[k],v) end
    end
  end
  for _,k in ipairs({"sunAltitude","sunIntensity","solarSlantPath","moonIntensity","directLight","directSunTransmittance","directMoonTransmittance","cloudAttenuation","upperDeckTransmission","groundDeckTransmission","cloudOpticalDepth","highCloudDirectFraction","cloudDirectFraction","highCloudMoonFraction","cloudMoonDirectFraction","cloudMultipleScatter","cloudIncidentSunIntensity","cloudIncidentMoonIntensity","receiverCloudTransmission","receiverAtmosphereTransmission","receiverSunTransmission","receiverMoonTransmission","moonAltitude","skySunDirectionalWeight","skyMoonDirectionalWeight","cloudShadowFactor","lightningEnergy","twilightShadowLine","frontDirectionX","frontDirectionZ","frontDarkness","frontPrecip","frontClearing","frontPenumbra","receiverDirectLight","receiverSunIntensity","receiverMoonIntensity"}) do easeScalar(k,target[k],dt,(fronts and (k:match("^front") and 10 or ((k:match("[Tt]ransmi") or k:match("^receiver") or k=="directLight" or k=="cloudAttenuation" or k=="cloudShadowFactor" or k=="sunIntensity" or k=="moonIntensity") and 6 or .18)) or .18)) end
  for _,k in ipairs({"ambientIntensity","receiverAmbientIntensity","stormDarkness","fogDensity","atmosphericVisibility","cloudIllumination","precipitationIllumination","lowerBounceStrength","postStormRecovery","postRainCleanliness","sunwardScatter","antisolarStrength"}) do easeScalar(k,target[k],dt,fronts and 8 or .75) end
  easeScalar("aerosolConcentration",target.aerosolConcentration,dt,2.8);easeScalar("humidity",target.humidity,dt,2.5);easeScalar("skyExposure",target.skyExposure,dt,fronts and 8 or 1.15)
  for _,k in ipairs({"sunDirection","moonDirection","directSunColor","moonlightColor"}) do ease3(state[k],target[k],dt,.18) end
  for _,k in ipairs({"zenithColor","horizonColor","sunwardColor","antisolarColor","skyAmbientColor","fogColor","aerosolColor","lowerBounceColor","precipitationColor","moonwardColor"}) do ease3(state[k],target[k],dt,fronts and 10 or .85) end
  return state
end

-- S165: exactly one source of effective sky directional gates for GPU sky
-- and CPU atmospheric/fog grading. Celestial altitude is a HARD physical veto;
-- smoothing describes gradual sky adaptation but cannot keep the Sun or Moon
-- glowing after its emitting body is below the relevant horizon.
function L.skyDirectionalWeights(incidentOnly)
  if incidentOnly~=true and L._S165DirectionalSkyTrial~=true and not (L._S662DirectionalDeckTrial and state._s662Cloud) then return 1,0 end
  local sun=(state.sunAltitude<=-12) and 0 or clamp01(state.skySunDirectionalWeight)
  local moon=(state.moonAltitude<=-2) and 0 or clamp01(state.skyMoonDirectionalWeight)
  return sun,moon
end

-- Use the neutral sky defaults for the opening, even when the underlying
-- low-frequency lighting sample still contains dust or storm humidity.
function L.skyScattering(weight)
  if weight<1 then
    return lerp(.45,state.humidity,weight),lerp(.05,state.aerosolConcentration,weight),
      lerp(.1,state.sunwardScatter,weight)
  end
  return state.humidity,state.aerosolConcentration,state.sunwardScatter
end

-- Apply the world-directional sky field to an already-valid vertical sky ramp.
-- `elevation01` is 0 at horizon and 1 at zenith. Camera orientation is only a
-- query coordinate: it never changes world lighting or cloud state.
function L.gradeSkyColor(r,g,b,dirX,dirZ,elevation01,incidentOnly)
  r,g,b=tonumber(r) or 0,tonumber(g) or 0,tonumber(b) or 0;elevation01=clamp01(elevation01)
  local dl=sqrt((tonumber(dirX) or 0)^2+(tonumber(dirZ) or 0)^2);if dl<1e-6 then return r,g,b end
  dirX,dirZ=(tonumber(dirX) or 0)/dl,(tonumber(dirZ) or 0)/dl
  local sx,sz=state.sunDirection[1] or 0,state.sunDirection[3] or 0;local sl=sqrt(sx*sx+sz*sz)
  local dot=0;if sl>1e-6 then dot=clamp(dirX*(sx/sl)+dirZ*(sz/sl),-1,1) end
  local horizon=1-elevation01
  local clear=not incidentOnly and V.peek and V.peek("ClearSky688")
  local weight=clear and clear.weight() or 1
  local humidity,aerosol,scatter=L.skyScattering(weight)
  local spreadPower=lerp(4.6,1.55,clamp01(humidity*.58+aerosol*.80))
  local sunward=(max(0,(dot+.05)/1.05)^spreadPower)*horizon
  local anti=(max(0,(-dot+.03)/1.03)^2.1)*horizon
  -- S165 opt-in closes the otherwise unconditional 0.06 Sun glow at night.
  local gated=incidentOnly==true or L._S165DirectionalSkyTrial==true or state._s662Cloud~=nil
  local sunGate,moonGate=L.skyDirectionalWeights(incidentOnly)
  local sunAmt=clamp01(sunward*(.06+.38*scatter)*sunGate)
  r,g,b=lerp(r,state.sunwardColor[1],sunAmt),lerp(g,state.sunwardColor[2],sunAmt),lerp(b,state.sunwardColor[3],sunAmt)
  local antiAmt=clamp01(anti*(.035+.22*state.antisolarStrength+.07*(1-aerosol))*sunGate)
  r,g,b=lerp(r,state.antisolarColor[1],antiAmt),lerp(g,state.antisolarColor[2],antiAmt),lerp(b,state.antisolarColor[3],antiAmt)
  -- Real Moon direction/phase and horizon determine a small cool glow, not
  -- Sun-relative fill. This agrees with the 3D SmoothSky pixel shader.
  if gated and moonGate>.001 then
    local mx,mz=state.moonDirection[1] or 0,state.moonDirection[3] or 0
    local ml=sqrt(mx*mx+mz*mz)
    if ml>1e-6 then
      local mdot=clamp(dirX*(mx/ml)+dirZ*(mz/ml),-1,1)
      local moonward=max(0,(mdot+.02)/1.02)^2.8
      local moonAmt=clamp01(moonward*horizon*moonGate*.16)
      r,g,b=lerp(r,state.moonwardColor[1],moonAmt),lerp(g,state.moonwardColor[2],moonAmt),lerp(b,state.moonwardColor[3],moonAmt)
    end
  end
  -- Incident irradiance at a cloud parcel uses its own water paths. A
  -- camera-to-front colour grade here would count the obstruction twice.
  if incidentOnly then return clamp(r,0,1.2),clamp(g,0,1.2),clamp(b,0,1.2) end
  -- A remote front can darken/contaminate its own horizon while clear sky
  -- behind the player stays bright. This is a world-space directional mosaic,
  -- not a camera-centered storm tint.
  local fx,fz=state.frontDirectionX or 0,state.frontDirectionZ or 0;local fl=sqrt(fx*fx+fz*fz)
  if fl>.001 and state.frontDarkness>.01 then
    local fd=max(0,dirX*(fx/fl)+dirZ*(fz/fl));local fa=clamp01((fd^2.4)*horizon*state.frontDarkness*.58)*weight
    local storm={state.fogColor[1]*.48,state.fogColor[2]*.51,state.fogColor[3]*.57}
    r,g,b=lerp(r,storm[1],fa),lerp(g,storm[2],fa),lerp(b,storm[3],fa)
    -- Clearing edge can carry a localized opening adjacent to the departing
    -- front rather than globally restoring daylight.
    local ca=clamp01((fd^2.0)*horizon*(state.frontClearing or 0)*.20*sunGate)*weight
    r,g,b=lerp(r,state.sunwardColor[1],ca),lerp(g,state.sunwardColor[2],ca),lerp(b,state.sunwardColor[3],ca)
  end
  return clamp(r,0,1.2),clamp(g,0,1.2),clamp(b,0,1.2)
end

function L.gradeVolumeColor(base,dirX,dirZ)
  local r,g,b=tonumber(base and base[1]) or state.fogColor[1],tonumber(base and base[2]) or state.fogColor[2],tonumber(base and base[3]) or state.fogColor[3]
  local rr,gg,bb=L.gradeSkyColor(r,g,b,dirX,dirZ,.12)
  local amount=clamp01(.18+state.fogDensity*.55+state.humidity*.20)
  return lerp(r,rr,amount),lerp(g,gg,amount),lerp(b,bb,amount)
end

-- S164 is a private research switch; not a setting and not save-persistent.
-- Default nil/false preserves the public-compatible and S162 visual paths.
L._S164CelestialEnergyTrial=false
-- S165 research switch: same world/astronomy source for sky/fog + SmoothSky,
-- no new light authority, and every OFF result matches S164 exactly.
L._S165DirectionalSkyTrial=false
-- S166 private A/B switch: default OFF retains exact S165 ground illumination.
L._S166ReceiverOpticalTrial=false
function L.peek()
  if not L._S662DirectionalDeckTrial then state._s662Cloud=nil end
  return state
end
function L.sample()
  -- Keep the internal spatial index out of public scalar/colour snapshots.
  local o={}
  for k,v in pairs(state) do
    if k~="_s662Cloud" then o[k]=type(v)=="table" and {v[1],v[2],v[3]} or v end
  end
  return o
end
function L.describe()
  return string.format("sun %.1f° atmT=%.2f recv=%.2f sun=%.2f moon=%.2f ambient=%.2f decks=%.2f/%.2f cloudOD=%.2f fog=%.2f aero=%s %.2f front=%.2f pen=%.2f",
    state.sunAltitude,state.directSunTransmittance,state.receiverDirectLight,state.receiverSunIntensity,state.receiverMoonIntensity,state.receiverAmbientIntensity,state.upperDeckTransmission,state.groundDeckTransmission,state.cloudOpticalDepth,state.fogDensity,tostring(state.aerosolType),state.aerosolConcentration,state.frontDarkness,state.frontPenumbra)
end
return L
