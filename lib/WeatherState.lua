-- THE WEATHER ITSELF: what it is, what it is becoming, and when it changes.
--
-- Everything the draw path and the battle layer read comes out of here --
-- as a number (State.channel) or as an id (State.id) -- and neither of
-- them ever asks what the weather is called in order to decide how to
-- behave.  That separation is what lets a transition be arithmetic and
-- lets a new weather type arrive without a line of renderer changing.
--
-- ---------------------------------------------------------------------
-- WHAT DECIDES THE WEATHER, highest priority first
-- ---------------------------------------------------------------------
--
--   1. config.force        the file pins one weather everywhere
--   2. config.locations    the file pins one on THIS map
--   3. a named OPTIONS weather pin (also disables fronts)
--   4. physical weather fronts when WEATHER FRONTS is ON
--   5. CYCLE/AUTO clock only when front authority does not own the sky
--
-- All four land on the same one-line answer -- an id -- which is then
-- eased into.  There is no second code path for a forced weather: forcing
-- is just a different way of choosing the id, so a forced storm fades in
-- like any other storm and every effect downstream is identical.
--
-- A LOCATION OVERRIDE PARKS THE CLOCK rather than consuming it.  Walk into
-- Lavender Town under a pinned fog and the AUTO timer stops where it is;
-- walk out and it resumes with the same time left on the same spell.
-- Otherwise a player who spent ten minutes in an overridden town would
-- come out into a sky that had silently rolled six times.
--
-- ---------------------------------------------------------------------
-- THE LADDER IS THE MODE
-- ---------------------------------------------------------------------
--
-- The engine's render_pipelines registry gives a pipeline an OFF/1/2/3
-- ladder, an OPTIONS row, persistence in save.options.pipelines and a
-- gate, all from the record's `levels` list.  So the ladder is not "how
-- strong is the weather", it is WHICH WEATHER -- level 1 is AUTO and
-- levels 2+ pin a type.  The player gets a weather picker on the main
-- OPTIONS menu without this mod drawing a single menu widget, and OFF is
-- genuinely off: at level 0 nothing here ticks, the present pass is not
-- eligible, and the engine skips allocating the present canvas entirely,
-- so the frame is byte-for-byte vanilla.
--
-- ---------------------------------------------------------------------
-- WHAT IS PERSISTED, AND WHERE
-- ---------------------------------------------------------------------
--
--   * the MODE (the ladder level) is a display setting and rides in
--     save.options.pipelines with TILT and ZOOM.  The engine writes it.
--   * the WEATHER (which spell is running, and how much is left) is world
--     state and rides in this mod's own save namespace (mod.save ->
--     save.modData.weather_fx).  Load a save from the middle of a storm
--     and it is still storming.
--
-- The eased channel values are deliberately NOT persisted: they are
-- recomputed from the weather in a couple of seconds, and a save carrying
-- them could restore a half-faded frame.  Loading snaps them instead.

local V = ...
local Harden = nil
pcall(function() Harden = V.require("Harden") end)
local mod = V.mod
local Types = V.require("Types")
local Settings = V.require("Settings")
local okHostRuntime, HostRuntime = pcall(V.require, "HostRuntime")
if not okHostRuntime or type(HostRuntime) ~= "table" then
  HostRuntime = { isGen3 = function() return false end }
end
local Config = V.require("Config")
local TOD = V.require("TimeOfDay")
local Seasons = V.require("Seasons")
-- 8.5.6 V90: Fronts is a true high-tier dependency. 2D/plain-3D cold boot
-- must not instantiate the regional Front world, WeatherDirector or StormCells
-- merely because WeatherState itself is always present. Keep references nil
-- until Fronts is actually selected; once loaded they stay cached so a later
-- downshift can retire their transient decision state without re-requiring.
local Fronts=nil
local WeatherDirector=nil
local StormCells=nil
local frontCallbacksBound=false
local frontPersistenceRestored=false
local frontWorldSpace=nil
local frontSpaceReady=false
local lastOutdoorMap,lastOutdoorX,lastOutdoorZ
local function restoreObserverSpace()
  frontWorldSpace=V.require("WeatherWorldSpace")
  if frontWorldSpace.restore then lastOutdoorMap,lastOutdoorX,lastOutdoorZ=frontWorldSpace.restore() end
  frontSpaceReady=true
end
local bindFrontCallbacks=nil
local function ensureFrontModules(restoreSaved)
  if not Fronts then
    local ok,v=pcall(V.require,"Fronts"); if ok and type(v)=="table" then Fronts=v end
  end
  if not WeatherDirector then
    local ok,v=pcall(V.require,"WeatherDirector"); if ok and type(v)=="table" then WeatherDirector=v end
  end
  if not StormCells then
    local ok,v=pcall(V.require,"StormCells"); if ok and type(v)=="table" then StormCells=v end
  end
  if bindFrontCallbacks then bindFrontCallbacks() end
  if restoreSaved and not frontPersistenceRestored then
    if not frontSpaceReady then pcall(restoreObserverSpace) end
    if Fronts and Fronts.restore then pcall(Fronts.restore) end
    if StormCells and StormCells.restore then pcall(StormCells.restore) end
    frontPersistenceRestored=true
  end
  return Fronts,WeatherDirector,StormCells
end
local Psystorm = V.require("Psystorm")
local Synoptic = nil
pcall(function() Synoptic = V.require("SynopticTransition") end)
local Legendary = nil
local function getLegendary()
  if not Legendary then Legendary = V.require("Legendary") end
  return Legendary
end

local State = {}

-- ------- the ladder
--
-- Built from Types.PINNED so the two can never disagree: add an id there
-- and the row grows a rung.

