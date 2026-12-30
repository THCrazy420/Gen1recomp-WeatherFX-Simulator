-- WEATHER AUDIO.
--
-- A looping bed per weather family, cross-faded when the weather turns,
-- with the volume following the eased channel so a storm swells as it
-- arrives rather than snapping on -- and a thunder one-shot fired from the
-- strike scheduler so the crack lands with the flash.
--
-- =====================================================================
-- WHAT IS AND IS NOT COVERED, STATED UP FRONT
-- =====================================================================
--
-- The looping precipitation BEDS are rain/storm recordings, so only weather
-- that actually contains rain is assigned one.  Wind is a separate layer and
-- gives gust-heavy snow, sand, ash and strong-wind weather an appropriate
-- voice without pretending rain is falling.  Thunder is a third, independent
-- one-shot layer. Quiet weather such as fog/light snow can remain silent.
--
-- =====================================================================
-- WHY love.audio DIRECTLY
-- =====================================================================
--
-- The engine's audio registry is built around the game's own music and
-- cries -- tracks it owns, selected through `music.select` and mixed at
-- the engine's volume.  A weather bed is neither: it plays UNDER whatever
-- music is running, follows a channel value rather than a track change,
-- and has to duck and swell continuously.  Driving `love.audio` directly
-- keeps that entirely inside this mod, where it can be switched off
-- without touching anything the engine mixes.
--
-- The cost is that the engine's own volume slider does not reach it, so
-- this carries its own -- `WEATHER SFX` in the mod manager, OFF included.
--
-- =====================================================================
-- CROSS-FADE, NOT SWAP
-- =====================================================================
--
-- Two slots, never one.  A weather change fades the outgoing bed down
-- while the incoming one comes up, over the same seconds the visual
-- transition takes, so the ear and the eye agree about when the storm
-- arrived.  Swapping the source instead would produce a click and a
-- discontinuity exactly at the moment the player is looking up.

local V = ...
local mod = V.mod
local Types = V.require("Types")
local Config = V.require("Config")
local Settings = V.require("Settings")
local Scene = V.require("Scene")
local State = V.require("WeatherState")
local Lightning = V.require("Lightning")
local Legendary = V.require("Legendary")
local WindEngineCached = false
local WeatherDirectorCached = false
local DistantWeatherCached = false
local function distantWeather()
  if DistantWeatherCached then return DistantWeatherCached end
  local ok,m=pcall(V.require,"DistantWeather")
  if ok and m then DistantWeatherCached=m;return m end
  return nil
end
local function windEngine()
  if WindEngineCached then return WindEngineCached end
  local ok, m = pcall(V.require, "WindEngine")
  if ok and m then WindEngineCached = m; return m end
  return nil
end
local function weatherDirector()
  if WeatherDirectorCached then return WeatherDirectorCached end
  local ok,m=pcall(V.require,"WeatherDirector")
  if ok and m then WeatherDirectorCached=m;return m end
  return nil
end

local Audio = {detail715={level=0}}
local mono715={thunder_clap="wx_thunder_clap",thunder_roll="wx_thunder_roll",thunder_zapdos="wx_thunder_zapdos"}
local masterLevels715={low=.4,medium=.7,high=1,off=0}

Audio.DIR = "assets/sounds/"

-- Which bed a weather uses, and how loud at full channel.  `nil` means
-- silent, which is most of the catalogue and is a decision rather than a
-- gap -- see the header.
--
-- Chosen by the weather's own id so the mapping is readable, with a
-- channel-driven fallback for anything unlisted (a new rain type gets rain
-- without being named here).
Audio.BEDS = {
  RAIN_LIGHT  = { file = "rain",        gain = 0.55 },
  RAIN        = { file = "rain",        gain = 0.55 },
  RAIN_HEAVY  = { file = "rain_heavy",  gain = 0.75 },
  HEAVY_RAIN  = { file = "heavy_storm", gain = 0.95 },
  STORM       = { file = "storm",       gain = 0.85 },
  -- GALE has no electrical activity. Use rain-only bed + the separate
  -- WindEngine layer so a loop with thunder texture can never imply lightning.
  GALE        = { file = "rain_heavy",  gain = 0.70 },
  -- 8.5.6: user-supplied hail/rain recording is the authored SLEET bed for
  -- direct 2D/3D weather. The old rain loop remains an explicit fallback and
  -- is also retained in the Fronts Director pool.
  SLEET       = { file = "sleet_hail_rain", gain = 0.58, fallback = { "rain" }, stream = true },
  -- Hail previously had no dedicated bed. A long hail recording now carries
  -- the pellet impact texture; stream it so the 94 s source is never decoded
  -- into a large permanent PCM buffer.
  HAIL        = { file = "hail_loop",       gain = 0.72, fallback = { "rain_heavy", "rain" }, stream = true },
  PRIMAL_RAIN = { file = "heavy_storm", gain = 1.0 },
  PSYSTORM    = { file = "storm",       gain = 0.65 },
  DRAGONSTORM = { file = "storm",       gain = 0.8 },
  FREEZING_RAIN = { file = "rain_heavy", gain = 0.60 },
  VERDANT_RAIN = { file = "rain", gain = 0.45 },
  -- THUNDERSNOW: EXPLICITLY NO BED.
  --
  -- `false` means "this weather is deliberately silent", as distinct from nil,
  -- which means "unlisted, work it out from the channels".
  --
  -- It used to be the `storm` bed, which is a RAIN recording. Nothing falls as
  -- rain in a thundersnow -- the catalogue entry is snow-only -- so the bed was
  -- describing weather that is not happening. It went unnoticed while a
  -- separate bug stopped the bed a frame after it started; fixing that in
  -- 4.30.28 made it audible and it sounded like rain.
  --
  -- Wind, spindrift and independent thunder still follow their own channels.
  THUNDERSNOW = false,
  -- Clear / non-rain: no bed (wind layer may still run from gust)
  CLEAR       = nil,
  SUNNY       = nil,
  FOG         = nil,
  MIST        = nil,
}

Audio.THUNDER = { "thunder_clap", "thunder_roll" }

-- THUNDER FOR WEATHERS WITH NO RAIN IN THEM.
--
-- `thunder_roll` is a SIXTY SECOND sample -- 1.88 MB against thunder_clap's
-- 224 KB, and longer than the rain beds themselves. It is a sustained rumble
-- with storm ambience under it, which is fine layered over a rain bed and is
-- indistinguishable from rain when there is no bed beneath it.
--
-- It is picked at random, so on THUNDERSNOW the first strike might be a clap
-- and the second a roll -- and from that point a minute of rain-like noise is
-- playing. That is "the second thunderclap starts the rain sounds", and it is
-- also why it sounded like it came back "after about a minute": that is the
-- sample looping round on a later strike.
--
-- One-shots are deliberately not stopped by the bed logic (4.30.28, so a clap
-- is never cut mid-sound), which is what lets it run its full length.
--
-- So: dry-thunder weathers get the short clap only.
Audio.THUNDER_DRY = { "thunder_clap" }

-- THUNDER EVENT / VOICE POLICY ------------------------------------------
--
-- Every visible world-space bolt gets its own thunder event.  The visual
-- scheduler may create one event containing several independent 3D bolts; the
-- voxel renderer publishes every bolt distance onto Lightning and Audio waits
-- briefly for that real geometry before scheduling sound.  In 2D, where no
-- world-space distance exists, Audio falls back to one plausible distant event.
--
-- Thunder propagation uses the speed of sound rather than an arbitrary audio
-- cooldown.  Existing one-shots are independent Sources and may overlap; a new
-- bolt never has to wait for the previous file to finish.
Audio.THUNDER_MIX = {
  maxVoices = 48,       -- safety ceiling; PSYSTORM averages well below this
  maxRolls = 1,         -- never stack multiple minute-long ambient rolls
  denseRate = 16.0,     -- dense bursts reserve the single roll for a delayed body
  speedOfSound = 343.0, -- world units/second (WorldLightning ranges behave as m)
  maxDelay = 6.0,
  fallbackGrace = 0.12, -- allow the 3D draw pass one frame to publish distances
  fallbackDistance = 320.0,
  nearDistance = 90.0,
  farDistance = 1200.0,
  farGain = 0.25,       -- distant thunder remains audible but clearly far away
  ordinaryToneNear = 140.0,
  ordinaryToneFar = 1200.0,
  ordinaryFarHighGain = 0.12,
  ordinaryFarPitch = 0.76,

  -- PSYSTORM needs a different acoustic shape from an ordinary thunderstorm.
  -- A multi-bolt psychic burst played as several identical full-pitch clap
  -- transients sounds like gunfire.  Keep one softened electrical crack for the
  -- nearest bolt, turn the remaining bolts into darker/lower thunder bodies,
  -- and add one delayed low rumble to give the burst weight and decay.
  psychicCrackGain = 0.88,
  psychicBoomGain = 0.68,
  psychicRumbleGain = 0.48,
  psychicCrackPitchMin = 0.84,
  psychicCrackPitchMax = 0.93,
  psychicBoomPitchMin = 0.68,
  psychicBoomPitchMax = 0.79,
  psychicRumblePitchMin = 0.58,
  psychicRumblePitchMax = 0.66,
  psychicCrackHighGain = 0.40,
  psychicBoomHighGain = 0.22,
  psychicRumbleHighGain = 0.12,
  psychicSecondaryStaggerMin = 0.035,
  psychicSecondaryStaggerMax = 0.105,
  psychicRumbleDelayMin = 0.16,
  psychicRumbleDelayMax = 0.28,

  -- Distance changes timbre, not just volume. Past this range the sharp
  -- electrical crack is physically filtered away and replaced by a broad low
  -- boom plus a delayed rolling body. This is the key anti-gunfire behavior.
  psychicFarStart = 420.0,
  psychicFarFull = 900.0,
  psychicFarBoomGain = 0.78,
  psychicFarBoomPitchMin = 0.50,
  psychicFarBoomPitchMax = 0.64,
  psychicFarBoomHighGain = 0.055,
  psychicFarTailGain = 0.52,
  psychicFarTailPitchMin = 0.40,
  psychicFarTailPitchMax = 0.53,
  psychicFarTailHighGain = 0.035,
  psychicFarTailDelayMin = 0.26,
  psychicFarTailDelayMax = 0.62,
}
Audio._audioClock = 0
Audio._lastThunderAt = -1e9 -- retained for old save/debug compatibility only
Audio._lastStrikeSerial = 0
Audio._oneshots = {}
Audio._oneshotMeta = setmetatable({}, { __mode = "k" })
Audio._pendingStrikeEvents = {}
Audio._scheduledThunder = {}
Audio._psychicBoltCounter = 0 -- 3/8 of PSYSTORM bolts audible (25% fewer than previous every second)
Audio.THUNDER_DURATION = {
  thunder_clap = 6.8,
  thunder_roll = 8.45,
  thunder_zapdos = 5.8,
}

local _AcousticModel=nil
local outside717={}
local room717={}

-- AcousticModel already applies an indoor gain for its non-mixer consumers.
-- Preserve the outdoor material/shelter mix at the door. Only contextGain
-- applies the user's indoor volume here. Blend back to live values as the
-- slower environmental sampler reacquires the outside air.
local function sampleAcoustics717(dt)
  if _AcousticModel==nil then
    local ok,m=pcall(V.require,"AcousticModel")
    _AcousticModel=(ok and m) or false
  end
  local q
  if _AcousticModel and _AcousticModel.peek then
    local ok,v=pcall(_AcousticModel.peek)
    if ok then q=v end
  end
  room717.model=q
  if not (q and q.rainGain and q.windGain and q.thunderGain) then
    room717.rain,room717.wind,room717.thunder=nil,nil,nil
    return
  end
  local inside=Scene.now.indoors or q.indoors
  if inside then
    outside717.hold=1
    room717.rain=outside717.rain or 1
    room717.wind=outside717.wind or 1
    room717.thunder=outside717.thunder or 1
  else
    local hold=math.max(0,(outside717.hold or 0)-dt*.35)
    outside717.hold=hold
    if hold==0 then
      outside717.rain,outside717.wind,outside717.thunder=q.rainGain,q.windGain,q.thunderGain
    end
    room717.rain=q.rainGain+hold*((outside717.rain or 1)-q.rainGain)
    room717.wind=q.windGain+hold*((outside717.wind or 1)-q.windGain)
    room717.thunder=q.thunderGain+hold*((outside717.thunder or 1)-q.thunderGain)
  end
end
local function acousticGain(kind)
  if room717[kind] then return room717[kind] end
  if _AcousticModel==nil then local ok,m=pcall(V.require,"AcousticModel"); _AcousticModel=(ok and m) or false end
  if _AcousticModel and _AcousticModel.gain then local ok,v=pcall(_AcousticModel.gain,kind); if ok then return tonumber(v) or 1 end end
  return 1
end

local function clamp01(v)
  v = tonumber(v) or 0
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

local function smooth01(v)
  v = clamp01(v)
  return v * v * (3 - 2 * v)
end

local function thunderDistanceDelay(distance)
  local mix = Audio.THUNDER_MIX or {}
  local d = math.max(0, tonumber(distance) or tonumber(mix.fallbackDistance) or 320)
  local speed = math.max(1, tonumber(mix.speedOfSound) or 343)
  return math.min(math.max(0, tonumber(mix.maxDelay) or 4), d / speed)
end
Audio.thunderDistanceDelay = thunderDistanceDelay

local function thunderDistanceGain(distance)
  local mix = Audio.THUNDER_MIX or {}
  local nearD = math.max(0, tonumber(mix.nearDistance) or 90)
  local farD = math.max(nearD + 1, tonumber(mix.farDistance) or 900)
  local farGain = math.max(0.05, math.min(1, tonumber(mix.farGain) or 0.55))
  local d = math.max(0, tonumber(distance) or tonumber(mix.fallbackDistance) or 320)
  local t = smooth01((d - nearD) / (farD - nearD))
  return 1 - (1 - farGain) * t
end
Audio.thunderDistanceGain = thunderDistanceGain

-- WIND IS ITS OWN LAYER, not another bed.
--
-- A bed is chosen -- a weather has one or it has none -- and the two slots
-- cross-fade between them.  Wind is not like that: a gale and a downpour
-- happen at once, and a blizzard is nothing BUT wind.  So it plays
-- alongside whatever bed is running, at a volume taken straight from the
-- `gust` channel, which means it swells and drops with the same oscillator
-- that leans the rain and drifts the snow.
--
-- This also gives most of the previously-silent weathers a voice without
-- misrepresenting them: a blizzard, a sandstorm, an ashfall and the strong
-- winds all carry gust, and wind is what they actually sound like.  Fog
-- has none and stays silent, which is correct -- fog is quiet.
Audio.WIND = { file = "wind", gain = 0.6 }
Audio.BLIZZARD_WIND = { file = "blizzard_wind", gain = 0.72, fallback = { "wind" }, stream = true }

