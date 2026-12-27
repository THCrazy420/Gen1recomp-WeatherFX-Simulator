-- WEATHER FRONTS.
--
-- Until now this mod had ONE weather.  It followed the player: walk out of
-- a blizzard and the blizzard came with you, because there was only ever a
-- single `State.id` and it described "the weather", not "the weather
-- somewhere".  That is fine for an effect and wrong for a world.
--
-- A front belongs to a PLACE.  Snow over Mahogany keeps snowing over
-- Mahogany after you leave, runs its own clock, and is still there when you
-- come back if it has not blown out.  The player is a visitor to whichever
-- front they are standing in.
--
-- =====================================================================
-- WHY REGIONS AND NOT MAPS
-- =====================================================================
--
-- Per-map weather sounds more accurate and is worse in play: crossing a map
-- boundary every twenty steps would mean the sky changing every twenty
-- steps, and a route split into three maps would have three weathers along
-- its length.  Weather systems are bigger than a screen.
--
-- So the world is divided into a few dozen REGIONS -- a town and the routes
-- around it -- and a front covers a whole region.  Walking from Route 30 to
-- Route 31 keeps the same sky because they are the same weather region; the
-- change happens at a boundary that feels like somewhere else.
--
-- Regions are matched by map-id PREFIX rather than an exhaustive list, so a
-- map mod that adds ROUTE_31_NORTH lands in the region its name implies
-- instead of falling through to nothing.
--
-- =====================================================================
-- WHAT MAKES IT A FRONT RATHER THAN A LOOKUP TABLE
-- =====================================================================
--
--   * Each region rolls its own weather on its own clock, using the same
--     weighting the global AUTO used -- so authored regional climate identity
--     still matters without inventing terrain-height weather.
--   * Fronts DRIFT.  When a region's spell ends it does not roll blind:
--     it is twice as likely to inherit what a neighbouring region already
--     has.  That is what turns independent rolls into weather that moves
--     across the map, and it is the whole reason `neighbours` exists.
--   * Everything runs whether or not the player is there.  A region the
--     player has never visited still has a sky, because the Pokegear card
--     needs to show one and because a front that only exists while watched
--     is not a front.
--
-- Cost: one table of ~30 numbers ticked per frame, and a roll per region
-- every few minutes.  Nothing here scales with anything.

local V = ...
local mod = V.mod
local Types = V.require("Types")
local Config = V.require("Config")
local FrontTopology = V.require("FrontTopology")
local WorldAtmosphere = V.require("WorldAtmosphere")

local Fronts = {}

-- ------- the map
--
-- `at` is the region's position on the Pokegear's 20x14 panel grid, which
-- is what lets the card draw a weather map rather than a list.  Kanto and
-- Johto are both here: this mod runs on both games, and a region table that
-- only knew one would leave the other with no fronts at all.
--
-- The coordinates are approximate by design -- close enough to read as a
-- map, not a survey.

