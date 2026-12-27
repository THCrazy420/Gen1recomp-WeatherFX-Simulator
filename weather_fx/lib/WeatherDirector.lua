-- WEATHER DIRECTOR
-- ----------------
-- World-simulation coordinator for WEATHER FRONTS mode.
--
-- Fronts.lua owns persistent regional source schedules and StormCells.lua owns
-- physical world-space systems.  The Director advances those systems and exposes
-- their observer sample, but it DOES NOT choose "the weather over the player".
-- Local rain/snow/hail is only the consequence of a real StormCell precipitation
-- footprint intersecting the observer.  A cloud precursor or regional forecast
-- can be visible on the horizon without changing local precipitation or rebuilding
-- the ordinary cloud field.
--
-- House rule: WEATHER FRONTS=ON means the world simulation runs.  OFF returns
-- authority to ordinary AUTO/CYCLE/manual weather and disables StormCells.

local V = ...
local Config = V.require("Config")
local Types = V.require("Types")
local Settings = nil
pcall(function() Settings = V.require("Settings") end)
local Fronts = V.require("Fronts")
local WorldAtmosphere = V.require("WorldAtmosphere")
local StormCells = nil
pcall(function() StormCells = V.require("StormCells") end)
local Psystorm = nil
pcall(function() Psystorm = V.require("Psystorm") end)
local Legendary = nil
pcall(function() Legendary = V.require("Legendary") end)

local D = {}
local S = {
  active=false, owns=false, target=nil, source="off", region=nil, ambient=nil,
  -- `target` is retained only for explicit summoned/legendary compatibility.
  -- Ordinary Fronts never publish a player-weather target.
  localWeather=Types.DEFAULT, localPrecip=0, serial=0,
  cellWeather=nil, cloudWeather=nil, spatialStrength=0, spatialCloud=0,
  lastMap=nil, lastReason="off",
}

local function clamp(v,a,b)
  v=tonumber(v) or 0
  if v<a then return a elseif v>b then return b end
  return v
end

local function frontsEnabled()
  local cfg=Config.get and Config.get() or nil
  return type(cfg)=="table" and type(cfg.fronts)=="table" and cfg.fronts.enabled~=false
end

local SEVERE_FALLBACK = {
  STORM="RAIN_HEAVY", HAIL="SLEET", BLIZZARD="SNOW_LIGHT", THUNDERSNOW="SNOW_LIGHT",
  DRAGONSTORM="RAIN_HEAVY", GALE="RAIN_HEAVY", SANDSTORM="STRONG_WINDS", DUSTSTORM="STRONG_WINDS",
  FREEZING_RAIN="RAIN_LIGHT", HEATWAVE="SUNNY",
}

local CLOUD_BY_WEATHER = {
  CLEAR="cumulus", SUNNY="cumulus", RAIN_LIGHT="nimbostratus", RAIN_HEAVY="nimbostratus",
  HEAVY_RAIN="nimbostratus", VERDANT_RAIN="nimbostratus", STORM="cumulonimbus",
  HAIL="cumulonimbus", THUNDERSNOW="cumulonimbus", DRAGONSTORM="cumulonimbus",
  GALE="cumulonimbus", STRONG_WINDS="stratocumulus", SNOW_LIGHT="altostratus",
  BLIZZARD="nimbostratus", SLEET="nimbostratus", FOG="stratus", HAUNTED_MIST="stratus",
  SMOG="stratus", SANDSTORM="altostratus", DUSTSTORM="altocumulus", ASHFALL="altostratus",
  PSYSTORM="cumulonimbus",
}
local CLOUD_HEIGHT = {
  stratus=.82, stratocumulus=1.00, cumulus=1.00, nimbostratus=1.08,
  altocumulus=1.28, altostratus=1.30, cirrus=1.74, cirrostratus=1.70,
  cirrocumulus=1.76, cumulonimbus=1.02,
}

