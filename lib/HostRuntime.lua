-- HostRuntime — one generation/edition authority for Gen1Recomp (Gen 1/2/3).
--
-- Engine modules are resolved at CALL time. Gen2Recomped can install edition-
-- specific proxies during boot; caching GameVersion at file scope can therefore
-- freeze the Red implementation before Gold/Silver/Crystal has finished loading.
local V = ...

local Host = {}

local SUPPORTED = {
  red = 1, blue = 1, yellow = 1,
  gold = 2, silver = 2, crystal = 2,
  firered = 3,
}

local function gameVersion()
  local ok, GV = pcall(require, "src.core.GameVersion")
  if ok and type(GV) == "table" then return GV end
  return nil
end

local function normalize(id)
  if type(id) ~= "string" then return nil end
  id = id:lower():gsub("pokemon%s*", ""):gsub("[^%w]", "")
  if id == "red" or id == "blue" or id == "yellow"
      or id == "gold" or id == "silver" or id == "crystal"
      or id == "firered" then
    return id
  end
  return nil
end

function Host.versionId()
  local GV = gameVersion()
  if GV then
    local id
    if type(GV.get) == "function" then
      local ok, value = pcall(GV.get)
      if ok then id = normalize(value) end
    end
    if not id then id = normalize(GV.current) end
    if id then return id end
  end

  -- Fallback only for engine variants that do not expose GameVersion yet.
  local mod = V and V.mod
  local candidates = {
    mod and mod.game and mod.game.version,
    mod and mod.game and mod.game.id,
    mod and mod.context and mod.context.version,
  }
  for _, value in ipairs(candidates) do
    local id = normalize(value)
    if id then return id end
  end
  return nil
end

function Host.generation()
  local GV = gameVersion()
  if GV and type(GV.generation) == "function" then
    local ok, value = pcall(GV.generation)
    if ok and tonumber(value) then return tonumber(value) end
  end
  local id = Host.versionId()
  return SUPPORTED[id] or 1
end

-- "all" in manifest.json resolves to the games installed in that host:
-- older Gen1Recomp releases know Gen1+Gen2, newer releases also know FireRed.
-- Reject any future/unknown game before registering Weather FX hooks rather
-- than interpreting that host's new generation as a Gen1 fallback.
function Host.supportsRunningEdition()
  local GV = gameVersion()
  if GV and type(GV.get) == "function" then
    local ok, raw = pcall(GV.get)
    if ok and type(raw) == "string" and raw ~= "" then
      return Host.supportsEdition(raw), raw
    end
  end
  local id = Host.versionId()
  -- Hosts which have not exposed an edition yet keep their existing deferred
  -- discovery behavior; a *known* unsupported edition may never enter.
  return id == nil or Host.supportsEdition(id), id
end

function Host.isGen1() return Host.generation() == 1 end
function Host.isGen2() return Host.generation() == 2 end
function Host.isGen3() return Host.generation() == 3 end

function Host.supportsEdition(id)
  id = normalize(id)
  return id ~= nil and SUPPORTED[id] ~= nil
end

function Host.supportedEditions()
  return { "red", "blue", "yellow", "gold", "silver", "crystal", "firered" }
end

-- Gen2Recomped has a native Gen-2 Weather module. Its battle field uses
-- RAIN/SUN/SANDSTORM/HAIL and already owns the cartridge-accurate modifiers,
-- upkeep, Thunder/Solar Beam interactions, etc. Weather FX must draw those
-- conditions, but must not multiply their mechanics a second time.
function Host.nativeGen2BattleWeather()
  if not Host.isGen2() then return false end

  -- Gen1Recomp 0.2.59's Gen2 path does not expose the old
  -- `src.battle.Weather` facade.  Its cartridge-faithful weather lives on
  -- `src.battle.gen2.Battle` (`battle.weather` + `weatherTurns`) instead.
  -- Detect that real model first, while retaining the facade probe for older
  -- Gen2Recomped hosts.
  local okBattle, Battle2 = pcall(require, "src.battle.gen2.Battle")
  if okBattle and type(Battle2) == "table" then return true end

  local ok, W = pcall(require, "src.battle.Weather")
  return ok and type(W) == "table"
      and type(W.current) == "function"
      and type(W.applyModifier) == "function"
end