Fronts.REGIONS = {
  -- ---- Johto  (continent tag drives which map page a marker may draw on)
  { id = "NEW_BARK", land = "johto",   label = "N.BARK",  at = { 16, 9 },
    maps = { "NEW_BARK", "ROUTE_29", "ROUTE_27" } },
  { id = "CHERRYGROVE", land = "johto", label = "CHERRY", at = { 14, 9 },
    maps = { "CHERRYGROVE", "ROUTE_30", "ROUTE_31" } },
  { id = "VIOLET", land = "johto",     label = "VIOLET",  at = { 12, 8 },
    maps = { "VIOLET", "SPROUT_TOWER", "RUINS_OF_ALPH", "ROUTE_32", "ROUTE_36" } },
  { id = "AZALEA", land = "johto",     label = "AZALEA",  at = { 12, 11 },
    maps = { "AZALEA", "SLOWPOKE_WELL", "ILEX_FOREST", "ROUTE_33", "ROUTE_34" } },
  { id = "GOLDENROD", land = "johto",  label = "GOLDEN",  at = { 9, 10 },
    maps = { "GOLDENROD", "NATIONAL_PARK", "ROUTE_35", "ROUTE_37" } },
  { id = "ECRUTEAK", land = "johto",   label = "ECRUTK",  at = { 9, 7 },
    maps = { "ECRUTEAK", "BURNED_TOWER", "TIN_TOWER", "ROUTE_38", "ROUTE_39" } },
  { id = "OLIVINE", land = "johto",    label = "OLIVIN",  at = { 6, 8 },
    maps = { "OLIVINE", "LIGHTHOUSE", "BATTLE_TOWER", "ROUTE_40", "ROUTE_41" } },
  { id = "CIANWOOD", land = "johto",   label = "CIANWD",  at = { 3, 8 },
    maps = { "CIANWOOD", "ROUTE_47", "ROUTE_48" } },
  { id = "MAHOGANY", land = "johto",   label = "MAHOGY",  at = { 13, 5 },
    maps = { "MAHOGANY", "LAKE_OF_RAGE", "ROUTE_42", "ROUTE_43", "ROUTE_44" } },
  { id = "BLACKTHORN", land = "johto", label = "BLACKT",  at = { 16, 5 },
    maps = { "BLACKTHORN", "DRAGONS_DEN", "ICE_PATH", "ROUTE_45", "ROUTE_46" } },
  { id = "MT_SILVER", land = "johto",  label = "MT.SLV",  at = { 18, 7 },
    maps = { "MT_SILVER", "SILVER_CAVE", "ROUTE_28" } },

  -- ---- Kanto
  { id = "PALLET", land = "kanto",     label = "PALLET",  at = { 4, 12 },
    maps = { "PALLET", "ROUTE_1", "ROUTE_21" } },
  { id = "VIRIDIAN", land = "kanto",   label = "VIRIDN",  at = { 4, 10 },
    maps = { "VIRIDIAN", "ROUTE_2", "ROUTE_22" } },
  { id = "PEWTER", land = "kanto",     label = "PEWTER",  at = { 4, 7 },
    maps = { "PEWTER", "MT_MOON", "ROUTE_3" } },
  { id = "CERULEAN", land = "kanto",   label = "CERULN",  at = { 9, 5 },
    maps = { "CERULEAN", "ROUTE_4", "ROUTE_5", "ROUTE_24", "ROUTE_25" } },
  { id = "VERMILION", land = "kanto",  label = "VERMIL",  at = { 9, 10 },
    maps = { "VERMILION", "ROUTE_6", "DIGLETTS_CAVE" } },
  { id = "LAVENDER", land = "kanto",   label = "LAVNDR",  at = { 13, 8 },
    maps = { "LAVENDER", "ROCK_TUNNEL", "ROUTE_10", "ROUTE_8", "ROUTE_12" } },
  { id = "CELADON", land = "kanto",    label = "CELADN",  at = { 7, 8 },
    maps = { "CELADON", "ROUTE_7", "ROUTE_16", "ROUTE_17", "ROUTE_18" } },
  { id = "FUCHSIA", land = "kanto",    label = "FUCHSA",  at = { 8, 12 },
    maps = { "FUCHSIA", "SAFARI", "ROUTE_13", "ROUTE_14", "ROUTE_15", "ROUTE_19" } },
  { id = "SAFFRON", land = "kanto",    label = "SAFFRN",  at = { 9, 8 },
    maps = { "SAFFRON", "ROUTE_9", "ROUTE_11" } },
  { id = "CINNABAR", land = "kanto",   label = "CINNBR",  at = { 4, 13 },
    maps = { "CINNABAR", "POKEMON_MANSION", "SEAFOAM", "ROUTE_20" } },
  { id = "INDIGO", land = "kanto",     label = "INDIGO",  at = { 2, 6 },
    maps = { "INDIGO", "VICTORY_ROAD", "ROUTE_23", "ROUTE_26" } },
}

Fronts.byId = {}
for i, r in ipairs(Fronts.REGIONS) do
  r.index = i
  Fronts.byId[r.id] = r
end

-- S202: regional weather inheritance uses real overworld corridors, NOT
-- the approximate Pokegear map-marker coordinates `at` (which overlap between
-- Johto and Kanto). Keep the Pokegear artwork/layout completely unchanged.
FrontTopology.apply(Fronts.REGIONS)