-- 8.5.6 FRONT-AUDIO LIBRARY
local AUDIO_BY_WEATHER = {
  BLIZZARD = { kind="wind", primary={"blizzard_wind"}, originals={"wind"} },
  WHITEOUT = { kind="wind", primary={"blizzard_wind"}, originals={"wind"} },
  THUNDERSNOW = { kind="wind", primary={"blizzard_wind"}, originals={"wind"} },
  SLEET = { kind="bed", primary={"sleet_hail_rain"}, originals={"rain"} },
  HAIL = { kind="bed", primary={"hail_loop"}, originals={"rain_heavy","rain"} },
  SANDSTORM = { kind="wind_sequence", primary={"wind_desert_1","wind_desert_2"}, originals={"wind_desert","wind"} },
  DUSTSTORM = { kind="wind_sequence", primary={"wind_desert_1","wind_desert_2"}, originals={"wind_desert","wind"} },
}

local function severeAllowed()
  if Settings and Settings.allowSevereWeather then
    local ok,v=pcall(Settings.allowSevereWeather); if ok then return v~=false end
  end
  return true
end
local function filterSevere(id)
  if severeAllowed() then return id end
  return SEVERE_FALLBACK[id] or id
end

-- Publish the exact observer consequence of the physical world. Cloud-only
-- influence is intentionally diagnostics/presentation metadata and NEVER local
-- weather authority. The tiny epsilon rejects analytic tails; WeatherState's
-- channel easing handles the visual/audio edge smoothly without a second hold
-- timer that could keep raining after the footprint has moved on.
local function sampleLocalPhysical(q,ambient)
  local precip=clamp(q and (q.precip or q.strength),0,1)
  local cloud=clamp(q and q.cloud,0,1)
  S.cellWeather=q and q.weather or nil
  S.cloudWeather=q and (q.cloudWeather or q.weather) or nil
  S.spatialStrength=precip
  S.spatialCloud=cloud
  S.localPrecip=precip
  if S.cellWeather and precip>.008 then
    S.localWeather=filterSevere(Types.get(S.cellWeather).id)
    if StormCells and StormCells._S660WorldStormTrial then
      -- Ash, sand and gusts also have a spatial footprint. Keep its strength
      -- for gameplay without reporting falling water for a dry front.
      local ch=Types.get(S.localWeather).ch or {}
      if math.max(ch.rain or 0,ch.hail or 0,ch.snow or 0)<=0 then S.localPrecip=0 end
    end
    S.source="cell"
    S.lastReason="physical-footprint"
  elseif ambient and V.require("RegionalWeather555").dryAir(ambient) then
    -- Fog, mist and sun have no falling-water footprint. Their regional air
    -- owns the dry observer's colour/fog channels. Keep actual rain separate.
    S.localWeather=filterSevere(ambient)
    S.spatialStrength=1
    S.localPrecip=0
    S.source="regional-air"
    S.lastReason="dry-regional-air"
  else
    S.localWeather=Types.DEFAULT
    S.source="world-gap"
    S.lastReason="no-local-precip"
  end
end