-- Cartridge Gen 2 owns Rain, Sun and Sandstorm.  Hail did not exist until
-- Gen 3, so Weather FX must retain ownership of its Hail mechanics when
-- running Gold/Silver/Crystal even though the host owns the three native
-- conditions above.
function Host.nativeGen2WeatherOwns(weather)
  if not Host.nativeGen2BattleWeather() then return false end
  local w = tostring(weather or ""):lower()
  return w == "rain" or w == "sun" or w == "sandstorm"
end

-- FireRed's Gen3 runtime is a separate engine. Its native field weather is
-- src.core.game3.weather, NOT src.battle.Weather or Gen2's battle model. These
-- are read-only accessors; Weather FX never rewrites the cartridge's flags.
function Host.nativeGen3FieldWeather()
  if not Host.isGen3() then return nil end
  local ok, W = pcall(require, "src.core.game3.weather")
  if not ok or type(W) ~= "table" or type(W.get) ~= "function" then return nil end
  local got, id = pcall(W.get)
  if not got then return nil end
  return tonumber(id)
end

-- Resolve *named native enum constants* rather than guessing from integer
-- IDs. Gen1Recomp 0.3.20 exposes retail field-weather IDs 0..15; the older
-- five-slot Gen3 compatibility contract used another numbering. A numeric
-- table shared between them rendered SUNNY_CLOUDS as rain and RAIN as fog.
-- Read only: Game3 retains full control over setweather/doweather/field flags.
local GEN3_FIELD_NAMED = {
  {"SUNNY_CLOUDS", "CLEAR"}, {"SUNNY", "SUNNY"},
  {"RAIN", "RAIN_LIGHT"}, {"SNOW", "SNOW_LIGHT"},
  {"RAIN_THUNDERSTORM", "STORM"},
  {"FOG_HORIZONTAL", "FOG"}, {"VOLCANIC_ASH", "ASHFALL"},
  {"SANDSTORM", "SANDSTORM"}, {"FOG_DIAGONAL", "FOG"},
  {"UNDERWATER", "CLEAR"}, {"SHADE", "CLEAR"},
  {"DROUGHT", "HEATWAVE"}, {"DOWNPOUR", "RAIN_HEAVY"},
  {"UNDERWATER_BUBBLES", "CLEAR"}, {"ABNORMAL", "CLEAR"},
}
local GEN3_FIELD_LEGACY = {
  [1] = "RAIN_LIGHT", [2] = "ASHFALL", [3] = "FOG",
  [4] = "SANDSTORM", [5] = "SUNNY",
}
function Host.nativeGen3FieldPreset()
  if not Host.isGen3() then return nil end
  local ok, W = pcall(require, "src.core.game3.weather")
  if not ok or type(W) ~= "table" or type(W.get) ~= "function" then return nil end
  local okId, id = pcall(W.get)
  id = okId and tonumber(id) or nil
  if not id or id == (tonumber(W.NONE) or 0) then return nil end
  -- A named enum is authoritative; never fall back to legacy numeric IDs
  -- for an unknown value on a newer host (which would make rain from clear).
  if type(W.RAIN) == "number" and type(W.VOLCANIC_ASH) == "number" then
    for _, row in ipairs(GEN3_FIELD_NAMED) do
      if type(W[row[1]]) == "number" and id == W[row[1]] then
        return row[2]
      end
    end
    -- Unknown nonzero weather is at least *not* guessed to be rain/snow.
    return "CLEAR"
  end
  -- Older Game3 host shims exposed get() without the retail enum constants.
  return GEN3_FIELD_LEGACY[id]
end

function Host.nativeGen3BattleWeather()
  if not Host.isGen3() then return false end
  local ok, B = pcall(require, "src.core.game3.battle.init")
  return ok and type(B) == "table" and type(B.isActive) == "function"
      and type(B.getState) == "function"
end

function Host.nativeGen3WeatherOwns(weather)
  if not Host.isGen3() then return false end
  local w = tostring(weather or ""):upper()
  -- All four are cartridge-native in Gen 3; especially HAIL, which was
  -- Weather FX-owned on Gen 2 and must never receive duplicate mechanics.
  return w == "RAIN" or w == "RAINY" or w == "SUN" or w == "SUNNY"
      or w == "SANDSTORM" or w == "HAIL"
end

return Host