-- Sandstorm is not one endlessly looping clip. Desert Wind 1 + 2 form a
-- sequenced pair: either can start, the next differs, and the next voice overlaps the outgoing one. Overall gain still
-- follows the live WindEngine envelope. At weak/front-edge wind we may allow a
-- genuine calm valley before the next recording; strong sandstorm wind stays
-- nearly continuous. The historical wind_desert MP3 is kept as fallback and is
-- byte-identical to the supplied Desert Wind 2 source.
Audio.SAND_WIND = {
  clips = {
    { file = "wind_desert_1", duration = 28.813, gain = 1.00 },
    { file = "wind_desert_2", duration = 32.392, gain = 1.00 },
  },
  fallback = { "wind_desert", "wind" },
  crossfadeMin = 1.25,
  crossfadeMax = 2.80,
  maxWeakLull = 4.80,
}

-- INDOOR ACOUSTICS -----------------------------------------------------
--
-- Lower volume alone sounds like the outdoor mix with the fader pulled down.
-- A building also removes high-frequency detail and softens transients, so
-- weather heard through walls/windows needs an occlusion filter. Love2D exposes
-- this through Source:setFilter on hosts with OpenAL EFX support. Some
-- Gen1Recomp/Love builds do not expose EFX, so every filter operation is
-- protected: unsupported hosts keep the existing volume attenuation instead of
-- losing weather audio entirely.
--
-- `highgain` is the amount of high-frequency energy that survives the low-pass
-- filter (1 = outdoor/unfiltered, smaller = more muffled). These are deliberately
-- different per layer: thunder loses the most sharp crack, wind loses hiss, and
-- rain keeps a little more texture so the player can still tell that it is raining.
Audio.INDOOR_ACOUSTICS = {
  transitionSeconds = 0.45,
  -- 8.1.52: walls should color the weather, not erase it. Rain is kept the
  -- brightest because its intelligibility lives heavily in the high-frequency
  -- texture; wind is darker; thunder keeps the strongest permitted muffling.
  rainHighGain = 0.55,
  windHighGain = 0.45,
  thunderHighGain = 0.40,
  minRetainedGain = 0.40, -- maximum building-only attenuation/muffling = 60%
}
Audio._indoorMix = 0
Audio._indoorState = nil
Audio._filterState = setmetatable({}, { __mode = "k" })
Audio._frameAudioCfg = nil
local function audioCfg()
  if Audio._frameAudioCfg then return Audio._frameAudioCfg end
  local c=Config.get(); return (c and c.audio) or {}
end
local function setVolumeIfChanged(src, owner, vol)
  if not (src and src.setVolume) then return end
  vol=math.max(0,math.min(1,tonumber(vol) or 0))
  local last=owner and owner._lastVolume
  if last==nil or (vol==0 and last~=0) or math.abs(last-vol)>=0.0015 then src:setVolume(vol); if owner then owner._lastVolume=vol end end
end
local function setPitchIfChanged(src, owner, pitch)
  if not (src and src.setPitch) then return end
  pitch=tonumber(pitch) or 1; local last=owner and owner._lastPitch
  if last==nil or math.abs(last-pitch)>=0.001 then src:setPitch(pitch); if owner then owner._lastPitch=pitch end end
end

local function indoorTarget()
  return (Scene.now and Scene.now.indoors) and 1 or 0
end

local function stepIndoorMix(dt)
  local target = indoorTarget()
  local cfg = audioCfg()
  local sec = tonumber(cfg.indoorTransition)
      or tonumber(Audio.INDOOR_ACOUSTICS.transitionSeconds) or 0.45
  sec = math.max(0.05, sec)
  local a = tonumber(Audio._indoorMix) or 0

  -- On the first audio frame, adopt the current room immediately. This avoids a
  -- save loaded inside a house briefly blasting the outdoor mix. After that,
  -- doorway/map transitions are smoothed.
  if Audio._indoorState == nil then
    a = target
    Audio._indoorState = target
  else
    local step = math.min(1, math.max(0, (tonumber(dt) or 0) / sec))
    if a < target then a = math.min(target, a + step)
    elseif a > target then a = math.max(target, a - step) end
    Audio._indoorState = target
  end
  Audio._indoorMix = a
  return a
end

local function indoorHighGain(kind, mix)
  mix = math.max(0, math.min(1, tonumber(mix) or 0))
  local cfg = audioCfg()
  local key = kind=="rain" and "indoorRainHighGain" or kind=="wind" and "indoorWindHighGain" or "indoorThunderHighGain"
  local floor = tonumber(cfg[key]) or Audio.INDOOR_ACOUSTICS[kind.."HighGain"] or 0.4
  -- Hard contract: entering a building alone may never remove more than 60%
  -- of a weather layer's high-frequency energy. This also upgrades old user
  -- configs that still contain the pre-8.1.52 0.20/0.12/0.08 values.
  local retained = tonumber(Audio.INDOOR_ACOUSTICS.minRetainedGain) or 0.40
  floor = math.max(retained, math.min(1, floor))
  return 1 - (1 - floor) * mix
end

local function applyIndoorFilter(src, kind, mix, cap)
  if not src or type(src.setFilter) ~= "function" then return false end
  local state = Audio._filterState[src]
  if state == false then return false end -- backend already told us EFX is unavailable

  mix = math.max(0, math.min(1, tonumber(mix) or 0))
  local high = indoorHighGain(kind, mix)
  -- The AcousticModel has always computed outdoor canopy/built-up filtering,
  -- but the mixer previously discarded it unless the player was indoors.
  -- For rain, use its material/canopy texture outdoors and smoothly hand back
  -- to the proven indoor occlusion curve at a doorway. No extra sound source is
  -- created, so this cannot double the rain bed or invent rain in dry weather.
  if kind == "rain" then
    local q=room717.model
    local materialHigh=q and audioCfg().materialResponse~=false and tonumber(q.rainTextureHighGain) or 1
    local outdoorHigh=1-(1-math.max(.58,math.min(1,materialHigh)))*(1-mix)
    high=outdoorHigh*high
  end
  if cap then
    -- A wall still attenuates the treble remaining after atmospheric absorption.
    high=high*clamp01(cap)
  end
  if high >= .998 then
    if state == "clear" then return true end
    local ok = pcall(function() src:setFilter() end)
    if ok then Audio._filterState[src] = "clear"; return true end
    Audio._filterState[src] = false; return false
  end
  if type(state) == "table" and state.kind == kind
      and math.abs((state.high or -1) - high) < 0.002 then
    return true
  end

  if type(state)~="table" then state={filter={type="lowpass",volume=1}} end
  state.filter.highgain=high
  local ok,supported=pcall(src.setFilter,src,state.filter)
  if not ok or supported == false then
    Audio._filterState[src] = false
    return false
  end
  state.kind,state.high=kind,high
  Audio._filterState[src]=state
  return true
end

Audio.applyIndoorFilter = applyIndoorFilter
Audio.indoorHighGain = indoorHighGain

-- Which wind.  Grit blowing across a desert does not sound like wind
-- through trees, and a sandstorm that borrowed the ordinary loop would be
-- the same lie as a blizzard borrowing the rain.
--
-- Matched by capability tag rather than by id, so a new sandy weather --
-- ashfall already, and whatever comes next -- gets the right wind without
-- being named here.
function Audio.windFileFor(def)
  if def then
    local id=tostring(def.id or ""):upper()
    if id=="BLIZZARD" or id=="WHITEOUT" or id=="THUNDERSNOW" then
      return Audio.BLIZZARD_WIND.file
    end
    -- Fine suspended ash lacks the grit impacts of a sand wall.
    if def.sandy and id~="ASHFALL" then return "__sand_sequence__" end
  end
  return Audio.WIND.file
end

-- A weather with no entry still gets rain if it is genuinely raining:
-- the id table is for tuning, not for gatekeeping.
local function bedFor(def)
  if not def then return nil end
  local id = def.id
  if Audio.BEDS[id] ~= nil then
    -- `false` is the explicit-silence sentinel; return nil so callers see
    -- "no bed" rather than a table.
    if Audio.BEDS[id] == false then return nil end
    return Audio.BEDS[id]
  end
  -- Explicit silence for clear-family
  if id == "CLEAR" or id == "SUNNY" or id == "FOG" or id == "MIST" then
    return nil
  end
  if Types.channel(def, "rain") >= 0.5 then
    return { file = "rain_heavy", gain = 0.6 }
  end
  if Types.channel(def, "rain") > 0 then
    return { file = "rain", gain = 0.45 }
  end
  return nil
end
Audio.bedFor = bedFor

-- ------- loading
--
-- Once per file, and never retried after a failure: a missing sound costs
-- one log line and silence, not a stutter every frame.

local cache, failed = {}, {}
local pathTried = {}

-- Predictive ready voices -------------------------------------------------
-- Research 431/707: known next-weather audio should be opened before urgent
-- playback, not on the same critical frame as the audible handoff. Keep the
-- residency bounded to one unplayed voice per asset+SourceType and only the
-- current / soft-target weather families.
local readyVoices = {}
local readyFresh = {}
Audio._prewarmStats = { prepared=0, consumed=0, failed=0, cleared=0, skippedOff=0 }

local function voiceKey(name,kind)
  return tostring(name or "").."/"..tostring(kind or "static")
end
local function retireSource(src)
  if not src then return end
  pcall(function()
    if src.setVolume then src:setVolume(0) end
    if src.setLooping then src:setLooping(false) end
    if src.stop then src:stop() end
  end)
  -- Sources own backend buffers/decoder state. Hot invalidation must retire
  -- them deterministically instead of waiting for Lua GC, especially for the
  -- long streaming weather beds added in 8.5.6.
  if type(src.release)=="function" then pcall(src.release,src) end
end
local function stopPreparedTable(t)
  for k,src in pairs(t or {}) do
    retireSource(src)
    t[k]=nil
  end
end
local function clearPreparedAudio()
  stopPreparedTable(readyVoices); stopPreparedTable(readyFresh)
  Audio._prewarmStats.cleared=(Audio._prewarmStats.cleared or 0)+1
end
Audio.clearPreparedAudio=clearPreparedAudio
local function takePrepared(t,key)
  local src=t[key]
  if src then t[key]=nil; Audio._prewarmStats.consumed=(Audio._prewarmStats.consumed or 0)+1 end
  return src
end
local function hasPrepared(t,name,kind) return t[voiceKey(name,kind)]~=nil end
function Audio.prewarmSnapshot()
  local a,b=0,0; for _ in pairs(readyVoices) do a=a+1 end; for _ in pairs(readyFresh) do b=b+1 end
  return {prepared=Audio._prewarmStats.prepared or 0,consumed=Audio._prewarmStats.consumed or 0,failed=Audio._prewarmStats.failed or 0,cleared=Audio._prewarmStats.cleared or 0,skippedOff=Audio._prewarmStats.skippedOff or 0,ready=a,fresh=b,signature=Audio._prewarmSignature}
end

-- ENGINE PATH (correct):
--   mod.assets:path("assets/sounds/rain.ogg") → PhysFS path the host can open
--   love.audio.newSource(path, "static"|"stream")
-- ByteData/newSource is unreliable on Gen1Recomp's sandboxed Love build.

local function assetPath(relative)
  if not mod then return nil end
  local p
  if mod.assets and type(mod.assets.path) == "function" then
    local ok, res = pcall(function() return mod.assets:path(relative) end)
    if ok and type(res) == "string" and res ~= "" then return res end
  end
  if type(mod.path) == "string" and mod.path ~= "" then
    return mod.path .. "/" .. relative
  end
  return nil
end

local function candidatePaths(name)
  local rels = {
    Audio.DIR .. name .. ".ogg",
    Audio.DIR .. name .. ".mp3",
    "assets/sounds/" .. name .. ".ogg",
    "assets/sounds/" .. name .. ".mp3",
    "sounds/" .. name .. ".ogg",
    "sounds/" .. name .. ".mp3",
    name .. ".ogg",
    name .. ".mp3",
  }
  local out = {}
  for _, rel in ipairs(rels) do
    local full = assetPath(rel)
    if full then out[#out + 1] = full end
    out[#out + 1] = rel  -- relative fallback for hosts that resolve from mod root
  end
  return out
end

local function makeSourceFromPath(path, kind)
  if not (love and love.audio and love.audio.newSource) then return nil end
  kind = kind or "static"
  local ok, src = pcall(love.audio.newSource, path, kind)
  if ok and src then return src end
  if kind == "stream" then
    ok, src = pcall(love.audio.newSource, path, "static")
    if ok and src then return src end
  end
  return nil
end

local function makeSourceFromBytes(bytes, label, kind)
  if not (love and love.audio and love.audio.newSource) then return nil end
  kind = kind or "static"
  local bd
  if love.filesystem and love.filesystem.newFileData then
    local ok,data=pcall(love.filesystem.newFileData,bytes,label)
    if ok then bd=data end
  end
  if not bd and love.data and love.data.newByteData then
    local ok,data=pcall(love.data.newByteData,bytes)
    if ok then bd=data end
  end
  if not bd then return nil end
  local function try(fn)
    local ok, src = pcall(fn)
    if ok and src then return src end
    return nil
  end
  if love.sound and love.sound.newDecoder then
    local src = try(function()
      return love.audio.newSource(love.sound.newDecoder(bd), kind)
    end)
    if src then return src end
  end
  local src = try(function() return love.audio.newSource(bd, kind) end)
  if src then return src end
  if love.sound and love.sound.newSoundData then
    src = try(function()
      return love.audio.newSource(love.sound.newSoundData(bd))
    end)
    if src then return src end
  end
  return nil
end

local function sourceFor(name, kind, skipReady)
  -- Existing short beds remain static. New long 8.5.6 recordings may opt into
  -- streaming so hail/desert audio does not permanently decode tens of MB of
  -- PCM. Every call still returns an independent Source voice.
  kind = kind or "static"
  local key = voiceKey(name,kind)
  if not (love and love.audio) then return nil end
  if not skipReady then
    local prepared=takePrepared(readyVoices,key)
    if prepared then return prepared end
  end

  if failed[key] then return nil end
  local function finish(src)
    if not src then return nil end
    cache[key] = src  -- template only
    failed[key] = nil
    if src.clone then
      local ok, c = pcall(function() return src:clone() end)
      -- A clone must be a distinct voice. Some constrained/wrapped backends
      -- have returned the same Source object; treating that as a clone lets a
      -- later play restart the sound already in flight.
      if ok and c and c ~= src then return c end
    end
    -- No clone: build a fresh instance from path/bytes below (do not return template)
    return nil
  end

  -- Prefer cached template → clone
  if cache[key] then
    local t = cache[key]
    if t.clone then
      local ok, c = pcall(function() return t:clone() end)
      if ok and c and c ~= t then return c end
    end
  end

  -- 1) Path-based (preferred — matches engine Sound/Music)
  local original=name:match("^original715:(.+)$")
  local preferred=not original and mono715[name]
  name=original or preferred or name
  for _, path in ipairs(candidatePaths(name)) do
    local src = makeSourceFromPath(path, kind)
    local inst = finish(src)
    if inst then return inst end
    if src then
      -- clone failed; create a second independent source from path
      local src2 = makeSourceFromPath(path, kind)
      if src2 then return src2 end
      return src
    end
  end

  -- 2) mod:read bytes → Decoder/Source (fallback)
  local data, label
  for _, try in ipairs({ ".ogg", ".mp3" }) do
    for _, prefix in ipairs({ Audio.DIR, "assets/sounds/", "sounds/", "" }) do
      local ok, body = pcall(function() return mod:read(prefix .. name .. try) end)
      if ok and body and type(body) == "string" and #body > 32 then
        data, label = body, name .. try
        break
      end
    end
    if data then break end
  end
  if data then
    local src = makeSourceFromBytes(data, label, kind)
    local inst = finish(src)
    if inst then return inst end
    if src then
      local src2 = makeSourceFromBytes(data, label, kind)
      if src2 then return src2 end
      return src
    end
  end

  if preferred then
    local backup=sourceFor("original715:"..name:sub(4),kind,true)
    if backup then
      cache[key]=cache[voiceKey("original715:"..name:sub(4),kind)]
      return backup
    end
  end
  if not failed[key] then
    failed[key] = true
    pcall(function()
      mod.log:warn("weather sound %s could not be opened (path+bytes)", name)
    end)
  end
  return nil