-- Advance the whole fronts simulation and publish physical observer readback.
-- Only explicit summoned/legendary events publish a compatibility target.
-- `sampleMapId` may be the last outdoor map while the player is indoors; that
-- keeps the outside world alive without allowing it to render inside.
function D.update(dt,mapId,sampleMapId,indoors,worldX,worldZ,lifetimeScale,currentId,streamSources)
  dt=clamp(dt,0,.25)
  local enabled=frontsEnabled()
  if not enabled then
    if StormCells and StormCells.setEnabled then StormCells.setEnabled(false) end
    if S.active then D.reset();S.serial=S.serial+1 end
    S.active=false;S.owns=false;S.lastReason="fronts-off"
    S.cellWeather,S.cloudWeather=nil,nil
    S.spatialStrength,S.spatialCloud=0,0
    S.localWeather=Types.DEFAULT;S.localPrecip=0
    return S
  end

  S.active=true
  -- Gated 2.5D world atmosphere owns its own clock; no player/camera inputs.
  WorldAtmosphere.update(dt,Fronts.REGIONS)
  local trackSchedule=StormCells and StormCells._S660WorldStormTrial==true
  local blocked=trackSchedule and not severeAllowed() and SEVERE_FALLBACK or nil
  Fronts.update(dt,lifetimeScale,trackSchedule,blocked)
  if StormCells and StormCells.setEnabled then StormCells.setEnabled(true) end

  local sampleId=sampleMapId or mapId
  local ambient,region=Fronts.weatherFor(sampleId)
  S.ambient=ambient
  -- On unknown maps the previous local readback cannot author a storm.
  local simAmbient=ambient or (not trackSchedule and currentId) or Types.DEFAULT

  local q=nil
  if StormCells and StormCells.update then
    q=StormCells.update(dt,sampleId,simAmbient,worldX,worldZ,lifetimeScale,streamSources,blocked)
  end
  if type(q)~="table" then
    -- A missing physical sample is a dry observer, never permission to promote
    -- the regional forecast into local weather/cloud authority.
    q={strength=0,precip=0,cloud=0,weather=nil,cloudWeather=nil}
  end

  -- Summoned/legendary skies remain features, but in Fronts they are inputs to
  -- the Director rather than WeatherState bypasses. Psystorm keeps its historic
  -- priority over a legendary rousing. The front/cell simulation above still
  -- advances underneath so the same world is ready the instant the event ends.
  local special,specialSource=nil,nil
  local directorStyle=true
  if Settings and Settings.frontStyleEnabled then
    local ok,v=pcall(Settings.frontStyleEnabled)
    if ok then directorStyle=(v==true) end
  end
  if directorStyle and Psystorm and Psystorm.weatherFor then
    local ok,v=pcall(Psystorm.weatherFor,mapId)
    if ok and v then special,specialSource=v,"psystorm" end
  end
  if directorStyle and not special and Legendary and Legendary.update then
    local ok,v=pcall(Legendary.update,mapId,indoors)
    if ok and v then special,specialSource=v,"legend" end
  end

  -- Ordinary Fronts publish NO player-weather target. The physical StormCell
  -- sample above is the sole local consequence. Explicit summoned/legendary
  -- events retain their compatibility target, but they do not rewrite front
  -- trajectories or the ambient cloud field underneath.
  local priorTarget,priorSource=S.target,S.source
  sampleLocalPhysical(q,ambient)
  S.region=region and region.id or nil
  S.target=nil
  S.owns=false
  if special then
    local d=Types.get(special)
    local candidate=filterSevere(d and d.id or special)
    local changed=(priorTarget~=candidate or priorSource~=specialSource)
    S.target=candidate;S.source=specialSource;S.owns=true;S.localWeather=candidate;S.localPrecip=1
    S.spatialStrength=1
    if changed then S.serial=S.serial+1 end
    S.lastReason="director-event"
  end
  S.lastMap=sampleId
  return S
end

function D.peek() return S end
function D.target() return S.active and S.target or nil end
function D.active() return S.active end
function D.serial() return S.serial end
function D.reset()
  S.active=false;S.owns=false;S.target=nil;S.source="off";S.region=nil;S.ambient=nil
  S.localWeather=Types.DEFAULT;S.localPrecip=0;S.serial=0
  S.cellWeather,S.cloudWeather=nil,nil;S.spatialStrength,S.spatialCloud=0,0
  S.lastMap=nil;S.lastReason="reset"
end
function D.cloudType()
  -- Compatibility helper only. In 3D Fronts, CloudArchitecture owns the slow
  -- independent fair-weather cloud regime and each StormCell owns its own front
  -- family. The Director must never retype the ordinary bank from a local target.
  local manual = Settings and Settings.cloudType and Settings.cloudType() or "director"
  local owns = Settings and Settings.directorOwns and Settings.directorOwns("clouds")
  if manual~="director" or owns==false then return manual~="director" and manual or "cumulus" end
  return "cumulus"
end
function D.cloudHeightScale()
  return CLOUD_HEIGHT[D.cloudType()] or 1.25
end

function D.audioPlan(weatherId,strength)
  local id=tostring(weatherId or S.localWeather or Types.DEFAULT):upper()
  local a=AUDIO_BY_WEATHER[id]
  if not a then return nil end
  local u=clamp(strength~=nil and strength or S.spatialStrength,0,1)
  return {
    weather=id, kind=a.kind, strength=u,
    primary=a.primary, originals=a.originals,
    source=S.source, serial=S.serial,
  }
end

function D.describe()
  if not S.active then return "OFF" end
  if S.target then return string.format("event:%s/%s",tostring(S.target),tostring(S.source)) end
  return string.format("world local=%s precip=%.3f cloud=%.3f",tostring(S.localWeather or Types.DEFAULT),
    tonumber(S.localPrecip) or 0,tonumber(S.spatialCloud) or 0)
end

return D