-- ------- which region a map is in

local cache = {}

function Fronts.regionFor(mapId)
  local id = tostring(mapId or "")
  if id == "" then return nil end
  local hit = cache[id]
  if hit ~= nil then return hit or nil end
  for _, region in ipairs(Fronts.REGIONS) do
    for _, prefix in ipairs(region.maps) do
      -- Map-family prefixes are token prefixes, not arbitrary substrings.
      -- ROUTE_1 may match ROUTE_1_GATE, but it must never capture ROUTE_10.
      local starts = id:sub(1,#prefix) == prefix
      local boundary = (#id == #prefix) or id:sub(#prefix+1,#prefix+1) == "_"
      if starts and boundary then
        cache[id] = region
        return region
      end
    end
  end
  cache[id] = false          -- remembered as "no region", not re-scanned
  return nil
end

-- ------- live state
--
-- One entry per region: what it is doing and how long is left.  Kept in the
-- mod's own save so a front survives a reload, which is the difference
-- between weather that lives somewhere and weather that is regenerated
-- whenever you look at it.

Fronts.state = {}
local trackSchedule660,blocked660=false,nil
-- Region lookup uses prefixes, whereas WeatherState's authored climate
-- table is indexed by exact map IDs. Represent each authored corridor with
-- one existing outdoor climate. A configured bias takes priority.
local climateMap660={
  INDIGO="INDIGO_PLATEAU",PALLET="ROUTE_21",VIRIDIAN="VIRIDIAN_FOREST",
  FUCHSIA="ROUTE_19",VERMILION="VERMILION_CITY",LAVENDER="LAVENDER_TOWN",
  CINNABAR="CINNABAR_ISLAND",
}
local function forecastMap(region)
  if trackSchedule660 then
    local bias=Config.get().bias
    if bias then
      for _,id in ipairs(region.maps) do if bias[id] then return id end end
    end
    if climateMap660[region.id] then return climateMap660[region.id] end
  end
  return region.maps[1]
end

local function rand()
  if love and love.math then return love.math.random() end
  return math.random()
end

-- The picker is WeatherState's, passed in rather than required, because
-- Fronts is loaded by WeatherState and requiring it back would be a cycle.
Fronts.pick = nil          -- set by WeatherState
Fronts.sunForbidden = nil  -- callback set by WeatherState; avoids dependency cycle

-- True until every region has rolled once.  A fresh save otherwise starts
-- with every front on CLEAR and rolls them independently over the next ten
-- minutes, so a player switching the mod on for the first time -- or
-- recording a video of it -- sees a dry world and reasonably concludes it
-- does nothing.  The GLOBAL AUTO clock has had a never-open-on-clear rule
-- since 2.2.1; the fronts never got it, which is the oversight this fixes.
Fronts.fresh = true

-- Every regional weather spell owns a persistent source identity. Two adjacent
-- regions may both be RAIN, but they are still two world systems with separate
-- lifecycles/trajectories. The serial changes only when that region begins a
-- new spell; camera/cull/player motion can never reroll it.
local function refreshSystem(region, st)
  st.serial = math.max(0, math.floor(tonumber(st.serial) or 0))
  local q = st.system
  if type(q) ~= "table" then q = {}; st.system = q end
  q.weather = st.id or Types.DEFAULT
  q.regionId = region.id
  q.sourceRegion = region.id
  q.land = region.land
  q.at = region.at
  q.left = tonumber(st.left) or 0
  q.serial = st.serial
  q.sourceKey = ("front:%s:%d"):format(region.id, st.serial)
  if st.primal555 then q.sourceKey=q.sourceKey..":primal555" end
  q.worldOwned = true
  return q
end

local function beginSpell(region, st, weather, left, primal)
  if blocked660 and blocked660[weather] then
    local fallback=blocked660[weather]
    if Config.weatherEnabled(fallback) and (not Fronts.canRoll or Fronts.canRoll(forecastMap(region),fallback)) then
      weather=fallback
    else
      weather=Types.DEFAULT
    end
    primal=nil
  end
  -- In the S202 air-field trial only, a repeated forecast is not a NEW front.
  -- Preserve sourceKey/StormCell identity across repeated same-weather checks.
  if not (WorldAtmosphere.enabled() and st.id == (weather or Types.DEFAULT)) then
    st.serial = math.max(0, math.floor(tonumber(st.serial) or 0)) + 1
  end
  st.primal555 = primal or nil
  st.id = weather or Types.DEFAULT
  if left ~= nil then st.left = left end
  return refreshSystem(region, st)
end

local function rollFor(region, first)
  -- S202 gated weather forecast is a consequence of the persistent atmosphere,
  -- not a random regional weather-category inheritance. Existing modes and
  -- private baseline retain the old picker byte-for-byte when this is OFF.
  if WorldAtmosphere.enabled() then
    local physical=WorldAtmosphere.forecast(region.id)
    if physical and Config.weatherEnabled(physical) then return physical end
  end
  local picked
  -- DRIFT: a front is twice as likely to inherit a neighbour's weather as
  -- to invent its own.  This is what makes the fronts move across the map
  -- instead of nineteen regions blinking independently.
  --
  -- Skipped on the OPENING roll, because at that moment every neighbour is
  -- still CLEAR -- inheriting from them would hand back the very thing the
  -- opening roll exists to avoid.
  if not first and rand() < (tonumber(Config.get().fronts.drift) or 0.5) then
    local n = region.neighbours
    if n and #n > 0 then
      local from = Fronts.state[n[math.max(1, math.ceil(rand() * #n))]]
      if from and from.id and not from.primal555 and Types.get(from.id).natural~=false
          and Config.weatherEnabled(from.id) and (not Fronts.canRoll or Fronts.canRoll(forecastMap(region),from.id)) then
        picked=from.id
      end
    end
  end
  if not picked and Fronts.pick then
    -- the region's OWN authored climate identity, using the same weighted roll
    -- the global AUTO uses; this is regional/lore climate, not terrain height
    local own=Fronts.state[region.id]
    picked = Fronts.pick(forecastMap(region), first and Types.DEFAULT or nil, own and own.id or nil)
  end

  -- The opening roll must not return CLEAR, and asking the weighted picker
  -- to exclude it is not enough on its own: the picker can legitimately
  -- come back with CLEAR when every other weight has been zeroed (a
  -- config that disables types, a `weight = 0`, a time of day that rules
  -- one out).  So the opening roll falls back to an explicit choice from
  -- the natural catalogue -- which is the one place in this mod where
  -- "anything but clear" is the actual requirement rather than a
  -- preference.
  if first and (not picked or picked == Types.DEFAULT) then
    local pool = {}
    for _, def in ipairs(Types.list) do
      if def.natural ~= false and def.id ~= Types.DEFAULT
          and Config.weatherEnabled(def.id) and (not Fronts.canRoll or Fronts.canRoll(forecastMap(region),def.id)) then
        pool[#pool + 1] = def.id
      end
    end
    if #pool > 0 then
      picked = pool[math.max(1, math.ceil(rand() * #pool))]
    end
  end

  return picked or Types.DEFAULT
end

-- How many regions open with weather on a fresh save.  Not all of them: a
-- world where every single region is doing something is as unconvincing as
-- one where none is, and clear skies somewhere are what make the weather
-- elsewhere read as weather.
Fronts.OPENING_FRONTS = 6

local function dwell(def)
  -- A diagnostic air-mass boundary updates forecasts on a short interval;
  -- unchanged categories keep their persistent storm sourceKey above.
  if WorldAtmosphere.enabled() then return 20 end
  local lo = math.max(12, (def.minMin or 4) * 1.5) * 60
  local hi = math.max(20, (def.maxMin or 10) * 1.5) * 60
  if hi < lo then hi = lo end
  return lo + rand() * (hi - lo)
end

function Fronts.ensure(region)
  local st = Fronts.state[region.id]
  if st then refreshSystem(region, st); return st end
  st = { id = Types.DEFAULT, left = 0, serial = 0 }
  Fronts.state[region.id] = st
  refreshSystem(region, st)
  return st
end

-- Every region ticks, including ones the player has never seen: a front
-- that only exists while watched is not a front, and the Pokegear card has
-- to show a sky over places the player is not standing in.
-- Rescale only the remaining regional weather lifetimes when the player
-- changes WEATHER DURATION. This deliberately leaves front movement math,
-- particles, clouds, wind and transition staging untouched.
function Fronts.rescaleRemaining(oldScale, newScale)
  oldScale = tonumber(oldScale) or 1
  newScale = tonumber(newScale) or 1
  if oldScale <= 0 or newScale <= 0 then return false end
  local ratio = newScale / oldScale
  if math.abs(ratio - 1) < 0.000001 then return false end
  for _, st in pairs(Fronts.state) do
    if type(st) == "table" and tonumber(st.left) and st.left > 0 then
      st.left = st.left * ratio
    end
  end
  return true
end

function Fronts.update(dt, speedScale, trackSchedule,blocked)
  trackSchedule660=trackSchedule==true
  blocked660=trackSchedule660 and blocked or nil
  if not Config.get().fronts.enabled then return end
  dt = tonumber(dt) or 0
  if dt <= 0 then return end
  if dt > 0.25 then dt = 0.25 end
  speedScale = tonumber(speedScale) or 1

  -- The opening roll: a handful of regions start with weather rather than
  -- the whole world starting dry.  Chosen by shuffling rather than by
  -- taking the first six, so it is not always the same corner of the map.
  if Fronts.fresh then
    Fronts.fresh = false

    -- PER CONTINENT, not across the whole world.
    --
    -- Shuffling all 22 regions and taking six could put every one of them
    -- in Johto -- roughly a one in fifty chance, and a certainty for
    -- somebody -- leaving a Gen 2 player who takes the train to Kanto in a
    -- region where nothing has started yet.  Splitting the roll means both
    -- halves of the world are weathered from the first frame, whichever
    -- one the player is standing in.
    --
    -- A continent with no regions (a Gen 1 game has no Johto ones by map
    -- id, though the table carries them) simply contributes none, so this
    -- costs nothing where it does not apply.
    local byLand = {}
    for _, region in ipairs(Fronts.REGIONS) do
      local land = region.land or "other"
      byLand[land] = byLand[land] or {}
      local list = byLand[land]
      list[#list + 1] = region
    end

    local lands = {}
    for land in pairs(byLand) do lands[#lands + 1] = land end
    table.sort(lands)                        -- stable, so runs are reproducible

    local perLand = math.max(1,
      math.floor(Fronts.OPENING_FRONTS / math.max(1, #lands) + 0.5))

    for _, land in ipairs(lands) do
      local list = byLand[land]
      for i = #list, 2, -1 do
        local j = math.max(1, math.ceil(rand() * i))
        list[i], list[j] = list[j], list[i]
      end
      for i = 1, math.min(perLand, #list) do
        local region = list[i]
        local st = Fronts.ensure(region)
        local id = rollFor(region, true)        -- never CLEAR
        beginSpell(region, st, id, math.max(4, dwell(Types.get(id)) * speedScale))
      end
    end
    if trackSchedule660 and not WorldAtmosphere.enabled() then
      -- Give the remaining regions genuine, staggered clear intervals.
      -- Leaving them at zero rolls every region in the loop immediately.
      for _,r in ipairs(Fronts.REGIONS) do
        local st=Fronts.ensure(r)
        if st.left<=0 then
          beginSpell(r,st,Types.DEFAULT,math.max(4,dwell(Types.get(Types.DEFAULT))*speedScale*(.15+.85*rand())))
        end
      end
    end
  end

  local night=Fronts.sunForbidden and Fronts.sunForbidden()
  for _, region in ipairs(Fronts.REGIONS) do
    local st = Fronts.ensure(region)
    if blocked660 and blocked660[st.id] then beginSpell(region,st,st.id,st.left) end
    -- A sunny front rolled during the day must not remain a SUNNY/HEATWAVE
    -- forecast after nightfall. Re-roll directly through WeatherState's picker
    -- (not neighbour drift, which could simply inherit another stale sunny front).
    if (night and Types.get(st.id).sunny) or (st.primal555 and not V.require("RegionalWeather555").allowed(st.id)) then
      local picked = Fronts.pick and Fronts.pick(forecastMap(region), st.id, st.id) or Types.DEFAULT
      if not picked or (night and Types.get(picked).sunny) then picked = Types.DEFAULT end
      beginSpell(region, st, picked, math.max(4, dwell(Types.get(picked)) * speedScale))
    end
    st.left = (st.left or 0) - dt
    if st.system then st.system.left = st.left end
    if st.left <= 0 then
      local id = rollFor(region, false)
      local event
      -- The optional rapid air-field model rechecks each forecast every 20 s.
      -- Preserve that model's independent source and cadence.
      if not WorldAtmosphere.enabled() then
        event=V.require("RegionalWeather555").evolution(st.id,id,Fronts.sunForbidden)
      end
      id=event or id
      local carry=trackSchedule660 and math.max(-dt,st.left) or 0
      beginSpell(region, st, id, math.max(4, dwell(Types.get(id)) * speedScale)+carry,event~=nil)
    end
  end
end

-- What is the weather over this map?  nil means "this map is in no region",
-- which is every interior and anywhere the table does not reach -- and the
-- caller falls back to the global weather, so nothing is lost.
function Fronts.weatherFor(mapId)
  if not Config.get().fronts.enabled then return nil end
  local region = Fronts.regionFor(mapId)
  if not region then return nil end
  local st = Fronts.state[region.id]
  return st and st.id or nil, region
end

-- Stable descriptor for the regional spell currently owning this map. Callers
-- must treat it as read-only; the table identity is retained for the life of the
-- spell so renderer/StormCell consumers can cache by sourceKey without churn.
function Fronts.systemFor(mapId)
  if not Config.get().fronts.enabled then return nil end
  local region=Fronts.regionFor(mapId); if not region then return nil end
  local st=Fronts.ensure(region)
  return refreshSystem(region, st)
end

local approachScratch={}
-- Return multiple independent neighboring spatial systems, not one weather ID.
-- Same-weather systems stay separate because sourceKey is region+spell serial.
-- The result is deterministically ordered by remaining spell life, then key.
function Fronts.approachingSystems(mapId,out,limit)
  out=out or approachScratch
  for i=#out,1,-1 do out[i]=nil end
  if not Config.get().fronts.enabled then return out,0 end
  local region=Fronts.regionFor(mapId);if not region then return out,0 end
  local tmp={}
  for _,rid in ipairs(region.neighbours or {}) do
    local rr=Fronts.byId[rid];local st=rr and Fronts.state[rid]
    if st and st.id then
      local d=Types.get(st.id);local ch=d and d.ch or {}
      local spatial=(tonumber(ch.rain) or 0)>0 or (tonumber(ch.snow) or 0)>0 or (tonumber(ch.hail) or 0)>0
        or (tonumber(ch.sand) or 0)>0 or (tonumber(ch.ash) or 0)>0 or (tonumber(ch.debris) or 0)>0
        or (tonumber(ch.strike) or 0)>0 or ((tonumber(ch.gust) or 0)>.55 and not d.sunny)
      if spatial and (tonumber(st.left) or 0)>0 then tmp[#tmp+1]=refreshSystem(rr,st) end
    end
  end
  table.sort(tmp,function(a,b)
    local al,bl=tonumber(a.left) or 0,tonumber(b.left) or 0
    if al==bl then return tostring(a.sourceKey)<tostring(b.sourceKey) end
    return al>bl
  end)
  local n=math.min(#tmp,math.max(1,math.floor(tonumber(limit) or 3)))
  for i=1,n do out[i]=tmp[i] end
  return out,n
end

-- Backward-compatible single-weather helper for older consumers.
function Fronts.approachingWeather(mapId)
  local q,n=Fronts.approachingSystems(mapId,nil,1)
  return n>0 and q[1].weather or nil
end

-- ------- persistence
--
-- Packed into one string rather than a table per region: the save is a flat
-- key/value store, and thirty keys that must be written and read in step is
-- thirty chances to half-save.  One key is atomic.

function Fronts.persist()
  if not Config.get().fronts.enabled then return end
  pcall(function()
    local out = {}
    for _, region in ipairs(Fronts.REGIONS) do
      local st = Fronts.state[region.id]
      if st then
        out[#out + 1] = ("%s=%s:%d:%d"):format(region.id, st.id, math.floor(st.left or 0), math.floor(st.serial or 0))
        if trackSchedule660 then
          -- Rollback keeps reading the original whole-second record.
          out[#out+1]=("@left660=%s:%.17g"):format(region.id,st.left or 0)
        end
        if st.primal555 then out[#out+1]="@primal555="..region.id end
      end
    end
    mod.save:set("fronts", table.concat(out, ";"))
    if WorldAtmosphere.enabled() then WorldAtmosphere.persist() end
  end)
end

function Fronts.restore()
  Fronts.state = {}
  trackSchedule660,blocked660=false,nil
  -- A save that already carries fronts is not fresh; only a world with no
  -- stored weather gets the opening roll.
  Fronts.fresh = true
  pcall(function()
    local packed = mod.save:get("fronts", nil)
    if type(packed) ~= "string" then return end
    local marks={}
    for rid in packed:gmatch("@primal555=([%w_]+)") do marks[rid]=true end
    for entry in packed:gmatch("[^;]+") do
      local rid, wid, left, serial = entry:match("^(.-)=(.-):(%-?%d+):(%d+)$")
      if not rid then rid, wid, left = entry:match("^(.-)=(.-):(%-?%d+)$") end
      if rid and Fronts.byId[rid] then
        -- An unknown weather id degrades to CLEAR rather than being kept:
        -- a save from a version with more weathers must not park a region
        -- on something this build cannot draw. Old saves had no source serial;
        -- serial=1 gives their current spell a stable identity after upgrade.
        local st={ id = Types.get(wid).id, left = tonumber(left) or 0, serial = tonumber(serial) or 1, primal555 = marks[rid] }
        Fronts.state[rid] = st
        refreshSystem(Fronts.byId[rid],st)
        Fronts.fresh = false
      end
    end
    for rid,value in packed:gmatch("@left660=([%w_]+):([^;]+)") do
      local st,n=Fronts.state[rid],tonumber(value)
      if st and n and n>=0 and n<1e10 and math.floor(n)==st.left then st.left=n end
    end
  end)
  for _, region in ipairs(Fronts.REGIONS) do Fronts.ensure(region) end
  if WorldAtmosphere.enabled() then
    -- S203: a cold load / save-slot switch is an authoritative world boundary.
    -- S202 restored a packed field when present, but silently reused the LAST
    -- slot's active clock/front when this slot had no (or a corrupt) field.
    -- Reset before attempting restoration. A valid checkpoint repopulates all
    -- layers atomically; an absent/malformed one starts clean on next update.
    -- This runs ONLY in the private world-field trial, so OFF modes preserve
    -- their existing state/save behavior byte-for-byte.
    WorldAtmosphere.reset()
    WorldAtmosphere.restore(Fronts.REGIONS)
  end
end

-- ------- for the Pokegear card

-- Which continent is this map on?  nil when unknown, which the map
-- overlay treats as "do not draw" rather than "draw everywhere".
function Fronts.landOf(mapId)
  local region = Fronts.regionFor(mapId)
  return region and region.land or nil
end

function Fronts.snapshot()
  local out = {}
  for _, region in ipairs(Fronts.REGIONS) do
    local st = Fronts.state[region.id]
    out[#out + 1] = {
      id = region.id, label = region.label, at = region.at,
      land = region.land,
      weather = st and st.id or Types.DEFAULT,
      left = st and math.floor(st.left or 0) or 0,
      sourceKey = st and refreshSystem(region,st).sourceKey or nil,
      serial = st and math.floor(st.serial or 0) or 0,
    }
  end
  return out
end

function Fronts.describe(mapId)
  local weather, region = Fronts.weatherFor(mapId)
  if not weather then return "-" end
  return ("%s/%s"):format(region.label, Types.get(weather).label)
end

return Fronts