end

-- Independent streaming voice used by the Sandstorm sequencer. We intentionally
-- do not cache a Source object here: sequential voices must own independent
-- decoder cursors so an overlap never seeks/restarts the outgoing clip.
-- Byte-only hosts clone a non-playing template instead of sharing playback.
local function freshSource(name,kind,skipReady)
  kind=kind or "stream"
  local key=voiceKey(name,kind)
  if not skipReady then
    local prepared=takePrepared(readyFresh,key)
    if prepared then return prepared end
  end
  if cache[key] or failed[key] then return sourceFor(name,kind,true) end
  for _,path in ipairs(candidatePaths(name)) do
    local src=makeSourceFromPath(path,kind)
    if src then return src end
  end
  -- Byte-only installs still need independent streaming cursors.
  return sourceFor(name,kind,true)
end

local function sourceForSpec(file,fallback,kind)
  local src=sourceFor(file,kind)
  if src then return src,file end
  for _,alt in ipairs(fallback or {}) do
    src=sourceFor(alt,kind)
    if src then return src,alt end
  end
  return nil,nil
end
Audio.sourceForSpec=sourceForSpec

local function sourceAlreadyActive(name,fresh)
  if fresh then
    for _,v in ipairs((Audio.sandWind and Audio.sandWind.voices) or {}) do
      if v and v.src and v.file==name then return true end
    end
    return false
  end
  for _,slot in ipairs(Audio.slots or {}) do
    if slot and slot.src and ((slot.requested or slot.file)==name or slot.file==name) then return true end
  end
  for _,w in ipairs({Audio.wind,Audio.windTail}) do
    if w and w.src and ((w.requested or w.file)==name or w.file==name) then return true end
  end
  return false
end

local function prewarmVoice(name,kind,fresh,allowWhileActive)
  if not name or name=="" then return false end
  kind=kind or "static"
  local t=fresh and readyFresh or readyVoices
  local key=voiceKey(name,kind)
  if Audio._prewarmTouched then Audio._prewarmTouched[(fresh and "F:" or "V:")..key]=true end
  if t[key] then return true end
  if not allowWhileActive and sourceAlreadyActive(name,fresh) then return true end
  local src=fresh and freshSource(name,kind,true) or sourceFor(name,kind,true)
  if not src then Audio._prewarmStats.failed=(Audio._prewarmStats.failed or 0)+1; return false end
  t[key]=src; Audio._prewarmStats.prepared=(Audio._prewarmStats.prepared or 0)+1
  return true
end
Audio.prewarmVoice=prewarmVoice

-- Forward declaration: Sandstorm sequence helpers are defined before the
-- generic stop helper body but must share the same local function.
local stopSource

function Audio.invalidate()
  outside717,room717={},{}
  Audio._windPitch715,Audio._flow717,Audio._ice717=nil,nil,nil
  -- invalidate is a hard engine/resource reset. Collect every owned Source
  -- first because active voices, cache templates and prewarmed voices may
  -- overlap by reference on constrained backends. Retire each object once.
  local seen={}
  local function retire(src)
    if src and not seen[src] then seen[src]=true; retireSource(src) end
  end
  retire(Audio.detail715.src)
  Audio.detail715={level=0}
  for _,src in ipairs(Audio._oneshots or {}) do retire(src) end
  for _,src in pairs(cache or {}) do retire(src) end
  for _,src in pairs(readyVoices or {}) do retire(src) end
  for _,src in pairs(readyFresh or {}) do retire(src) end
  for _,slot in ipairs(Audio.slots or {}) do retire(slot and slot.src) end
  retire(Audio.wind and Audio.wind.src); retire(Audio.windTail and Audio.windTail.src)
  if Audio.sandWind and Audio.sandWind.voices then
    for _,v in ipairs(Audio.sandWind.voices) do retire(v and v.src) end
  end
  cache, failed = {}, {}
  -- Already retired above; clear the ready tables without touching dead Source
  -- objects a second time.
  for k in pairs(readyVoices) do readyVoices[k]=nil end
  for k in pairs(readyFresh) do readyFresh[k]=nil end
  Audio._prewarmStats.cleared=(Audio._prewarmStats.cleared or 0)+1
  Audio._prewarmSignature=nil
  Audio.slots = { {}, {} }
  Audio.wind = { level = 0, file = nil }
  Audio.windTail = { level = 0, file = nil }
  Audio.sandWind = { voices={{},{}} , active=1, next=nil, elapsed=0, lull=0, serial=0, master=0, lastBaseVol=0, lastPitch=1 }
  Audio.frontWindLull = { mode="wind", timer=6.0, env=1, target=1 }
  Audio._oneshots = {}
  Audio._oneshotMeta = setmetatable({}, { __mode = "k" })
  Audio._pendingStrikeEvents = {}
  Audio._scheduledThunder = {}
  Audio._overlap716=0
  if Lightning and Lightning.clearWorldStrikeBatches then pcall(Lightning.clearWorldStrikeBatches) end
  Audio._audioClock = 0
  Audio._lastThunderAt = -1e9
  Audio._indoorMix = 0
  Audio._indoorState = nil
  Audio._filterState = setmetatable({}, { __mode = "k" })
  Audio._worldAudioWasActive = false
  Audio._frameAudioCfg = nil
end

-- ------- the two bed slots

Audio.slots = { {}, {} }     -- { file, src, level, target }
Audio.wind = { level = 0, file = nil }   -- ordinary/blizzard wind voice
Audio.windTail = { level = 0, file = nil } -- outgoing wind voice during soft handoff
Audio.sandWind = { voices={{},{}} , active=1, next=nil, elapsed=0, lull=0, serial=0, master=0, lastBaseVol=0, lastPitch=1 }
Audio.frontWindLull = { mode="wind", timer=6.0, env=1, target=1 }
local audioRandom
Audio.lastStrike = -1

local function styleIsFronts()
  if Settings and Settings.weatherStyle then
    local ok,v=pcall(Settings.weatherStyle)
    if ok then return v=="front3d" end
  end
  if Settings and Settings.frontStyleEnabled then
    local ok,v=pcall(Settings.frontStyleEnabled)
    if ok then return v==true end
  end
  return false
end

local function frontWindEnvelope(dt,strength,fronts)
  local f=Audio.frontWindLull
  if fronts==nil then fronts=styleIsFronts() end
  if not fronts then
    f.mode="wind";f.timer=6.0;f.target=1
    f.env=math.min(1,(f.env or 1)+dt*2.5)
    return f.env
  end
  strength=math.max(0,math.min(1,tonumber(strength) or 0))
  f.timer=(tonumber(f.timer) or 0)-dt
  if f.timer<=0 then
    if f.mode=="wind" then
      f.mode="lull";f.target=0
      local maxL=4.8-(2.8*strength)
      local minL=0.45+(0.25*strength)
      f.timer=minL+audioRandom()*math.max(.05,maxL-minL)
    else
      f.mode="wind";f.target=1
      -- Strong fronts keep wind present for longer stretches; lighter systems
      -- breathe more often. The schedule is independent of clip length.
      f.timer=3.5+strength*8.0+audioRandom()*5.5
    end
  end
  -- In strong shear the wind softens between gusts but does not cut
  -- completely to silence while rain and snow are still blowing sideways.
  if f.mode=="lull" then f.target=.56*smooth01((strength-.12)/.68) end
  local speed=f.target>f.env and 1.9 or 1.35
  if f.env<f.target then f.env=math.min(f.target,f.env+dt*speed)
  elseif f.env>f.target then f.env=math.max(f.target,f.env-dt*speed) end
  return f.env
end
Audio.frontWindEnvelope=frontWindEnvelope

local function stopSandVoice(v)
  if not v then return end
  if v.src then stopSource(v.src) end
  v.src,v.file,v.level,v.elapsed,v.duration=nil,nil,0,0,nil
  v._lastPitch,v._lastVolume,v.nextClip,v.fade=nil,nil,nil,nil
end

local function resetSandWind()
  local sw=Audio.sandWind
  if not sw then return end
  for i=1,2 do stopSandVoice(sw.voices[i]) end
  sw.active=1;sw.next=nil;sw.elapsed=0;sw.lull=0;sw.master=0;sw.lastBaseVol=0;sw.lastPitch=1;sw.serial=(sw.serial or 0)+1
end
Audio.resetSandWind=resetSandWind

audioRandom = function()
  if love and love.math and love.math.random then
    local ok,v=pcall(love.math.random)
    if ok and type(v)=="number" then return math.max(0,math.min(1,v)) end
  end
  return math.random()
end