-- OFF, then two automatic modes, then one rung per pinned weather.
--
-- CYCLE exists because AUTO is honest weather and honest weather is mostly
-- nothing happening: CLEAR carries the largest weight and spells run for
-- minutes, so a player can walk a long way between visible skies and
-- reasonably conclude the mod is broken.  CYCLE gives up realism for
-- variety -- it walks the catalogue in order, skipping clear skies, so
-- something is always falling and every weather gets its turn.
State.LEVEL_LABELS = { "OFF", "AUTO", "CYCLE" }
State.LEVEL_IDS = { false, "AUTO", "CYCLE" }   -- parallel: what each rung means
for _, id in ipairs(Types.PINNED) do
  State.LEVEL_LABELS[#State.LEVEL_LABELS + 1] = Types.get(id).label
  State.LEVEL_IDS[#State.LEVEL_IDS + 1] = id
end

-- ------- live state


-- Single entry for changing active weather id (avoids ad-hoc State.id writes).
function State.setWeather(id, reason)
  if type(id) ~= "string" or id == "" then return false end
  local Types = select(2, pcall(V.require, "Types"))
  if Types and Types.get then
    local def = Types.get(id)
    if def and def.id then id = def.id end
  end
  State.id = id
  if reason then State.pinnedBy = reason end
  return true
end

State.id = Types.DEFAULT      -- the weather actually running
State.left = 0                -- seconds until AUTO picks again
State.level = 0               -- last ladder level seen
State.ch = {}                 -- eased channel values: the draw path's input
State._spatialStrength = 1
State._spatialCloud = 1
State._cellWeather = nil
State._cellCloudWeather = nil
State._frontLocalWeather = Types.DEFAULT -- exact physical footprint consequence in 3D Fronts
State._worldX, State._worldZ = 0, 0
local SPATIAL_AMPLITUDE={rain=true,splash=true,snow=true,hail=true,sand=true,ash=true,debris=true,psy=true,fog=true,veil=true,dim=true,cool=true,warm=true,glare=true,gust=true,strike=true}
local FRONT_OWNER_BY_CHANNEL={
  rain="intensity",splash="intensity",snow="intensity",hail="intensity",sand="intensity",ash="intensity",debris="intensity",psy="intensity",
  fog="fog",veil="fog",gust="wind",cool="temperature",warm="temperature",strike="lightning",
}
State._indoorAccum = 0
State._wasIndoors = false
State._pausedWeatherId = nil
State.elapsed = 0             -- seconds of weather clock, for oscillators
State.dirty = false           -- channels hold values the OFF path must clear
State.pinnedBy = "none"       -- what chose the current weather, for the debug row
-- True on the first AUTO roll after the system is switched on.  AUTO is
-- honest weather, so CLEAR carries the biggest weight and spells run for
-- minutes -- which means the most likely first experience of switching the
-- mod on is a long dry sky, indistinguishable from a mod that is not
-- working.  The FIRST spell after switching on is therefore never CLEAR.
-- Every roll after that is unweighted by this.
State.fresh = false
State._bootSnapFog = true
State._controlRevisions = {}
local lastControlRevision
State._controlResponse = 0
-- Where CYCLE has got to. Persisted with the weather transition so a reload
-- cannot repeat/skip catalogue entries in the middle of a player preview.
State.cycleIndex = 0
State.mode = "AUTO"           -- AUTO | CYCLE | FRONT | PIN, decided by authority
State.overrideMap = nil       -- the map an active location override belongs to

-- CUSTOM Weather Director ownership is meaningful only while physical fronts
-- own the weather. Manual pins, AUTO/CYCLE and config/location overrides retain
-- their historical authority regardless of the Director CUSTOM switches.
function State.directorAllows(channel)
  if State.pinnedBy~="front_physical" then return true end
  if not (Settings and Settings.directorOwns) then return true end
  local ok,v=pcall(Settings.directorOwns,channel)
  return not ok or v~=false
end
function State.frontOwned() return State.pinnedBy=="front_physical" end

-- Wet phases require the winning physical precipitation owner. A dry
-- observer may sample only wind from the dominant enabled physical cloud,
-- and only where that same source has a nonzero leading outflow.
local passageModels={}
local dragonSample,thunderSample={},{}
local sectionFlux551 = {rain="rainFlux",splash="rainFlux",snow="snowFlux",
  sand="gritFlux",debris="gritFlux",gust="windFlux"}
local function stormSection(weather,gate,module,sample)
  if State.pinnedBy~="front_physical" or not StormCells or State._wasIndoors then return nil end
  local q=StormCells.peek()
  if not q then return nil end
  local wet=(q.precip or 0)>.008
  local id,key
  if wet then
    if q.weather~=weather or not q.worldOwned or State._cellWeather~=q.weather
        or State._frontLocalWeather~=q.weather then return nil end
    id,key=q.cellId,q.sourceKey
  else
    if q.cloudWeather~=weather or not q.cloudWorldOwned or State._frontLocalWeather~=Types.DEFAULT then return nil end
    id,key=q.cloudCellId,q.cloudSourceKey
  end
  if Settings.get(gate)~="on" then return nil end
  local model=passageModels[weather]
  if not model then model=V.require(module);passageModels[weather]=model end
  for _,cell in ipairs(StormCells.cells()) do
    if cell.id==id and cell.sourceKey==key and model.enabledFor(cell) then
      local section=model.sampleInto(cell,State._worldX,State._worldZ,sample,wet and q or nil)
      section.dryWindOnly=not wet
      if wet or (section.windFlux>.008 and (section.section=="inflow" or section.section=="gust-edge")) then
        return section
      end
    end
  end
end
function State.passage551()
  return stormSection("DRAGONSTORM","stormPassage551","StormPassage551",dragonSample)
end
function State.passage552()
  return stormSection("STORM","stormPassage552","StormPassage552",thunderSample)
end
-- Soft handoff when regional front / AUTO target changes (map walks).
-- Direct menu pins choose immediately, but render on a short visible ramp.
State.softFrom = nil
State.softTo = nil
State.softT = 0
State.softDur = 0
-- Player menu pins take effect NOW as a weather choice, but the atmosphere and
-- falling-weather channels must not materialize at 100% on that same frame.
-- Scratch is reused and never stored in a game save or allocated per frame.
State.visualFrom,State.visualTo=nil,nil
State.visualT,State.visualDur=0,0
State._visualHandoff={active=false,u=1,cloudU=1,precipU=1,stormU=1,windU=1,atmosU=1,lightU=1,manual=true,serial=0}
State._visualChannelFrom={}
function State.beginVisibleWeather(fromId,toId,seconds)
  if not fromId or not toId or fromId==toId then return false end
  State.visualFrom,State.visualTo=fromId,toId
  -- When a player picks another weather halfway through an earlier change,
  -- begin from each ACTUAL current channel, not a full-strength type preset.
  for _,key in ipairs(Types.channels) do
    State._visualChannelFrom[key]=tonumber(State.ch[key]) or 0
  end
  State.visualT=0
  -- Serial identifies each independent weather handoff for the 3D cloud/sky
  -- renderer. A mid-ramp menu change must begin from the last DRAWN profile,
  -- not a complete preset that has never yet been visible to the player.
  State._visualHandoff.serial=State._visualHandoff.serial+1
  State.visualDur=math.max(3.2,math.min(8.0,tonumber(seconds) or 5.4))
  State._visualHandoff.active=false
  return true
end
State.mapsTowardCommit = 0
-- A battle-created sky temporarily owns AUTO/CYCLE until its fresh dwell expires.
-- This is persisted so saving immediately after battle does not let a regional
-- front erase the weather on reload. Explicit player/config pins still outrank it.
State._battleCarry = false
State._weatherLifetimeScale = nil

-- Zero-allocation hot-path scratch. These are immutable control names and a
-- reused AUTO-family table; recreating them inside State.update() only fed GC.
local CONTROL_KEYS={"intensity","rainIntensity","snowIntensity","fogIntensity","sandIntensity","dustIntensity","windIntensity","stormDarkness"}
local FAMILY_SCALE={}

for _, key in ipairs(Types.channels) do State.ch[key] = 0 end

local function rand(a, b)
  if love and love.math and love.math.random then
    if a then return love.math.random(a, b) end
    return love.math.random()
  end
  if a then return math.random(a, b) end
  return math.random()
end

-- ------- region bias
--
-- Geography answers "where does it snow" with authored REGIONAL CLIMATE identity
-- plus water/coast/forest context; the voxel world itself is flat. Seasons
-- (lib/Seasons.lua) multiply the same weights when SEASONS is ON.  A seasonal multiplier of 0 is a hard
-- gate (no snow in summer, no heatwave in winter) even on maps that
-- normally bias toward that weather; non-zero values only lean the dice.
--
-- These are the BUILT-IN defaults.  config.lua's `bias` table is merged
-- over them, so a player adds a region by adding a row rather than by
-- editing this file.

State.BIAS = {
  ROUTE_23        = { frozen = 6.0, fog = 1.6 },
  INDIGO_PLATEAU  = { frozen = 8.0, fog = 1.6 },
  ROUTE_22        = { frozen = 2.0 },
  ROUTE_19        = { fog = 2.6, wet = 1.4 },
  ROUTE_20        = { fog = 2.6, wet = 1.4 },
  ROUTE_21        = { fog = 2.4, wet = 1.4, sandy = 1.8 },
  CINNABAR_ISLAND = { fog = 2.0, wet = 1.3, sunny = 1.8, sandy = 3.5 },
  POKEMON_MANSION_1F = { sandy = 2.0, indoors = true },
  VERMILION_CITY  = { fog = 1.8 },
  LAVENDER_TOWN   = { fog = 3.2 },
  ROUTE_12        = { fog = 1.8, wet = 1.2 },
  VIRIDIAN_FOREST = { fog = 2.2, wet = 1.3 },
}

-- Multiplier for one weather type on one map.  Types are matched by the
-- capability tags they already carry for the battle layer (`wet`,
-- `frozen`, `sunny`, `sandy`) plus a `fog` tag inferred from the channel
-- table -- so a NEW TYPE IS BIASED CORRECTLY without being added to a
-- second list anywhere.
local function biasFor(mapId, def)
  local row = Config.get().bias[mapId or ""] or State.BIAS[mapId or ""]
  local mult = 1
  if row then
    if def.frozen and row.frozen then mult = mult * row.frozen end
    if def.wet and row.wet then mult = mult * row.wet end
    if def.sunny and row.sunny then mult = mult * row.sunny end
    if def.sandy and row.sandy then mult = mult * row.sandy end
    if Types.channel(def, "fog") > 0 and row.fog then mult = mult * row.fog end
  end
  -- Snow, ice and grit anywhere else in Kanto are novelties rather than
  -- forecasts -- but "novelty" tuned for plausibility made them
  -- effectively invisible, so the RARE WX setting scales the suppression
  -- rather than the weather.  The geography still shows through at every
  -- setting except OFTEN: a map that argues for snow keeps its bonus, and
  -- this only decides how hard everywhere else is pushed down.
  local exotic = Settings.exoticScale()
  -- RARE WEATHER=OFF is a hard catalogue gate, exactly as the menu says.
  -- The old path only applied the zero through the out-of-place suppression
  -- branch, so a cold/dry-region-biased map could still roll snow, hail,
  -- sleet, sandstorm or ashfall while the player had explicitly turned rare
  -- weather OFF. Geography may BOOST these families at RARE/NORMAL/OFTEN,
  -- but it must never override an explicit OFF.
  if exotic <= 0 and (def.frozen or def.sandy) then return 0 end
  local function suppress(base)
    -- 1 is the realistic original; higher values relax toward no suppression.
    local relaxed = base + (1 - base) * math.min(1, (exotic - 1) / 6)
    return math.min(1, relaxed)
  end
  if def.frozen and not (row and row.frozen) then mult = mult * suppress(0.2) end
  if def.sandy and not (row and row.sandy) then mult = mult * suppress(0.25) end
  return mult
end

-- ------- the AUTO picker

local function weightOf(def, mapId, previousId, daylight)
  if def.natural == false then return 0 end       -- primal weathers are never rolled
  if not Config.weatherEnabled(def.id) then return 0 end
  -- Hard ban: sun / heat never rolls at night (real night or TIME → NITE).
  -- nightWeight=0 was not enough when TIME OF DAY was off, or when a day
  -- spell was still ticking after sundown.
  if def.sunny then
    local night = false
    if TOD.isNight and TOD.isNight() then night = true
    elseif (tonumber(daylight) or 1) < 0.18 then night = true end
    if night then return 0 end
  end
  local w = (def.weight or 1) * (Config.tuningFor(def.id).weight or 1)
  if def.id == previousId then w = w * 0.15 end   -- rarely repeat a spell
  if def.follows and def.follows[previousId or ""] then w = w * 2.8 end
  if Settings.is("daytime", "on") then
    -- daylight is 1 at noon and ~0 at midnight; blend each type's two
    -- weights along it rather than switching at a threshold, so an evening
    -- is genuinely halfway and not "day until it is suddenly night"
    local day = def.dayWeight or 1
    local night = def.nightWeight or 1
    w = w * (night + (day - night) * daylight)
  end
  -- Seasonal multiplier (1 when SEASONS is OFF).  Applied after geography
  -- so a 0 (summer snow, winter heatwave) kills the roll even on a map
  -- that biases hard toward that weather; non-zero values only lean it.
  w = w * Seasons.multiplier(def)
  return w * biasFor(mapId, def)
end

-- Total-weight roulette over the whole catalogue, so every type stays
-- reachable however the biases stack; a table that somehow sums to zero
-- falls back to CLEAR rather than to nil.
-- `exclude` drops one id from the roll entirely, used for the first spell
-- after switching on.
-- Fronts rolls each region's weather with the SAME weighting the global
-- AUTO uses, so the geography that favours snow on a cold route still
-- does.  Passed as a function rather than required back, because Fronts is
-- required from here and the reverse would be a cycle.
-- `exclude` is passed through: the opening roll uses it to keep a fresh
-- world from starting every front on CLEAR, and dropping it silently was
-- why it did exactly that.

-- True when the sky must not stay sunny (night / NITE).
local function sunForbidden()
  if TOD.isNight and TOD.isNight() then return true end
  if TOD.daylight and (tonumber(TOD.daylight()) or 1) < 0.18 then return true end
  return false
end

-- HOISTED above its first caller. `local function` is not visible above
-- its own declaration, so this resolved to a nil global and threw inside
-- the weather-advance path -- which decides how long a weather lasts.
local function dwellFor(def)
  local lo = (def.minMin or 4) * 60
  local hi = (def.maxMin or 10) * 60
  if hi < lo then hi = lo end
  local seconds = lo + rand() * (hi - lo)
  local tuning = Config.tuningFor(def.id)
  return math.max(2, seconds * Settings.speedScale() * (tuning.duration or 1))
end

local function breakSunnyIfNight(mapId)
  if not sunForbidden() then return nil end
  local def = Types.get(State.id)
  if not (def and def.sunny) then return nil end
  -- Return a natural replacement target so the normal synoptic handoff owns
  -- the visual transition. Forced/menu weather is resolved above AUTO and does
  -- not call this helper. CLEAR is the safe fallback.
  local nextId = State.pick(mapId or State.lastMapId, State.id)
  if not nextId or Types.get(nextId).sunny then nextId = Types.DEFAULT end
  return nextId
end

-- Fronts owns weather away from the player, but the same night-sun rule must
-- apply to those regions too (including Pokegear forecasts). V90 binds this
-- callback only after Fronts is actually selected/needed, keeping lower-tier
-- cold boot free of Front-only module instantiation.

function State.resetDwell(id)
  local def=Types.get(id or State.id)
  State.left=dwellFor(def)
  return State.left
end

function State.adoptWeather(id,reason)
  local def=Types.get(id)
  if not def then return false end
  local previous=State.id
  State.id=def.id
  if previous~=def.id then State.beginVisibleWeather(previous,def.id,5.4) end
  State.pinnedBy=reason or State.pinnedBy
  State._battleCarry = reason == "battle-end"
  if State._battleCarry and State._wasIndoors then
    -- A battle fought indoors still carries its final sky outside. Replace the
    -- pre-battle paused weather and start the 5-minute indoor-change window
    -- from the battle end, not from when the player entered the building.
    State._pausedWeatherId = def.id
    State._indoorAccum = 0
  end
  State.softFrom,State.softTo=nil,nil
  State.softT,State.softDur=0,0
  State.mapsTowardCommit=0
  if Synoptic and Synoptic.reset then Synoptic.reset() end
  State.resetDwell(def.id)
  State.persist()
  return true
end

function State.pick(mapId, exclude, previousId)
  local daylight = TOD.daylight()
  local total, weights = 0, {}
  for i, def in ipairs(Types.list) do
    local w = weightOf(def, mapId, previousId or State.id, daylight)
    if w ~= w or w < 0 then w = 0 end             -- NaN and negatives out
    if exclude and def.id == exclude then w = 0 end
    weights[i] = w
    total = total + w
  end
  if total <= 0 then return Types.DEFAULT end
  local roll = rand() * total
  for i, w in ipairs(weights) do
    roll = roll - w
    if w > 0 and roll <= 0 then return Types.list[i].id end
  end
  return Types.list[#Types.list].id
end

bindFrontCallbacks=function()
  if frontCallbacksBound or not Fronts then return end
  Fronts.canRoll=function(mapId,id)
    return weightOf(Types.get(id),mapId,Types.DEFAULT,TOD.daylight())>0
  end
  Fronts.sunForbidden=sunForbidden
  Fronts.pick=function(mapId,exclude,previousId) return State.pick(mapId,exclude,previousId) end
  frontCallbacksBound=true
end

-- WEATHER FRONTS=ON has one supervisory scheduler.  This wrapper keeps a
-- fail-safe copy of the inherited direct path so a missing optional module can
-- never make weather disappear, while normal builds always use WeatherDirector.
local function updateFrontAuthority(dt,mapId,indoors,sampleMapId)
  -- 2D and plain 3D do not run the Front/Director world in the background.
  -- This guard is deliberately before Config, WeatherDirector, Fronts and
  -- StormCells work so the lower tiers pay only one style check.
  local frontStyle=nil
  if Settings.frontStyleEnabled then
    local ok,v=pcall(Settings.frontStyleEnabled); if ok then frontStyle=v==true end
  end
  -- Older embedded test/host surfaces predate weatherStyle/frontStyleEnabled.
  -- Fail open there to their existing Config.fronts authority; production V79
  -- always has the style helper, so 2D/plain-3D still avoid this Config read.
  local cfg=nil
  if frontStyle==nil then
    cfg=Config.get(); frontStyle=cfg.fronts and cfg.fronts.enabled~=false
  end
  if not frontStyle then
    if State._frontRuntimeActive then
      if StormCells and StormCells.suspendForStyle then StormCells.suspendForStyle()
      elseif StormCells and StormCells.setEnabled then pcall(StormCells.setEnabled,false) end
      -- V89: leaving 3D Fronts is an ownership boundary. WeatherState stops
      -- scheduling the Director below this branch, so reset its already-loaded
      -- decision object here as well; otherwise Director.active/target can stay
      -- stale even though no Front work is executing. This runs only on an
      -- actual Fronts -> lower-tier transition and does not load any new module.
      if WeatherDirector and WeatherDirector.reset then pcall(WeatherDirector.reset) end
    end
    State._frontRuntimeActive=false
    State._directorDecision=nil
    State._cellWeather,State._cellCloudWeather,State._cellAmbient=nil,nil,nil
    State._frontLocalWeather=Types.DEFAULT
    State._spatialStrength,State._spatialCloud=1,1
    return false
  end
  State._frontRuntimeActive=true
  -- First true Fronts frame is the only cold-boot point that instantiates and
  -- restores the high-tier world. Lower tiers never call this helper.
  ensureFrontModules(true)
  cfg=cfg or Config.get()
  local frontsOn=(cfg.fronts and cfg.fronts.enabled~=false)
  local sampleX,sampleZ=State._worldX,State._worldZ
  if indoors then
    sampleMapId=lastOutdoorMap or sampleMapId
    sampleX,sampleZ=lastOutdoorX or sampleX,lastOutdoorZ or sampleZ
  else
    lastOutdoorMap,lastOutdoorX,lastOutdoorZ=mapId,sampleX,sampleZ
  end
  local streamSources=not indoors or lastOutdoorMap~=nil
  if WeatherDirector and WeatherDirector.update then
    local ok,d=pcall(WeatherDirector.update,dt,mapId,sampleMapId,indoors,
      sampleX,sampleZ,Settings.speedScale(),State.id,streamSources)
    if ok and type(d)=="table" then
      State._directorDecision=d
      if d.active then
        State._cellAmbient=d.ambient
        State._cellWeather=d.cellWeather
        State._cellCloudWeather=d.cloudWeather
        State._frontLocalWeather=d.localWeather or Types.DEFAULT
        State._spatialStrength=tonumber(d.spatialStrength) or 0
        State._spatialCloud=tonumber(d.spatialCloud) or 0
      else
        State._cellWeather,State._cellCloudWeather,State._cellAmbient=nil,nil,nil
        State._frontLocalWeather=Types.DEFAULT
        State._spatialStrength,State._spatialCloud=0,0
      end
      return frontsOn
    end
  end

  -- Defensive fallback is physical-only too. The regional forecast is allowed
  -- to seed StormCells, but it never becomes local precipitation or ordinary
  -- cloud-bank authority merely because the Director module failed to answer.
  if Fronts and Fronts.update then Fronts.update(dt,Settings.speedScale()) end
  if StormCells and StormCells.setEnabled then StormCells.setEnabled(frontsOn) end
  if frontsOn and StormCells and StormCells.update then
    local sample=sampleMapId or mapId
    local ambient=(Fronts and select(1,Fronts.weatherFor(sample))) or Types.DEFAULT
    State._cellAmbient=ambient
    local q=StormCells.update(dt,sample,ambient,sampleX,sampleZ,Settings.speedScale(),streamSources) or {}
    local precip=tonumber(q.precip or q.strength) or 0
    State._cellWeather=q.weather
    State._cellCloudWeather=(tonumber(q.cloud) or 0)>.012 and (q.cloudWeather or q.weather) or nil
    State._spatialStrength=math.max(0,math.min(1,precip))
    State._spatialCloud=math.max(0,math.min(1,tonumber(q.cloud) or 0))
    if State._cellWeather and State._spatialStrength>.008 then
      State._frontLocalWeather=State._cellWeather
    else
      State._frontLocalWeather=Types.DEFAULT
    end
  else
    State._cellWeather,State._cellCloudWeather,State._cellAmbient=nil,nil,nil
    State._frontLocalWeather=Types.DEFAULT
    State._spatialStrength,State._spatialCloud=0,0
  end
  State._directorDecision=nil
  return frontsOn
end

-- The rotation CYCLE walks: every natural weather that actually shows
-- something, in catalogue order, minus anything switched off in the
-- config.  Rebuilt each time it is needed rather than cached, because the
-- config can change under a hot reload and the list is nineteen entries.
function State.cycleList()
  local out = {}
  for _, def in ipairs(Types.list) do
    if def.natural ~= false
        and def.id ~= Types.DEFAULT
        and Config.weatherEnabled(def.id) then
      out[#out + 1] = def.id
    end
  end
  return out
end

local function nextInCycle()
  local list = State.cycleList()
  if #list == 0 then return Types.DEFAULT end
  -- Skip sunny entries at night so CYCLE cannot land on SUNNY/HEATWAVE.
  for _ = 1, #list do
    State.cycleIndex = (State.cycleIndex % #list) + 1
    local id = list[State.cycleIndex]
    local def = Types.get(id)
    if not (def and def.sunny and sunForbidden and sunForbidden()) then
      return id
    end
  end
  return Types.DEFAULT
end


-- ------- setting the weather

function State.set(id, snap)
  State.id = Types.get(id).id
  if snap then State.settle() end
  State.persist()
end

-- Slam every channel to the current weather's value.  Used on load and on
-- hot reload, never during play.

-- 2D fog/veil overlay is only for true fog-family weather.
-- Other types may use light atmospheric channels in Types, but those must
-- not paint the screen-space fog bank (boot residual / clear-sky haze).
local FOG_WEATHER = {
  FOG = true, MIST = true, HAUNTED_MIST = true, SMOG = true,
}
function State.isFogWeather(id)
  id = tostring(id or State.id or ""):upper()
  return FOG_WEATHER[id] and true or false
end

function State.settle()
  local def = Types.get(State.id)
  for _, key in ipairs(Types.channels) do
    State.ch[key] = Types.channel(def, key)
  end
  -- Never keep fog/veil unless this weather is fog-family (fixes boot haze).
  if not State.isFogWeather(def.id) then
    State.ch.fog = 0
    State.ch.veil = 0
    State.ch.fogSpeed = 0
  end
  if def.id == "CLEAR" then
    for _, key in ipairs(Types.channels) do
      State.ch[key] = 0
    end
  end
  State.dirty = true
end

function State.clearChannels()
  for _, key in ipairs(Types.channels) do
    State.ch[key] = 0
  end
  State.dirty = true
end

function State.markGentleIntro(seconds)
  State._gentleIntro = math.max(State._gentleIntro or 0, tonumber(seconds) or 6.0)
end

function State.currentRaw() return Types.get(State.id) end
function State.current()
  if State.pinnedBy=="front_physical" and (tonumber(State._spatialStrength) or 1) <= 0.008 then
    return Types.get(Types.DEFAULT)
  end
  return Types.get(State.id)
end

function State.channel(key)
  local v = State.ch[key]
  if type(v) ~= "number" or v ~= v then return 0 end
  return v
end

-- Read-only live synoptic handoff state for the climate and strict-3D bridges.
-- The returned table is module-owned and reused; callers must not mutate it.
function State.synoptic()
  if State.visualTo and State._visualHandoff.active then return State._visualHandoff end
  if Synoptic and Synoptic.peek then return Synoptic.peek() end
  return nil
end

-- ------- the tick

-- Seconds for a channel to cover most of the distance to its target.  Fog
-- rolls in slowly, rain starts and stops briskly, and the light changes
-- fastest of all because the sky darkening ahead of a storm is the cue
-- that sells it.  Scaled by config.transitionSeconds.
local TAU = {
  rain = 2.8, rainSpeed = 2.2, rainLen = 1.6, rainAngle = 1.8, splash = 1.4,
  snow = 3.4, snowSpeed = 2.6, snowDrift = 2.8,
  hail = 2.4, sand = 3.0, debris = 2.8, ash = 3.6,
  fog = 3.8, fogSpeed = 3.2, veil = 3.2,
  dim = 2.0, cool = 2.2, warm = 2.2, glare = 1.8,
  gust = 2.4, strike = 1.6,
}
local TAU_CLEAR_OUT = {
  fog = 0.12, fogSpeed = 0.12, veil = 0.10, dim = 0.35,
}
-- Fronts samples a new regional air mass on a seam or a forecast boundary.
-- Let its optical cues develop over tens of seconds. The physical rain,
-- snow, strike, and surface channels still follow the exact wet footprint.
local FRONT_AIR_IN={fog=15,veil=15,dim=9,cool=9,warm=9,glare=9}
local FRONT_AIR_OUT={fog=22,veil=22,dim=14,cool=14,warm=14,glare=14}
local TAU_DEFAULT = 1.0

local function ease(current, target, dt, tau)
  if current == target then return target end
  -- Exponential approach: frame-rate independent, and it cannot overshoot
  -- however large dt is, which a linear step toward a target can.
  local k = 1 - math.exp(-dt / tau)
  local next_ = current + (target - current) * k
  if math.abs(target - next_) < 0.0005 then return target end
  return next_
end

-- Channels that are AMOUNTS (and so scale with intensity/density) rather
-- than rates, angles or counts (which must not).
local AMOUNT = {
  rain = true, snow = true, hail = true, sand = true, debris = true,
  fog = true, veil = true, dim = true, splash = true, warm = true,
  cool = true, glare = true,
}

-- Resolve the weather this frame should be heading toward, and say who
-- decided.  Returns nil to mean "leave it alone" (AUTO between rolls).
local function resolveTarget(mapId, indoors)
  local cfg = Config.get()
  local directorStyle = Settings.frontStyleEnabled and Settings.frontStyleEnabled() or false

  -- The diagnostic switch outranks everything, including `force`: its job
  -- is to answer "is this mod working", and an answer that could itself be
  -- overridden would not be an answer.
  if Settings.debugRain(Config) then
    State._battleCarry = false
    State.pinnedBy = "debug"
    State.overrideMap = nil
    return "RAIN_HEAVY", true
  end

  if cfg.force and not directorStyle then
    State._battleCarry = false
    State.pinnedBy = "config"
    State.overrideMap = nil
    return cfg.force, true
  end

  -- The WEATHER row (mod menu): same pin as OPTIONS ladder / config.force,
  -- from the mod manager instead of a text file.  Below `force` rather
  -- than above it because the file is the deliberate per-playthrough
  -- setting and the row is the convenient one -- and a player who set both
  -- is better served by the one that took more effort to express.
  local always = Settings.alwaysWeather()
  if always then
    State._battleCarry = false
    State.pinnedBy = "always"
    State.overrideMap = nil
    return always, true
  end

  -- WHO OUTRANKS WHOM, and why this order.
  --
  -- The ladder rung is read FIRST when it names a weather, because that
  -- rung is the player standing in the OPTIONS menu choosing a sky. A
  -- location override is a default for the unattended case -- it says
  -- "Lavender Town is usually foggy", not "Lavender Town is always foggy
  -- no matter what you asked for".
  --
  -- Reported from play: PRIML pinned on the row, and the sky (and so the
  -- battle) was the map's weather instead. Reading the override first made
  -- every certainty override a silent veto on the menu, and the player has
  -- no way to see why the row they just moved did nothing.
  --
  -- AUTO is allowed to use geographic/location authority. CYCLE is not:
  -- CYCLE is a single world spell clock and must survive map boundaries until
  -- its own timer expires. Letting a per-map override run first made walking
  -- through a door/route boundary replace the active cycle weather immediately.
  local rung = State.LEVEL_IDS[State.level + 1]
  -- The host OPTIONS ladder may retain a named rung from another style. It is
  -- not a competing authority in 3D + Fronts; the Director owns this world.
  if directorStyle then rung = "AUTO" end
  if rung ~= nil and rung ~= false and rung ~= "AUTO" and rung ~= "CYCLE" then
    State._battleCarry = false
    State.overrideMap = nil
    State.mode = "PIN"
    State.pinnedBy = "menu"
    return rung, false
  end

  -- FireRed's setweather/doweather map script is gameplay authority when WX
  -- is AUTO. Translate its *field* code to a Weather FX visual preset but do
  -- not write the native weather state or interfere with any manual choice.
  -- NONE releases ownership; the first release transition clears stale native
  -- rain before allowing our ordinary AUTO/front clock to resume.
  if (not directorStyle) and HostRuntime.isGen3 and HostRuntime.isGen3() and rung == "AUTO" then
    local native = HostRuntime.nativeGen3FieldPreset()
    if native then
      State._gen3NativeLast = native
      State.mode = "AUTO"
      State.pinnedBy = "gen3_native"
      State.overrideMap = nil
      return native, true
    end
    if State._gen3NativeLast then
      State._gen3NativeLast = nil
      State.mode = "AUTO"
      State.pinnedBy = "gen3_native"
      State.overrideMap = nil
      return "CLEAR", true
    end
  else
    State._gen3NativeLast = nil
  end

  -- A move-set battle sky intentionally carries back into the overworld.
  -- AUTO/CYCLE resume only after that new spell has lived for its normal dwell;
  -- only explicit player/config pins above may cancel it.
  if (not directorStyle) and State._battleCarry and (State.left or 0) > 0 then
    State.mode = (rung == "CYCLE") and "CYCLE" or "AUTO"
    State.pinnedBy = "battle-end"
    State.overrideMap = nil
    return nil, false
  end

  local frontsOn = cfg.fronts and cfg.fronts.enabled ~= false

  -- CYCLE is a fallback automatic authority, never a competitor to physical
  -- weather fronts. With fronts OFF it owns one world-persistent spell timer
  -- across map boundaries. With fronts ON the cycle clock is suspended exactly
  -- where it stands and front/weather-cell authority continues below. Turning
  -- fronts OFF later resumes that same cycle rather than having secretly rolled
  -- several unseen weather types underneath the fronts.
  if rung == "CYCLE" and not frontsOn then
    State.mode = "CYCLE"
    State.pinnedBy = "cycle"
    State.overrideMap = nil
    return nil, false
  elseif rung == "CYCLE" and frontsOn then
    State.mode = "FRONT"
    State.pinnedBy = "front_physical"
    State.overrideMap = nil
  end

  local override = (not directorStyle) and Config.locationFor(mapId, indoors) or nil
  if override then
    if override.chance >= 1 then
      State.pinnedBy = "location"
      State.overrideMap = mapId
      return override.weather, true
    end
    -- A chance override is rolled ONCE per arrival, not per frame: the
    -- map is remembered, so walking in and out re-rolls but standing
    -- still does not flicker.
    if State.overrideMap ~= mapId then
      State.overrideMap = mapId
      if rand() < override.chance then
        State.pinnedBy = "location"
        return override.weather, true
      end
      State.pinnedBy = "auto"
    elseif State.pinnedBy == "location" then
      return override.weather, true
    end
  else
    State.overrideMap = nil
  end

  -- THE PSYSTORM, which is not weather but a reaction to what is standing
  -- here.  Above the front -- when Mewtwo's cave is storming and the
  -- region's front says fog, the cave wins -- and below anything the
  -- player or the config asked for explicitly.  The front is only
  -- overruled, never overwritten, so it resumes on the way out.
  local psy = (not directorStyle) and Psystorm.weatherFor(mapId) or nil
  if psy then
    State.pinnedBy = "psystorm"
    return psy, true
  end

  -- A BIRD, if one has stirred here.  Below the psystorm, which is a place
  -- reacting to what is standing in it, and above the region's front,
  -- which is only the ordinary sky.  Like the psystorm it overrules the
  -- front rather than overwriting it, so the front resumes on the way out.
  local bird = (not directorStyle) and getLegendary().update(mapId, indoors) or nil
  if bird then
    State.pinnedBy = "legend"
    return bird, true
  end

  -- THE FRONT OVER THIS MAP, if there is one.
  --
  -- Below everything the player or the config asked for explicitly --
  -- force, a location override, a pinned rung -- and above the global AUTO
  -- clock, which is what it replaces.  A map in no region (every interior,
  -- and anywhere the region table does not reach) falls through to AUTO
  -- exactly as before, so nothing is lost where fronts do not apply.
  --
  -- `parksClock` is true: the global clock must not keep rolling
  -- underneath, or leaving a front's region would drop the player into a
  -- stale global weather that had been advancing unseen.
  State.mode = (rung == "CYCLE" and frontsOn) and "FRONT" or "AUTO"
  local directed=State._directorDecision
  if frontsOn and directed and directed.active then
    State.mode="FRONT"
    if directed.owns and directed.target then
      -- Explicit summoned/legendary event compatibility only. Ordinary Fronts
      -- never publish a player-weather target.
      State.pinnedBy="director_event"
      return directed.target,true
    end
    -- Local weather is a READBACK of the exact StormCell precipitation footprint.
    -- A regional forecast or cloud-only precursor stays visible in world space but
    -- cannot make it rain/snow over the observer.
    State.pinnedBy="front_physical"
    return directed.localWeather or Types.DEFAULT,true
  elseif frontsOn then
    -- Defensive fallback remains physical-only. Never fall back to the region's
    -- forecast and never let cloud-only influence become local precipitation.
    State.mode="FRONT";State.pinnedBy="front_physical"
    if State._cellWeather and (tonumber(State._spatialStrength) or 0)>.008 then return State._cellWeather,true end
    return Types.DEFAULT,true
  end

  State.pinnedBy = "auto"
  return nil, false
end

-- Shared helpers and lookup tables. Only transitions need the helpers, and
-- each call reads the current state instead of capturing frame locals.
local function hardSetWeather(id)
  if not id then return end
  local fromId=State.id
  if fromId~=id then
    -- A manual edit bypasses a long AUTO weather forecast, not the visible
    -- fade. Existing channels continue from their actual current values.
    local base=tonumber(Config.get().transitionSeconds) or 3.2
    State.beginVisibleWeather(fromId,id,base*1.7)
  end
  State.id = id
  State.softFrom, State.softTo = nil, nil
  State.softT, State.softDur = 0, 0
  State.mapsTowardCommit = 0
  if Synoptic and Synoptic.reset then Synoptic.reset() end
  State.persist()
end

local function beginSoftWeather(toId)
  if not toId or toId == State.id then
    if toId == State.id then
      State.softFrom, State.softTo = nil, nil
      State.softT, State.softDur = 0, 0
      State.mapsTowardCommit = 0
    end
    return
  end
  if State.softTo == toId then return end
  -- A natural front supersedes a partial manual ramp. The renderer snapshots
  -- its last drawn atmosphere when the transition token changes; keeping a
  -- stale manual handoff here would hide the synoptic forecast from the sky.
  State.visualFrom,State.visualTo=nil,nil
  State._visualHandoff.active=false
  State.softFrom = State.id
  State.softTo = toId
  State.softT = 0
  State.mapsTowardCommit = 0
  local base = tonumber(Config.get().transitionSeconds) or 3.2
  -- AUTO/front changes use a synoptic plan rather than a symmetric renderer
  -- crossfade. Clouds/pressure/wind can lead precipitation, lightning can
  -- arrive late, and clearing skies can keep a broken deck after rain ends.
  -- Manual/config pins never come through here, preserving their immediate
  -- selected-weather sky response.
  if Synoptic and Synoptic.begin then
    local ok,dur=pcall(Synoptic.begin,State.softFrom,State.softTo,base)
    if ok and tonumber(dur) then State.softDur=tonumber(dur) else State.softDur=math.max(32.0,base*10.0) end
  else
    State.softDur = math.max(32.0, base * 10.0)
  end
end

-- Menu pin / force / legend / psystorm: snap. Fronts & soft location: blend.
local HARD_PIN = {
  config = true, force = true, always = true, menu = true, debug = true,
  pin = true, legend = true, psystorm = true, director_event = true, gen3_native = true,
}

local indoorLight = { dim = true, cool = true, warm = true, strike = true }

-- The whole per-frame job.  `level` is the ladder rung the engine hands
-- the pipeline; everything below keys off it, including doing nothing at 0.
function State.update(dt, level, mapId, indoors, worldX, worldZ)
  dt = tonumber(dt) or 0
  if dt < 0 or dt ~= dt then dt = 0 end
  if dt > 0.25 then dt = 0.25 end   -- a load hitch is not eight seconds of weather
  if type(State.ch) ~= "table" then State.ch = {} end
  if type(State.id) ~= "string" or State.id == "" then
    State.id = (Types and Types.DEFAULT) or "CLEAR"
  end

  -- Deterministic diagnostics replay can temporarily publish the exact recorded
  -- weather authority/channels. It is read-only presentation tooling and is
  -- deliberately evaluated before menu/front scheduling for this frame.
  do
    local okR,R=pcall(V.require,"WeatherReplay")
    local q=okR and R and R.weatherOverride and R.weatherOverride() or nil
    if type(q)=="table" then
      State.id=q.id or State.id;State.left=tonumber(q.left) or State.left;State.level=tonumber(q.level) or State.level
      State.elapsed=tonumber(q.elapsed) or State.elapsed;State.pinnedBy=q.pinnedBy or "replay";State.mode=q.mode or State.mode
      State.softFrom,State.softTo=q.softFrom,q.softTo;State.softT=tonumber(q.softT) or 0;State.softDur=tonumber(q.softDur) or 0
      if type(q.ch)=="table" then for k,v in pairs(q.ch) do State.ch[k]=v end end
      State.dirty=true;return
    end
  end

  -- The engine OPTIONS ladder and the Weather FX Mod Manager row are two
  -- views of one weather authority. Accept the engine rung FIRST so a newer
  -- OPTIONS edit can replace a stale Mod Manager OFF/named value in this same
  -- tick. (8.1.83 did the OFF test first, which made the OPTIONS WEATHER row
  -- appear inert after the other menu had selected OFF.)
  local directorStyle = Settings.frontStyleEnabled and Settings.frontStyleEnabled() or false
  if not directorStyle then
    if Settings.syncWeatherFromLadder then pcall(Settings.syncWeatherFromLadder,level) end
  else
    -- 3D + Fronts has one scheduler: WeatherDirector. The host WEATHER pipeline
    -- remains internally alive at AUTO only so its update/present hooks run; an
    -- old OFF/named rung or hotkey change cannot stop or pin the front world.
    level = (Settings.frontDirectorLevel and Settings.frontDirectorLevel(level)) or 1
  end

  -- WEATHER=OFF is a true hard disable, not an alias for AUTO. By this point
  -- both menu surfaces have been reconciled, so this tests the newest player
  -- choice rather than a stale duplicate.
  if Settings.weatherDisabled and Settings.weatherDisabled() then level = 0 end
  local wasOff = (State.level or 0) <= 0
  State.level = level or 0
  if State.level <= 0 then
    State.visualFrom,State.visualTo=nil,nil
    State.visualT,State.visualDur=0,0
    State._visualHandoff.active=false
    State._manualWeatherResponse=0
  end
  if wasOff and State.level > 0 then
    State.fresh = true
    State._battleCarry = false
    State.left = 0
    State.softFrom, State.softTo = nil, nil
    State.softT, State.softDur = 0, 0
    State.mapsTowardCommit = 0
    if Synoptic and Synoptic.reset then Synoptic.reset() end
  end

  -- NOTE: debug rain does NOT fake a level here, and 2.0.1's attempt to
  -- was a real bug.  The engine gates every pipeline stage on
  -- Pipelines.level() before it asks this mod anything, so an internal
  -- override pinned the weather and eased every channel while drawing
  -- nothing at all.  lib/Ladder.lua moves the engine's own number instead.

  if State.level <= 0 then
    -- OFF: no clock, no easing, no draw.  Channels are zeroed ONCE on the
    -- way out -- `dirty` is what makes it once rather than every frame --
    -- so switching back on starts from a clear sky rather than from
    -- wherever the last session's storm had got to, and a session spent
    -- at OFF costs one comparison per frame.
    if State.dirty then
      for _, key in ipairs(Types.channels) do State.ch[key] = 0 end
      State.dirty = false
    end
    return
  end

  State.elapsed = State.elapsed + dt
  State._worldX,State._worldZ=tonumber(worldX) or State._worldX or 0,tonumber(worldZ) or State._worldZ or 0

  -- WEATHER DURATION is a lifetime-only testing control. Apply edits to the
  -- already-running spell immediately by rescaling its remaining dwell time.
  -- Do not touch dt, elapsed, channel easing, particle motion or softT/softDur:
  -- those are visual/simulation clocks and must keep their authored speeds.
  local lifetimeScale = Settings.speedScale()
  local priorLifetimeScale = tonumber(State._weatherLifetimeScale)
  if priorLifetimeScale and priorLifetimeScale > 0
      and math.abs(lifetimeScale - priorLifetimeScale) > 0.000001 then
    local ratio = lifetimeScale / priorLifetimeScale
    if tonumber(State.left) and State.left > 0 then State.left = State.left * ratio end
    if Fronts and Fronts.rescaleRemaining then Fronts.rescaleRemaining(priorLifetimeScale, lifetimeScale) end
    if StormCells and StormCells.rescaleRemaining then StormCells.rescaleRemaining(priorLifetimeScale,lifetimeScale) end
    State.persist()
  end
  State._weatherLifetimeScale = lifetimeScale

  -- Boot / load: kill any residual 2D fog bank unless weather is fog-family.
  if State._bootSnapFog then
    State._bootSnapFog = false
    if not State.isFogWeather(State.id) then
      State.ch.fog = 0
      State.ch.veil = 0
      State.ch.fogSpeed = 0
    end
  end

  -- ---- Indoor / cave weather gate (overworld) ----
  -- Falling/visible weather is hidden indoors, but the OUTDOOR world keeps
  -- evolving. In particular CYCLE owns one persistent world spell timer across
  -- buildings and map transitions; entering a building must never reroll it.
  local INDOOR_CHANGE_SEC = 5 * 60
  -- DEBUG RAIN is the deliberate exception: its documented purpose is to
  -- prove the precipitation pipeline works everywhere, including indoors.
  -- Scene.drawScale already allows it there; do not zero the source channels
  -- here or the draw path would be enabled with nothing left to draw.
  if indoors and not Settings.debugRain(Config) then
    if not State._wasIndoors then
      State._wasIndoors = true
      State._indoorAccum = 0
      State._pausedWeatherId = State.id
    end
    State._indoorAccum = (State._indoorAccum or 0) + (tonumber(dt) or 0)
    -- No falling/residual weather indoors. Keep only the non-spatial storm
    -- lighting channels so INDOORS=TINT can retain the authored room grade
    -- while Scene.drawScale supplies precipitation=false. `strike` stays only
    -- as scheduler/audio state; Draw suppresses every lightning visual indoors.
    for _, key in ipairs(Types.channels) do
      if not indoorLight[key] then State.ch[key] = 0 end
    end
    State.dirty = true
    -- Still sample map id so exit transition is detected.
    State.lastMapId = mapId
    -- The Weather Director keeps the outdoor front world alive while indoors,
    -- but the indoor gate above still owns presentation and keeps precipitation
    -- invisible. Sampling the last outdoor map prevents an interior map id from
    -- inventing a new regional forecast.
    local frontsOn=updateFrontAuthority(dt,mapId,true,State._lastOutdoorMapId or mapId)
    local L = getLegendary()
    L.speedScale = Settings.speedScale()
    L.tick(dt)

    -- CYCLE weather belongs to the world, not the current map. Keep its clock
    -- running while the player is indoors. If a transition was already in
    -- progress, advance/commit it invisibly; otherwise advance only when the
    -- dwell timer actually expires. The exit path below therefore resumes the
    -- CURRENT world spell instead of restoring an entry snapshot or rerolling.
    local indoorRung = State.LEVEL_IDS[(State.level or 0) + 1]
    if indoorRung == "CYCLE" and not frontsOn and not State._battleCarry then
      State.mode,State.pinnedBy="CYCLE","cycle"
      if State.softTo then
        State.softT=(State.softT or 0)+dt
        local dur=State.softDur or 32
        if State.softT>=dur then
          State.id=State.softTo
          State.softFrom,State.softTo=nil,nil
          State.softT,State.softDur=0,0
          State.mapsTowardCommit=0
          if Synoptic and Synoptic.reset then Synoptic.reset() end
          State.left=dwellFor(Types.get(State.id))
          State.persist()
        end
      else
        State.left=(State.left or 0)-dt
        if State.left<=0 then
          local nextId=nextInCycle()
          State.id=Types.get(nextId or State.id).id
          State.left=dwellFor(Types.get(State.id))
          State.fresh=false
          State.persist()
        end
      end
    end
    return
  elseif State._wasIndoors then
    local stayed = State._indoorAccum or 0
    local paused = State._pausedWeatherId
    State._wasIndoors = false
    State._indoorAccum = 0
    State._pausedWeatherId = nil
    -- Channels already 0 from indoor gate; ease back up (no settle jump).
    local exitRung=State.LEVEL_IDS[(State.level or 0)+1]
    local exitFrontsOn=(Config.get().fronts and Config.get().fronts.enabled~=false)
    if exitRung=="CYCLE" and not exitFrontsOn then
      -- The cycle clock continued indoors because fronts were OFF. Never restore
      -- the entry snapshot and never reroll merely because a building is a map.
      State.mode,State.pinnedBy="CYCLE","cycle"
      State.overrideMap=nil
      State.persist()
    elseif exitRung=="CYCLE" and exitFrontsOn then
      -- Front authority owns the outdoor world. CYCLE remained frozen indoors;
      -- the next resolve immediately picks up the same persistent moving front.
      State.mode,State.pinnedBy="FRONT","front_physical"
      State.overrideMap=nil
    elseif stayed >= INDOOR_CHANGE_SEC then
      -- AUTO keeps its older long-indoor refresh behavior. Regional fronts are
      -- the authority outdoors, so do not briefly install an unrelated global
      -- roll before correcting toward the local front.
      local dd=State._directorDecision
      local frontStyle=Settings.frontStyleEnabled and Settings.frontStyleEnabled() or false
      if frontStyle and not Fronts then ensureFrontModules(true) end
      local frontId=(dd and dd.active and dd.owns and dd.target) or (frontStyle and dd and dd.localWeather) or nil
      local nxt = frontStyle and (frontId or Types.DEFAULT) or State.pick(mapId, paused)
      if not nxt then nxt = paused or Types.DEFAULT end
      State.id = Types.get(nxt).id
      State.pinnedBy = frontStyle and ((dd and dd.owns and dd.target) and "director_event" or "front_physical") or "auto"
      State.softFrom, State.softTo = nil, nil
      State.softT, State.softDur = 0, 0
      State.mapsTowardCommit = 0
      State.left = dwellFor(Types.get(State.id))
      if Synoptic and Synoptic.reset then Synoptic.reset() end
      State.persist()
    else
      if paused then
        State.id = paused
        State.softFrom, State.softTo = nil, nil
        State.softT, State.softDur = 0, 0
        State.persist()
      end
    end
    State.markGentleIntro(5.5)
  end

  -- Every region and physical front ticks independently of the player. The
  -- Weather Director coordinates that world and publishes only the exact local
  -- physical sample; it does not schedule a player-centred weather target.
  if not indoors then State._lastOutdoorMapId=mapId end
  local frontsOn=updateFrontAuthority(dt,mapId,false,mapId)
  -- Ticked here beside the front clock because this is where dt exists;
  -- resolveTarget below has no dt, and a tick placed there silently never
  -- expired anything.
  -- the scale is read at ARM time inside Legendary; handing it over here
  -- keeps Legendary free of a Settings dependency
  local L = getLegendary()
  L.speedScale = Settings.speedScale()
  L.tick(dt)
  -- TOD.update is NOT called here.  The clock belongs to the TIME
  -- pipeline, whose update runs whatever the weather ladder is doing --
  -- otherwise turning weather off would stop time, which is exactly the
  -- bug that welding the two together caused in the first place.  Calling
  -- it in both places would also double the cycle rate.

  local mapChanged = (mapId ~= nil and State.lastMapId ~= nil and mapId ~= State.lastMapId)
  if mapChanged and State.softTo then
    State.mapsTowardCommit = (State.mapsTowardCommit or 0) + 1
  end
  State.lastMapId = mapId
  local target, parksClock = resolveTarget(mapId, indoors)
  if not target and not State.softTo and State.mode == "AUTO" and State.pinnedBy == "auto" then
    target = breakSunnyIfNight(mapId)
  end

  -- First outdoor moment this session: weather may begin.
  -- Indoor/cave loads keep channels at 0 until this runs.
  if (State._needOutdoorStart or State._sessionStart) and not indoors then
    State._needOutdoorStart = false
    if State.id~=Types.DEFAULT then State.beginVisibleWeather(Types.DEFAULT,State.id,7.0) end
    local always = Settings.alwaysWeather and Settings.alwaysWeather()
    local directorStyle = Settings.frontStyleEnabled and Settings.frontStyleEnabled() or false
    -- Config.force is another legacy manual-weather authority. Like ACTIVE
    -- WEATHER / the host ladder, it is intentionally dormant in 3D + Fronts;
    -- the Weather Director alone chooses regional weather identity there.
    local cfgForce = (not directorStyle) and Config.get() and Config.get().force or nil
    -- Gradual start: set weather id, keep channels at 0, ease ramps intensity.
    -- Never settle() here — that caused the visible jump on load/outdoor entry.
    if always or cfgForce then
      local id = cfgForce or always
      State.id = Types.get(id).id
      if State.id~=Types.DEFAULT then State.beginVisibleWeather(Types.DEFAULT,State.id,7.0) end
      State.pinnedBy = cfgForce and "force" or "always"
      State.softFrom, State.softTo = nil, nil
      State.softT, State.softDur = 0, 0
      State._sessionStart = false
      State.clearChannels()
      State.markGentleIntro(7.0)
      State.persist()
    elseif State._sessionStart then
      State._sessionStart = false
      local rung = State.LEVEL_IDS[(State.level or 0) + 1]
      if rung == "AUTO" or rung == nil or rung == false then
        local dd=State._directorDecision
        local frontStyle = Settings.frontStyleEnabled and Settings.frontStyleEnabled() or false
        local frontEvent=(dd and dd.active and dd.owns and dd.target) or nil
        local nextId
        if frontStyle then nextId=frontEvent or (dd and dd.localWeather) or Types.DEFAULT
        else nextId=State.pick(mapId,nil) end
        if nextId then
          State.id = nextId
          -- Fronts starts from the physical local sample without a global cloud
          -- handoff. Front descriptors/ambient clouds already own the sky.
          if (not frontStyle) and State.id~=Types.DEFAULT then State.beginVisibleWeather(Types.DEFAULT,State.id,7.0) end
          State.left = frontStyle and 0 or dwellFor(Types.get(nextId))
          State.softFrom, State.softTo = nil, nil
          State.softT, State.softDur = 0, 0
          State.pinnedBy = frontEvent and "director_event" or (frontStyle and "front_physical" or "auto")
          State.clearChannels()
          State.markGentleIntro(frontStyle and 2.0 or 7.0)
          State.persist()
        end
      elseif type(rung) == "string" and rung ~= "CYCLE" then
        State.id = Types.get(rung).id
        if State.id~=Types.DEFAULT then State.beginVisibleWeather(Types.DEFAULT,State.id,7.0) end
        State.pinnedBy = "menu"
        State.softFrom, State.softTo = nil, nil
        State.clearChannels()
        State.markGentleIntro(7.0)
        State.persist()
      else
        State.clearChannels()
        State.markGentleIntro(7.0)
      end
    else
      State.clearChannels()
      State.markGentleIntro(6.0)
    end
  end


  if target then
    if State.mode=="FRONT" and State.pinnedBy=="front_physical" then
      -- A physical footprint crossing is not a global weather transition. Change
      -- the local catalogue id immediately, cancel any stale synoptic handoff, and
      -- let the existing channel time constants + exact spatial amplitude ease the
      -- local precipitation/surface response. Cloud geometry is owned elsewhere.
      if State.id~=target or State.softTo then
        State.id=Types.get(target).id
        State.softFrom,State.softTo=nil,nil
        State.softT,State.softDur=0,0
        State.visualFrom,State.visualTo=nil,nil
        State._visualHandoff.active=false
        State.mapsTowardCommit=0
        if Synoptic and Synoptic.reset then Synoptic.reset() end
        State.persist()
      end
    elseif HARD_PIN[State.pinnedBy or ""] then
      if State.id ~= target then
        hardSetWeather(target)
        -- The choice takes effect immediately; the drawn weather starts from
        -- the CURRENT weather and builds continuously instead of hard cutting.
        State._gentleIntro = 0
        State._manualWeatherResponse = State.visualDur
      end
    else
      beginSoftWeather(target)
    end
    if not parksClock then State.left = math.max(State.left or 0, 0) end
  elseif State.mode == "CYCLE" then
    -- Soft-rotate only when CYCLE itself owns weather. WEATHER FRONTS=ON changes
    -- mode to FRONT above, freezing this timer until fronts are disabled.
    if not State.softTo then
      State.left = (State.left or 0) - dt
      if State.left <= 0 then
        State._battleCarry = false
        local nextId = nextInCycle()
        State.fresh = false
        beginSoftWeather(nextId)
        State.left = dwellFor(Types.get(nextId or State.id))
        State.persist()
      end
    end
  elseif State.mode == "FRONT" then
    -- Physical fronts own the automatic sky. Intentionally do not consume the
    -- global AUTO/CYCLE dwell clock underneath them.
  else
    -- AUTO: soft crossfade into the next pick (never hard-cut the sky).
    if not State.softTo then
      State.left = (State.left or 0) - dt
      if State.left <= 0 then
        if State._battleCarry then
          -- End battle authority cleanly. On the next frame resolveTarget gets
          -- first refusal again, so a regional front/location can resume instead
          -- of an unrelated global AUTO roll stealing the handoff.
          State._battleCarry = false
          State.left = 0
          State.persist()
        else
          local nextId = State.pick(mapId, State.fresh and Types.DEFAULT or nil)
          State.fresh = false
          beginSoftWeather(nextId)
          State.left = dwellFor(Types.get(nextId or State.id))
          State.persist()
        end
      end
    end
  end

  -- Keep the planner lifetime exactly aligned with State.softTo. A map/load or
  -- authority change may cancel a handoff without going through hardSetWeather.
  if not State.softTo and Synoptic and Synoptic.active and Synoptic.active() and Synoptic.reset then
    Synoptic.reset()
  end

  -- Soft weather handoff: advance blend; commit after time or a few maps.
  if State.softTo then
    State.softT = (State.softT or 0) + dt
    local dur = State.softDur or 32
    -- Synoptic timing is physical time, not map-count time. Older revisions
    -- allowed three map crossings to commit at 72%, which could instantly skip
    -- the final rain/lightning/cloud stages simply because the player walked
    -- quickly. Map traversal may continue throughout the handoff, but only the
    -- completed atmospheric plan commits the discrete id.
    local ready = (State.softT >= dur)
    if ready then
      State.id = State.softTo
      State.softFrom, State.softTo = nil, nil
      State.softT, State.softDur = 0, 0
      State.mapsTowardCommit = 0
      if Synoptic and Synoptic.reset then Synoptic.reset() end
      State.left = dwellFor(Types.get(State.id))
      State.persist()
    end
  end

  -- The menu's atmosphere/precipitation use the same advancing clock. Direct
  -- changes do not need a 58-second natural synoptic forecast, but even rapid
  -- menu scrolling must never instantly install a full-strength sky/particle field.
  if State.visualTo then
    State.visualT=math.min(State.visualDur,State.visualT+dt)
    if State.visualT>=State.visualDur then
      State.visualFrom,State.visualTo=nil,nil
      State.visualT,State.visualDur=0,0
      State._visualHandoff.active=false
    else
      local q=State._visualHandoff
      local u=math.max(0,math.min(1,State.visualT/math.max(.001,State.visualDur)))
      u=u*u*(3-2*u)
      q.active=true;q.u=u;q.cloudU=u;q.precipU=u;q.atmosU=u
      q.stormU=u*u*(3-2*u);q.windU=u;q.lightU=u
    end
  end
  -- ease every channel toward the active weather (or a blend mid-handoff)
  local def = Types.get(State.id)
  local defTo = State.softTo and Types.get(State.softTo) or nil
  local blendU = 0
  if defTo and State.softDur and State.softDur > 0 then
    if Synoptic and Synoptic.update then
      -- Internal hot-path module: call directly. A pcall here plus one pcall per
      -- channel made the transition planner needlessly expensive on low-end
      -- devices; the optional-module guard already supplies the fallback.
      Synoptic.update(dt,State.id,State.softTo,State.softT,State.softDur)
    end
    blendU = math.min(1, math.max(0, (State.softT or 0) / State.softDur))
    -- Legacy fallback / diagnostics still expose a smooth scalar; individual
    -- channels below use the staged synoptic curves when available.
    blendU = blendU * blendU * (3 - 2 * blendU)
  end
  local tuning = Config.tuningFor(def.id)
  local menuIntensity = Settings.intensity()
  local tuningIntensity = tuning.intensity or 1
  local amount = menuIntensity * tuningIntensity
  local speed = tuning.speed or 1
  -- AUTO intensity multiplies on top, per FAMILY rather than globally, so
  -- the rain, the fog and the lightning breathe on unrelated rhythms
  -- instead of swelling together (which would read as the brightness
  -- being turned up and down).  Computed once per frame per family, not
  -- per channel: five sines a frame, not fifteen.
  local familyScale = nil
  if Settings.get("intensity") == "auto" then
    familyScale = FAMILY_SCALE
    for family in pairs(Settings.AUTO_FAMILIES) do
      familyScale[family] = Settings.autoScale(family, State.elapsed, Config)
    end
  end
  -- Menu dials are controls, not meteorological fronts. Keep natural weather
  -- transitions slow, but make an explicit strength edit visibly take effect
  -- within a fraction of a second. This avoids the old 3-10 second "setting did
  -- nothing" impression while preserving all normal onset/clearing curves.
  -- Settings increments its global revision for every key edit. Keep the
  -- per-key fallback for providers without the revision pair.
  local rev=Settings._keyRevision and Settings.optionRevision and Settings.optionRevision()
  if rev==nil or rev~=lastControlRevision then
    lastControlRevision=rev
    for _,k in ipairs(CONTROL_KEYS) do
      local r=Settings.keyRevision and Settings.keyRevision(k) or 0
      if r~=(State._controlRevisions[k] or 0) then State._controlRevisions[k]=r;State._controlResponse=.75 end
    end
  end
  local controlFast=(State._controlResponse or 0)>0
  if controlFast then State._controlResponse=math.max(0,(State._controlResponse or 0)-(tonumber(dt) or 0)) end
  local weatherFast=(State._manualWeatherResponse or 0)>0
  if weatherFast then State._manualWeatherResponse=math.max(0,(State._manualWeatherResponse or 0)-(tonumber(dt) or 0)) end
  local tauScale = math.max(0.05, (Config.get().transitionSeconds or 3.2) / 3.2)
  if State._gentleIntro and State._gentleIntro > 0 then
    State._gentleIntro = State._gentleIntro - (tonumber(dt) or 0)
    if State._gentleIntro < 0 then State._gentleIntro = 0 end
    -- Slower approach during intro so weather builds in instead of popping
    tauScale = tauScale * 1.85
  end

  -- These menu controls are frame constants. 8.1.23 re-read all of them for
  -- every amount channel (and WIND again for gust), creating avoidable Lua
  -- dispatch in the hottest weather loop. Read once; the numerical targets are
  -- identical because settings cannot mutate in the middle of this update.
  local activeId,targetId=State.id,State.softTo
  local sourceFog=State.isFogWeather(activeId)
  local targetFog=targetId and State.isFogWeather(targetId) or false
  local sandId=(targetId=="SANDSTORM" and "SANDSTORM") or (activeId=="SANDSTORM" and "SANDSTORM") or nil
  local dustId=(targetId=="DUSTSTORM" and "DUSTSTORM") or (activeId=="DUSTSTORM" and "DUSTSTORM") or nil
  local sandMul=sandId and Settings.sandIntensity and (Settings.sandIntensity() or 1) or 1
  local dustMul=dustId and Settings.dustIntensity and (Settings.dustIntensity() or 1) or 1
  local fogMul=Settings.fogIntensity and (Settings.fogIntensity() or 1) or 1
  if Settings.fogOff and Settings.fogOff() then fogMul=0 end
  local rainMul=Settings.rainIntensity and (Settings.rainIntensity() or 1) or 1
  if Settings.rainOff and Settings.rainOff() then rainMul=0 end
  local snowMul=Settings.snowIntensity and (Settings.snowIntensity() or 1) or 1
  if Settings.snowOff and Settings.snowOff() then snowMul=0 end
  local windMul=Settings.windIntensity and (Settings.windIntensity() or 1) or 1
  local darknessMul=Settings.stormDarknessScale and (Settings.stormDarknessScale() or 1) or 1
  local section=State.passage551() or State.passage552()
  local naturalFront=State.pinnedBy=="front_physical" and not State._wasIndoors
    and not controlFast and not weatherFast and not State.visualTo

  for _, key in ipairs(Types.channels) do
    -- INTENSITY scales the TARGET, not the drawn result, so turning it
    -- down makes a storm genuinely lighter rather than making a full storm
    -- transparent -- and channels that are not amounts (fall speed, lean
    -- angle, strikes per minute) are left alone by it.
    local goal = Types.channel(def, key)
    if section and section.dryWindOnly and key=="gust" and State.directorAllows("wind") then
      goal=Types.channel(Types.get(section.weather or "DRAGONSTORM"),key)
    end
    if defTo and blendU > 0 then
      local goalB = Types.channel(defTo, key)
      if Synoptic and Synoptic.active and Synoptic.active() and Synoptic.goal then
        local v=Synoptic.goal(key,goal,goalB)
        if tonumber(v) then goal=tonumber(v) else goal=goal+(goalB-goal)*blendU end
      else
        -- Compatibility fallback for hosts that omit SynopticTransition.
        local u = blendU
        local outW = 1.0 - (u * u)
        local inW = u * (2.0 - u)
        if inW > 1 then inW = 1 end
        if outW < 0 then outW = 0 end
        local mixed = goal * outW + goalB * inW
        if AMOUNT[key] then
          local floor = math.max(goal * outW, goalB * inW)
          goal = math.max(mixed, floor)
        else
          goal = mixed
        end
      end
    end
    local family = familyScale and Settings.CHANNEL_FAMILY[key]
    if AMOUNT[key] then
      local autoFamily = family and familyScale[family] or 1
      local scale = amount * autoFamily
      -- FOG INTENSITY is deliberately independent from the fixed SOFT/NORMAL/
      -- HEAVY INTENSITY row. Keep per-weather tuning, and keep the AUTO haze
      -- oscillator when INTENSITY=AUTO, but do not let the fixed global dial
      -- secretly thicken/thin fog or veil. This matches both the menu help and
      -- the 3D path, which already treated fog separately.
      if key == "fog" or key == "veil" then
        scale = tuningIntensity * autoFamily
      end
      -- During an AUTO/front handoff, family-specific menu dials follow both
      -- ends of the transition. The ids and menu multipliers were cached once
      -- above because they are invariant across every channel in this frame.
      if key == "rain" then
        -- RAIN INTENSITY changes density/count only. rainSpeed/rainLen/rainAngle
        -- are separate channels and deliberately never read this multiplier.
        if rainMul <= 0 then goal = 0
        else goal = math.min(6.0, goal * scale * rainMul) end
      elseif key == "snow" then
        -- Dedicated SNOW INTENSITY is a true percentage multiplier and stacks
        -- with global INTENSITY/AUTO. Do not use the old generic 2.0 cap: the
        -- authored Snow/Blizzard/Thundersnow catalogue legitimately exceeds 2.
        if snowMul <= 0 then goal = 0
        else goal = math.min(45.0, goal * scale * snowMul) end
      elseif key == "sand" then
        -- SAND INTENSITY / DUST INTENSITY scale particles; cap unchanged (2.0).
        if sandId then
          if sandMul <= 0 then goal = 0
          else goal = math.min(2.0, goal * scale * sandMul) end
        elseif dustId then
          if dustMul <= 0 then goal = 0
          else goal = math.min(2.0, goal * scale * dustMul) end
        else
          goal = math.min(2.0, goal * scale)
        end
      elseif key == "fog" or key == "veil" then
        -- Fog-family: FOG INTENSITY. Sand/dust: haze scaled by sand/dust + fog dials.
        -- Caps unchanged (20.0 max).
        if sourceFog or targetFog then
          if fogMul <= 0 then goal = 0
          else goal = math.min(20.0, goal * scale * fogMul) end
        elseif sandId then
          -- Haze toward 25% visibility at 500% (sandHaze 0..0.75 → strong fog).
          local haze = 0
          if Settings.sandHaze then haze = Settings.sandHaze() or 0 end
          if sandMul <= 0 or haze <= 0 then goal = 0
          else
            local m = (0.4 + haze * 12.0) * (fogMul > 0 and math.max(0.25, fogMul) or 1)
            goal = math.min(20.0, goal * scale * m)
          end
        elseif dustId then
          local haze = 0
          if Settings.dustHaze then haze = Settings.dustHaze() or 0 end
          if dustMul <= 0 or haze <= 0 then goal = 0
          else
            local m = (0.4 + haze * 12.0) * (fogMul > 0 and math.max(0.25, fogMul) or 1)
            goal = math.min(20.0, goal * scale * m)
          end
        else
          -- No fog-family weather at either end: preserve the historical
          -- no-screen-haze contract.  Incoming/outgoing fog is handled above.
          goal = 0
        end
      elseif key == "dim" then
        if sandId or dustId then
          -- Sand/dust must not darken the screen; visibility is haze/blur only.
          goal = 0
        else
          goal = math.min(2.0, goal * scale * darknessMul)
        end
      else
        goal = math.min(2.0, goal * scale)
      end
    elseif key == "rainSpeed" or key == "snowSpeed" or key == "fogSpeed" then
      goal = goal * speed
    elseif key == "gust" then
      -- Wind intensity scales the physical gust authority, not simulation time.
      goal = math.min(3.0, goal * windMul)
    elseif family then
      -- `strike` is a RATE, not an amount, so it is not scaled by
      -- INTENSITY -- but it is exactly the thing that should cluster and
      -- go quiet under AUTO, so the family multiplier reaches it here.
      goal = goal * familyScale[family]
    end
    -- Physical front footprint: only amplitudes fade toward the storm edge.
    -- Kinematic channels (fall speed/angle/length/drift) keep authored values,
    -- so walking into a fringe changes amount/intensity, never particle speed.
    if State.pinnedBy=="front_physical" and SPATIAL_AMPLITUDE[key] then
      local owner=FRONT_OWNER_BY_CHANNEL[key]
      local owns=(not owner) or State.directorAllows(owner)
      if key=="strike" and not owns then
        -- Lightning OFF means no new front-owned electrical authority. The
        -- scheduler also has a hard admission gate, so an eased prior value can
        -- decay without producing a fresh strike.
        goal=0
      elseif owns then
        local flux=section and section[sectionFlux551[key]]
        goal=goal*(flux or math.max(0,math.min(1,tonumber(State._spatialStrength) or 1)))
      end
    end
    -- Both flat and voxel presentation consume these same live channel values.
    -- For manual selections, the target itself follows the sky/cloud clock;
    -- the filter merely follows that ramp without introducing a second,
    -- unrelated multi-second rain/snow delay or a first-frame particle jump.
    if State.visualTo and State._visualHandoff.active then
      local q=State._visualHandoff
      local u=(key=="strike") and q.stormU
        or ((key=="dim" or key=="cool" or key=="warm" or key=="glare"
             or key=="fog" or key=="veil") and q.atmosU or q.precipU)
      local original=State._visualChannelFrom[key] or 0
      goal=original+(goal-original)*u
    end
    local tau = (TAU[key] or TAU_DEFAULT) * tauScale
    if State.visualTo then tau=math.min(.30,tau) end
    if controlFast and (AMOUNT[key] or key=="gust") then tau=math.min(tau,0.12) end
    -- The player's selection starts promptly, never at full intensity on the
    -- first rendered frame. A 0.14-second fast path previously jumped straight
    -- to full rain/snow/darkness while the sky had yet to change. Use the same
    -- bounded transition window for ALL weather channels, including strike.
    if weatherFast and (AMOUNT[key] or key=="strike" or key=="gust" or key=="rainSpeed" or key=="rainLen" or key=="rainAngle") then
      tau=math.min(.30,tau)
    end
    if naturalFront and FRONT_AIR_IN[key] and
       not ((key=="fog" or key=="veil") and fogMul<=0 or key=="dim" and darknessMul<=0) then
      local timing=goal<(State.ch[key] or 0) and FRONT_AIR_OUT or FRONT_AIR_IN
      tau=timing[key]*tauScale
    elseif goal <= 0.0001 and TAU_CLEAR_OUT[key] and not State.softTo and not weatherFast then
      tau = TAU_CLEAR_OUT[key] * tauScale
    end
    State.ch[key] = ease(State.ch[key] or 0, goal, dt, tau)
  end
  State.dirty = true
end

-- ------- persistence

function State.persist()
  -- In-game benchmark phases temporarily force weather for repeatable timing.
  -- They must never leak that synthetic weather into the player's save.
  if State._suppressPersist then return end
  if frontSpaceReady and frontWorldSpace and frontWorldSpace.persist then
    pcall(frontWorldSpace.persist,lastOutdoorMap,lastOutdoorX,lastOutdoorZ)
  end
  pcall(function()
    local pop=V.require("AmbientPopulation559")
    local air=V.peek and V.peek("CloudArchitecture")
    if air and not State._deferredAirMass then return air.persistAmbient569(pop) end
    return pop.persist()
  end)
  -- save.writing may run while the Director still points at a previous
  -- slot. An empty destination is not permission to import that forecast.
  if frontPersistenceRestored then
    if Fronts and Fronts.persist then Fronts.persist() end
    if StormCells and StormCells.persist then StormCells.persist() end
  end
  local ok = pcall(function()
    mod.save:set("id", State.id)
    mod.save:set("left", math.floor(State.left or 0))
    mod.save:set("softFrom", State.softFrom or "")
    mod.save:set("softTo", State.softTo or "")
    mod.save:set("softT", tonumber(State.softT) or 0)
    mod.save:set("softDur", tonumber(State.softDur) or 0)
    mod.save:set("cycleIndex", tonumber(State.cycleIndex) or 0)
    mod.save:set("battleCarry", State._battleCarry and 1 or 0)
  end)
  if not ok then
    -- A save bucket that will not take a write is not worth a crash inside
    -- a render tick; the weather simply will not survive the session.
    mod.log:warn("could not write weather state to the mod save")
  end
end

function State.restore()
  local engine=V.peek and V.peek("EngineRuntime")
  if engine and engine.onWorldChanged then engine.onWorldChanged() end
  pcall(function() V.require("AmbientPopulation559").restore() end)
  State._deferredAirMass=true
  if Settings.frontStyleEnabled and Settings.frontStyleEnabled() then
    local ok=pcall(function() V.require("CloudArchitecture").restoreAmbient569() end)
    if ok then State._deferredAirMass=nil end
  else
    local air=V.peek and V.peek("CloudArchitecture")
    if air and air.reset then air.reset() end
  end
  -- S30: save.loaded may replace the loader's mod.save bucket inside the same
  -- process. The next genuine Fronts frame must restore this NEW world, not
  -- trust a completion flag left by the previous save/title state.
  frontPersistenceRestored=false
  frontSpaceReady=false
  lastOutdoorMap,lastOutdoorX,lastOutdoorZ=nil,nil,nil
  State._lastOutdoorMapId=nil
  -- Position conversion precedes the first climate pass in all styles.
  -- Rebase the lightweight chart now, leaving Director startup deferred.
  pcall(restoreObserverSpace)
  State._frontRuntimeActive=false
  State._weatherLifetimeScale=nil
  State._directorDecision=nil
  State._cellWeather,State._cellCloudWeather,State._cellAmbient=nil,nil,nil
  State._frontLocalWeather=Types.DEFAULT
  State._spatialStrength,State._spatialCloud=1,1
  if WeatherDirector and WeatherDirector.reset then WeatherDirector.reset() end
  if StormCells and StormCells.reset then StormCells.reset() end
  -- Always clear process-local transition state first. Loading a different save
  -- must never inherit the previous world's half-finished front.
  State.softFrom, State.softTo = nil, nil
  State.softT, State.softDur = 0, 0
  State.visualFrom,State.visualTo=nil,nil
  State.visualT,State.visualDur=0,0
  State._visualHandoff.active=false
  State._manualWeatherResponse=0
  State.mapsTowardCommit = 0
  local hadSavedWeather = false
  local ok = pcall(function()
    local rawId = mod.save:get("id", nil)
    hadSavedWeather = type(rawId) == "string" and rawId ~= ""
    local id = hadSavedWeather and rawId or Types.DEFAULT
    local left = tonumber(mod.save:get("left", 0)) or 0
    State.id = Types.get(id).id       -- unknown ids degrade to CLEAR
    State.left = math.max(0, left)
    State.cycleIndex = math.max(0, math.floor(tonumber(mod.save:get("cycleIndex", State.cycleIndex or 0)) or 0))
    State._battleCarry = (tonumber(mod.save:get("battleCarry", 0)) or 0) ~= 0

    local sf = mod.save:get("softFrom", "")
    local st = mod.save:get("softTo", "")
    local tt = tonumber(mod.save:get("softT", 0)) or 0
    local td = tonumber(mod.save:get("softDur", 0)) or 0
    if type(sf)=="string" and type(st)=="string" and sf~="" and st~=""
        and Types.byId[sf] and Types.byId[st] and td>0 and tt>=0 and tt<td then
      State.softFrom, State.softTo = sf, st
      State.softT, State.softDur = math.min(tt,td), td
      -- The persisted discrete id is the source until the handoff commits.
      State.id = sf
    end
  end)
  if not ok then
    State.id = Types.DEFAULT
    State.left = 0
    State.softFrom, State.softTo = nil, nil
    State.softT, State.softDur = 0, 0
    hadSavedWeather = false
    State._battleCarry = false
  end
  State.overrideMap = nil
  if Synoptic and Synoptic.reset then Synoptic.reset() end
  if State.softTo and Synoptic and Synoptic.begin then
    pcall(function()
      Synoptic.begin(State.softFrom,State.softTo,Config.get().transitionSeconds or 3.2)
      if Synoptic.update then Synoptic.update(0,State.softFrom,State.softTo,State.softT,State.softDur) end
    end)
  end
  -- V90: do not restore Front persistence from the save-created/save-loaded
  -- callback. At that point some hosts have not yet published persisted mod
  -- options, so weatherStyle() can still report the schema default (front3d)
  -- and instantiate the entire high tier on a real 2D/3D cold boot. The first
  -- actual Fronts runtime frame calls ensureFrontModules(true), which restores
  -- exactly once after the live player style is authoritative.

  -- Start on exactly what the player set:
  --   ALWAYS / config.force → that weather, snapped now
  --   saved AUTO/CYCLE → resume the saved spell/transition
  --   brand-new AUTO world → roll on first outdoor tick
  local forced = nil
  local directorStyle = Settings.frontStyleEnabled and Settings.frontStyleEnabled() or false
  pcall(function()
    local cfg = Config.get()
    if (not directorStyle) and cfg and cfg.force then forced = cfg.force end
  end)
  if not forced and Settings.alwaysWeather then
    forced = Settings.alwaysWeather()
  end
  if forced and Types.get(forced) then
    State.id = Types.get(forced).id
    State._battleCarry = false
    State.pinnedBy = ((not directorStyle) and Config.get() and Config.get().force) and "force" or "always"
    State.left = 0
    State.softFrom, State.softTo = nil, nil
    State.softT, State.softDur = 0, 0
    State._sessionStart = false
  else
    State._sessionStart = not hadSavedWeather
  end

  -- Store intended weather id, but do NOT paint the sky until we know the
  -- player is outdoors. Loading in a cave/building must start with no weather.
  State.settle()
  for _, key in ipairs(Types.channels) do
    State.ch[key] = 0
  end
  State._needOutdoorStart = true
  State._bootSnapFog = true
  State.dirty = true
end

-- ------- for the debug row and the battle layer

function State.describe()
  local def = State.current()
  local rung = State.LEVEL_IDS[(State.level or 0) + 1]
  if rung == false then
    -- Say WHY nothing is happening.  A config with `force` set and the
    -- OPTIONS row on OFF is the single most confusing state this mod can
    -- be in, and a readout that just says "OFF" makes the player hunt for
    -- a bug that is one menu row away.
    if Config.get().force then return "OFF (force ignored - row is OFF)" end
    return "OFF (row is OFF)"
  end
  if State.pinnedBy == "front_physical" then
    local dd=(WeatherDirector and WeatherDirector.describe and WeatherDirector.describe()) or nil
    local fd=(Fronts and Fronts.describe and Fronts.describe(State.lastMapId)) or "inactive"
    if dd then return ("FRONT %s | DIR %s"):format(fd,dd) end
    return ("FRONT %s"):format(fd)
  end
  if State.pinnedBy == "auto" or State.pinnedBy == "cycle" then
    return ("%s %s %ds"):format(State.pinnedBy:upper(), def.label,
      math.floor(State.left or 0))
  end
  return ("%s %s"):format(State.pinnedBy:upper(), def.label)
end

return State
