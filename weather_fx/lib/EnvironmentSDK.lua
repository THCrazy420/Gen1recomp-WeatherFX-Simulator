local V = ...
local SDK={version=8}
local function req(n) local ok,m=pcall(V.require,n); if ok then return m end end
function SDK.snapshot(x,z)
  local H=req('HostAdapter'); if x==nil and H and H.worldPosition then x,z=H.worldPosition() end; x,z=tonumber(x) or 0,tonumber(z) or 0
  local out={api=8,x=x,z=z}
  local modules={living='LivingWorld',micro='Microclimate',worldClimate='WorldClimate',volume='VolumetricWeather',volumeRenderer='VolumetricRenderer',lighting='UnifiedLighting',weatherLighting='WeatherLightingState',ecosystem='EcosystemEngine',accumulation='AccumulationGeometry',streamer='WorldStreamer',gpuWeather='GPUWeatherEngine',surfaceVisuals='SurfaceVisuals',profiler='SystemProfiler',workloadRouter='WorkloadRouter'}
  -- V91: the broad snapshot is a read-only SDK surface. Sampling it from a
  -- lower tier must not instantiate Front-only mesoscale state.
  local Settings=req('Settings')
  local fronts=Settings and Settings.frontStyleEnabled and Settings.frontStyleEnabled() or false
  if fronts then modules.mesoscale='MesoscaleField' end
  for k,n in pairs(modules) do local m=req(n); if m and m.sample then out[k]=m.sample() end end
  out.capabilities=out.capabilities or {}
  out.capabilities.mesoscale=fronts
  out.capabilities.distantWeather=fronts
  local S=req('EnvironmentSurface'); if S and S.sample then out.surface=S.sample(x,z) end
  local W=req('WindFlow'); if W and W.sampleAt then out.wind=W.sampleAt(x,z) end
  local Hy=req('Hydrology'); if Hy and Hy.sampleAt then out.hydrology=Hy.sampleAt(x,z) end
  local LP=req('LightProbeGrid'); if LP and LP.sampleAt then out.lightProbe=LP.sampleAt(x,z) end
  local WI=req('WeatherWorldInteraction'); if WI and WI.sample then out.weatherInteraction=WI.sample() end
  local WD=req('WorldEventDirector'); if WD and WD.active then out.worldEvents=WD.active({}) end
  return out
end
function SDK.actorWeatherEffects(entity,extra) local L=req('LivingWorld'); return L and L.actorEffects and L.actorEffects(entity,extra or {}) or nil end
function SDK.pokemonWeatherProfile(entity) local L=req('LivingWorld'); return L and L.actorProfile and L.actorProfile(entity) or nil end
function SDK.followerWeatherEffects() local L=req('LivingWorld'); return L and L.followerEffects and L.followerEffects() or nil end
function SDK.actorAnimationRequests(entity,extra,out) local L=req('LivingWorld'); return L and L.animationRequests and L.animationRequests(entity,extra or {},out or {}) or (out or {}) end
function SDK.actorSurfaceProfile(entity) local L=req('LivingWorld'); local p=L and L.actorProfile and L.actorProfile(entity) or nil; return p and {footprint=p.footprint,personality=p.personality,species=p.species,speciesName=p.speciesName,types=p.types} or nil end
function SDK.surfaceMarks(map,out) local L=req('LivingWorld'); return L and L.surfaceMarks and L.surfaceMarks(map,out or {}) or (out or {}) end
function SDK.surfaceTrailStats() local T=req('SurfaceTrails'); return T and T.stats and T.stats() or nil end
function SDK.worldEvents(out) local D=req('WorldEventDirector'); return D and D.active and D.active(out or {}) or (out or {}) end
function SDK.worldEventCapabilities() local D=req('WorldEventDirector'); return D and D.capabilities and D.capabilities() or {} end
function SDK.worldEventStats() local D=req('WorldEventDirector'); return D and D.stats and D.stats() or nil end
function SDK.forecast(x,z,seconds) local F=req('ForecastEngine'); return F and F.at and F.at(x,z,seconds) or nil end
function SDK.subscribe(kind,fn) local E=req('EnvironmentalEvents'); return E and E.subscribe and E.subscribe(kind,fn) or false end
function SDK.events(since) local E=req('EnvironmentalEvents'); return E and E.recent and E.recent(since or 0,{}) or {} end
return SDK