local function pickSandClip(previous)
  local clips=Audio.SAND_WIND.clips or {}
  if #clips==0 then return nil end
  local idx=math.floor(audioRandom()*#clips)+1
  if idx>#clips then idx=#clips end
  if #clips>1 and clips[idx].file==previous then idx=idx%#clips+1 end
  return clips[idx],idx
end

local function startSandVoice(slot,clip)
  if not slot or not clip then return false end
  stopSandVoice(slot)
  local src=freshSource(clip.file,"stream")
  local actual=clip.file
  if not src then
    for _,alt in ipairs(Audio.SAND_WIND.fallback or {}) do
      src=freshSource(alt,"stream")
      if src then actual=alt;break end
    end
  end
  if not src then return false end
  slot.src,slot.file,slot.level,slot.elapsed,slot.duration=src,actual,0,0,tonumber(clip.duration) or 30
  if src.getDuration then
    local ok,seconds=pcall(src.getDuration,src,"seconds")
    if ok and seconds and seconds>0 then slot.duration=seconds end
  end
  local ok,playing=pcall(function()
    src:setLooping(false)
    src:setVolume(0)
    return src:play()
  end)
  if not ok or playing==false then stopSandVoice(slot);return false end
  return true
end

local function sandLevel717(v,pitch,vol,indoor)
  applyIndoorFilter(v.src,"wind",indoor)
  setPitchIfChanged(v.src,v,pitch)
  setVolumeIfChanged(v.src,v,vol*v.level)
end

-- Two-voice sequence: random first clip, smooth overlap, and wind-strength
-- authority. At full Sandstorm strength clips overlap continuously. At weak
-- front edges a completed clip may yield to a genuine calm valley before the
-- next one starts, up to ~4.8 s, matching the Director's natural-lull rule.
local function updateSandWind(dt,want,pitch,master,indoorMix,frontMode)
  local sw=Audio.sandWind
  local cfg=Audio.SAND_WIND
  want=math.max(0,math.min(1,tonumber(want) or 0))
  local a=sw.voices[sw.active]
  -- Keep the decoder clock running through a passing lull. Resetting the
  -- sequence each time restarts the same opening and reopens the stream.
  if want<=.002 and not a.src and sw.lull<=0 then return end
  if not a.src and sw.lull<=0 then
    local clip=pickSandClip()
    if not startSandVoice(a,clip) then return end
  end

  if sw.lull>0 then
    sw.lull=math.max(0,sw.lull-dt)
    if sw.lull<=0 and not a.src then
      startSandVoice(a,pickSandClip())
    end
    return
  end

  -- The decoder advances at playback pitch. Counting wall seconds instead
  -- cut the ending off slow clips and left a gap after fast ones.
  local travel=dt*math.max(.25,pitch or 1)
  if a.src then a.elapsed=(a.elapsed or 0)+travel end
  local strength=want
  local xf=(cfg.crossfadeMin or 1.25)+((cfg.crossfadeMax or 2.8)-(cfg.crossfadeMin or 1.25))*strength
  local remaining=(a.duration or 30)-(a.elapsed or 0)
  if a.file and remaining<8 and not a.nextClip then
    a.nextClip=pickSandClip(a.file)
    if a.nextClip and not hasPrepared(readyFresh,a.nextClip.file,"stream") then
      prewarmVoice(a.nextClip.file,"stream",true,true)
    end
  end
  local other=sw.active==1 and 2 or 1
  local b=sw.voices[other]

  -- Strong wind pre-rolls the next clip for a continuous blend. Very weak
  -- front-edge wind is allowed to finish cleanly and breathe before restarting.
  local weak=frontMode and strength<0.30
  if not weak and remaining<=xf and not b.src then
    if startSandVoice(b,a.nextClip or pickSandClip(a.file)) then
      sw.next=other
      a.fade=math.max(.01,remaining)
    end
  end

  sw.master=math.min(1,(tonumber(sw.master) or 0)+dt/0.55)
  local baseVol=math.min(1,strength*master*acousticGain("wind"))
  sw.lastBaseVol=baseVol;sw.lastPitch=pitch or 1
  if b.src then
    b.elapsed=(b.elapsed or 0)+travel
    -- Equal power prevents a 3 dB dip between independent recordings.
    -- Hold the crossfade span even if a new gust arrives underneath it.
    local u=clamp01(1-remaining/(a.fade or xf))
    a.level=math.sqrt(1-u);b.level=math.sqrt(u)
  else
    a.level=1
  end
  if a.src then pcall(sandLevel717,a,pitch or 1,baseVol*sw.master,indoorMix) end
  if b.src then pcall(sandLevel717,b,pitch or 1,baseVol*sw.master,indoorMix) end

  if remaining<=0 then
    local pending=a.nextClip
    stopSandVoice(a)
    if b.src then
      sw.active=other;sw.next=nil
    else
      -- Lulls are Director/front behavior only. Plain 2D/3D Sandstorm stays
      -- continuously sequenced but still breathes in loudness with WindEngine.
      if weak then
        local maxL=tonumber(cfg.maxWeakLull) or 4.8
        local scale=math.max(0,math.min(1,(0.30-strength)/0.30))
        sw.lull=0.35+audioRandom()*math.max(0,maxL*scale-0.35)
      else
        startSandVoice(a,pending or pickSandClip())
      end
    end
  end
end
Audio.updateSandWind=updateSandWind

local function fadeSandWindOut(dt,master,indoorMix)
  local sw=Audio.sandWind
  if not sw then return end
  local has=false
  for i=1,2 do if sw.voices[i] and sw.voices[i].src then has=true end end
  if not has then sw.lull=0;return end
  sw.master=math.max(0,(tonumber(sw.master) or 1)-dt/0.55)
  local base=math.min(1,(tonumber(sw.lastBaseVol) or 0))
  for i=1,2 do
    local v=sw.voices[i]
    if v and v.src then
      pcall(sandLevel717,v,sw.lastPitch or 1,base*sw.master,indoorMix)
    end
  end
  if sw.master<=0.0001 then resetSandWind() end
end
Audio.fadeSandWindOut=fadeSandWindOut

local function moveWindToTail()
  local w=Audio.wind
  if not (w and w.src) then return end
  local t=Audio.windTail
  if t and t.src then stopSource(t.src) end
  Audio.windTail={src=w.src,file=w.file,requested=w.requested,level=tonumber(w.level) or 0,_lastPitch=w._lastPitch,_lastVolume=w._lastVolume,high717=w.high717}
  w.src,w.file,w.requested,w.level,w._lastPitch,w._lastVolume,w.high717=nil,nil,nil,0,nil,nil,nil
end

local function updateWindTail(dt,master,indoorMix)
  local t=Audio.windTail
  if not (t and t.src) then return end
  t.level=math.max(0,(tonumber(t.level) or 0)-dt/0.55)
  pcall(function()
    applyIndoorFilter(t.src,"wind",indoorMix,t.high717)
    setVolumeIfChanged(t.src,t,math.min(1,(t.level or 0)*master*acousticGain("wind")))
  end)
  if t.level<=0.0001 then
    stopSource(t.src);Audio.windTail={level=0,file=nil}
  end
end

local function slotFor(file)
  for i = 1, 2 do
    if (Audio.slots[i].requested or Audio.slots[i].file) == file then return Audio.slots[i] end
  end
  return nil
end

local function freeSlot()
  local quietest, best = nil, 2
  for i = 1, 2 do
    local s = Audio.slots[i]
    if not s.file then return s end
    if (s.level or 0) < best then quietest, best = s, s.level or 0 end
  end
  return quietest
end

-- ------- volume
--
-- Two multipliers on top of the bed's own gain, both continuous so
-- nothing steps: how much of the weather is actually falling, and where
-- the player is.

-- True only when the player is in the live overworld (or battle).
-- Title screen, launcher, and pure menus have no mapId / world visibility.
local function inOverworldAudio()
  local now = Scene.now
  if not now then return false end
  -- Scene intentionally keeps the last sampled mapId when the overworld becomes
  -- temporarily unsampleable (battle transitions, UI changes, load edges). That
  -- sticky map identity is useful for weather continuity, but it is NOT proof
  -- that gameplay still exists. On return to the title/main menu the old mapId
  -- can therefore remain populated for a frame or longer. Audio authority must
  -- follow the live visible scene instead: world and battle are audible; hidden
  -- launcher/title/full-screen non-world states are not. Standard in-game pause
  -- menus still resolve visible=world through Scene.inspect and remain audible.
  return now.visible == "world" or now.visible == "battle"
end

local function contextGain()
  if not inOverworldAudio() then return 0 end
  local cfg = audioCfg()
  local vis = Scene.now and Scene.now.visible
  if vis == "battle" then
    return tonumber(cfg.battle) or 0.35
  end
  -- Indoor attenuation cross-fades with the same state as the low-pass filter.
  -- Before the first update, seed from the scene so loading a save inside a
  -- building never gets one full-volume outdoor frame.
  if Audio._indoorState == nil then
    Audio._indoorMix = indoorTarget()
  end
  local mix = math.max(0, math.min(1, tonumber(Audio._indoorMix) or 0))
  local inside = tonumber(cfg.indoors) or 0.55
  -- 8.1.52 indoor audibility contract: building entry can reduce the already
  -- distance-adjusted outdoor weather bed by at most 60%. The player can still
  -- fully silence Weather FX with WEATHER SFX=OFF; this floor applies only to
  -- automatic building occlusion. It intentionally clamps legacy config/menu
  -- values below 0.40 so old saves cannot recreate the near-silent behavior.
  local retained = tonumber(Audio.INDOOR_ACOUSTICS.minRetainedGain) or 0.40
  inside = math.max(retained, math.min(1, inside))
  return 1 - (1 - inside) * mix
end

function Audio.masterGain()
  local sfx = Settings.get("sfx")
  if sfx == "off" or sfx == false then return 0 end
  local cfg = audioCfg()
  if cfg.enabled == false then return 0 end
  local row = masterLevels715[sfx]
  if row == nil then row = 0.85 end  -- default audible if row missing
  return row * (tonumber(cfg.volume) or 1) * contextGain()
end


-- WeatherState intentionally zeros live channels indoors so precipitation is
-- not DRAWN through roofs. Audio needs different authority: the outside weather
-- is still active and Config.audio.indoors is the attenuation for hearing it
-- through a building. Outdoors use eased live channels; indoors use the static
-- current-weather definition.
function Audio.channelForContext(key,current)
  if Scene.now and Scene.now.indoors then
    current=current or (State.current and State.current())
    if current then
      local ok,outside=pcall(Types.channel,current,key)
      if ok and tonumber(outside) then return math.max(0,tonumber(outside)) end
    end
  end
  local ok,live=pcall(State.channel,key)
  return ok and tonumber(live) or 0
end

-- Thunder used to have a hard 45% volume floor. Indoors that defeated the
-- building attenuation entirely (e.g. 0.24 * 0.8 = 0.192 was forced back to
-- 0.45). Keep the outdoor presence floor, but never let it override occlusion.
local function thunderVolume(master, thunderGain)
  local v = math.max(0, tonumber(master) or 0) * math.max(0, tonumber(thunderGain) or 1)
  -- Muted and low user settings must also hold for outdoor tails.
  return math.min(1, v)
end
Audio.thunderVolume = thunderVolume

-- ------- the tick


local function rainFamilyId(id)
  -- Strict rain-family. Never substring-match STORM (would match DUSTSTORM).
  if not id then return false end
  id = tostring(id):upper()
  if id == "DUSTSTORM" or id == "SANDSTORM" or id == "ASHFALL"
      or id == "FLOCKSTORM" or id == "SNOW_LIGHT" or id == "BLIZZARD"
      or id == "HAIL" or id == "CLEAR" or id == "FOG" or id == "MIST" then
    return false
  end
  if id:find("RAIN", 1, true) ~= nil then return true end
  if id == "STORM" or id == "PSYSTORM" or id == "DRAGONSTORM" then return true end
  if id == "SLEET" or id == "GALE" or id == "THUNDERSNOW" or id == "PRIMAL_RAIN"
      or id == "HEAVY_RAIN" then
    return true
  end
  return false
end

local function strikeWeatherId(id)
  -- Audio follows the exact same authored authority as the visual scheduler.
  -- RAIN_LIGHT (RAIN) and RAIN_HEAVY (HEAVY) have no strike channel and must
  -- NEVER thunder, even while an outgoing storm channel is still easing down.
  if not id then return false end
  id = tostring(id):upper()
  if Types.hasLightning then return Types.hasLightning(id) end
  local def = Types.get and Types.get(id) or (State.current and State.current())
  return Types.channel(def, "strike") > 0.01
end
Audio.strikeWeatherId = strikeWeatherId

-- S703. Stream looping weather beds on the ordinary paths. Keep the
-- prewarm and playback keys identical so the prepared voice is consumed.
-- Short one-shots and the director's own plan retain their existing source types.
local function streamLoop703()
  local style=Settings.weatherStyle and Settings.weatherStyle()
  return style=="2d" or style=="3d" or style=="front3d"
end

-- Director.audioPlan returns a fresh table per call. Only its immutable
-- file choices are consumed here. Strength, source and serial remain dynamic.
local files717={}
local function plan717(id)
  local WD=weatherDirector()
  if not (WD and WD.audioPlan and id) then return nil end
  if files717[id]==nil then
    local ok,plan=pcall(WD.audioPlan,id,1)
    if not ok then return nil end
    if plan and plan.primary and plan.primary[1] then
      files717[id]={kind=plan.kind,file=plan.primary[1],fallback=plan.originals}
    else files717[id]=false end
  end
  return files717[id]
end
local function prewarmWeatherFamily(id,def)
  if not id then return end
  id=tostring(id):upper()
  def=def or (Types.get and Types.get(id)) or nil
  if not def then return end

  local bed=bedFor(def)
  if bed and bed.file then
    local file,kind=bed.file,((bed.stream==true or streamLoop703()) and "stream" or "static")
    if styleIsFronts() then
      local plan=plan717(id)
      if plan and plan.kind=="bed" then file=plan.file end
    end
    prewarmVoice(file,kind,false)
  end

  local gust=tonumber(Types.channel(def,"gust")) or 0
  if gust>0.05 and audioCfg().wind~=false then
    local wf=Audio.windFileFor(def)
    if wf=="__sand_sequence__" then
      for _,clip in ipairs((Audio.SAND_WIND and Audio.SAND_WIND.clips) or {}) do prewarmVoice(clip.file,"stream",true) end
    elseif wf then
      local kind=(streamLoop703() or (wf==Audio.BLIZZARD_WIND.file and Audio.BLIZZARD_WIND.stream)) and "stream" or "static"
      prewarmVoice(wf,kind,false)
    end
  end

  if strikeWeatherId(id) and audioCfg().thunder~=false and (tonumber(audioCfg().thunderGain) or 1)>0
      and Settings.get("lightning")~="off" then
    prewarmVoice("thunder_clap","static",false)
    if (tonumber(Types.channel(def,"rain")) or 0)>0.02 then prewarmVoice("thunder_roll",streamLoop703() and "stream" or "static",false) end
  end
end

function Audio.prewarmForWeather(currentId,targetId,currentDef,knownMaster)
  if (knownMaster or Audio.masterGain())<=0 then
    Audio._prewarmStats.skippedOff=(Audio._prewarmStats.skippedOff or 0)+1
    -- Do not memoize while disabled: OFF -> ON must warm the still-current weather.
    return false
  end
  local style=tostring(Settings.weatherStyle and Settings.weatherStyle() or "")
  if Audio._prewarmSignature and Audio._current715==currentId and Audio._target715==targetId and Audio._style715==style then return true end
  Audio._current715,Audio._target715,Audio._style715=currentId,targetId,style
  local sig=table.concat({tostring(currentId or ""),tostring(targetId or ""),style},"|")
  if sig==Audio._prewarmSignature then return true end
  Audio._prewarmSignature=sig
  Audio._prewarmTouched={}
  prewarmWeatherFamily(currentId,currentDef)
  if targetId and tostring(targetId):upper()~=tostring(currentId or ""):upper() then prewarmWeatherFamily(targetId,nil) end
  -- Prune stale ready voices only AFTER marking the new current/target family.
  -- A prewarmed soft target therefore survives the exact frame it becomes the
  -- committed current weather instead of being thrown away and reopened.
  for key,src in pairs(readyVoices) do
    if not Audio._prewarmTouched["V:"..key] then
      retireSource(src)
      readyVoices[key]=nil
    end
  end
  for key,src in pairs(readyFresh) do
    if not Audio._prewarmTouched["F:"..key] then
      retireSource(src)
      readyFresh[key]=nil
    end
  end
  Audio._prewarmTouched=nil
  return true
end

stopSource = function(src)
  if not src then return end
  pcall(function()
    if src.setVolume then src:setVolume(0) end
    if src.setLooping then src:setLooping(false) end
    if src.stop then src:stop() end
  end)
end

local function oneShotAlive(src)
  if not src then return false end
  if type(src.isPlaying) == "function" then
    local ok, playing = pcall(src.isPlaying,src)
    if ok then return playing == true end
  end
  -- Standard Love Sources expose isPlaying(), but if a wrapped host does not,
  -- expire known thunder files by their real sample duration. This prevents a
  -- six-voice pool from becoming permanently full just because playback state
  -- cannot be queried. The small margins are intentionally longer than the
  -- shipped files, so this never clips a real sample early.
  local meta = Audio._oneshotMeta and Audio._oneshotMeta[src]
  if meta then
    local duration = Audio.THUNDER_DURATION and Audio.THUNDER_DURATION[meta.name]
    local started = tonumber(meta.startedAt)
    if duration and started then
      local pitch = math.max(0.25, tonumber(meta.pitch) or 1)
      return ((tonumber(Audio._audioClock) or 0) - started) < (duration / pitch)
    end
  end
  return true
end

local function pruneOneShots(weighted)
  local list = Audio._oneshots or {}
  Audio._oneshotMeta = Audio._oneshotMeta or setmetatable({}, { __mode = "k" })
  local w,total,strongest = 0,0,0
  for r = 1, #list do
    local src = list[r]
    if oneShotAlive(src) then
      if weighted then
        local meta=Audio._oneshotMeta[src]
        local energy=meta and meta.weight or 1
        total=total+energy
        strongest=math.max(strongest,energy)
      end
      w = w + 1
      if w ~= r then list[w] = src end
    else
      Audio._oneshotMeta[src] = nil
    end
  end
  for i = #list, w + 1, -1 do list[i] = nil end
  Audio._oneshots = list
  if weighted then return list,total-strongest end
  return list
end
Audio.pruneOneShots = pruneOneShots

local function thunderVoiceCounts()
  local total, rolls = 0, 0
  for _, src in ipairs(pruneOneShots()) do
    total = total + 1
    local meta = Audio._oneshotMeta and Audio._oneshotMeta[src]
    if meta and meta.name == "thunder_roll" then rolls = rolls + 1 end
  end
  return total, rolls
end
Audio.thunderVoiceCounts = thunderVoiceCounts

local function strikeRateNow()
  -- Natural handoffs own a deliberately staged live strike channel; manual
  -- pins have no softTo and therefore retain exact definition authority.
  if State and State.softTo and State.synoptic then
    local tr=State.synoptic()
    if type(tr)=="table" and tr.active then
      return math.max(0,tonumber(State.ch and State.ch.strike) or 0)
    end
  end
  local id = State and State.id
  local rate = 0
  pcall(function()
    if Types.strikeRate then
      rate = Types.strikeRate(id)
    else
      local def = Types.get and Types.get(id) or (State.current and State.current())
      rate = tonumber(Types.channel(def, "strike")) or 0
    end
  end)
  return math.max(0, tonumber(rate) or 0)
end
Audio.strikeRateNow = strikeRateNow

-- Legacy helper kept for external callers/tests. Thunder no longer has a
-- cooldown: each bolt is scheduled independently and its physical distance is
-- what spaces the sounds out.
local function thunderGapForRate(_rate)
  return 0
end
Audio.thunderGapForRate = thunderGapForRate

local function clearThunderQueues()
  Audio._pendingStrikeEvents = {}
  Audio._scheduledThunder = {}
  Audio._overlap716=0
  Audio._psychicBoltCounter = 0
  if Lightning and Lightning.clearWorldStrikeBatches then
    pcall(Lightning.clearWorldStrikeBatches)
  elseif Lightning then
    Lightning.worldStrikeBatches = {}
  end
end
Audio.clearThunderQueues = clearThunderQueues

local function queueStrikeEvent(serial, now, wxId, strikeRate)
  serial = tonumber(serial) or 0
  if serial <= 0 then return false end
  Audio._pendingStrikeEvents = Audio._pendingStrikeEvents or {}
  for _, e in ipairs(Audio._pendingStrikeEvents) do
    if tonumber(e.serial) == serial then return false end
  end
  local legendaryPick = nil
  pcall(function() legendaryPick = Legendary.thunderSound() end)
  Audio._pendingStrikeEvents[#Audio._pendingStrikeEvents + 1] = {
    serial = serial,
    visualAt = tonumber(now) or 0,
    createdAt = tonumber(now) or 0,
    wxId = wxId,
    strikeRate = math.max(0, tonumber(strikeRate) or 0),
    legendaryPick = legendaryPick,
  }
  while #Audio._pendingStrikeEvents > 24 do table.remove(Audio._pendingStrikeEvents, 1) end
  return true
end
Audio.queueStrikeEvent = queueStrikeEvent

local function randomUnit()
  local r = (love and love.math and love.math.random) or math.random
  local ok, v = pcall(r)
  if not ok then return 0.5 end
  return clamp01(tonumber(v) or 0.5)
end

local function rangeRand(a, b)
  a, b = tonumber(a) or 0, tonumber(b) or tonumber(a) or 0
  if b < a then a, b = b, a end
  return a + (b - a) * randomUnit()
end

local function psychicDistanceT(distance)
  local mix = Audio.THUNDER_MIX or {}
  local a = tonumber(mix.psychicFarStart) or 420
  local b = math.max(a + 1, tonumber(mix.psychicFarFull) or 900)
  return smooth01((math.max(0, tonumber(distance) or a) - a) / (b - a))
end
Audio.psychicDistanceT = psychicDistanceT

local function psychicProfile716(role)
  local mix = Audio.THUNDER_MIX or {}
  local lo, hi, gain, highGain
  if role == "crack" then
    lo = tonumber(mix.psychicCrackPitchMin) or 0.84
    hi = tonumber(mix.psychicCrackPitchMax) or 0.93
    gain = tonumber(mix.psychicCrackGain) or 0.88
    highGain = tonumber(mix.psychicCrackHighGain) or 0.40
  elseif role == "rumble" then
    lo = tonumber(mix.psychicRumblePitchMin) or 0.58
    hi = tonumber(mix.psychicRumblePitchMax) or 0.66
    gain = tonumber(mix.psychicRumbleGain) or 0.48
    highGain = tonumber(mix.psychicRumbleHighGain) or 0.12
  elseif role == "farTail" then
    lo = tonumber(mix.psychicFarTailPitchMin) or 0.40
    hi = tonumber(mix.psychicFarTailPitchMax) or 0.53
    gain = tonumber(mix.psychicFarTailGain) or 0.52
    highGain = tonumber(mix.psychicFarTailHighGain) or 0.035
  elseif role == "farBoom" then
    lo = tonumber(mix.psychicFarBoomPitchMin) or 0.50
    hi = tonumber(mix.psychicFarBoomPitchMax) or 0.64
    gain = tonumber(mix.psychicFarBoomGain) or 0.78
    highGain = tonumber(mix.psychicFarBoomHighGain) or 0.055
  else
    lo = tonumber(mix.psychicBoomPitchMin) or 0.68
    hi = tonumber(mix.psychicBoomPitchMax) or 0.79
    gain = tonumber(mix.psychicBoomGain) or 0.68
    highGain = tonumber(mix.psychicBoomHighGain) or 0.22
  end

  return lo,hi,gain,highGain
end

-- The near role used to stop exactly where its absorption curve started.
-- Blend both ends of the same random draw for continuous colour and level.
local function absorption716(distance)
  local m=Audio.THUNDER_MIX
  local a=tonumber(m.ordinaryToneNear) or 140
  return smooth01(((tonumber(distance) or a)-a)/math.max(1,(tonumber(m.psychicFarFull) or 900)-a))
end
local function blend716(a,b,t) return a+(b-a)*t end
local function psychicThunderTone(role, distanceGain, distance, nearRole)
  local dg=clamp01(distanceGain)
  local t=absorption716(distance)
  local tail=role=="rumble" or role=="farTail"
  local lo,hi,gain,highGain=psychicProfile716(nearRole or (tail and "rumble") or role)
  local l,h,g,f=psychicProfile716(tail and "farTail" or "farBoom")
  lo,hi=blend716(lo,l,t),blend716(hi,h,t)
  gain,highGain=blend716(gain,g,t),blend716(highGain,f,t)
  -- Distance volume remains handled independently. This only shapes spectrum;
  -- far thunder is quieter overall but has more low-frequency weight.
  highGain = math.max(0.025, math.min(1, highGain * (0.64 + 0.36 * dg)))
  return rangeRand(lo, hi), math.max(0, gain), highGain
end
Audio.psychicThunderTone = psychicThunderTone

-- Ordinary storms also change character with distance. Previously only the
-- propagation delay and volume changed, so a far strike could sound like the
-- same close clap played quietly. Real distance removes high-frequency crack
-- energy first and leaves a lower, broader body. Keep this lightweight: one
-- scalar curve drives pitch + low-pass while the existing distanceGain owns
-- loudness and the existing scheduler owns physical delay.
local function ordinaryThunderTone(distance, lightningClass)
  local mix = Audio.THUNDER_MIX or {}
  local nearD = tonumber(mix.ordinaryToneNear) or 140
  local farD = math.max(nearD + 1, tonumber(mix.ordinaryToneFar) or 1200)
  local d = math.max(0, tonumber(distance) or tonumber(mix.fallbackDistance) or 320)
  local farT = smooth01((d - nearD) / (farD - nearD))
  local farPitch = math.max(0.45, math.min(1, tonumber(mix.ordinaryFarPitch) or 0.76))
  local pitch = 1 - (1 - farPitch) * farT + rangeRand(-0.025, 0.025)
  local farHigh = math.max(0.02, math.min(1, tonumber(mix.ordinaryFarHighGain) or 0.12))
  local highGain = 1 - (1 - farHigh) * farT
  local cls=tostring(lightningClass or "ground")
  if cls=="cloud_to_cloud" or cls=="intracloud" or cls=="sheet" then
    -- Cloud-contained lightning naturally reads broader/darker than a nearby
    -- ground impact even at equal range.
    pitch=pitch-0.035
    highGain=highGain*0.78
  end
  return math.max(0.55,math.min(1.08,pitch)),1,math.max(0.04,math.min(1,highGain)),farT
end
Audio.ordinaryThunderTone = ordinaryThunderTone

local function scheduleBoltThunder(event, distances, strikeMeta)
  Audio._scheduledThunder = Audio._scheduledThunder or {}
  local count = #distances
  local mix = Audio.THUNDER_MIX or {}
  local wxId = tostring(event and event.wxId or ""):upper()
  local psychic = wxId == "PSYSTORM"

  -- PSYSTORM can emit several visible bolts in one burst. Playing thunder for
  -- every one produced too many overlapping voices, especially when distant
  -- bolts also own a low rolling tail. Keep the spatial/distance mix intact,
  -- but three of each EIGHT actual psychic bolts are acoustically active:
  -- exactly 25% fewer sounds than the previous every-second-bolt (4/8) policy.
  -- The cadence persists across bursts and across 2D/3D presentations.
  -- All four visible strikes may remain, only thunder voices are less frequent.
  local audible = nil
  local audibleCount = count
  if psychic then
    audible = {}
    audibleCount = 0
    local serial = tonumber(Audio._psychicBoltCounter) or 0
    for i = 1, count do
      serial = serial + 1
      local phase=serial % 8
      if phase == 2 or phase == 4 or phase == 6 then
        audible[i] = true
        audibleCount = audibleCount + 1
      end
    end
    Audio._psychicBoltCounter = serial
  end

  local primaryIndex, primaryDistance = nil, math.huge
  if psychic then
    for i, raw in ipairs(distances) do
      if audible[i] then
        local d = math.max(0, tonumber(raw) or tonumber(mix.fallbackDistance) or 320)
        if d < primaryDistance then primaryDistance, primaryIndex = d, i end
      end
    end
  end
  local visualAt = tonumber(event.visualAt) or tonumber(Audio._audioClock) or 0
  local farStart = tonumber(mix.psychicFarStart) or 420

  for i, distance in ipairs(distances) do
    if (not psychic) or audible[i] then
      local meta = type(strikeMeta)=="table" and strikeMeta[i] or (event.frontRemote and event or nil)
      distance = math.max(0, tonumber(distance) or tonumber(mix.fallbackDistance) or 320)
      local dg = thunderDistanceGain(distance)
      local dueAt = visualAt + thunderDistanceDelay(distance)
      local role, pitch, eventGain, highGain
      if psychic then
        local nearRole = i == primaryIndex and "crack" or "boom"
        role = distance >= farStart and "farBoom" or nearRole
        pitch,eventGain,highGain=psychicThunderTone(role,dg,distance,nearRole)
        if i ~= primaryIndex then
          dueAt = dueAt + rangeRand(mix.psychicSecondaryStaggerMin or 0.035,
                                    mix.psychicSecondaryStaggerMax or 0.105)
        end
      else
        pitch, eventGain, highGain = ordinaryThunderTone(distance, meta and meta.class)
        if wxId=="DRAGONSTORM" and not event.legendaryPick then
          -- Preserve the near attack, stretch the body of the cell at range.
          -- Vary resonances locally without perturbing the simulation RNG.
          local phase=(tonumber(event.serial) or 0)*2.4+i*1.73
          local depth=absorption716(distance)
          pitch=pitch*(.92-.09*depth+.044*math.sin(phase))
          highGain=highGain*(.90-.24*depth)
        end
      end
      Audio._scheduledThunder[#Audio._scheduledThunder + 1] = {
        serial = event.serial, wxId = event.wxId, strikeRate = event.strikeRate, frontRemote = event.frontRemote,
        legendaryPick = event.legendaryPick, burstSize = count, audibleBurstSize = audibleCount, boltIndex = i,
        distance = distance, distanceGain = dg, visualAt = visualAt, dueAt = dueAt,
        psychicRole = role, pitch = pitch, eventGain = eventGain,
        toneHighGain = highGain,
        pan = meta and tonumber(meta.pan) or nil,
        lightningClass = meta and tostring(meta.class or "ground") or "ground",
        groundImpact = (not meta) or meta.groundImpact ~= false,
        strikeDx = meta and tonumber(meta.dx) or nil,
        strikeDz = meta and tonumber(meta.dz) or nil,
      }

      -- Keep one rolling body on the nearest audible bolt across the whole
      -- range. Secondary reflections emerge gradually as the cell recedes.
      local tailWeight=psychic and (i==primaryIndex and 1 or psychicDistanceT(distance)) or 0
      if tailWeight>.005 then
        local t=absorption716(distance)
        local tailRole=distance>=farStart and "farTail" or "rumble"
        local tp,tg,th=psychicThunderTone(tailRole,dg,distance)
        local delay=rangeRand(
          blend716(mix.psychicRumbleDelayMin or .16,mix.psychicFarTailDelayMin or .26,t),
          blend716(mix.psychicRumbleDelayMax or .28,mix.psychicFarTailDelayMax or .62,t))
        Audio._scheduledThunder[#Audio._scheduledThunder + 1] = {
          serial=event.serial, wxId=event.wxId, strikeRate=event.strikeRate, frontRemote=event.frontRemote,
          legendaryPick=event.legendaryPick, burstSize=count, audibleBurstSize=audibleCount, boltIndex=i,
          distance=distance, distanceGain=dg, visualAt=visualAt,
          dueAt=visualAt+thunderDistanceDelay(distance)+delay,
          psychicRole=tailRole, pitch=tp, eventGain=tg*tailWeight,
          toneHighGain=th, isRumbleLayer=true,
          pan=meta and tonumber(meta.pan),strikeDx=meta and tonumber(meta.dx),strikeDz=meta and tonumber(meta.dz),
          lightningClass=meta and tostring(meta.class or "ground") or "ground",
          groundImpact=(not meta) or meta.groundImpact~=false,
        }
      end
    end
  end

  table.sort(Audio._scheduledThunder, function(a, b)
    return (tonumber(a.dueAt) or 0) < (tonumber(b.dueAt) or 0)
  end)
end
Audio.scheduleBoltThunder = scheduleBoltThunder

local fallbackDistanceOne = { 320 }
local function resolveStrikeEvents(now)
  local pending = Audio._pendingStrikeEvents or {}
  local hasWorldDistanceBridge = Lightning and type(Lightning.takeWorldStrikeBatch) == "function"
  local grace = hasWorldDistanceBridge
      and math.max(0, tonumber((Audio.THUNDER_MIX or {}).fallbackGrace) or 0.12)
      or 0
  local w = 0
  for r = 1, #pending do
    local event = pending[r]
    local batch = nil
    if hasWorldDistanceBridge then
      local ok, got = pcall(Lightning.takeWorldStrikeBatch, event.serial)
      if ok then batch = got end
    end
    if batch and type(batch.distances) == "table" and #batch.distances > 0 then
      scheduleBoltThunder(event, batch.distances, batch.strikes)
    elseif (tonumber(now) or 0) - (tonumber(event.createdAt) or 0) >= grace then
      fallbackDistanceOne[1] = tonumber((Audio.THUNDER_MIX or {}).fallbackDistance) or 320
      scheduleBoltThunder(event, fallbackDistanceOne)
    else
      w = w + 1
      if w ~= r then pending[w] = event end
    end
  end
  for i = #pending, w + 1, -1 do pending[i] = nil end
  Audio._pendingStrikeEvents = pending
end
Audio.resolveStrikeEvents = resolveStrikeEvents

local function stopSlot(slot)
  if not slot then return end
  slot.air715,slot.pitch717,slot.high717=nil,nil,nil
  stopSource(slot.src)
  slot.file, slot.requested, slot.src, slot.level, slot.target, slot._lastVolume, slot._lastPitch, slot._playCheck = nil, nil, nil, 0, nil, nil, nil, 0
end

-- Stop the looping beds and wind, but LEAVE ONE-SHOTS ALONE.
--
-- A thunder clap is fired by a strike and lasts a second or two on its own. It
-- is not part of the bed and must not be cancelled when the bed stops -- doing
-- so cuts a clap off mid-sound, and if the bed-stop runs every frame (as it did
-- for snow-only storms) no clap is ever audible at all.
function Audio.stopBedsOnly()
  if Audio.detail715.src then stopSource(Audio.detail715.src) end
  Audio.detail715={level=0}
  for i = 1, 2 do stopSlot(Audio.slots[i]) end
  local w = Audio.wind
  if w then
    stopSource(w.src)
    w.src, w.file, w.requested, w.level, w._lastPitch, w._lastVolume = nil, nil, nil, 0, nil, nil
  end
  if Audio.windTail and Audio.windTail.src then stopSource(Audio.windTail.src) end
  Audio.windTail={level=0,file=nil}
  resetSandWind()
  Audio._bedFile = nil
end

-- Full stop, one-shots included. For leaving the world entirely -- a save
-- load, the title screen -- where a clap left ringing would be wrong.
function Audio.stopAllBeds()
  outside717,room717={},{}
  Audio._windPitch715,Audio._flow717=nil,nil
  Audio.stopBedsOnly()
  clearPreparedAudio(); Audio._prewarmSignature=nil
  if Audio._oneshots then
    for _, src in ipairs(Audio._oneshots) do stopSource(src) end
    Audio._oneshots = {}
  end
  Audio._oneshotMeta = setmetatable({}, { __mode = "k" })
  clearThunderQueues()
end

local function pickThunderForEvent(event, rollVoices)
  local pick = event and event.legendaryPick or nil
  if type(pick) ~= "string" or pick == "" then
    local dryThunder = false
    pcall(function()
      local def = Types.get and Types.get(event and event.wxId)
      if not def then def = State.current and State.current() end
      if def then dryThunder = (tonumber(Types.channel(def, "rain")) or 0) <= 0.02 end
    end)
    local dense = (tonumber(event and event.strikeRate) or 0) >= (tonumber((Audio.THUNDER_MIX or {}).denseRate) or 16)
    local burst = (tonumber(event and event.burstSize) or 1) > 1
    local names = (dryThunder or dense or burst) and Audio.THUNDER_DRY or Audio.THUNDER
    local cls=tostring(event and event.lightningClass or "ground")
    -- Cloud-only electricity carries a broader rolling body; nearby ground
    -- impacts retain the sharper transient. Distance still has final authority.
    if dryThunder then
      pick="thunder_clap"
    elseif event.isRumbleLayer then
      pick="thunder_roll"
    elseif event.psychicRole then
      pick="thunder_clap"
    elseif cls=="cloud_to_cloud" or cls=="intracloud" or cls=="sheet" then
      pick = "thunder_roll"
    elseif event.wxId=="DRAGONSTORM" then
      -- Ground impacts gradually favour sustained rolls as range increases.
      local variation=((tonumber(event.serial) or 0)*.618+(tonumber(event.boltIndex) or 1)*.381)%1
      pick=variation<absorption716(event.distance) and "thunder_roll" or "thunder_clap"
    elseif (tonumber(event and event.distance) or 999) < 145 then
      pick = "thunder_clap"
    else
      local r = (love.math and love.math.random or math.random)
      pick = names[r(#names)]
    end
  end
  if pick == "thunder_roll" then
    local maxRolls = math.max(0, math.floor(tonumber((Audio.THUNDER_MIX or {}).maxRolls) or 1))
    if rollVoices >= maxRolls then pick = "thunder_clap" end
  end
  return pick
end

local function applyThunderToneFilter(src, indoorMix, highCap)
  return applyIndoorFilter(src,"thunder",indoorMix,highCap)
end

-- Match the voxel camera basis. Rotation during sound propagation changes
-- the arrival azimuth, never the impact or the time of arrival.
local viewX716,viewZ716
local function pan715(dx,dz,pan)
  if dx and dz and dx*dx+dz*dz>.0001 and V.peek then
    -- Fetch the camera basis once per active update, including the arrival
    -- frame. A signed forward component keeps rear sources behind the head.
    if viewX716==nil then
      viewX716=false
      local A=V.peek("DramalessAtmos")
      if A and A._Voxel3D and A._cameraViewDirection and Settings.weatherStyle and Settings.weatherStyle()~="2d" then
        local x,_,z=A._cameraViewDirection(A._Voxel3D)
        if x and z then
          local n=math.sqrt(x*x+z*z)
          if n>.001 then viewX716,viewZ716=x/n,z/n end
        end
      end
    end
    if viewX716 then
      local n=math.sqrt(dx*dx+dz*dz)
      return (viewX716*dz-viewZ716*dx)/n,(viewX716*dx+viewZ716*dz)/n
    end
  end
  return math.max(-1,math.min(1,tonumber(pan) or 0))
end

local function place715(src,pan,forward)
  if not src.setPosition or not src.setRelative then return end
  if src.getChannelCount and src:getChannelCount()~=1 then return end
  -- Elevate diffuse sky sources on a unit hemisphere. Azimuth-only
  -- fallbacks have no depth information and stay in the front stereo arc.
  local side=pan*.86
  src:setRelative(true)
  if forward then
    local z=-forward*.86
    src:setPosition(side,math.sqrt(math.max(0,1-side*side-z*z)),z)
  else
    src:setPosition(side,0,-math.sqrt(1-side*side))
  end
end

local function position716(src,owner,pan,forward)
  if not owner.lastPan or math.abs(owner.lastPan-pan)>.018
      or (forward==nil)~=(owner.lastForward==nil)
      or (forward and math.abs(owner.lastForward-forward)>.018) then
    pcall(place715,src,pan,forward)
    owner.lastPan,owner.lastForward=pan,forward
  end
end
Audio.applyThunderToneFilter = applyThunderToneFilter

local function playThunderEvent(event, master, indoorMix)
  if type(event)~="table" then return false end
  local totalVoices, rollVoices = thunderVoiceCounts()
  local maxVoices = math.max(1, math.floor(tonumber((Audio.THUNDER_MIX or {}).maxVoices) or 48))
  if totalVoices >= maxVoices then
    -- Extremely defensive ceiling only. Normal worst-case PSYSTORM concurrency
    -- is well below 48, so ordinary gameplay still gives every bolt a voice.
    return false
  end

  local pick = pickThunderForEvent(event, rollVoices)
  local src = sourceFor(pick, pick=="thunder_roll" and streamLoop703() and "stream" or "static")
  -- Never pitch-stretch the legacy minute-long stereo bed as an echo.
  if src and pick=="thunder_roll" and event.isRumbleLayer and src.getChannelCount then
    local ok,n=pcall(src.getChannelCount,src)
    if ok and n~=1 then src=nil end
  end
  if not src and pick ~= "thunder_clap" then
    pick = "thunder_clap"
    src = sourceFor(pick, "static")
  end
  if not src then
    pcall(function() mod.log:warn("weather thunder sound failed to load (clap/roll/zapdos)") end)
    return false
  end

  local tg = 1
  pcall(function() tg = tonumber(audioCfg().thunderGain) or 1 end)
  local distanceGain = math.max(0, math.min(1, tonumber(event and event.distanceGain) or 1))
  local eventGain = math.max(0, tonumber(event and event.eventGain) or 1)
  local userThunder=Settings.thunderVolumeScale and Settings.thunderVolumeScale() or 1
  local vol = math.min(1, thunderVolume(master, tg) * userThunder * distanceGain * eventGain * acousticGain("thunder"))
  local pitch = tonumber(event and event.pitch)
  local pan,forward=pan715(event.strikeDx,event.strikeDz,event.pan)
  local okPlay,played = pcall(function()
    applyThunderToneFilter(src, indoorMix, event and event.toneHighGain)
    src:setVolume(vol)
    if pitch and src.setPitch then src:setPitch(math.max(0.25, math.min(2.0, pitch))) end
    pcall(place715,src,pan,forward)
    if src.setLooping then src:setLooping(false) end
    return src:play()
  end)
  if not okPlay or played==false then return false end

  local now = tonumber(Audio._audioClock) or 0
  Audio._oneshots = Audio._oneshots or {}
  Audio._oneshotMeta = Audio._oneshotMeta or setmetatable({}, { __mode = "k" })
  Audio._oneshots[#Audio._oneshots + 1] = src
  Audio._oneshotMeta[src] = {
    name = pick, _lastVolume=vol,lastPan=pan,lastForward=forward,
    weight=distanceGain*eventGain,frontRemote=event.frontRemote,
    dx=event and event.strikeDx,dz=event and event.strikeDz,pan=event and event.pan,
    startedAt = now,
    serial = event and event.serial,
    boltIndex = event and event.boltIndex,
    burstSize = event and event.burstSize,
    distance = event and event.distance,
    distanceGain = distanceGain,
    eventGain = eventGain,
    pitch = pitch,
    psychicRole = event and event.psychicRole,
    toneHighGain = event and event.toneHighGain,
    isRumbleLayer = event and event.isRumbleLayer or false,
    propagationDelay = event and ((tonumber(event.dueAt) or now) - (tonumber(event.visualAt) or tonumber(event.dueAt) or now)) or 0,
  }
  if not event.frontRemote and not event.isRumbleLayer and
      (event.wxId=="DRAGONSTORM" or event.wxId=="PSYSTORM") then
    local d=Audio.detail715
    local drive=distanceGain*eventGain
    -- A weak reflection cannot yank the field away from a nearby crack.
    if d.storm~=event.wxId or drive>=(d.drive or 0) then
      d.storm,d.drive=event.wxId,drive
      d.dx,d.dz=event.strikeDx,event.strikeDz
    end
  end
  if event.frontRemote then Audio._remotePlaying716=true end
  Audio._lastThunderAt = now
  return true
end
Audio.playThunderEvent = playThunderEvent

local function processScheduledThunder(now, master, indoorMix, canThunder, canRemote)
  resolveStrikeEvents(now)
  local list = Audio._scheduledThunder or {}
  local w = 0
  for r = 1, #list do
    local event = list[r]
    -- A listener can stand in clear air and still hear a distant storm.
    -- Conversely, muting or leaving Fronts retires pending remote arrivals.
    if event.frontRemote and not canRemote then
      -- discard
    elseif (tonumber(event.dueAt) or 0) <= now then
      if canThunder or event.frontRemote then playThunderEvent(event, master, indoorMix) end
    else
      w = w + 1
      if w ~= r then list[w] = event end
    end
  end
  for i = #list, w + 1, -1 do list[i] = nil end
  Audio._scheduledThunder = list
end
Audio.processScheduledThunder = processScheduledThunder

-- One streamed foreground texture. Cross weather identities only at
-- silence. A nearby funnel has priority over all general ambience.
local function incoming717(focus)
  local W=windEngine()
  if focus>.008 and W and W.direction and Scene.now.visible=="world" then
    local x,z=W.direction()
    local side,forward=pan715(x,z)
    if forward then return -side*focus,-forward*focus end
  end
  return 0,0
end

local function detailTarget715(id,rain,snow,thunderOn,thunderGain)
  local wind=audioCfg().wind~=false
  local d=Audio.detail715
  local t=Audio._audioClock
  if wind and V.peek and Scene.now.visible=="world" and not Scene.now.indoors then
    local T=V.peek("Tornado")
    if T and T.sound715 then
      local level,x,z,water=T.sound715()
      if level>(d.file=="wx_vortex" and .015 or .035) then
        local side,forward=pan715(x,z)
        return "wx_vortex",.82*level,.80+.16*level+.085*water+.016*math.sin(t*.81),
          "wind",side,.43+.57*level,forward
      end
    end
  end
  if (id=="DRAGONSTORM" or id=="PSYSTORM") and thunderOn then
    local psy=id=="PSYSTORM"
    local flash=clamp01(Lightning.flash and Lightning.flash("soft") or 0)
    local power=clamp01(Audio.channelForContext("strike")/(psy and 84 or 7))
    local drive=d.drive or 0
    local drift=math.sin(.33*t)
    local charge=clamp01(.38+.22*math.sin(t*1.32+drift*1.6)+.16*math.sin(t*2.21-drift)
        +flash*.31+drive*.46)
    local side,forward=pan715(d.dx,d.dz)
    local focus=drive*.73
    -- Along the Dragon cell's frozen flank the crackle recedes under snow.
    local ice=psy and 0 or Audio._ice717 or 0
    return "wx_corona",power*(.17+.38*charge)*thunderGain*(1-.38*ice),
      (psy and 1.04 or .77)+charge*.08+.018*drift-.065*ice,"thunder",side*focus,
      (.62+.36*charge)*(1-.32*ice),
      (forward or 0)*focus
  end
  if wind and (id=="SWARM" or id=="FLOCKSTORM") then
    local bugs=id=="SWARM"
    local flow=Audio._flow717 or 0
    local lift=clamp01(.48+.21*flow+.23*math.sin(t*.76+flow)+.16*math.sin(t*1.91))
    local side,forward=0,nil
    local W=windEngine()
    if W and W.direction then
      local x,z=W.direction()
      -- Arrive upwind, cross the listener, then pass downwind.
      local along=.55*math.sin(t*(bugs and .56 or .38))
      local across=.23*math.sin(t*.81+1.7)
      side,forward=pan715(x,z)
      if forward then side,forward=side*along+forward*across,forward*along-side*across end
    end
    return bugs and "wx_swarm" or "wx_wings",clamp01(Audio.channelForContext("debris"))*(bugs and .32 or .58)*lift,
      (bugs and 1.02 or .89)+.07*lift,"wind",side,.88,forward
  end
  if snow>.035 and (id=="SNOW_LIGHT" or id=="BLIZZARD" or id=="THUNDERSNOW" or id=="SLEET") then
    -- Snow channels span 1.35 (sleet) to 9 (electrified whiteout).
    -- A falling flake is much quieter than a wind-driven sheet of grains.
    local flow=Audio._flow717 or 0
    local density=clamp01(snow/5.5)
    local drift=density*(.18+.44*flow)
    local side,forward=incoming717(.80*flow)
    return "wx_spindrift",drift,.84+.13*density+.12*flow,"rain",side,.62+.34*flow,forward
  end
  if rain>.03 and audioCfg().materialResponse~=false
      and (not Settings.surfaceWeatherAudioOn or Settings.surfaceWeatherAudioOn()) then
    local q=room717.model
    local cover=math.max(id=="VERDANT_RAIN" and .81 or 0,q and q.canopy or 0)
    if cover>(d.file=="wx_canopy" and .12 or .20) then
      local flow=Audio._flow717 or 0
      local side,forward=incoming717(math.min(.55,flow*1.45))
      local beat=math.sin(.78*t+.75*math.sin(t*.37))
      local gain=.64*clamp01(rain*1.7)*cover*(.92+.08*beat+.12*flow)
      return "wx_canopy",gain,1.04-.11*clamp01(rain)+.055*flow+.017*beat,"rain",side,1,forward
    end
  end
end
local function updateDetail715(dt,id,master,indoor,rain,snow,thunderOn,thunderGain)
  local d=Audio.detail715
  if d.storm then
    d.drive=d.drive*math.exp(-dt*1.8)
    if d.drive<.008 or not thunderOn or d.storm~=id then
      d.storm,d.drive,d.dx,d.dz=nil,nil,nil,nil
    end
  end
  local file,level,pitch,kind,pan,high,forward=detailTarget715(id,rain,snow,thunderOn,thunderGain)
  if (level or 0)<.002 then file=nil end
  if d.src and d.file~=file then
    d.level=math.max(0,d.level-dt*2.8)
    if d.level>.001 and (d.kind~="thunder" or thunderOn) and (d.kind~="wind" or audioCfg().wind~=false) then
      pcall(setVolumeIfChanged,d.src,d,d.level*master*acousticGain(d.kind))
      return
    end
    stopSlot(d)
    d.lastPan=nil
  end
  if not file then return end
  if not d.src then
    d.src=sourceFor(file,"stream")
    if not d.src then return end
    d.file,d.level,d.kind=file,0,kind
    d.smoothPitch,d.smoothHigh=pitch,high
    d.side,d.forward,d.lastPan,d.lastForward=pan,forward,nil,nil
    local ok,played=pcall(function()
      d.src:setLooping(true)
      d.src:setVolume(0)
      return d.src:play()
    end)
    if not ok or played==false then stopSlot(d);return end
  end
  d.level=d.level+(level-d.level)*(1-math.exp(-dt*4.8))
  local rate=1-math.exp(-dt*8)
  d.smoothPitch=blend716(d.smoothPitch,pitch,rate)
  d.smoothHigh=blend716(d.smoothHigh,high,rate)
  if kind=="thunder" then
    d.side,d.forward=blend716(d.side,pan,rate),blend716(d.forward,forward,rate)
    pan,forward=d.side,d.forward
  end
  position716(d.src,d,pan,forward)
  pcall(setPitchIfChanged,d.src,d,d.smoothPitch)
  applyIndoorFilter(d.src,kind,indoor,d.smoothHigh)
  pcall(setVolumeIfChanged,d.src,d,d.level*master*acousticGain(kind))
end

-- Protected, reusable source operations. Stereo beds already have a diffuse
-- sound field. Only the mono precipitation detail takes a world bearing.
local function rainLevel717(slot,dt,master,indoor,range,pitch)
  local src=slot.src
  local vol=math.min(1,slot.level*master*acousticGain("rain"))
  local k=1-math.exp(-dt*4)
  if slot.target>0 then
    slot.air715=blend716(slot.air715 or range,range,k)
    slot.pitch717=blend716(slot.pitch717 or pitch,pitch,k)
  end
  local air=slot.air715 or 0
  applyIndoorFilter(src,"rain",indoor,1-.84*air)
  setPitchIfChanged(src,slot,(slot.pitch717 or pitch)-.055*air)
  setVolumeIfChanged(src,slot,vol)
  slot._playCheck=(slot._playCheck or 0)+dt
  if slot.target>0 and vol>.01 and slot._playCheck>=.1 then
    slot._playCheck=0
    if src.isPlaying and not src:isPlaying() then src:play() end
  end
end

local function windLevel717(w,dt,master,indoor,pitch,high)
  w.high717=blend716(w.high717 or high,high,1-math.exp(-dt*5))
  applyIndoorFilter(w.src,"wind",indoor,w.high717)
  setPitchIfChanged(w.src,w,pitch)
  setVolumeIfChanged(w.src,w,w.level*master*acousticGain("wind"))
end

function Audio.update(dt)
  viewX716=nil
  if not (love and love.audio) then return end
  dt = tonumber(dt) or 0
  if dt <= 0 then return end
  if dt > 0.25 then dt = 0.25 end

  -- TITLE/HOME-SCREEN NON-INTERFERENCE.
  --
  -- Weather FX owns only the Sources it created. Older builds called
  -- stopAllBeds() on *every title-screen frame*. Even though that function
  -- targets Weather FX Sources, repeatedly mutating/stopping Sources while the
  -- engine is starting its own title cry can disturb shared/quirky backends.
  -- Clean up exactly once when leaving a live world, then do absolutely no
  -- audio work until a map/battle exists again. A cold boot on the title screen
  -- therefore never touches love.audio Sources at all.
  local worldAudio = inOverworldAudio()
  if not worldAudio then
    if Audio._worldAudioWasActive then
      Audio.stopAllBeds()
    end
    Audio._worldAudioWasActive = false
    Audio._wxId = nil
    Audio._bedFile = nil
    Audio._frameAudioCfg = nil
    return
  end
  Audio._worldAudioWasActive = true

  -- WEATHER=OFF is a hard audio boundary, distinct from AUTO. Stop loops,
  -- ringing thunder and queued strike arrivals once on the transition, then do
  -- no weather-audio work until the ladder is re-enabled.
  local liveWeatherLevel=tonumber(State.level)
  local hardWeatherOff = (liveWeatherLevel~=nil and liveWeatherLevel<=0)
      or (Settings.weatherDisabled and Settings.weatherDisabled())
  local opening=V.peek and V.peek("ClearSky688")
  if hardWeatherOff or (opening and opening.active()) then
    if not Audio._hardWeatherOff then
      Audio.stopAllBeds()
      if hardWeatherOff and Lightning and Lightning.reset then pcall(Lightning.reset) end
      Audio._wxId,Audio._bedFile,Audio._frameAudioCfg=nil,nil,nil
    end
    Audio._hardWeatherOff=true
    return
  end
  Audio._hardWeatherOff=false

  local rootCfg=Config.get(); Audio._frameAudioCfg=(rootCfg and rootCfg.audio) or {}
  Audio._audioClock = (tonumber(Audio._audioClock) or 0) + dt
  local indoorMix = stepIndoorMix(dt)

  local master = Audio.masterGain()
  if master<=0 then
    if not Audio._muted715 then Audio.stopAllBeds() end
    Audio._muted715=true
    Audio._lastStrikeSerial=tonumber(Lightning.strikeSerial) or 0
    Lightning.justStruck=false
    if styleIsFronts() then
      local D=distantWeather()
      if D and D.takeThunderEvents then D.takeThunderEvents() end
    end
    return
  end
  Audio._muted715=false
  -- One authoritative weather snapshot per audio frame. The old path called
  -- State.current() repeatedly through bed/rain/thunder/wind branches.
  local current = State.current and State.current() or nil
  local wxId = State.id or (current and current.id) or nil
  if type(wxId) == "string" then wxId = wxId:upper() end


  local targetWxId = State.softTo and tostring(State.softTo):upper() or nil
  local syn = nil
  if targetWxId and State.synoptic then
    local v=State.synoptic()
    if type(v)=="table" and v.active then syn=v end
  end

  -- Prepare known audio before any audible bed/wind/thunder decision this frame.
  Audio.prewarmForWeather(wxId,targetWxId,current,master)
  sampleAcoustics717(dt)
  local fronts=styleIsFronts()

  -- Bed identity follows the source/target WEATHER family, while gain follows
  -- the continuous precipitation channels below. This lets rain audio emerge
  -- with the first real drops during a natural onset instead of staying silent
  -- until State.id commits. Manual selections still snap State.id immediately.
  local wantFile, wantGain = nil, 0
  -- Continuous rain bed: rain-family weather with an audible precipitation context.
  -- Multi-layer 60s seamless beds remove audible loop pauses.
  local rainCh = Audio.channelForContext("rain",current)
  local snowCh = Audio.channelForContext("snow",current)
  local hailCh = Audio.channelForContext("hail",current)
  -- The rain recording follows liquid and pellet flux. Leftover snow
  -- during a handoff cannot start a wet bed or force it to full volume.
  local precipCh=rainCh
  if hailCh > precipCh then precipCh = hailCh end

  -- A finite storm front owns its rain bed by PHYSICAL distance, not by the
  -- player's locally eased precipitation channel. Crossing the rain footprint
  -- therefore does not revoke audio: the bed remains at authored full gain
  -- throughout the footprint, then falls off smoothly from its physical edge.
  -- `present` intentionally remains true a little beyond audible range so the
  -- local eased channel cannot briefly reassert a full-volume bed behind a
  -- receding front.
  local frontRain=nil
  if fronts then
    local DW=distantWeather()
    if DW and DW.rainAudio then
      local ok,q=pcall(DW.rainAudio)
      if ok and type(q)=="table" and q.present and q.weather then frontRain=q end
    end
  end
  local frontGain=frontRain and math.max(0,math.min(1,tonumber(frontRain.gain) or 0)) or 0
  local frontWxId=frontRain and tostring(frontRain.weather):upper() or nil
  local frontOwnsRain=frontWxId and rainFamilyId(frontWxId) or false

  local precipAudible = precipCh > 0.02
  local bedWxId, bedDef = wxId, current
  if frontOwnsRain then
    bedWxId=frontWxId
    bedDef=Types.get and Types.get(frontWxId) or nil
    precipAudible=frontGain>0.002
  end
  if (not frontOwnsRain) and syn and targetWxId then
    local targetDef = Types.get and Types.get(targetWxId) or nil
    local sourceRain = rainFamilyId(wxId)
    local targetRain = rainFamilyId(targetWxId)
    if sourceRain and targetRain then
      -- Existing rain/storm audio changes character around the middle of the
      -- precipitation handoff instead of at the final id commit.
      if (tonumber(syn.precipU) or 0) >= 0.50 then bedWxId,bedDef=targetWxId,targetDef end
    elseif targetRain and precipAudible then
      bedWxId,bedDef=targetWxId,targetDef
    elseif sourceRain then
      bedWxId,bedDef=wxId,current
    end
  end
  local authoredHail = bedDef and tonumber(Types.channel(bedDef,"hail")) or 0
  local allowRainSfx = master > 0 and (rainFamilyId(bedWxId) or authoredHail > 0.02) and precipAudible
  -- A weather listed as `false` in BEDS is deliberately silent and must not be
  -- given the generic rain bed by the fallback below -- that fallback exists so
  -- an UNLISTED rain type still gets rain, not to override an explicit choice.
  local silentBed = bedDef and bedDef.id and Audio.BEDS[bedDef.id] == false or false
  -- THE FALLBACK MUST NOT INVENT RAIN.
  --
  -- Every bed in assets/sounds is a RAIN recording. The fallback below exists
  -- so an UNLISTED rain type still gets rain -- it was never meant to give a
  -- rain bed to a weather with no rain in it.
  --
  -- The `silentBed` check above matches State.current().id against BEDS, which
  -- only works for the base weather. A weather VARIANT has its own id, is not
  -- in BEDS, and so slipped past it: bedFor() returned nil (the def has no rain
  -- channel), the fallback then handed it the generic rain bed, and
  -- THUNDERSNOW sounded like rain again a minute in -- once a variant became
  -- active.
  --
  -- Matching ids cannot cover weathers this table has never heard of. Ask the
  -- weather instead: no rain channel, no rain bed. That holds for THUNDERSNOW,
  -- for its variants, and for anything added later.
  -- RAIN THE WEATHER HAS, NOT RAIN THE CHANNEL CURRENTLY SHOWS.
  --
  -- `State.channel("rain")` is the LIVE value: eased between weathers and
  -- pushed around by the drifting front system. For a snow-only weather it
  -- starts at 0 and can creep above the threshold later as a neighbouring
  -- front bleeds in -- which is why THUNDERSNOW was silent at first and started
  -- sounding like rain roughly a minute in. The gate was reading a number that
  -- legitimately changes, so it legitimately unlocked.
  --
  -- The bed should follow what the WEATHER is, and THUNDERSNOW is snow-only for
  -- its whole duration. Read the definition's own rain channel, which is
  -- static, and fall back to the live value only when there is no definition to
  -- ask.
  local defRain = bedDef and tonumber(Types.channel(bedDef, "rain")) or nil
  local defHail = bedDef and tonumber(Types.channel(bedDef, "hail")) or nil
  local hasRainChannel
  if defRain ~= nil then hasRainChannel = defRain > 0.02 else hasRainChannel = rainCh > 0.02 end
  local hasHailChannel
  if defHail ~= nil then hasHailChannel = defHail > 0.02 else hasHailChannel = hailCh > 0.02 end
  local wantFallback,wantStream=nil,false
  if allowRainSfx and not silentBed and (hasRainChannel or hasHailChannel or bedFor(bedDef)) then
    local bed = bedFor(bedDef)
    if (not bed or not bed.file) and hasRainChannel then
      bed = { file = "rain", gain = 0.55 }
    end
    -- In 3D + Fronts, ask the Weather Director for its best-match recording.
    -- Today the supplied Sleet/Hail recordings are primary and the original
    -- Weather FX rain beds remain in the plan as fallbacks; future uploaded
    -- sounds can extend the same pool without another mixer rewrite.
    if bed and bed.file then
      local plan=fronts and plan717(bedWxId)
      if plan and plan.kind=="bed" then
        wantFile,wantFallback=plan.file,plan.fallback or bed.fallback
      else
        wantFile,wantFallback=bed.file,bed.fallback
      end
      wantStream=bed.stream==true or streamLoop703()
      if frontOwnsRain then
        -- Distance is the only spatial attenuation for a front rain bed. At or
        -- inside the physical precipitation edge frontGain is 1.0, so the bed
        -- reaches exactly its authored full weather gain. Only after exiting
        -- can the target begin to decrease.
        wantGain = (bed.gain or 0.6) * frontGain
      else
        -- A tiny live channel used to wake the bed at 58% of authored gain.
        local onset=smooth01((precipCh-.02)/.26)
        wantGain=(bed.gain or .6)*.8*math.min(1.2,.5+precipCh*.65)*onset
        if wantGain<.001 then wantFile=nil end
      end
    end
  else
    -- Weather changed away from rain, or no audible precipitation context: stop.
    wantFile, wantGain = nil, 0
  end

  local weatherChanged = wxId ~= Audio._wxId
  if weatherChanged or wantFile ~= Audio._bedFile then
    Audio._wxId = wxId
    Audio._bedFile = wantFile
    -- Ordinary weather handoffs are SOFT audio boundaries. Keep the outgoing
    -- bed alive in the spare slot while its level ramps to zero; the incoming
    -- bed starts in the other slot at zero. This is the cross-fade the module's
    -- two-slot design was built for. The previous path called stopSlot() here,
    -- so every rain<->storm identity change clicked/restarted instead of fading.
    --
    -- Do not call stopAllBeds() merely because the new weather has no rain bed:
    -- that also kills the independent wind loop. Snow->blizzard therefore used
    -- to restart the SAME wind Source even though both weathers continuously
    -- own wind. Hard stops remain reserved for title/unload, WEATHER=OFF and
    -- invalidate().
    for i = 1, 2 do
      local slot = Audio.slots[i]
      if slot and slot.file and (slot.requested or slot.file) ~= wantFile then slot.target = 0 end
    end
    -- A transition BETWEEN lightning weathers may keep a clap already in
    -- flight. A transition INTO a non-lightning weather must not: RAIN and
    -- HEAVY are rain-only from the first frame selected.
    if weatherChanged and not strikeWeatherId(wxId) then
      -- Local strikes must not replay after a quick storm -> clear -> storm
      -- selection. A distant cell owns its own propagation across this edge.
      for i=#Audio._oneshots,1,-1 do
        local src=Audio._oneshots[i]
        local meta=Audio._oneshotMeta[src]
        if not (meta and meta.frontRemote) then
          stopSource(src)
          Audio._oneshotMeta[src]=nil
          table.remove(Audio._oneshots,i)
        end
      end
      for i=#Audio._scheduledThunder,1,-1 do
        if not Audio._scheduledThunder[i].frontRemote then table.remove(Audio._scheduledThunder,i) end
      end
      for i=#Audio._pendingStrikeEvents,1,-1 do Audio._pendingStrikeEvents[i]=nil end
      Audio._lastStrikeSerial = tonumber(Lightning.strikeSerial) or Audio._lastStrikeSerial or 0
      Lightning.justStruck = false
    end
    -- Bed file swap between lightning-capable storms must NOT cut thunder mid-clap.
  end

  if not allowRainSfx then
    -- Fade any rain recording away; never hard-stop wind or thunder merely
    -- because the current frame has no audible rain bed.
    for i = 1, 2 do
      local slot = Audio.slots[i]
      if slot and slot.file then slot.target = 0 end
    end
    Audio._bedFile = nil
  end

  if wantFile and not slotFor(wantFile) then
    local slot = freeSlot()
    if slot then
      -- Rapid A->B->C retargets can temporarily occupy both slots. Reclaim only
      -- the quietest old voice; the ordinary two-weather case never hard-cuts.
      if slot.file then stopSlot(slot) end
      slot.requested,slot.level,slot.target = wantFile,0,wantGain
      local actual
      slot.src,actual=sourceForSpec(wantFile,wantFallback,wantStream and "stream" or "static")
      slot.file=actual or wantFile
      if slot.src then
        pcall(function()
          slot.src:setLooping(true)
          slot.src:setVolume(0)
          slot.src:play()
        end)
      else
        slot.file,slot.requested,slot.target = nil,nil,nil
      end
    end
  end

  local seconds = 0.30
  local range=frontOwnsRain and smooth01((tonumber(frontRain.edge) or 0)/1150) or 0
  local wet=frontOwnsRain and frontGain or clamp01(precipCh)
  local bedPitch=.974+.035*wet+.025*(Audio._flow717 or 0)
  if bedWxId=="FREEZING_RAIN" then bedPitch=bedPitch+.062
  elseif bedWxId=="HAIL" then bedPitch=bedPitch+.045*clamp01(hailCh)
  elseif bedWxId=="SLEET" then bedPitch=bedPitch-.036*clamp01(snowCh)
  elseif bedWxId=="DRAGONSTORM" or bedWxId=="HEAVY_RAIN" then bedPitch=bedPitch-.045 end
  for i = 1, 2 do
    local slot = Audio.slots[i]
    if slot and slot.file then
      local target = (allowRainSfx and (slot.requested or slot.file) == wantFile) and wantGain or 0
      slot.target = target
      local step = dt / seconds
      if slot.level < target then
        slot.level = math.min(target, slot.level + step)
      elseif slot.level > target then
        slot.level = math.max(target, slot.level - step)
      end
      if slot.src then pcall(rainLevel717,slot,dt,master,indoorMix,range,bedPitch) end
      if target <= 0 and (slot.level or 0) <= 0.0001 then stopSlot(slot) end
    end
  end

  -- ------- wind
  do
    local want,wFile=0,nil
    local windOk=master>0
    local windCfg=audioCfg()
    if windCfg and windCfg.wind==false then windOk=false end
    local windActive,windPitch,windHigh=false,1.0,1
    local flow=0
    Audio._ice717=0
    local gust,procedural=0,0
    local windDef=current
    if windOk then
      gust=Audio.channelForContext("gust",current)
      if gust>0.05 then
        windActive=true
        procedural=1.0
        local p=1.0
        local WE=windEngine()
        if WE then
          local ws=WE.peek and WE.peek() or (WE.state and WE.state())
          if ws then
            procedural=math.max(0,math.min(1,tonumber(ws.audio) or 0))
            p=tonumber(ws.pitch) or 1
          end
        end
        flow=clamp01(math.min(1,gust)*procedural)
        local base=math.max(.82,math.min(1.08,p))
        -- Low airborne load softens hiss. Deep squalls have more low body,
        -- while abrasive ash gusts are much softer than sand blasts.
        windHigh=.66+.34*math.sqrt(flow)
        if wxId=="DRAGONSTORM" or wxId=="BRAWL_WIND" then base=base*.91
        elseif wxId=="ASHFALL" or wxId=="SMOG" then base=base*.95;windHigh=windHigh*.73
        elseif wxId=="GALE" then base=base*1.04 end
        Audio._windPitch715=(Audio._windPitch715 or base)+(base-(Audio._windPitch715 or base))*(1-math.exp(-dt*5))
        windPitch=Audio._windPitch715
        if syn and targetWxId and (tonumber(syn.windU) or 0)>0.35 and Types.get then
          windDef=Types.get(targetWxId) or current
        end
        wFile=Audio.windFileFor(windDef)

        local authoredGain=Audio.WIND.gain
        if wFile==Audio.BLIZZARD_WIND.file then authoredGain=Audio.BLIZZARD_WIND.gain end
        want=math.min(1,gust)*procedural*authoredGain*1.18

        -- Fronts mode adds a separate natural gust/lull scheduler on top of the
        -- physical WindEngine. Plain 2D/3D keep their existing continuous wind
        -- behavior; only the recording identities are replaced there.
        local envelope=frontWindEnvelope(dt,flow,fronts)
        want=want*envelope
        flow=flow*envelope

        -- Let the Weather Director choose the best available Fronts recording.
        -- The data-only plan keeps original sounds in the fallback pool.
        if fronts then
          local plan=plan717(windDef and windDef.id or wxId)
          if plan and plan.kind=="wind" then wFile=plan.file end
        end
        -- The frozen flank carries wind-driven snow. Keep the existing wind
        -- voice and crossfade tail; leave the rain bed on its own spatial gain.
        if wxId=="DRAGONSTORM" and not (Scene.now and Scene.now.indoors) and State.passage551 and State.directorAllows("wind") then
          local passage=State.passage551()
          if passage then
            local holding=Audio.wind.requested==Audio.BLIZZARD_WIND.file
            local snowMargin=holding and .02 or .07
            Audio._ice717=clamp01(passage.snowFlux-passage.rainFlux)
            if passage.snowFlux>snowMargin+math.max(passage.rainFlux,passage.gritFlux) then
              wFile=Audio.BLIZZARD_WIND.file
            end
          end
        end
      end
    end

    Audio._flow717=windActive and blend716(Audio._flow717 or flow,flow,1-math.exp(-dt*5)) or 0
    local w=Audio.wind
    if not windOk then
      if w.src then stopSlot(w) end
      if Audio.windTail.src then stopSlot(Audio.windTail) end
      local sw=Audio.sandWind
      if sw.voices[1].src or sw.voices[2].src or sw.lull>0 then resetSandWind() end
    elseif not windActive then
      if w and w.src then moveWindToTail() end
      fadeSandWindOut(dt,master,indoorMix)
    elseif wFile=="__sand_sequence__" then
      -- Sandstorm has its own two-voice sequential mixer. It still receives the
      -- exact same live wind-strength envelope as particles/cloud advection.
      if w and w.src then moveWindToTail() end
      updateSandWind(dt,want,windPitch,master,indoorMix,fronts)
    else
      if Audio.sandWind and ((Audio.sandWind.voices[1] and Audio.sandWind.voices[1].src)
          or (Audio.sandWind.voices[2] and Audio.sandWind.voices[2].src) or (Audio.sandWind.lull or 0)>0) then
        fadeSandWindOut(dt,master,indoorMix)
      end
      local requested=wFile
      -- A short excursion over the freezing boundary may reverse while the
      -- previous voice is still fading. Restore its cursor without decoding
      -- a third copy of the same wind recording.
      if Audio.windTail.src and Audio.windTail.requested==requested then
        Audio.wind,Audio.windTail=Audio.windTail,w
        w=Audio.wind
      end
      if w.src and w.requested and requested and w.requested~=requested then
        moveWindToTail()
      elseif w.src and (not w.requested) and w.file and requested and w.file~=requested then
        moveWindToTail()
      end
      if (not w.src) and requested then
        local fallback,kind=nil,streamLoop703() and "stream" or "static"
        if requested==Audio.BLIZZARD_WIND.file then
          fallback=Audio.BLIZZARD_WIND.fallback
          kind=Audio.BLIZZARD_WIND.stream and "stream" or "static"
        end
        local actual
        w.src,actual=sourceForSpec(requested,fallback,kind)
        w.file=actual or requested
        w.requested=requested
        if w.src then
          pcall(function()
            w.src:setLooping(true)
            w.src:setVolume(0)
            w.src:play()
          end)
          w.level=0
        end
      end
      local step=dt/0.35
      if (w.level or 0)<want then w.level=math.min(want,(w.level or 0)+step)
      elseif (w.level or 0)>want then w.level=math.max(want,(w.level or 0)-step) end
      if w.src then pcall(windLevel717,w,dt,master,indoorMix,windPitch,windHigh) end
    end
    updateWindTail(dt,master,indoorMix)
  end

  -- ------- one delayed thunder event per visible lightning bolt
  local age = Lightning.age or -1
  local thunderOn = true
  local a = audioCfg()
  local userThunder=Settings.thunderVolumeScale and Settings.thunderVolumeScale() or 1
  if a and a.thunder == false then thunderOn = false end
  -- Settings.get() is already guarded and frame-cached. Avoid a second pcall in
  -- this hot audio path; option changes invalidate the cached key immediately.
  local lightMode = tostring(Settings.get("lightning") or "full"):lower()
  if lightMode == "off" then thunderOn = false end

  local thunderWxId = wxId
  local weatherCanThunder = strikeWeatherId(wxId)
  if syn and targetWxId then
    local liveStrike=tonumber(State.ch and State.ch.strike) or 0
    local sourceHas=strikeWeatherId(wxId)
    local targetHas=strikeWeatherId(targetWxId)
    weatherCanThunder = liveStrike > 0.01 and (sourceHas or targetHas)
    if targetHas and (tonumber(syn.stormU) or 0) > 0.02 then thunderWxId=targetWxId
    elseif sourceHas then thunderWxId=wxId
    else thunderWxId=targetWxId end
  end
  if (tonumber(a.thunderGain) or 1)<=0 or userThunder<=0 then
    thunderOn=false
  end
  -- The distant wash has no local impacts beyond the wet footprint.
  local drops=rainCh
  if frontOwnsRain then
    drops=frontRain.inside and math.min(rainCh,frontGain) or 0
  end
  updateDetail715(dt,wxId,master,indoorMix,drops,snowCh,thunderOn,userThunder*(tonumber(a.thunderGain) or 1))
  if not thunderOn and (#Audio._oneshots>0 or #Audio._scheduledThunder>0 or #Audio._pendingStrikeEvents>0) then
    for _,src in ipairs(Audio._oneshots) do stopSource(src) end
    Audio._oneshots={}
    Audio._oneshotMeta=setmetatable({}, {__mode="k"})
    clearThunderQueues()
  end
  local canThunder = thunderOn and master > 0 and weatherCanThunder
  local serial = tonumber(Lightning.strikeSerial) or 0
  local lastSerial = tonumber(Audio._lastStrikeSerial) or 0
  local newStrike = serial > lastSerial
  if not newStrike and Lightning.justStruck == true then
    -- Legacy/tests may only raise justStruck. Give that event a synthetic
    -- monotonic serial so it still enters the same queue.
    serial = lastSerial + 1
    newStrike = true
  end
  if newStrike then
    Audio._lastStrikeSerial = serial
    Lightning.justStruck = false
    if canThunder then
      queueStrikeEvent(serial, tonumber(Audio._audioClock) or 0, thunderWxId, strikeRateNow())
    end
  end

  -- Distant StormCells own their electrical charge independently of the local
  -- weather. A clear map can therefore hear a storm several maps away. These
  -- events use the exact same speed-of-sound delay, attenuation and indoor
  -- filtering as local world bolts, but never create a duplicate local strike.
  local remoteFronts=fronts
  if not remoteFronts and Audio._remotePlaying716 then
    for i=#Audio._oneshots,1,-1 do
      local src=Audio._oneshots[i]
      local meta=Audio._oneshotMeta[src]
      if meta and meta.frontRemote then
        stopSource(src)
        Audio._oneshotMeta[src]=nil
        table.remove(Audio._oneshots,i)
      end
    end
    Audio._remotePlaying716=nil
  end
  if remoteFronts then
    -- Drain the single-consumer event stream while muted too. A later
    -- volume change must never play strikes from before the change.
    local DW=distantWeather();local events=DW and DW.takeThunderEvents and DW.takeThunderEvents() or nil
    if events and thunderOn and master>0 then
      local one=Audio._remoteDistanceOne or {0};Audio._remoteDistanceOne=one
      for i=1,#events do
        local e=events[i];e.visualAt=tonumber(Audio._audioClock) or 0
        one[1]=math.max(0,tonumber(e.distance) or 0)
        scheduleBoltThunder(e,one)
      end
    end
  end

  -- WorldLightning publishes the real distance of every bolt during the render
  -- pass. On the following update those distances resolve the scheduler event
  -- into individual arrivals. No cooldown is applied: two bolts mean two
  -- independent thunder voices, even while the first sound is still ringing.
  processScheduledThunder(tonumber(Audio._audioClock) or 0, master, indoorMix, canThunder, remoteFronts and thunderOn and master>0)

  -- Existing thunder can still be ringing while the player crosses a doorway.
  -- Re-apply the current occlusion mix so the transition affects the whole sound,
  -- not only one-shots that started after entering/leaving the building.
  -- Count the gain of competing voices, excluding the strongest arrival.
  -- A nearly inaudible echo should not duck a nearby strike by a full voice.
  -- Take headroom immediately and restore it gradually as the burst clears.
  local playing,overlap=pruneOneShots(true)
  local previous=Audio._overlap716 or 0
  if #playing>0 and overlap<previous then
    overlap=overlap+(previous-overlap)*math.exp(-dt*6)
  end
  Audio._overlap716=overlap
  local mixGain=thunderVolume(master,tonumber(a.thunderGain) or 1)
      *userThunder*acousticGain("thunder")/math.sqrt(1+.48*overlap)
  for _, src in ipairs(playing) do
    local meta = Audio._oneshotMeta and Audio._oneshotMeta[src]
    -- Preserve BOTH acoustic dimensions for the lifetime of the voice. The old
    -- maintenance pass reapplied only indoor occlusion, which cleared the
    -- distance low-pass outdoors one frame after a far thunder event began.
    -- Combining the current room mix with the event's immutable distance tone
    -- keeps distant lightning darker/lower while still muffling it further when
    -- the player steps indoors.
    applyThunderToneFilter(src, indoorMix, meta and meta.toneHighGain)
    local dg=meta and meta.distanceGain or 1
    local eg=meta and meta.eventGain or 1
    if meta and meta.dx and meta.dz then
      position716(src,meta,pan715(meta.dx,meta.dz,meta.pan))
    end
    pcall(setVolumeIfChanged,src,meta,mixGain*dg*eg)
  end
  viewX716=nil
  Audio.lastStrike = age

end

-- Force a bed to be audible this frame (used when rain/storm is drawn).
function Audio.nudgeFromVisual(weatherId, hasPrecipAnim, hasLightning)
  -- Visual rendering is NOT audio authority. This callback executes from the
  -- draw path after Audio.update(); allowing it to stop a bed makes sound depend
  -- on whether a 2D/3D frame happened to draw precipitation that frame, which is
  -- exactly how audio became audible only while gameplay was paused. Keep this
  -- as diagnostics only. Audio.update follows WeatherState + Scene every frame.
  Audio._lastVisualNudgeId=weatherId
  Audio._lastVisualPrecip=hasPrecipAnim==true
  Audio._lastVisualLightning=hasLightning==true
  return true
end


function Audio.describe()
  local playing = {}
  for i = 1, 2 do
    local s = Audio.slots[i]
    if s.file and (s.level or 0) > 0.01 then
      playing[#playing + 1] = ("%s%.0f%%"):format(s.file, s.level * 100)
    end
  end
  if (Audio.wind.level or 0) > 0.01 then
    playing[#playing + 1] = ("%s%.0f%%"):format(
      Audio.wind.file or "wind", Audio.wind.level * 100)
  end
  if Audio.detail715.src then playing[#playing+1]=Audio.detail715.file end
  if #playing == 0 then return "-" end
  return table.concat(playing, "+")
end

return Audio
