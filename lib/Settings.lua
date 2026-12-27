-- The mod's own settings: the rows on this mod's page in the mod manager,
-- and typed readers for them.
--
-- WHY NOT THE OPTIONS MENU.  The engine gives a render pipeline a row on
-- the main OPTIONS menu for free (label + ladder + persistence), and the
-- WEATHER row is exactly that -- so the one setting the player changes
-- often is one button press from where they already are.  Everything here
-- is a set-once preference (quality, accessibility, whether battles get
-- weather), and putting seven more rows on the main menu to sit unused
-- would be worse for the player than a page in the manager they visit
-- once.  Dramatic Shape's ModSetting mirrors its two onto both menus
-- because they are per-scene settings; these are not.
--
-- Every read goes through mod.options:get, which falls back to the row's
-- declared default, so a fresh install with nothing persisted reads the
-- same values as a configured one and no caller ever needs a `or`.

local V = ...
local mod = V.mod
local Types = V.require("Types")

local Settings = {}
local Experiments606 = V.require("ExperimentalSettings606")

-- Row order is page order.  Choice values are the stored ones; the first
-- element of each pair is what the row shows.
Settings.SCHEMA = {
  {
    key = "quality", label = "GRAPHICS QUALITY", type = "choice", default = "auto",
    choices = { { "AUTO", "auto" }, { "MAX", "max" }, { "HIGH", "high" },
                { "MEDIUM", "medium" }, { "LOW", "low" },
                { "POTATO", "potato" } },
    help = "3D Fronts starts at POTATO each launch. Raise graphics after loading. Water reflections stay SIMPLE until you change WATER REFLECTION DETAIL or apply Recommended. AUTO adjusts weather detail to help hold your frame rate. Manual graphics tiers stay fixed.",
  },
  {
    key = "autoPerformance", label = "AUTO PERFORMANCE", type = "choice", default = "balanced",
    choices = { { "BALANCED", "balanced" }, { "PERFORMANCE FIRST", "aggressive" }, { "OFF", "off" } },
    help = "Used only when GRAPHICS QUALITY is AUTO. BALANCED tries to use the best-looking settings your system can hold at the chosen frame-rate target and will climb back toward HIGH or MAX when there is room. PERFORMANCE FIRST lowers effects sooner to protect frame rate. OFF stops automatic adjustments. Manual graphics-quality levels are never changed.",
  },
  {
    key = "performanceTarget", label = "FRAME RATE GOAL", type = "choice", default = "60",
    choices = { { "60 FPS", "60" }, { "50 FPS", "50" }, { "40 FPS", "40" }, { "30 FPS", "30" } },
    help = "Sets the frame-rate goal used by automatic performance tuning. A lower target allows Weather FX to keep more visual detail before reducing workload. This does not change game speed, weather duration, or animation timing.",
  },
  {
    key = "textureDetail", label = "WEATHER TEXTURE DETAIL", type = "choice", default = "quality",
    choices = { { "FOLLOW QUALITY", "quality" }, { "FULL", "full" }, { "HIGH", "high" },
                { "MEDIUM", "medium" }, { "LOW", "low" }, { "MINIMUM", "minimum" } },
    help = "Controls the resolution of Weather FX generated textures, including fog, water, ice, foam, and ripple detail. Lower settings reduce memory and texture-processing cost. FOLLOW QUALITY lets the master graphics setting choose.",
  },
  {
    key = "reflectionDetail", label = "WATER REFLECTION DETAIL", type = "choice", default = "quality",
    choices = { { "FOLLOW QUALITY", "quality" }, { "FULL", "full" }, { "SKY + SUN/MOON", "sky" }, { "SIMPLE", "simple" } },
    help = "3D Fronts starts at SIMPLE to avoid loading reflection shaders as you raise Graphics Quality. Water still moves. Choose SKY + SUN/MOON for sky reflections, FULL for nearby world reflections or FOLLOW QUALITY to match Graphics Quality. First use may pause briefly.",
  },
  {
    key = "effectDistance", label = "3D EFFECT DISTANCE", type = "choice", default = "quality",
    choices = { { "FOLLOW QUALITY", "quality" }, { "FAR", "far" }, { "MEDIUM", "medium" }, { "NEAR", "near" }, { "MINIMUM", "minimum" } },
    help = "Controls how far from the player detailed 3D weather effects are drawn. Lower settings reduce distant visual work while keeping the actual storm and weather system active in the world. FOLLOW QUALITY lets the master graphics setting choose.",
  },
  {
    key = "simulationDetail", label = "BACKGROUND WEATHER DETAIL", type = "choice", default = "quality",
    choices = { { "FOLLOW QUALITY", "quality" }, { "FULL", "full" }, { "BALANCED", "balanced" }, { "LIGHT", "light" }, { "MINIMUM", "minimum" } },
    help = "Controls how often slower background weather calculations update. Lower settings reduce processor use for distant clouds, local climate, and environmental checks while keeping important nearby weather responsive. FOLLOW QUALITY lets the master graphics setting choose.",
  },
  {
    key = "weatherStyle", label = "WEATHER STYLE", type = "choice", default = "front3d",
    choices = { { "2D WEATHER", "2d" }, { "3D WEATHER", "3d" }, { "3D FRONTS", "front3d" } },
    help = "Chooses the main Weather FX system. 2D WEATHER uses the classic flat weather layer. 3D WEATHER uses world-space rain, snow, fog, clouds, lightning and other voxel effects without moving weather fronts. 3D FRONTS uses the same 3D effects plus the regional Weather Fronts and Weather Director system. Changing this setting also changes which Weather FX submenus are shown, so you only see controls that matter to the style you picked.",
  },
  {
    -- ALWAYS <WEATHER>: the "always snow", "always rain" switch, on the
    -- page a player can reach without a text editor.  `force` in
    -- config.lua does the same job for a folder install; this is the same
    -- setting for the .modpkg case, which is the one that has caught us
    -- out three times now.
    --
    -- ONE ROW RATHER THAN TWENTY SWITCHES, because these are mutually
    -- exclusive by nature: "always snow" and "always rain" cannot both be
    -- true, and twenty independent toggles would let a player set that and
    -- then wonder which one won.  A single-select row cannot express the
    -- contradiction in the first place.
    --
    -- The choices are built from the catalogue below, so adding a weather
    -- type adds its rung here with no second list to keep in step.
    key = "always", label = "ACTIVE WEATHER", type = "choice", default = "auto",
    choices = nil,          -- filled in below
    help = "Chooses weather only for 2D WEATHER and plain 3D WEATHER. RANDOM lets Weather FX choose naturally, CYCLE rotates through weather, OFF turns ordinary Weather FX weather off, and a named weather pins that weather. In 3D FRONTS this selector is intentionally hidden and ignored because the Weather Director exclusively owns active weather geography.",
  },
  {
    key = "intensity", label = "WEATHER STRENGTH", type = "choice", default = "auto",
    choices = { { "SOFT", "soft" }, { "NORMAL", "normal" },
                { "HEAVY", "heavy" }, { "EXTREME", "extreme" }, { "AUTO", "auto" } },
    help = "Controls the overall strength of active weather. SOFT = 45%, NORMAL = 100%, HEAVY = 150%, and EXTREME = 225% for precipitation and debris; AUTO lets each weather naturally grow and ease over time. Fog has its own separate density setting.",
  },
  {
    key = "rainIntensity", label = "RAIN AMOUNT", type = "choice", default = "100",
    choices = {
      { "OFF", "off" }, { "25%", "25" }, { "50%", "50" }, { "75%", "75" },
      { "100%", "100" }, { "125%", "125" }, { "150%", "150" }, { "200%", "200" },
    },
    help = "Controls the amount of falling rain. OFF removes raindrops but leaves the storm itself, including clouds, wind, lightning, and lighting. Percentage choices change rain density only and combine with WEATHER STRENGTH.",
  },
  {
    key = "snowIntensity", label = "SNOW AMOUNT", type = "choice", default = "100",
    choices = {
      { "OFF", "off" },
      { "10%", "10" },
      { "25%", "25" },
      { "50%", "50" },
      { "75%", "75" },
      { "100%", "100" },
      { "125%", "125" },
      { "150%", "150" },
      { "200%", "200" },
      { "250%", "250" },
      { "300%", "300" },
      { "400%", "400" },
      { "500%", "500" },
    },
    help = "Controls the amount of falling snow. OFF removes snowflakes but leaves the rest of the cold-weather effects active. Higher percentages increase snowfall within the selected graphics and particle limits and combine with WEATHER STRENGTH.",
  },
  {
    key = "snowAccumulation", label = "SNOW ACCUMULATION", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Turns persistent ground snow and footprints on or off without changing falling snow or the active weather. OFF immediately removes existing Weather FX snow banks and prevents new accumulation. ON starts accumulation again from a clean field using the normal snowfall buildup rate.",
  },
  {
    key = "weatherRenderDistance", label = "3D FALLING WEATHER DISTANCE", type = "choice", default = "100",
    choices = { { "25%", "25" }, { "50%", "50" }, { "75%", "75" }, { "100%", "100" } },
    help = "Sets the reach of 3D falling rain, snow, hail, sand, and similar precipitation as a percentage of the active voxel render distance. 100% requests the full live render distance; lower values intentionally shorten precipitation for performance. EFFECT DISTANCE and active graphics-quality limits can still cap expensive distant detail, so this is the precipitation-specific distance control rather than a second global distance setting.",
  },
  {
    -- Separate from INTENSITY so players can keep storms heavy without a
    -- thick fog bank (or the reverse). Multiplies fog/veil channels only.
    key = "fogIntensity", label = "FOG DENSITY", type = "choice", default = "100",
    choices = {
      { "OFF", "off" },
      { "10%", "10" },
      { "25%", "25" },
      { "50%", "50" },
      { "100%", "100" },
      { "150%", "150" },
      { "200%", "200" },
      { "250%", "250" },
      { "300%", "300" },
      { "350%", "350" },
      { "400%", "400" },
      { "450%", "450" },
      { "500%", "500" },
    },
    help = "Controls fog and haze density. OFF removes Weather FX fog, low percentages create light mist, and high percentages can create a heavy whiteout. This does not change rain or snow amounts.",
  },
  {
    key = "sandIntensity", label = "SANDSTORM DENSITY", type = "choice", default = "100",
    choices = {
      { "OFF", "off" },
      { "10%", "10" },
      { "25%", "25" },
      { "50%", "50" },
      { "100%", "100" },
      { "150%", "150" },
      { "200%", "200" },
      { "250%", "250" },
      { "300%", "300" },
      { "350%", "350" },
      { "400%", "400" },
      { "450%", "450" },
      { "500%", "500" },
    },
    help = "Controls sandstorm particles and sand haze. OFF removes the sand effect; higher percentages make the storm visually denser without changing its duration or the particle limit.",
  },
  {
    key = "dustIntensity", label = "DUST DENSITY", type = "choice", default = "100",
    choices = {
      { "OFF", "off" },
      { "10%", "10" },
      { "25%", "25" },
      { "50%", "50" },
      { "100%", "100" },
      { "150%", "150" },
      { "200%", "200" },
      { "250%", "250" },
      { "300%", "300" },
      { "350%", "350" },
      { "400%", "400" },
      { "450%", "450" },
      { "500%", "500" },
    },
    help = "Controls dust-storm particles and dust haze. OFF removes the dust effect; higher percentages make the storm visually denser without changing its duration or the particle limit.",
  },
  {
    -- Snow, hail, sleet, sandstorm and ashfall are the weathers Kanto has
    -- no obvious business having, so the built-in region bias suppresses
    -- them hard away from the few maps that argue for them.  That was
    -- tuned for plausibility and it made them effectively invisible: a
    -- player could run AUTO for hours and never see snow.  This row is the
    -- dial between "plausible" and "I would like to see the thing I
    -- installed", and it defaults to the middle rather than to realism.
    key = "exotic", label = "RARE WEATHER", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "RARE", "rare" },
                { "NORMAL", "normal" }, { "OFTEN", "often" } },
    help = "Controls how often unusual weather such as snow, hail, sleet, sandstorms, dust storms, and ashfall appears outside places that naturally favor it. OFF removes those conditions from automatic weather; RARE is the most conservative setting.",
  },
  {
    key = "speed", label = "WEATHER DURATION", type = "choice", default = "normal",
    choices = { { "NORMAL", "normal" }, { "2X", "2x" },
                { "4X", "4x" }, { "10X", "10x" }, { "20X", "20x" } },
    help = "Controls how long weather lasts before it expires. NORMAL uses the intended duration; 2X, 4X, 10X, and 20X make weather end that many times sooner. This does not speed up the game, particles, wind, clouds, or weather transitions.",
  },
  {
    key = "daytime", label = "DAY / NIGHT CYCLE", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Turns Weather FX day/night lighting and time-based weather behavior on or off. OFF leaves time-of-day presentation to the game or another compatible mod instead of applying Weather FX day/night changes.",
  },
  {
    -- Seasons were left out of the first design because Gen 1/2 have none
    -- and the region bias already answers "where does it snow".  Players
    -- still asked for a calendar, so this is the opt-in layer on top: four
    -- seasons, a hemisphere flip, and seasonal weight multipliers on AUTO.
    key = "seasons", label = "SEASONS", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Turns the four-season calendar on or off. When enabled, seasons influence automatic weather and seasonal visuals, such as more winter snow and stronger summer sun. The active season follows the selected time source and hemisphere.",
  },
  {
    -- AUTO preserves the existing clock-derived season on all old saves.
    -- Manual seasons are a deliberate player-controlled preview of the same
    -- thermal calendar, not a mutation of the device/game clock or water ice.
    key = "seasonMode", label = "SEASON", type = "choice", default = "auto",
    choices = { { "AUTO", "auto" }, { "SPRING", "spring" },
                { "SUMMER", "summer" }, { "AUTUMN", "autumn" },
                { "WINTER", "winter" } },
    help = "AUTO follows the selected clock and hemisphere. Choose a season to experience its natural weather and gradual ice/thaw without changing the game clock. Return to AUTO to resume the calendar. SEASONS OFF takes precedence.",
  },
  {
    key = "clouds", label = "3D CLOUDS", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Shows or hides Weather FX 3D cloud banks when a compatible 3D world is active. Turning clouds off does not stop rain, snow, hail, lightning, or other weather systems.",
  },
  {
    key = "cloudHeight", label = "CLOUD HEIGHT", type = "choice", default = "raised",
    choices = { { "VERY LOW", "verylow" }, { "LOW", "original" }, { "NORMAL", "normal" },
                { "HIGH", "raised" }, { "VERY HIGH", "veryhigh" } },
    help = "Raises or lowers each cloud family within its own altitude band. Very Low through Very High use 72%, 100%, 125%, 150% and 182% of the original height. Already falling particles keep their trajectories.",
  },
  {
    key = "cloudDensity", label = "CLOUD DENSITY", type = "choice", default = "normal",
    choices = { { "LOW", "low" }, { "NORMAL", "normal" }, { "HIGH", "high" }, { "VERY HIGH", "veryhigh" } },
    help = "Controls how densely Weather FX fills the 3D sky with cloud banks. NORMAL exactly preserves the authored weather coverage. LOW opens more sky gaps, while HIGH and VERY HIGH fill more cloud cells and puffs without changing precipitation amount, weather timing, or cloud movement.",
  },
  {
    -- S133 SHOWCASE: in-game A/B presentation choice for ONE specific visual
    -- research case (persistent Field8). All other cloud owners and styles are
    -- deliberately unchanged. Never forces a new front, wind, or save state.
    key = "cloudShowcase", label = "STORM CLOUD SHOWCASE", type = "choice", default = "best",
    choices = {
      { "BEST RETAINED / S117", "best" },
      { "S113 CORE ONLY", "core" },
      { "S117 RAIN SHIELD ONLY", "shield" },
      { "S117 + ORIGINAL VDB 24", "vdb24" },
      { "MAX SOURCE DETAIL / VDB 48", "maxdetail" },
      { "S132 CONNECTED ROOT (EXPERIMENT)", "connected" },
      { "S132 ROOT + VDB 48 (EXPERIMENT)", "connectedhi" },
    },
    help = "PRIVATE BEST-OF VISUAL TEST. Works only on a live Director-owned Field 8 thunderstorm in 3D FRONTS. BEST RETAINED = S113 cloud core + S108 shared optical transport + S117 matched rain shaft; this is the default. CORE and SHIELD isolate material for comparison, ORIGINAL VDB 24/48 adds source detail, CONNECTED ROOT compares rejected S132 research anatomy. Your storm path, other cloud families, seasons, rain ownership, and saves are unchanged. The high-detail modes use additional GPU memory; return to BEST RETAINED for normal testing.",
  },
  {
    key = "cloudFamilyPreview", label = "AMBIENT CLOUDS (8 FAMILIES)", type = "choice", default = "director",
    choices = {
      { "AUTOMATIC / DIRECTOR", "director" },
      { "CUMULUS", "cumulus" }, { "STRATUS", "stratus" },
      { "STRATOCUMULUS", "stratocumulus" },
      { "ALTOSTRATUS", "altostratus" }, { "ALTOCUMULUS", "altocumulus" },
      { "CIRRUS", "cirrus" }, { "CIRROSTRATUS", "cirrostratus" },
      { "CIRROCUMULUS", "cirrocumulus" },
    },
    help = "PRIVATE GALLERY: Only the eight non-precipitating ambient families belong on this persistent cloud bank. NIMBOSTRATUS and CUMULONIMBUS belong to actual Director-owned moving StormCells and must be inspected on real storms, not simulated by assigning a storm name to fair-weather puffs. Legacy saved storm preview values are ignored safely. No new cloud is spawned. AUTOMATIC restores natural ambient weather; none of these shapes is artwork-approved.",
  },
  {
    -- S137 PRIVATE / ART AND PERFORMANCE NOT APPROVED. A selectable way to
    -- inspect real volumetric density across all ten cloud genera in game.
    -- OFF is mandatory until Yellow+Crystal+hardware perf and art gates pass.
    key = "allCloudVolumesResearch", label = "ALL CLOUD VOLUMES (TEST)", type = "choice", default = "off",
    choices = { { "RETAINED LOOK (SAFE)", "off" }, { "3D DENSITY — PRIVATE TEST", "on" } },
    help = "PRIVATE VISUAL TEST: replaces billboard cloud layers with true 3D density in the 3D WEATHER and 3D FRONTS sky, including thin wisps and broad sheets. CLOUDS MAY LOOK INCORRECT AND MAY RUN VERY SLOWLY, especially on Crystal. Does not change 2D WEATHER, the Weather Director, precipitation, the host or voxel mods. Return to RETAINED LOOK for normal play. This is NOT an approved release look.",
  },
  {
    -- S239 PRIVATE: explicit 12/24/32/48/64/96/128 actual volume integration.
    -- Legacy remains default so public and non-3D graphics never regress.
    key = "allCloudRaySamplesResearch", label = "3D CLOUD RAY DETAIL (TEST)", type = "choice", default = "off",
    choices = {
      { "LEGACY FAMILY BUDGET", "off" }, { "12 STEPS (CONTROL)", "12" },
      { "24 STEPS (CONTROL)", "24" }, { "32 STEPS", "32" },
      { "48 STEPS", "48" }, { "64 STEPS (HIGH)", "64" },
      { "96 STEPS (VERY HIGH)", "96" }, { "128 STEPS (ULTRA / EXPERIMENT)", "128" },
    },
    help = "PRIVATE 3D cloud quality experiment, not 2D weather. Native shader executes the selected number of camera-ray samples for actual volume clouds, including combined storm clouds. 128 can be VERY demanding; it does not create finer 3D density, additional sunlight probes or AAA artwork. Compare matched Yellow/Crystal frames at 32/64/128. OFF retains protected legacy performance and rendering.",
  },
  {
    key = "cloudSculptPreview", label = "CUMULUS 3D SCULPT (PRIVATE)", type = "choice", default = "off",
    choices = { { "RETAINED CLOUDS (SAFE)", "off" }, { "S240 CROWN / CAVITIES (REVIEW)", "on" } },
    help = "PRIVATE, VISUALLY UNAPPROVED A/B: builds separate original-owner 3D cumulus banks with attached crown billows and real dry-air pockets. Requires ALL CLOUD VOLUMES (TEST) ON, affects only volumetric cumulus banks, NOT storms, 2D clouds or protected weather. Switch OFF to restore baseline S234 cloud banks. Initial texture preparation may stall software renderers.",
  },
  {
    key = "cloudSkyPreview", label = "CUMULUS 3D LIGHT (PRIVATE)", type = "choice", default = "off",
    choices = { { "RETAINED LIGHTING (SAFE)", "off" }, { "S240 SUN + SKY (REVIEW)", "on" } },
    help = "PRIVATE, VISUALLY UNAPPROVED: uses per-sample sunlight, diffused skylight and bounded multiple-scattering approximation for S240 crown/cavity cloud banks. Requires BOTH CUMULUS 3D SCULPT and ALL CLOUD VOLUMES (TEST) ON. Preserves existing cloud opacity for clean A/B. OFF restores prior optical shading.",
  },
  {
    key = "cloudDefinitionPreview", label = "3D CLOUD DEFINITION (PRIVATE)", type = "choice", default = "off",
    choices = { { "S240 ORIGINAL SOFTNESS", "off" },
      { "S242 BILLOW CONTOUR (A/B)", "contour" },
      { "S242 BILLOW + 3D DETAIL (A/B)", "detail" },
      { "S242 3D DETAIL + LOCAL SUN RELIEF (A/B)", "relight" } },
    help = "PRIVATE VISUAL/QUALITY EXPERIMENT, NOT APPROVED: tightens density-space billow boundaries without screen sharpening or replacing weather-linked colors. DETAIL adds a bounded world-space density perturbation to the SAME sunlight and view rays. LOCAL SUN RELIEF additionally preserves the 3D sun-probed convex/cavity contrast that the broad S240 sky-light path previously discarded, while retaining diffuse sky fill and weather colors. Only affects S240 sculpted true-3D cumulus with ALL CLOUD VOLUMES (TEST) ON; leaves 2D clouds, storm VDB sources, and lower families unchanged. OFF exactly restores the original S240 density and shader. May cost GPU time.",
  },
  {
    -- S243 PRIVATE only; existing Cu sculpt and VDB storm source unchanged.
    key = "cloudFamilyFinishPreview", label = "OTHER 3D CLOUD FINISH (PRIVATE)", type = "choice", default = "off",
    choices = { { "S242 OTHER FAMILIES (SAFE)", "off" },
      { "S243 FAMILY 3D DEFINITION (A/B)", "detail" },
      { "S243 DEFINITION + LOCAL LIGHT (A/B)", "relight" } },
    help = "PRIVATE VISUAL/QUALITY TEST for low/mid/high 3D families: Stratus, Stratocumulus, Altostratus, Altocumulus, Cirrostratus, Cirrocumulus, Cirrus, and non-Front Cumulonimbus, with protected thin-cloud limits. Uses world-space X/Y/Z density detail plus bounded sun-column relief while preserving S241 weather color, 3D owner identity and opacity. Requires ALL CLOUD VOLUMES (TEST). S242 sculpted Cu and original storm VDB textures are unchanged. Real Director storm anatomy still needs separate QA. OFF is byte-compatible with S242 shader path. Not art approved.",
  },
  {
    -- S247 true 3D lobe and valley density. Explicitly unapproved.
    key = "cloudS247StructuralReliefPreview", label = "3D LOBES + VALLEYS (PRIVATE)", type = "choice", default = "off",
    choices = { { "S244 PREFERRED CLOUD SHAPES (SAFE)", "off" },
      { "S248 STRATOCUMULUS SCULPT (EXPERIMENT)", "sc" },
      { "S248 ALTOCUMULUS SCULPT (EXPERIMENT)", "ac" },
      { "S248 BOTH 3D SCULPT SOURCES (EXPERIMENT)", "both" } },
    help = "RESEARCH ONLY; no cloud artwork approved. S248 preserves existing S244 macro cloud and applies 128x72x128 source-owned 3D parent/child relief and carved dry-air valleys only within existing partially condensed material; no full-body replacement, screen sharpening, source warping, or puff cards. Same density drives ray alpha and sun self-shadow. Requires ALL CLOUD VOLUMES (TEST). S244 remains normal OFF, S240/S242 cumulus, S241 colors and VDB storms untouched. Mutually exclusive with S246 test. Native visual vetting required before promotion.",
  },
  {
    key = "cloudS249UndercutPreview", label = "3D CLOUD UNDERSIDE VALLEYS (PRIVATE)", type = "choice", default = "off",
    choices = { { "S244/S248 UNCHANGED (SAFE)", "off" },
      { "S249 STRATOCUMULUS UNDERCUT (RESEARCH)", "sc" },
      { "S249 ALTOCUMULUS UNDERCUT (RESEARCH)", "ac" },
      { "S249 BOTH FAMILIES (RESEARCH)", "both" } },
    help = "PRIVATE AND VISUALLY UNAPPROVED. S249 carves 128x72x128 world-stable 3D dry-air pockets and lower-face valleys INSIDE the existing Sc/Ac cloud macro footprint instead of adding puffs or replacing source. Same modified density reaches solar and view rays; weather colors and original 128-step option retained. Needs ALL CLOUD VOLUMES (TEST). OFF always restores S244/S248; S244 remains approved comparator. Do not promote without matched Yellow and Crystal multi-angle native QA.",
  },
  {
    key = "cloudS250ChannelPreview", label = "3D CLOUD OPEN VALLEYS (PRIVATE)", type = "choice", default = "off",
    choices = { { "S244 ORIGINAL (SAFE)", "off" },
      { "S250 STRATOCUMULUS OPEN VALLEYS (TEST)", "sc" },
      { "S250 ALTOCUMULUS OPEN VALLEYS (TEST)", "ac" },
      { "S250 BOTH FAMILY GAP SOURCES (TEST)", "both" } },
    help = "PRIVATE RESEARCH ONLY. S250 uses true 3D undercut channels that reach through some existing cloud material and lower-lobe pockets so separate billows are visible from ground/side. Unlike rejected S247 full replacement, this is subtractive only, cannot add mass, and never alters persistent source owner/weather. Does not touch storm VDB, protected Cumulus/Cirrus, skylight palette or 128-step mechanism. Requires ALL CLOUD VOLUMES (TEST). OFF preserves S244 baseline. S249 lower-only tests remain accessible separately; S250 takes precedence if both manually selected.",
  },
  {
    -- S246 genuinely different cloud SOURCES, not extra sharpening. OFF default.
    key = "cloudS246FamilyAnatomyPreview", label = "CONNECTED 3D CLOUD ANATOMY (PRIVATE)", type = "choice", default = "off",
    choices = { { "S244 UNCHANGED SOURCE (SAFE)", "off" },
      { "S246 CONNECTED STRATOCUMULUS (EXPERIMENT)", "sc" },
      { "S246 PATCHED ALTOCUMULUS (EXPERIMENT)", "ac" },
      { "S246 BOTH GENUS SOURCES (EXPERIMENT)", "both" } },
    help = "PRIVATE ART RESEARCH ONLY, NOT AAA APPROVED. Introduces independently sculpted connected real 3D R16F source density with raised rolls/troughs for low Sc and clustered mid-level Ac, sampled identically for ray alpha and sunlight. Keeps persistent world owner and existing sky/weather colors; does NOT affect Cu, cirrus, nimbostratus, VDB Cb, S244 boundary detail or 2D Weather. Requires ALL CLOUD VOLUMES (TEST). OFF preserves exact S244 appearance and never loads new assets. Do not promote without matched genuine Yellow/Crystal native A/B and restore evidence.",
  },
  {
    key = "cloudTrue3DDetailPreview", label = "GENUINE 3D CLOUD DETAIL (PRIVATE)", type = "choice", default = "off",
    choices = { { "S243 ORIGINAL SOURCE TEXTURE (SAFE)", "off" },
      { "S244 ALTROSTRATUS 3D EDGE EROSION (A/B)", "alt" },
      { "S244 CIRROSTRATUS 3D ICE EROSION (A/B)", "cir" },
      { "S244 BOTH 3D DETAIL MATERIALS (A/B)", "both" } },
    help = "Unapproved AAA-technique research. Separately authored 64x64x64 WORLD-SPACE periodic 3D Perlin/Worley volume detail is sampled only near existing connected cloud boundaries; it is NOT a new cloudlet/2D cutout. Uses the same density in sunlight and view rays, no change to weather colors or 128-ray mode. Available only on ambient Altostratus/Cirrostratus with ALL CLOUD VOLUMES (TEST) ON. OFF exactly restores the S243 source. Must pass native visual and performance QA before promotion.",
  },
  {
    key = "cloudWeatherColorPreview", label = "WEATHER-LINKED CLOUD COLORS (PRIVATE)", type = "choice", default = "off",
    choices = { { "PREVIOUS CLOUD COLORS (SAFE)", "off" }, { "S241 SHARED WEATHER / SKY (REVIEW)", "on" } },
    help = "PRIVATE weather coherence preview for 3D cloud families and real storms. Uses the SAME eased Weather FX rain/snow/cloud cover plus shared sunlight, moon/sky ambient and front shading for ALL volumetric cloud colors. Reduces disconnected bright white versus dark-grey clouds in widespread rain or overcast without making every cloud identical. Dense storm undersides, sunlit upper towers, sunset and high ice can still differ naturally. OFF exactly restores prior S240 colors; no change to geometry or cloud opacity. Requires cloud rendering and works alongside the S240 sculpt/light previews.",
  },
  {
    key = "cloudBankStyle", label = "CLOUD SHAPE", type = "choice", default = "volumetric", hidden = true,
    choices = { { "VOLUMETRIC", "volumetric" }, { "BLOCKY", "blocky" } },
    help = "Chooses the shape of Weather FX 3D cloud banks. VOLUMETRIC keeps the rounded atmospheric bank. BLOCKY uses flat, shallow, slightly translucent rectangular cloud tiles with a voxel/pixel silhouette while preserving the same cloud height, density, wind drift, fronts, rain origins, lightning and tornado attachment points.",
  },
  {
    key = "waterStyle", label = "WATER LOOK", type = "choice", default = "weatherfx",
    choices = { { "ENHANCED", "weatherfx" }, { "ORIGINAL", "original" } },
    help = "Chooses the 3D water renderer. ENHANCED uses Weather FX waves, tides, ripples, freezing and ice, while ORIGINAL returns water presentation to the active 3D world mod. Changing this does not turn weather on or off.",
  },
  {
    key = "surfMotion", label = "SURF MOTION", type = "choice", default = "full",
    choices = { { "FULL WAVE", "full" }, { "EASY SWAY", "easy" },
                { "GENTLE DRIFT", "gentle" }, { "OFF", "off" } },
    help = "Controls how much the player and first-person camera rise and fall with enhanced 3D waves while Surfing. FULL WAVE keeps the original wave-following motion, EASY SWAY has about half the lift, GENTLE DRIFT keeps a small movement, and OFF removes bobbing. This never changes water height, Surf movement or collision. ORIGINAL water rendering remains under the active 3D world mod's control.",
  },
  {
    key = "leafColor", label = "LEAF COLOR", type = "choice", default = "seasonal",
    choices = {
      { "SEASONAL", "seasonal" },
      { "GREEN", "green" },
      { "YELLOW", "yellow" },
      { "ORANGE", "orange" },
      { "BROWN", "brown" },
    },
    help = "Controls the color of 3D wind-blown leaves. SEASONAL follows the active season; the other choices keep the selected color all year.",
  },
  {
    key = "snowShape", label = "3D SNOW SHAPE", type = "choice", default = "flake",
    choices = { { "3D BALL", "ball" }, { "3D FLAKE", "flake" } },
    help = "Chooses the base shape of falling 3D snow. 3D BALL keeps compact rounded snow particles; 3D FLAKE uses plate/crystal silhouettes. Shape is independent from 3D SNOW DETAIL, so both BALL and FLAKE support all five realism levels.",
  },
  {
    key = "snowRealism", label = "3D SNOW DETAIL", type = "choice", default = "follow",
    choices = { { "FOLLOW MASTER", "follow" }, { "BASIC", "basic" }, { "ENHANCED", "enhanced" },
                { "DETAILED", "detailed" }, { "ADVANCED", "advanced" }, { "REALISTIC", "realistic" } },
    help = "Chooses one of five visual-realism models for the selected 3D SNOW SHAPE. BALL progresses from a soft round pellet to shaded, compact, irregular/rimed snow aggregates; FLAKE progresses from a simple soft plate to hexagonal plates, branched crystals and mixed realistic snow-crystal habits. FOLLOW MASTER uses ALL 3D PARTICLE DETAIL. This changes particle appearance, not snowfall amount.",
  },
  {
    key = "particleRealism", label = "ALL 3D PARTICLE DETAIL", type = "choice", default = "detailed",
    choices = { { "BASIC", "basic" }, { "ENHANCED", "enhanced" }, { "DETAILED", "detailed" },
                { "ADVANCED", "advanced" }, { "REALISTIC", "realistic" } },
    help = "Master five-level realism setting for 3D weather particles. Each level selects a different particle construction from simple geometry through physically richer silhouettes, motion and shading. Per-family controls can FOLLOW MASTER or override it. Particle counts remain controlled by the amount/quality settings.",
  },
  { key = "rainRealism", label = "3D RAIN DETAIL", type = "choice", default = "follow", choices = { { "FOLLOW MASTER", "follow" }, { "BASIC", "basic" }, { "ENHANCED", "enhanced" }, { "DETAILED", "detailed" }, { "ADVANCED", "advanced" }, { "REALISTIC", "realistic" } }, help = "Chooses the 3D raindrop model. Higher levels progress from simple streaks to size-varying, wind-sheared drops with rounded/oblate heads, tapered tails and richer specular response. FOLLOW MASTER uses 3D PARTICLE REALISM." },
  { key = "hailRealism", label = "3D HAIL DETAIL", type = "choice", default = "follow", choices = { { "FOLLOW MASTER", "follow" }, { "BASIC", "basic" }, { "ENHANCED", "enhanced" }, { "DETAILED", "detailed" }, { "ADVANCED", "advanced" }, { "REALISTIC", "realistic" } }, help = "Chooses the 3D hailstone model from simple pellets through faceted, layered and irregular ice stones. FOLLOW MASTER uses 3D PARTICLE REALISM." },
  { key = "sleetRealism", label = "3D SLEET DETAIL", type = "choice", default = "follow", choices = { { "FOLLOW MASTER", "follow" }, { "BASIC", "basic" }, { "ENHANCED", "enhanced" }, { "DETAILED", "detailed" }, { "ADVANCED", "advanced" }, { "REALISTIC", "realistic" } }, help = "Chooses the 3D sleet/ice-pellet model from simple pellets through translucent, irregular frozen drops. FOLLOW MASTER uses 3D PARTICLE REALISM." },
  { key = "sandRealism", label = "3D SAND DETAIL", type = "choice", default = "follow", choices = { { "FOLLOW MASTER", "follow" }, { "BASIC", "basic" }, { "ENHANCED", "enhanced" }, { "DETAILED", "detailed" }, { "ADVANCED", "advanced" }, { "REALISTIC", "realistic" } }, help = "Chooses the 3D sand-grain model from simple soft grit through irregular angular grains with varied aspect and shading. FOLLOW MASTER uses 3D PARTICLE REALISM." },
  { key = "dustRealism", label = "3D DUST DETAIL", type = "choice", default = "follow", choices = { { "FOLLOW MASTER", "follow" }, { "BASIC", "basic" }, { "ENHANCED", "enhanced" }, { "DETAILED", "detailed" }, { "ADVANCED", "advanced" }, { "REALISTIC", "realistic" } }, help = "Chooses the 3D dust model from simple motes through layered irregular airborne particles with richer turbulent drift. FOLLOW MASTER uses 3D PARTICLE REALISM." },
  { key = "ashRealism", label = "3D ASH DETAIL", type = "choice", default = "follow", choices = { { "FOLLOW MASTER", "follow" }, { "BASIC", "basic" }, { "ENHANCED", "enhanced" }, { "DETAILED", "detailed" }, { "ADVANCED", "advanced" }, { "REALISTIC", "realistic" } }, help = "Chooses the 3D ash model from simple flakes through curled, irregular porous fragments with varied fall/tumble behavior. FOLLOW MASTER uses 3D PARTICLE REALISM." },
  { key = "debrisRealism", label = "3D LEAVES & DEBRIS DETAIL", type = "choice", default = "follow", choices = { { "FOLLOW MASTER", "follow" }, { "BASIC", "basic" }, { "ENHANCED", "enhanced" }, { "DETAILED", "detailed" }, { "ADVANCED", "advanced" }, { "REALISTIC", "realistic" } }, help = "Chooses the 3D leaf/debris particle model from simple cards through asymmetric blades/fragments with richer curl, flutter and orientation. FOLLOW MASTER uses 3D PARTICLE REALISM." },
  {
    key = "cloudType", label = "CLOUD TYPE", type = "choice", default = "director", hidden = true,
    choices = { { "DIRECTOR", "director" }, { "CUMULUS", "cumulus" }, { "STRATUS", "stratus" },
                { "STRATOCUMULUS", "stratocumulus" }, { "NIMBOSTRATUS", "nimbostratus" },
                { "ALTOCUMULUS", "altocumulus" }, { "ALTOSTRATUS", "altostratus" },
                { "CIRRUS", "cirrus" }, { "CIRROSTRATUS", "cirrostratus" },
                { "CIRROCUMULUS", "cirrocumulus" }, { "CUMULONIMBUS", "cumulonimbus" } },
    help = "Chooses the 3D cloud family. DIRECTOR lets Weather Fronts select cloud structure that matches the active weather/front; the manual choices lock the visible cloud family while preserving world-space wind motion. Low, middle and high cloud families use distinct bank structure rather than density-only variants.",
  },
  {
    key = "hemisphere", label = "SEASON HEMISPHERE", type = "choice",
    default = "northern",
    choices = { { "NORTH", "northern" }, { "SOUTH", "southern" } },
    help = "Chooses which seasonal calendar to use. NORTH uses northern-hemisphere seasons and SOUTH reverses them so December falls in summer. This only matters while SEASONS is on.",
  },
  {
    key = "seasonNotify", label = "SEASON NOTICES", type = "choice",
    default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Shows or hides the short season/location notice when entering a map or when the season changes. This does not change the season itself.",
  },
  {
    key = "battles", label = "BATTLE WEATHER", type = "choice", default = "subtle",
    choices = { { "OFF", "off" }, { "SUBTLE", "subtle" }, { "FULL", "full" } },
    help = "Controls battle weather visuals in one place. OFF hides rain, sand, snow, fog, and other Weather FX battle presentation; SUBTLE keeps it lighter so menus remain easy to read; FULL uses the complete visual presentation. WEATHER RULES separately controls battle mechanics.",
  },
  {
    key = "battleDamage", label = "BATTLE WEATHER DAMAGE", type = "choice",
    default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Turns Weather FX battle rules on or off. These rules can include weather damage, type power changes, accuracy changes, Solar Beam behavior, terrain interactions, abilities, and held-item interactions when supported.",
  },
{
    -- The one house rule with a menu row. `terrain` deliberately has none:
    -- it only fires on named maps and contradicts nothing, so it is a config
    -- decision rather than a thing to flip mid-run. Amplified changes how
    -- every primal sky and every sandstorm hits, which is exactly the kind
    -- of thing a player wants to try, dislike, and turn off without editing
    -- a file.
    --
    -- AUTO defers to config.lua (off unless the file says otherwise), so the
    -- row adds a way to answer without taking the file's answer away.
    key = "amplified", label = "STRONGER BATTLE WEATHER", type = "choice", default = "auto",
    choices = { { "DEFAULT", "auto" }, { "OFF", "off" }, { "ON", "on" } },
    help = "DEFAULT automatically follows Weather FX's installed rules. ON increases battle bonuses for harsh sun, heavy rain, sandstorms and hail. OFF uses standard bonuses.",
  },
  {
    key = "lightning", label = "LIGHTNING", type = "choice", default = "full",
    choices = { { "OFF", "off" }, { "SOFT", "soft" }, { "FULL", "full" } },
    help = "Controls lightning presentation. FULL uses the complete bolt and flash effect, SOFT keeps a gentler glow with less abrupt flashing, and OFF disables Weather FX lightning presentation.",
  },
  {
    key = "weather2dLightning", label = "2D WEATHER LIGHTNING", type = "choice", default = "2d", styles={"2d"},
    choices = { { "2D BOLTS", "2d" }, { "3D BOLTS", "3d" } },
    help = "Chooses the lightning-bolt style only while WEATHER RENDERING is set to 2D OVERLAY. 2D BOLTS keeps the classic screen-space strike. 3D BOLTS keeps the 2D rain, snow, fog, and other weather overlays but renders lightning as depth-tested world-space bolts when a compatible voxel host is active. 3D weather keeps its normal world-space lightning regardless of this setting.",
  },
  {
    key = "lightningFlash", label = "FLASH BRIGHTNESS", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "LOW", "low" }, { "NORMAL", "normal" }, { "HIGH", "high" } },
    help = "Controls only the brightness of the world-light flash caused by lightning. OFF keeps bolts, timing, and thunder but removes the bright flash; LOW, NORMAL, and HIGH change flash brightness without changing strike frequency.",
  },
  {
    key = "lightningFrequency", label = "LIGHTNING FREQUENCY", type = "choice", default = "normal",
    choices = { { "RARE", "rare" }, { "LOW", "low" }, { "NORMAL", "normal" }, { "HIGH", "high" }, { "EXTREME", "extreme" } },
    help = "Controls how often lightning opportunities occur during lightning-capable storms. NORMAL exactly preserves Weather FX's authored strike timing. This changes strike frequency only; bolt quality, flash brightness, thunder volume, and character-strike chance remain separate controls.",
  },
  {
    key = "stormDarkness", label = "STORM DARKNESS", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "LOW", "low" }, { "NORMAL", "normal" }, { "HIGH", "high" } },
    help = "Controls how strongly storms darken the Weather FX sky and screen grading. OFF keeps precipitation and clouds without extra storm darkening; LOW is gentler, NORMAL is standard, and HIGH is more dramatic.",
  },
  {
    -- AROUND is the safe default: it uses the documented render.letterbox
    -- hook and cannot contend with anything.  BEHIND additionally patches
    -- BattleState.draw to replace the battle's white field, which is the
    -- only engine internal this mod touches -- opt-in, and it stands down
    -- when another mod is staging battles or SGB colour mode is on.
    key = "backdrops", label = "BATTLE BACKGROUNDS", type = "choice", default = "around",
    choices = { { "OFF", "off" }, { "AROUND", "around" }, { "BEHIND", "behind" } },
    help = "Controls Weather FX battle scenery. OFF disables it, AROUND fills the side areas around the battle, and BEHIND also places the scenery behind the battlers. This changes presentation only.",
  },
  {
    key = "sfx", label = "WEATHER VOLUME", type = "choice", default = "medium",
    choices = { { "OFF", "off" }, { "LOW", "low" },
                { "MEDIUM", "medium" }, { "HIGH", "high" } },
    help = "Controls the main Weather FX sound volume for rain and storm beds, wind, thunder, and other weather ambience. OFF mutes Weather FX weather sounds; LOW, MEDIUM, and HIGH change their overall loudness.",
  },
  {
    key = "splash", label = "RAIN SPLASHES", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Shows or hides the small splash effects created when rain hits the ground or water. Turning splashes off does not reduce rainfall.",
  },
  {
    key = "indoors", label = "INDOOR WEATHER LIGHTING", type = "choice", default = "tint",
    choices = { { "OFF", "off" }, { "TINT", "tint" } },
    help = "Controls whether outdoor storm darkness and lightning glow can tint indoor scenes. OFF keeps indoor scenes unaffected by outside storms; TINT allows the indoor lighting response. Rain never falls indoors.",
  },
  {
    -- OFF by default, and the row itself says why.  This is the only
    -- setting in the mod that MOVES THE PLAYER, and a warp does not know
    -- what the story expects: even restricted to places already visited,
    -- being carried mid-errand can strand you without the HM you set out
    -- with, or drop you the wrong side of a gate you have not opened from
    -- that direction.  None of that is fixable here, because "where the
    -- player is supposed to be right now" is a fact only the story knows.
    key = "tornado", label = "TORNADOES", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "Turns tornado events on or off during Gale. In 3D, mature tornadoes pull you up on contact, including early saves with no safe relocation map: those lift and lower you on your current safe cell. If another previously visited, escape-safe map exists, a carried player may relocate there. Over water, funnels become waterspouts. In 2D, relocation-only tornadoes sweep you off-screen, then return you at a validated visited destination.",
  },
  {
    key = "tornadoRealism", label = "3D TORNADO DETAIL", type = "choice", default = "hyper",
    choices = { { "CLASSIC • PERFORMANCE", "low" }, { "DYNAMIC • BALANCED", "medium" }, { "CINEMATIC • MAX REALISM", "hyper" } },
    help = "3D tornado visuals ONLY. CLASSIC runs the exact original pre-realism funnel renderer for less powerful devices; DYNAMIC has a reduced layered cloud funnel; CINEMATIC adds dense independent cloud banks, active world-space leaves, depth and ground/waterspout mist. The funnel itself stays the SAME when moving onto water. Does not alter 2D tornadoes, chance, movement, real contact, player lift, safety or weather timing. You can switch live.",
  },
  {
    key = "tornadoPickup", label = "TORNADO PICKUP CHANCE", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "RARE", "rare" }, { "NORMAL", "normal" }, { "FREQUENT", "frequent" } },
    help = "Controls tornado relocation chance. In 3D this controls whether a newly formed eligible tornado actively approaches you; direct physical contact with any mature funnel can still trigger pickup. In 2D it controls whether a relocation-only Gale tornado event occurs at all; if no carry is selected, no 2D tornado is shown.",
  },
  {
    key = "tornadoDuration", label = "TORNADO DURATION", type = "choice", default = "normal",
    choices = { { "SHORT", "short" }, { "NORMAL", "normal" }, { "LONG", "long" } },
    help = "Controls how long a mature roaming 3D tornado remains before naturally dissipating. NORMAL exactly preserves the current authored duration. This does not change cloud descent, formation speed, waterspout conversion, pickup safety, transfer timing, or the final rope-back-to-cloud animation.",
  },
  {
    -- 2D = original Weather FX overlays (fog, rain particles, etc.).
    -- 3D = Dramaless/Potato voxel-pass weather when that host is running.
    -- AUTO = 3D when the host is available, otherwise 2D.
    key = "present", label = "WEATHER RENDERING", type = "choice", default = "auto", hidden = true, compatibility = true,
    choices = { { "AUTO", "auto" }, { "2D OVERLAY", "2d" }, { "3D WORLD", "3d" } },
    help = "Chooses how overworld weather is drawn. AUTO uses 3D weather in compatible 3D or first-person views and 2D weather otherwise; 2D OVERLAY forces the classic overlay; 3D WORLD forces the 3D presentation when supported. Battles keep their own weather presentation.",
  },
  {
    key = "pauseMenuWeather", label = "PAUSE MENU WEATHER", type = "choice", default = "animated",
    choices = { { "ANIMATED", "animated" }, { "FROZEN", "frozen" } },
    help = "Controls Weather FX while the START/pause menu and its pause submenus are open. ANIMATED keeps visible weather moving. FROZEN keeps the current weather visible but pauses Weather FX animation until you return to gameplay; weather simulation and scheduling continue in the background.",
  },
  {
    key = "screenEffects", label = "WEATHER SCREEN EFFECTS", type = "choice", default = "full",
    choices = { { "FULL", "full" }, { "REDUCED", "reduced" }, { "OFF", "off" } },
    help = "Controls camera-sized weather flashes, grading, psychic wash, compatibility veils, and glare. FULL exactly preserves the current presentation, REDUCED halves these screen effects, and OFF removes them. World-space rain, snow, clouds, tornadoes, lightning bolts, thunder, fog banks, and physical 3D lighting remain active.",
  },
  {
    key = "celestialRendering", label = "SUN, MOON & STARS STYLE", type = "choice", default = "match",
    choices = { { "MATCH WEATHER", "match" }, { "2D SKY", "2d" }, { "3D WORLD", "3d" } },
    help = "Chooses how the sun, moon, stars, planets, constellations, and other celestial objects are presented in voxel overworlds. MATCH WEATHER follows WEATHER RENDERING. 2D SKY keeps the screen-space celestial style but now projects it from the real voxel camera direction so the sun and moon stay fixed in the world instead of following the camera. 3D WORLD keeps the full world-space celestial system even when WEATHER RENDERING is set to 2D OVERLAY.",
  },
  {
    key = "celestialRealism", label = "SKY OPTICS DETAIL", type = "choice", default = "detailed",
    choices = { { "BASIC", "basic" }, { "ENHANCED", "enhanced" }, { "DETAILED", "detailed" },
                { "ADVANCED", "advanced" }, { "PHOTOREAL", "photoreal" } },
    help = "Five-level fidelity for Sun/Moon source appearance and supported atmospheric optics. Higher levels increase disc/phase smoothness, aureole structure, cloud-gap shaft quality, halo/sundog/pillar sampling and temporal stability without changing weather, celestial position, event eligibility or particle amount.",
  },
  {
    key = "sunLensFlare", label = "SUN LENS FLARE", type = "choice", default = "enhanced",
    choices = { { "OFF", "off" }, { "LOW", "low" }, { "NORMAL", "normal" }, { "ENHANCED", "enhanced" }, { "STRONG", "strong" } },
    help = "Controls camera-lens flare from the visible Sun in 2D WEATHER, 3D WEATHER and 3D FRONTS. OFF removes lens ghosts and bloom while leaving the Sun, physical cloud lighting, halos, rays and weather untouched. ENHANCED is the recommended realistic presentation; STRONG is intentionally more cinematic.",
  },
  {
    key = "nightSkyBrightness", label = "NIGHT SKY BRIGHTNESS", type = "choice", default = "normal",
    choices = { { "LOW", "low" }, { "NORMAL", "normal" }, { "HIGH", "high" } },
    help = "Controls the overall visibility of stars, planets, constellations, and the Milky Way while preserving their relative brightness hierarchy. NORMAL exactly preserves the current night sky. This does not brighten the sun, moon, aurora, meteors, clouds, or objects hidden behind weather and world geometry.",
  },
  {
    key = "transitionSpeed", label = "WEATHER CHANGE SPEED", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "QUICK", "quick" },
                { "NATURAL", "natural" }, { "SLOW", "slow" } },
    help = "Controls how quickly natural weather builds, changes, and clears. QUICK shortens the transition, NATURAL uses the tuned pace, and SLOW makes changes more gradual. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "fronts", label = "WEATHER FRONTS", type = "choice", default = "config", hidden = true, compatibility = true,
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Turns large regional weather fronts and the Weather Director on or off. ON makes the director choose the active regional/front weather, coordinate cloud-shield and precipitation-core handoffs, and give fronts authority over automatic/CYCLE weather without rapid boundary changes. CYCLE pauses until fronts are turned OFF. Choosing a named WEATHER automatically turns fronts OFF so the player's explicit weather cannot be replaced. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "directorMode", label = "AUTOMATIC FRONT CONTROL", type = "choice", default = "full",
    choices = { { "FULL", "full" }, { "CUSTOM", "custom" } },
    help = "FULL coordinates the supported weather channels. CUSTOM lets you choose which channels follow a physical front where you are. The Director always controls cloud geography in 3D Fronts.",
  },
  { key = "directorIntensity", label = "FRONT CONTROLS WEATHER STRENGTH", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "CUSTOM Director control. ON lets fronts choose how strong precipitation/debris should be for each part of a system. OFF keeps the player's WEATHER STRENGTH and family amount controls authoritative." },
  { key = "directorClouds", label = "FRONT CONTROLS CLOUDS", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "CUSTOM Director control. ON lets fronts choose cloud family, coverage and altitude band. It never teleports cloud banks; existing world-space wind/advection still moves them. OFF keeps the player's cloud choices authoritative." },
  { key = "directorWind", label = "FRONT CONTROLS WIND", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "CUSTOM Director control. ON lets fronts strengthen and rotate wind as the system evolves. OFF keeps WIND STRENGTH as the fixed player multiplier." },
  { key = "directorFog", label = "FRONT CONTROLS FOG", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "CUSTOM Director control. ON lets fronts create and clear meteorologically appropriate fog/mist. OFF keeps FOG DENSITY under player control." },
  { key = "directorLightning", label = "FRONT CONTROLS LIGHTNING", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "CUSTOM Director control. ON lets front-owned thunderstorm weather generate electrical activity. OFF prevents front-owned lightning generation while leaving manual/non-front lightning settings available." },
  { key = "directorTemperature", label = "FRONT CONTROLS TEMPERATURE", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "CUSTOM Director control. ON lets fronts influence the simulated thermal state used for rain/snow/sleet/freezing choices. OFF leaves the normal seasonal/local temperature model in control." },
  { key = "directorEnvironment", label = "FRONT CONTROLS GROUND EFFECTS", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "CUSTOM Director control. ON lets front-owned weather create persistent wetness, snow accumulation, ice/thaw and related environment response. OFF keeps falling weather visible but blocks new Director-owned persistent surface changes." },
  { key = "allowSevere", label = "ALLOW SEVERE WEATHER", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "Allows the Weather Director to select severe automatic weather and severe front events. OFF keeps front simulation active but prevents the Director from escalating into the severe-weather catalogue; manually selected weather remains player authority." },
  {
    key = "frontStrength", label = "FRONT SIZE / REACH", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "GENTLE", "gentle" },
                { "NATURAL", "natural" }, { "STRONG", "strong" }, { "MAX", "max" } },
    help = "Controls how far regional weather tends to continue across neighboring areas. Higher settings make the same weather system persist across more of the connected world. This does not increase particle counts. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "mesoscale", label = "LOCAL WEATHER CHANGES", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Turns smaller local variations inside a regional weather system on or off. ON allows moving rain bands, cloud breaks, fog pockets, and locally stronger or weaker weather; OFF keeps regional weather more uniform. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "mesoscaleStrength", label = "LOCAL WEATHER STRENGTH", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "SUBTLE", "subtle" },
                { "NATURAL", "natural" }, { "STRONG", "strong" } },
    help = "Controls how different nearby parts of the same weather system can become. SUBTLE keeps local changes small, NATURAL uses the tuned amount, and STRONG creates more noticeable local variation. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "frontOrganizedStorms", label = "ORGANIZED STORM CLOUDS", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "Draw a wind-shaped bank of rising towers and a spreading anvil on active thunderstorms, thundersnow, primal rain and Dragon Storms. The storm supplies the location and age. Look toward an approaching front to see its outline.",
  },
  {
    key = "stormStructure548", label = "STORM STRUCTURE", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "With ORGANIZED STORM CLOUDS on, use the experimental storm generator for thunderstorm and Dragon Storm structure. Switch this off to compare the original storm from the same viewpoint. REGIONAL STORM SIZE controls the reach of new storms separately.",
  },
  {
    key = "stormCores549", label = "REGIONAL STORM TOWERS", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "With ORGANIZED STORM CLOUDS and STORM STRUCTURE on, let the individual cores in a regional storm grow their own towers beneath a shared canopy. REGIONAL STORM SIZE lets new storms develop these cores.",
  },
  {
    key = "stormRender549", label = "EFFICIENT STORM RENDERING", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "With ORGANIZED STORM CLOUDS and STORM STRUCTURE on, render smooth interiors of large nearby storms at half resolution. Thin edges and distant storms keep full image resolution. Distant storms share lighting between nearby samples until a flash or approach restores full lighting detail.",
  },
  {
    key = "stormAppearance550", label = "STORM APPEARANCE", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "Use source-based storm precipitation, wind, airborne material, living groups and regional air in 3D Fronts. Enable ORGANIZED STORM CLOUDS for the four severe storm shafts.",
  },
  {
    key = "stormPassage551", label = "DRAGON STORM PASSAGE", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "With STORM APPEARANCE on, cross a Dragon Storm's wind edge, rain corridor and frozen flank. Enable ORGANIZED STORM CLOUDS to see its distant curtains.",
  },
  {
    key = "stormPassage552", label = "THUNDERSTORM PASSAGE", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "With STORM APPEARANCE on, follow an ordinary thunderstorm's wind edge, rain shaft and clearing. Also refines first-person rain in a physical thunderstorm or Dragon Storm. ORGANIZED STORM CLOUDS show distant rain.",
  },
  {
    key = "s553StormLightFoot", label = "STORM SKY AND RAIN", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "With STORM APPEARANCE and ORGANIZED STORM CLOUDS on, trace the sky lighting under regional storms. THUNDERSTORM PASSAGE also enables the new shape of the distant rain in an ordinary thunderstorm.",
  },
  {
    key = "frontCloudVariation555", label = "PROCEDURAL CLOUD VARIETY", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "In 3D Fronts, grow volumetric clouds from each source's seed. ORGANIZED STORM CLOUDS also enables source-shaped thunderstorm volumes.",
  },
  {
    key = "frontPrimalEvents555", label = "REGIONAL PRIMAL EVENTS", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "Allow established regional weather to develop into rare primal weather in 3D Fronts. Requires Allow Severe Weather.",
  },
  {
    key = "s554StormLightReuse", label = "STORM LIGHT REUSE", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "With STORM SKY AND RAIN on, use the faster diffuse light calculation inside organized thunderstorms and Dragon Storms.",
  },
  {
    key = "frontRegionalStormSize", label = "REGIONAL STORM SIZE", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "Let new severe regional fronts form as isolated cells, traveling lines, broad canopies or long-lived shields. The same storm drives the local weather. An existing storm keeps its size and track until it ends.",
  },
  {
    key = "frontScBankPreview", label = "STRATOCUMULUS BANKS", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "CONNECTED BANK", "bank" }, { "SCULPTED ROLLS", "rolls" },
                { "SUNLIT ROLLS", "sunlit" }, { "SHEARED FOLDS", "sheared" } },
    help = "Compare connected and sculpted Stratocumulus banks at 24 ray samples. SUNLIT ROLLS uses the same sculpt with directional scattering from the Sun or Moon. SHEARED FOLDS varies the shape and internal moisture with height using the same lighting. A new bank takes time to build.",
  },
  {
    key = "frontCloudRaySamples", label = "FRONT CLOUD RAY DETAIL", type = "choice", default = "32",
    choices = { { "STANDARD / 12 STEPS", "12" }, { "HIGH / 24 STEPS", "24" },
      { "32 STEPS", "32" }, { "48 STEPS", "48" }, { "64 STEPS", "64" },
      { "96 STEPS", "96" }, { "ULTRA / 128 STEPS", "128" } },
    help = "Choose the near cloud detail from 12 to 128 steps. Distant clouds use fewer steps and regain detail as they approach. Thin ice clouds and long paths retain extra samples. Launch uses 12. Recommended uses 32. Storms and rain have their own limits.",
  },
  {
    key = "frontAtmosDetails", label = "FRONT ATMOSPHERIC DETAILS", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "LOW", "low" }, { "NORMAL", "normal" }, { "HIGH", "high" } },
    help = "Controls lightweight 3D Fronts atmosphere detail such as warm/cold leading-edge tint, clearing glow, dry sectors, virga, haze differentiation, ice-crystal glitter and dust/ash sunset banding. It reuses the existing front, cloud, sun, temperature and wind state and does not shorten front visibility.",
  },
  {
    key = "rareSkyOptics", label = "RARE SKY OPTICS", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Allows conditional front-owned fogbows, sundogs, light pillars and ice-crystal arcs when the real sun/moon angle, cloud/ice conditions and deterministic front seed are suitable. These effects remain uncommon and world/sky anchored.",
  },
  {
    key = "advancedCloudShapes", label = "ADVANCED CLOUD SHAPES", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Allows rare front-owned cloud morphology such as Kelvin-Helmholtz waves, asperitas undersides, pileus caps, roll and horseshoe clouds, overshooting tops, back-sheared anvils, flanking towers and inflow bands. These modify the existing front-cloud descriptors rather than creating a duplicate cloud system.",
  },
  {
    key = "windIntensity", label = "WIND STRENGTH", type = "choice", default = "100",
    choices = { { "25%", "25" }, { "50%", "50" }, { "75%", "75" }, { "100%", "100" },
                { "125%", "125" }, { "150%", "150" }, { "200%", "200" } },
    help = "Controls the strength of Weather FX wind. It affects gust force, precipitation drift, cloud and fog movement, leaves and debris, and wind sound response. Whether wind can affect player walking is controlled separately.",
  },
  {
    key = "windWalk", label = "WIND PUSH ON PLAYER", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Allows strong headwinds and tailwinds to slightly affect walking speed. Bike and Surf speed are unchanged. OFF makes wind visual and audible only; DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "puddles", label = "WET GROUND & PUDDLES", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "OFF", "off" }, { "LOW", "low" }, { "NORMAL", "on" }, { "HIGH", "high" } },
    help = "Controls the visible amount of rain wetness and puddling. NORMAL uses the same wet-ground strength as the previous ON setting, LOW is gentler, HIGH is stronger, and OFF removes the visible wet-ground response without changing rainfall or surface simulation. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "rainAccumulation", label = "DYNAMIC RAIN ACCUMULATION", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "LOW", "low" }, { "NORMAL", "normal" }, { "HIGH", "high" } },
    help = "Controls how quickly rain builds persistent wetness and standing puddles in the 3D world. OFF keeps falling rain but blocks new rain-driven surface accumulation; LOW is slower, NORMAL is authored behavior, and HIGH fills wet surfaces faster without changing rainfall density.",
  },
  {
    key = "puddleGrowth", label = "DYNAMIC PUDDLE GROWTH", type = "choice", default = "normal",
    choices = { { "OFF / IMMEDIATE", "off" }, { "SLOW", "slow" }, { "NORMAL", "normal" }, { "FAST", "fast" } },
    help = "Controls how quickly visible puddle footprints grow toward the amount of standing water stored by Weather FX. OFF removes gradual growth and uses the current wetness immediately; drying and thawing still remain dynamic.",
  },
  {
    key = "puddleSizeMix", label = "PUDDLE SIZE VARIATION", type = "choice", default = "mixed",
    choices = { { "UNIFORM", "uniform" }, { "MIXED", "mixed" }, { "WIDE MIX", "wide" } },
    help = "Controls the range of persistent rain-puddle sizes. MIXED produces small, medium and large puddles; WIDE MIX increases the difference between them. Puddle positions remain deterministic and world-anchored across map returns.",
  },
  {
    key = "rainRippleDetail", label = "RAIN IMPACT RIPPLES", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "LOW", "low" }, { "NORMAL", "normal" }, { "HIGH", "high" } },
    help = "Controls expanding rain rings and small impact ripples on enhanced water and puddles. This changes ripple presentation only; OFF does not reduce rain, wetness or accumulation.",
  },
  {
    key = "waterFreezing", label = "DYNAMIC WATER FREEZING", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "SLOW", "slow" }, { "NORMAL", "normal" }, { "FAST", "fast" } },
    help = "Controls the rate that eligible Weather FX water and puddles freeze with temperature and snow. OFF prevents new Weather FX freezing while still allowing already-frozen Weather FX surfaces to thaw safely.",
  },
  {
    key = "iceSurfaceDetail", label = "ICE SURFACE DETAIL", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "LOW", "low" }, { "NORMAL", "normal" }, { "HIGH", "high" } },
    help = "Controls clear/cloudy ice, branching cracks, reflective texture and dynamic melt-water patches across frozen puddles, lakes, rivers and sea ice. Real open holes still follow authoritative thaw/load-bearing state. Higher levels add richer procedural detail without changing collision.",
  },
  {
    key = "waterWeatherDetail", label = "WATER WEATHER RESPONSE", type = "choice", default = "normal",
    choices = { { "LOW", "low" }, { "NORMAL", "normal" }, { "HIGH", "high" } },
    help = "Controls enhanced-water atmospheric response such as shoreline spray/mist, weather/time-of-day color and reflection tuning, and offshore wave-structure emphasis. It does not shorten water distance or replace the host reflection pass.",
  },
  {
    key = "rainbows", label = "RAINBOWS", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Allows rainbows to appear after rain when the sun, clouds, and viewing conditions line up. They form and fade gradually and are blocked by normal world depth. OFF disables them; DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "godRays", label = "SUNBEAMS & GLARE", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Controls bright sun rays and glare when looking toward an unobstructed sun. OFF removes the ray/glare effect while leaving the sun itself visible. Buildings and other world geometry can still block the effect.",
  },
  {
    key = "snowPackShape", label = "SNOW COVER SHAPE", type = "choice", default = "natural",
    choices = { { "CLASSIC", "classic" }, { "NATURAL", "natural" }, { "REALISTIC", "realistic" } },
    help = "Controls persistent accumulated-snow geometry. CLASSIC keeps rounded banks, NATURAL uses irregular wind-smoothed drifts, and REALISTIC increases asymmetry and broken edges without changing snow depth, footprints or collision.",
  },
  {
    key = "dustDevils", label = "DUST DEVILS", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "RARE", "rare" }, { "NORMAL", "normal" }, { "FREQUENT", "frequent" } },
    help = "Controls small world-space dust-devil events during sustained warm, dry wind. They reuse the existing World Event Director and wind/dust state rather than creating a separate weather simulation.",
  },
  {
    key = "freezingFogBloom", label = "FREEZING FOG & ICE BLOOM", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "LOW", "low" }, { "NORMAL", "normal" }, { "HIGH", "high" } },
    help = "Controls restrained luminous haze and ice-crystal bloom when fog or mist is present below freezing. This is presentation only and does not change simulated visibility or fog density.",
  },
  {
    key = "celestialShafts", label = "VOLUMETRIC SUN / MOON SHAFTS", type = "choice", default = "sunmoon",
    choices = { { "OFF", "off" }, { "SUN ONLY", "sun" }, { "SUN + MOON", "sunmoon" } },
    help = "Controls depth-tested volumetric shafts through real cloud gaps. SUN + MOON permits restrained moon shafts at night using actual moon direction and cloud transmission; this does not brighten or move the celestial bodies themselves.",
  },
  {
    key = "sunsetOptics", label = "SUNRISE / SUNSET OPTICS", type = "choice", default = "normal",
    choices = { { "OFF", "off" }, { "SUBTLE", "subtle" }, { "NORMAL", "normal" }, { "HIGH", "high" } },
    help = "Controls low-sun atmosphere details such as afterglow, anti-twilight pink/blue banding, blue-hour depth, dust/ash horizon layering and the brief clear-horizon green flash. It does not recolor normal midday weather.",
  },
  {
    key = "npcLightning", label = "CHARACTER LIGHTNING STRIKES", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Allows lightning to occasionally strike visible non-player characters for the temporary visual strike effect. It does not change the character's permanent data or start a battle. OFF prevents these character strikes; DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "npcStrikeChance", label = "STRIKE CHANCE", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "5%", "5" }, { "10%", "10" },
                { "20%", "20" }, { "35%", "35" }, { "50%", "50" } },
    help = "Controls how often an eligible lightning strike targets a visible non-player character. This only applies while CHARACTER STRIKES is enabled. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "tornadoFrequency", label = "TORNADO FREQUENCY", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "RARE", "rare" },
                { "NORMAL", "normal" }, { "OFTEN", "often" }, { "EXTREME", "extreme" } },
    help = "Controls how often Gale gets a tornado opportunity. At the normal/default rate, 2D Gale checks every 90 seconds and has the configured carry chance (10% at NORMAL CARRY CHANCE) to start a relocation tornado. Higher settings check more often. In 3D it also shortens the interval between additional roaming tornado opportunities. The hard maximum active-tornado cap and CARRY CHANCE remain separate.",
  },
  {
    key = "celestialEvents", label = "SPECIAL EVENTS", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Turns special sky events on or off, including eclipses, shooting stars, meteor showers, unusual moon events, and seasonal aurora. Normal sun, moon, stars, and lunar phases remain when this is off. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "smoothSky", label = "SMOOTH SKY", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Turns Weather FX's smooth sky gradient on or off in supported 3D views. OFF leaves the active world renderer's normal sky presentation in control. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "celestialMotion", label = "SUN & MOON MOTION", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Controls whether the sun and moon move smoothly between game-clock updates. OFF allows their position to step with the underlying clock; ON interpolates the motion. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "timeSource", label = "TIME SOURCE", type = "choice", default = "auto",
    choices = { { "DEFAULT", "config" }, { "AUTO", "auto" }, { "SYSTEM", "system" },
                { "GAME CYCLE", "cycle" }, { "OFF", "off" } },
    help = "Chooses where Weather FX gets its clock. AUTO follows the voxel clock, including a fixed DAY or NIGHT, and falls back to GAME CYCLE without it. SYSTEM uses your device clock. GAME CYCLE runs a simulated day. OFF stops clock publishing. DEFAULT uses the installed setting.",
  },
  {
    key = "dayLength", label = "DAY LENGTH", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "12 MIN", "12" }, { "24 MIN", "24" },
                { "48 MIN", "48" }, { "96 MIN", "96" } },
    help = "Sets how many real minutes one full simulated day lasts when TIME SOURCE is GAME CYCLE. Shorter values make the day/night cycle advance faster. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "seasonLength", label = "SEASON LENGTH", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "5 DAYS", "5" }, { "15 DAYS", "15" },
                { "30 DAYS", "30" }, { "60 DAYS", "60" } },
    help = "Sets the number of simulated days in each season. Shorter values make spring, summer, autumn, and winter change more often. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "indoorAudio", label = "INDOOR WEATHER VOLUME", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "MAX MUFFLE", "muted" }, { "QUIET", "quiet" },
                { "NATURAL", "natural" }, { "LOUD", "loud" } },
    help = "Controls how much outdoor weather can be heard from inside buildings. Building attenuation is capped at 60%, so even MAX MUFFLE keeps at least 40% of the outdoor distance-adjusted weather volume. QUIET, NATURAL, and LOUD retain progressively more outside sound. WEATHER SFX OFF is the separate full-mute control. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "thunderAudio", label = "THUNDER SOUNDS", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Turns thunder sounds on or off. Lightning can remain visible when thunder sounds are disabled. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "thunderVolume", label = "THUNDER VOLUME", type = "choice", default = "100",
    choices = { { "25%", "25" }, { "50%", "50" }, { "75%", "75" }, { "100%", "100" },
                { "125%", "125" }, { "150%", "150" } },
    help = "Controls thunder loudness without changing lightning frequency or strike timing. Distance fading and indoor muffling still apply. THUNDER SOUNDS remains the master on/off control.",
  },
  {
    key = "windAudio", label = "WIND SOUNDS", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Turns wind ambience on or off for gust-heavy weather. This does not disable physical wind, cloud movement, precipitation drift, or wind effects on walking. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "weatherEncounters", label = "WEATHER POKEMON ENCOUNTERS", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Allows natural weather to influence which wild Pokémon are more likely to appear and can also affect fishing. OFF restores the game's normal encounter selection. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "legendaryEvents", label = "LEGENDARY EVENTS", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Enables rare weather-linked legendary events. Gen 1 can feature Articuno, Zapdos, and Moltres; Gen 2-capable games can also feature Raikou, Entei, Suicune, Lugia, Ho-Oh, and Celebi. OFF disables these special events without removing ordinary weather. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "followerChip", label = "FOLLOWER WEATHER DAMAGE", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Allows supported overworld Pokémon followers to take slow weather damage from harmful conditions. This is separate from battle weather rules and, with the standard Weather FX setup, cannot faint a follower. DEFAULT uses Weather FX's installed setting.",
  },
  {
    key = "livingWorld", label = "WORLD WEATHER REACTIONS", type = "choice", default = "config",
    choices = { { "DEFAULT", "config" }, { "ON", "on" }, { "OFF", "off" } },
    help = "Enables Pokemon-friendly living-weather presentation: seasonal fireflies and spring petals, cold breath, Fire-type rain steam, Electric-type lightning sparks, persistent Pokemon/bike surface tracks, Surf wakes, gradual actor wetness/snow-cover data, and read-only companion reaction data. It never moves NPCs, changes battle stats, or alters story scripts. DEFAULT uses Weather FX's installed setting.",
  },

  {
    key = "cinematicLook", label = "CINEMATIC LOOK", type = "choice", default = "normal",
    choices = { { "NORMAL / ORIGINAL LIGHTING", "normal" }, { "CINEMATIC", "cinematic" }, { "CUSTOM", "custom" } },
    help = "Master presentation look shared by 2D WEATHER, 3D WEATHER and 3D FRONTS. NORMAL adds no cinematic colour or lighting treatment. CINEMATIC enables the authored filmic treatment. CUSTOM uses the individual cinematic colour, lighting and vignette controls below. This changes presentation only; it does not choose weather or move fronts.",
  },
  {
    key = "cinematicColor", label = "FILM COLOR", type = "choice", default = "film",
    choices = { { "OFF", "off" }, { "SUBTLE", "subtle" }, { "FILM", "film" }, { "RICH", "rich" } },
    help = "CUSTOM cinematic control. Adjusts restrained world colour separation and low-sun warmth without recolouring the UI or changing weather state. OFF preserves the normal game colour treatment.",
  },
  {
    key = "cinematicLighting", label = "FILM LIGHTING", type = "choice", default = "film",
    choices = { { "OFF", "off" }, { "SOFT", "soft" }, { "FILM", "film" }, { "DRAMATIC", "dramatic" } },
    help = "CUSTOM cinematic control. Shapes world highlight/shadow presentation while preserving the physical Sun/Moon/weather lighting directions. OFF adds no cinematic lighting change.",
  },
  {
    key = "cinematicContrast", label = "FILM CONTRAST", type = "choice", default = "film",
    choices = { { "OFF", "off" }, { "SOFT", "soft" }, { "FILM", "film" }, { "STRONG", "strong" } },
    help = "CUSTOM cinematic control. Adds a bounded film-style contrast curve to the world presentation without changing weather, cloud opacity, UI, or gameplay visibility rules. OFF preserves the normal game contrast.",
  },
  {
    key = "cinematicVignette", label = "FILM VIGNETTE", type = "choice", default = "subtle",
    choices = { { "OFF", "off" }, { "SUBTLE", "subtle" }, { "MEDIUM", "medium" }, { "STRONG", "strong" } },
    help = "CUSTOM cinematic control. Adds a soft edge vignette to the rendered world only; menus, HUD and text boxes are kept readable. OFF removes it completely.",
  },
  {
    key = "cinematicMovieMode", label = "MOVIE MODE", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "Showcase mode available in 2D WEATHER, 3D WEATHER and 3D FRONTS. ON time-compresses Weather FX world evolution so clouds, fronts, weather transitions and surface aftermath progress faster while falling particles and camera controls remain natural-speed. When TIME SOURCE uses Weather FX CYCLE, that day/night cycle is compressed too; SYSTEM/HOST clock authority is never overridden. It never spawns weather around the camera or changes world-space ownership.",
  },
  {
    key = "cinematicMovieSpeed", label = "MOVIE MODE SPEED", type = "choice", default = "4x",
    choices = { { "2X", "2x" }, { "4X", "4x" }, { "8X", "8x" } },
    help = "Sets the time-compression multiplier used while CINEMATIC MOVIE MODE is ON. This accelerates Weather FX simulation clocks uniformly; it does not speed up player movement or turn rain/snow particles into fast-forward streaks.",
  },
  {
    key = "weatherPreset", label = "QUICK SETUP PRESET", type = "choice", default = "realistic",
    choices = { { "REALISTIC", "realistic" }, { "CINEMATIC", "cinematic" }, { "CLASSIC", "classic" }, { "ACCESSIBLE", "accessible" }, { "PERFORMANCE", "performance" }, { "CUSTOM", "custom" } },
    help = "REALISTIC selects 3D Fronts and AUTO strength. CINEMATIC and ACCESSIBLE also select 3D Fronts. CLASSIC selects 2D and preserves your cloud and sky choices for the return to 3D. PERFORMANCE lowers quality, keeps 3D Fronts and its simulation detail setting if active, and otherwise selects plain 3D. FOLLOW QUALITY can change update intervals. CUSTOM keeps your choices.",
  },
  {
    key = "weatherForecast", label = "WEATHER FORECAST", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Shows the Pokégear/Town Map Weather FX forecast features. OFF hides forecast presentation without stopping fronts, storm cells, weather history, or simulation.",
  },
  {
    key = "stormWarnings", label = "STORM WARNINGS", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Shows short unobtrusive alerts when a severe storm, blizzard, tornado-capable cell, or thunderstorm is approaching. Alerts are presentation-only and use the same persistent front/cell simulation as the forecast.",
  },
  {
    key = "weatherRadar", label = "WEATHER MAP", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Adds restrained front and storm-cell markers to the Town Map weather overlay. The radar reads existing persistent storm cells and never creates separate weather.",
  },
  {
    key = "weatherHistory", label = "WEATHER HISTORY", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Shows Current / Next / Recent weather information in the forecast interface so changing weather reads as one persistent system instead of unrelated random effects.",
  },
  {
    key = "pokemonReactions", label = "POKEMON REACTIONS", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Enables presentation-only Pokémon weather reactions such as enjoying rain/snow, lightning interest, rain steam, and shaking off water. It never changes AI, movement, stats, scripts, or battle outcomes.",
  },
  {
    key = "npcWeatherReactions", label = "NPC REACTIONS", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Enables presentation-only human weather reactions such as bracing into wind, cold breath, wet/snow material response, and shelter poses where supported. Scripts and collision paths remain authoritative and unchanged.",
  },
  {
    key = "npcColdBreath", label = "NPC COLD BREATH", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Shows visible breath for human NPCs during sufficiently cold weather. Pokémon never receive this generic human breath effect; their species-specific reactions remain separate.",
  },
  {
    key = "surfaceTracks", label = "FOOTPRINTS & TRACKS", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Enables presentation-only footprints, bike tracks, slide marks, and similar temporary surface traces in suitable wet, muddy, snowy, or frosty surfaces.",
  },
  {
    key = "seasonalAmbience", label = "SEASONAL AMBIENCE", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Enables seasonal presentation such as petals, fireflies, frost ambience, cold breath, and post-storm recovery details without changing the season calendar itself.",
  },
  {
    key = "weatherMaterials", label = "WET / SNOWY WORLD LOOK", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Enables wetness, restrained specular response, snow/frost/ice coating and drying/melt presentation on supported terrain, buildings and actors while leaving collision and map geometry untouched.",
  },
  {
    key = "surfaceWeatherAudio", label = "RAIN / SNOW GROUND SOUNDS", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Lets rain, runoff and impacts use the material below them so roofs, water, grass, paths, snow and ice sound different. OFF keeps the main weather mix but removes material-response coloration.",
  },
  {
    key = "locationSeasonBanner", label = "LOCATION & SEASON POPUP", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Shows the optional location/season entry banner. This is presentation-only and does not alter seasonal weather probabilities.",
  },
  {
    key = "battleAnnouncements", label = "BATTLE WEATHER NOTICE", type = "choice", default = "change",
    choices = { { "EVERY BATTLE", "always" }, { "WHEN CHANGED", "change" }, { "NEVER", "never" } },
    help = "Controls inherited-weather battle announcements. EVERY BATTLE announces the inherited condition on entry, WHEN CHANGED only announces a new weather state, and NEVER suppresses the notice while leaving battle weather itself unchanged.",
  },
  {
    key = "waterspouts", label = "WATERSPOUTS", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "Allows tornado-capable severe cells over connected water/sea routes to author a water-twister presentation using the existing persistent tornado system. OFF leaves ordinary tornadoes unchanged.",
  },
  {
    key = "visualProvenance", label = "SHOW EFFECT OWNERS (DEBUG)", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "FULL diagnostics records the declared owner and last result for each visible Weather FX layer/pass. This is intended to identify exactly which renderer produced an unexpected visual.",
  },
  {
    key = "weatherReplay", label = "RECORD WEATHER BUG REPLAY", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "RECORD", "record" }, { "REPLAY", "replay" } },
    help = "Select RECORD to start a new in-memory weather incident. OFF stops recording or playback. REPLAY needs frames recorded in this session. Selecting an action starts it once. Reopening the menu or loading saved settings does not restart it.",
  },
  {
    key = "adaptiveSubsystems", label = "SMART PERFORMANCE BALANCING", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } },
    help = "When AUTO quality is active, lets Weather FX identify the expensive subsystem and scale that presentation family first instead of lowering unrelated effects. Simulation/world history remain unchanged.",
  },
  {
    key = "diagSky", label = "DEBUG SKY", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "FULL diagnostics layer-isolation switch for Weather FX sky rendering. It affects debug isolation only." },
  { key = "diagClouds", label = "DEBUG CLOUDS", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "FULL diagnostics layer-isolation switch for cloud rendering." },
  { key = "diagPrecip", label = "DEBUG PRECIP", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "FULL diagnostics layer-isolation switch for precipitation rendering." },
  { key = "diagFog", label = "DEBUG FOG", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "FULL diagnostics layer-isolation switch for all Weather FX fog rendering, allowing fog to be disabled independently while investigating visual ownership or performance problems." },
  { key = "diagLightning", label = "DEBUG LIGHTNING", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "FULL diagnostics layer-isolation switch for lightning rendering." },
  { key = "diagWorldEvents", label = "DEBUG WORLD EVENTS", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "FULL diagnostics layer-isolation switch for authored world events." },
  { key = "diagCelestial", label = "DEBUG CELESTIAL", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "FULL diagnostics layer-isolation switch for sun, moon, stars, aurora and related celestial presentation." },
  { key = "diagWater", label = "DEBUG WATER", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "FULL diagnostics layer-isolation switch for enhanced water/surface reflections." },
  { key = "diagLivingWorld", label = "DEBUG LIVING WORLD", type = "choice", default = "on", choices = { { "ON", "on" }, { "OFF", "off" } }, help = "FULL diagnostics layer-isolation switch for living-world presentation." },
  {
    key = "particleCap", label = "MAX WEATHER PARTICLES", type = "choice", default = "tier",
    choices = { { "DEFAULT", "config" }, { "FOLLOW QUALITY", "tier" },
                { "2,000", "2000" }, { "4,000", "4000" }, { "8,000", "8000" },
                { "12,000", "12000" }, { "20,000", "20000" } },
    help = "Adds an optional absolute limit to the number of live Weather FX particles after the selected graphics-quality rules are applied. FOLLOW QUALITY removes the extra limit; numbered choices set a maximum. DEFAULT uses Weather FX's installed setting.",
  },
  {
    -- The same switch as config.lua's `debugRain`, on the page a player
    -- can actually reach.  It is HERE and not only in the file because a
    -- .modpkg install has no editable config.lua at all -- so a debug
    -- switch that lived only in the file was unreachable for exactly the
    -- people most likely to need it.
    key = "debugRain", label = "TEST RAIN", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "ON", "on" } },
    help = "For testing only. ON forces heavy rain so you can quickly verify that Weather FX is drawing and updating; it can override normal weather selection while active. Turn it off after testing.",
  },
  {
    key = "debug", label = "DEBUG TOOLS", type = "choice", default = "off",
    choices = {
      { "OFF", "off" },
      { "SIMPLE", "simple" },
      { "FULL", "full" },
      { "3D", "3d" },
      { "ON", "on" },  -- alias of FULL (older saves / habit)
    },
    help = "Shows Weather FX diagnostic information on screen. SIMPLE shows the main status, FULL shows detailed weather and rendering information, and 3D focuses on the 3D weather connection. OFF hides diagnostics.",
  },
}

-- S606: supported live research flags are persistent menu choices, not diagnostic overrides.
for _,r in ipairs(Experiments606.rows) do
  Settings.SCHEMA[#Settings.SCHEMA+1]={key=r.key,label=r.label.." ("..r.key:sub(4):upper()..")",type="choice",default=r.default,choices={{"OFF","off"},{"ON","on"}},help=r.help,experimental=true,styles={"front3d"}}
end
Settings.SCHEMA[#Settings.SCHEMA+1]={key="expEarlyCloudCull",label="EARLY CLOUD CULLING",type="choice",default="off",choices={{"OFF","off"},{"ON","on"}},help="Experimental. ON may improve performance but can hide visible clouds during turns. Incompatible with mixed and multiple fragment queues (S649 and S650). Keep OFF for those trials. Precipitation culling is unchanged.",experimental=true,styles={"3d","front3d"}}
Settings.experimentalStatus=Experiments606.status
Settings.experimentalRegistry=Experiments606

function Settings.optionText(row,fronts)
  if fronts and row.key=="cloudDensity" then
    return "CLOUD PUFF DETAIL","Changes puff counts on fronts that use them. The weather simulation controls cloud cover, seeded volume density and precipitation."
  end
  return row.label or row.key,row.help
end

-- Real in-game submenu layout. The engine's public mod.options schema is kept
-- complete for persistence/fallback, while SettingsMenu presents these groups
-- as nested pages so the player never has to scroll a 50-row wall.
Settings.STYLE_ORDER = {"2d","3d","front3d"}
Settings.STYLE_LABELS = { ["2d"]="2D WEATHER", ["3d"]="3D WEATHER", front3d="3D FRONTS" }
-- These are shortcuts, not duplicate settings. Every shortcut points at the
-- same one canonical SCHEMA key used by its detailed submenu.
Settings.ROOT_KEYS = {"weatherStyle","always","intensity","quality","performanceTarget"}
Settings.COMPATIBILITY_KEYS = { present=true, fronts=true }

Settings.GROUPS = {
  -- STYLE-SPECIFIC WEATHER RENDERING PAGES.
  -- Only controls that truly have no effect in the selected renderer are hidden.
  -- The same canonical setting may be referenced by different style pages; this
  -- duplicates menu ACCESS only, never stored state.
  { id="2d_weather", styles={"2d"}, label="2D RAIN, SNOW & WEATHER", help="Classic 2D rain, snow, fog, sand and ground-impact controls.",
    keys={"rainIntensity","snowIntensity","snowAccumulation","fogIntensity","sandIntensity","dustIntensity","splash"} },
  { id="2d_storms", styles={"2d"}, label="2D STORMS & LIGHTNING", help="Lightning, flash, storm darkness and character-strike controls used by 2D weather.",
    keys={"lightning","weather2dLightning","lightningFlash","lightningFrequency","stormDarkness","npcLightning","npcStrikeChance"} },
  { id="2d_tornado", styles={"2d"}, label="2D TORNADOES", help="Controls the 2D Gale tornado event. 3D funnel-detail and 3D roaming-duration controls stay hidden because the 2D tornado does not use them.",
    keys={"tornado","tornadoPickup","tornadoFrequency","waterspouts"} },

  { id="3d_precip", styles={"3d","front3d"}, label="3D RAIN, SNOW & PARTICLES", help="3D weather amounts, falling-weather distance, ground splashes and five-level particle-detail models.",
    keys={"rainIntensity","snowIntensity","snowAccumulation","weatherRenderDistance","sandIntensity","dustIntensity","splash","particleRealism","rainRealism","snowShape","snowRealism","hailRealism","sleetRealism","sandRealism","dustRealism","ashRealism","debrisRealism"} },
  { id="3d_clouds", styles={"3d"}, label="3D CLOUDS & FOG", help="Mid-range 3D cloud presentation: one original volumetric cloud deck, cloud density and 3D fog. The deck remains world-persistent and stationary except while weather transitions; Front/Director multi-deck simulation is not running in this style.",
    keys={"clouds","cloudDensity","fogIntensity"} },
  { id="front_clouds", styles={"front3d"}, label="3D FRONTS: CLOUD DECKS", help="Adjust the height, puff detail and sampling of moving cloud layers. The Director controls where clouds form. Contact and breakup tests are in Experimental Settings.",
    keys={"clouds","cloudHeight","cloudDensity","frontCloudRaySamples","frontPrimalEvents555","fogIntensity"} },
  { id="3d_storms", styles={"3d","front3d"}, label="3D STORMS & LIGHTNING", help="World-space lightning, flashes, storm darkness and character-strike controls.",
    keys={"lightning","lightningFlash","lightningFrequency","stormDarkness","npcLightning","npcStrikeChance"} },
  { id="3d_tornado", styles={"3d","front3d"}, label="3D TORNADOES", help="World-space tornado detail, duration, pickup behavior, frequency and waterspouts.",
    keys={"tornado","tornadoRealism","tornadoPickup","tornadoDuration","tornadoFrequency","waterspouts"} },

  -- FRONT-ONLY PAGES. Plain 3D deliberately has no Front/Director controls;
  -- choosing 3D + FRONTS is the switch that activates this simulation layer.
  { id="front_behavior", styles={"front3d"}, label="3D FRONTS: FRONT BEHAVIOR", help="How large moving weather fronts are and how much local variation they contain.",
    keys={"frontStrength","mesoscale","mesoscaleStrength"} },
  { id="front_director", styles={"front3d"}, label="3D FRONTS: FRONT CONTROL", help="Choose full automatic front control or CUSTOM control over individual weather systems.",
    keys={"directorMode","directorIntensity","directorWind","directorFog","directorLightning","directorTemperature","directorEnvironment","allowSevere"} },
  { id="front_visuals", styles={"front3d"}, label="3D FRONTS: ATMOSPHERIC VISUALS", help="Large-scale front colour, virga, advanced cloud morphology and rare physically conditioned sky optics.",
    keys={"frontAtmosDetails","rareSkyOptics","advancedCloudShapes"} },

  { id="experimental", styles={"3d","front3d"}, label="EXPERIMENTAL SETTINGS", help="SELECT explains a setting. In 3D Fronts you can compare all trials off with recommended values. Plain 3D has separate cloud tests.",
    keys={"expEarlyCloudCull","allCloudVolumesResearch","allCloudRaySamplesResearch","cloudSculptPreview","cloudSkyPreview","cloudDefinitionPreview","cloudFamilyFinishPreview","cloudS246FamilyAnatomyPreview","cloudS247StructuralReliefPreview","cloudS249UndercutPreview","cloudS250ChannelPreview","cloudTrue3DDetailPreview","cloudWeatherColorPreview"} },
  { id="legacy_info", label="COMPATIBILITY STATUS", help="Read-only: settings replaced by the supported renderer or weather style. No duplicate weather controls.",keys={} },

  -- SHARED WORLD SYSTEMS. These pages intentionally appear inside ALL three
  -- style trees. Enhanced water, Surf, wind and world presentation are useful
  -- regardless of whether precipitation itself is 2D, 3D or front-driven.
  { id="water", label="WATER & SURF", help="Enhanced water, reflections and Surf motion. Available with 2D, 3D and 3D Fronts weather.",
    keys={"waterStyle","surfMotion","puddles","waterWeatherDetail"} },
  { id="surface_realism", styles={"3d","front3d"}, label="3D SURFACE & ICE", help="Dynamic rain accumulation, puddle growth and size variation, rain rings, freezing/thaw and procedural ice detail.",
    keys={"rainAccumulation","puddleGrowth","puddleSizeMix","rainRippleDetail","waterFreezing","iceSurfaceDetail"} },
  { id="atmos_realism", styles={"3d","front3d"}, label="3D ATMOSPHERE DETAILS", help="Accumulated snow shape, dust devils, freezing fog/bloom, volumetric sun/moon shafts and realistic sunrise/sunset optics.",
    keys={"snowPackShape","dustDevils","freezingFogBloom","celestialShafts","sunsetOptics"} },
  { id="world_effects", label="WIND & WORLD EFFECTS", help="Wind behavior and shared world/screen presentation used across all weather styles.",
    keys={"windIntensity","windWalk","rainbows","godRays","leafColor","screenEffects","indoors"} },
  { id="cinematic", label="CINEMATIC", help="Shared filmic look and accelerated weather showcase controls. Available in 2D Weather, 3D Weather and 3D Fronts.",
    keys={"cinematicLook","cinematicColor","cinematicLighting","cinematicContrast","cinematicVignette","cinematicMovieMode","cinematicMovieSpeed"} },

  -- Common pages are available for every style.
  { id="behavior", label="WEATHER BEHAVIOR", help="Weather transition speed, presets, rare-weather frequency and pause-menu presentation.",
    keys={"weatherPreset","exotic","speed","transitionSpeed","pauseMenuWeather"} },
  { id="forecast", label="FORECASTS & WARNINGS", help="Forecasts, storm warnings, Town Map weather information and weather history.",
    keys={"weatherForecast","stormWarnings","weatherRadar","weatherHistory"} },
  { id="skytime", label="SKY, TIME & SEASONS", help="Day/night, seasons, sun/moon/stars, sky brightness and special sky events.",
    keys={"daytime","timeSource","dayLength","seasons","seasonMode","seasonLength","hemisphere","seasonNotify","locationSeasonBanner","celestialRendering","celestialRealism","sunLensFlare","nightSkyBrightness","celestialEvents","smoothSky","celestialMotion"} },
  { id="sound", label="SOUND", help="Weather volume, ground impacts, indoor acoustics, thunder and wind sounds.",
    keys={"sfx","surfaceWeatherAudio","indoorAudio","thunderAudio","thunderVolume","windAudio"} },
  { id="living", label="LIVING WORLD", help="Pokémon/NPC reactions, tracks, ambience and weather material response.",
    keys={"livingWorld","pokemonReactions","npcWeatherReactions","npcColdBreath","surfaceTracks","seasonalAmbience","weatherMaterials","weatherEncounters","legendaryEvents","followerChip"} },
  { id="battle", label="BATTLES", help="Battle weather visuals, rules, notices and battle backgrounds.",
    keys={"battles","battleAnnouncements","battleDamage","amplified","backdrops"} },
  { id="performance", label="PERFORMANCE", help="AUTO quality, target FPS and advanced graphics/performance overrides. Shared water/world effects may still use these controls even with 2D precipitation.",
    keys={"quality","autoPerformance","adaptiveSubsystems","performanceTarget","textureDetail","reflectionDetail","effectDistance","simulationDetail","particleCap"} },
  { id="diagnostics", label="ADVANCED DIAGNOSTICS", help="Replay and layer-isolation tools for troubleshooting. Most players never need these.",
    keys={"debug","visualProvenance","weatherReplay","diagSky","diagClouds","diagPrecip","diagFog","diagLightning","diagWorldEvents","diagCelestial","diagWater","diagLivingWorld"} },
  { id="testing", label="TESTING", help="Temporary test controls. Leave these off during normal play.",
    when=function() return Settings.debugHudMode and Settings.debugHudMode()~="off" end,
    keys={"debugRain"} },
}

-- Keep the submenu, persistence schema and reset action in registry order.
-- Legacy 3D controls above have separate style and pipeline rules.
for _,group in ipairs(Settings.GROUPS) do
  if group.id=="experimental" then
    for _,key in ipairs(Experiments606.keys) do group.keys[#group.keys+1]=key end
    break
  end
end

-- Row-level style filter is used by both native submenu and manager fallback.
local legacyExperimental606={allCloudVolumesResearch=true,allCloudRaySamplesResearch=true,cloudSculptPreview=true,cloudSkyPreview=true,cloudDefinitionPreview=true,cloudFamilyFinishPreview=true,cloudS246FamilyAnatomyPreview=true,cloudS247StructuralReliefPreview=true,cloudS249UndercutPreview=true,cloudS250ChannelPreview=true,cloudTrue3DDetailPreview=true,cloudWeatherColorPreview=true}
function Settings.optionVisibleForStyle(row,style)
  if not row then return false end
  if row.styles then for _,v in ipairs(row.styles) do if v==style then return true end end;return false end
  if legacyExperimental606[row.key] then return style=='3d' end
  if row.key=='directorClouds' then return false end -- Fronts is always cloud authority
  return true
end

-- The host and grouped menu request rows by key. Remember their indices
-- without retaining stale row objects if a host replaces the schema.
local rowIndices = {}
for i,row in ipairs(Settings.SCHEMA) do rowIndices[row.key]=i end
function Settings.row(key)
  local row=Settings.SCHEMA[rowIndices[key]]
  if row and row.key==key then return row end
  for i,entry in ipairs(Settings.SCHEMA) do
    if entry.key==key then rowIndices[key]=i;return entry end
  end
  return nil
end

-- One profile for installation and both Recommended commands. The schema
-- stores AUTO as RANDOM for active weather and DEFAULT for battle bonuses.
-- The supporting switches keep AUTO effective after previous manual overrides.
local recommendedKeys={
  "weatherStyle","clouds","always","present","intensity","amplified",
  "daytime","timeSource","seasons","seasonMode",
  "directorMode","cloudFamilyPreview","cloudType",
  "quality","autoPerformance","adaptiveSubsystems","textureDetail",
  "reflectionDetail","effectDistance","simulationDetail","particleCap",
}
function Settings.recommendedFronts()
  local rows={}
  for _,key in ipairs(recommendedKeys) do
    rows[#rows+1]={key,Settings.row(key).default}
  end
  for _,r in ipairs(Settings.experimentalRegistry.rows) do
    rows[#rows+1]={r.key,r.default}
  end
  rows[#rows+1]={"expEarlyCloudCull","off"}
  rows[#rows+1]={"frontCloudRaySamples",Settings.row("frontCloudRaySamples").default}
  return rows
end

function Settings.group(id)
  for _,g in ipairs(Settings.GROUPS) do if g.id==id then return g end end
  return nil
end

-- Resolve an explicit choice without consulting legacy PRESENT / FRONTS.
-- The hidden FRONTS reader also uses this, so calling weatherStyle there
-- would recurse while migrating a save with no explicit style.
local function savedWeatherStyle()
  local game=package.loaded["src.core.Game"] or require("src.core.Game")
  local opts=game and game.save and game.save.options and game.save.options.modOptions
  opts=opts and opts[mod.id]
  if opts then return opts.weatherStyle end
end

local function explicitWeatherStyle()
  local runtime=Settings._runtimeValues and Settings._runtimeValues.weatherStyle
  if runtime=="2d" or runtime=="3d" or runtime=="front3d" then return runtime end
  -- Prefer the new explicit style. If an older save has no weatherStyle key,
  -- infer its initial menu presentation from the legacy PRESENT/FRONTS backing
  -- values so existing 2D users are not silently moved to 3D Fronts.
  local ok,explicit=pcall(savedWeatherStyle)
  if ok and explicit~=nil then
    local v=Settings.get("weatherStyle")
    if v=="2d" or v=="3d" or v=="front3d" then return v end
  end
end

function Settings.weatherStyle()
  local explicit=explicitWeatherStyle()
  if explicit then return explicit end
  local p=Settings.get("present")
  local f=Settings.get("fronts")
  if p=="2d" then return "2d" end
  if f=="on" then return "front3d" end
  -- Older saves can contain just FRONTS=OFF with PRESENT absent or AUTO.
  -- Preserve that choice in both the style selector and runtime authority.
  if p=="3d" or f=="off" then return "3d" end
  local v=Settings.get("weatherStyle")
  if v=="2d" or v=="3d" or v=="front3d" then return v end
  return "front3d"
end

function Settings.frontStyleEnabled() return Settings.weatherStyle()=="front3d" end

-- The render-pipeline WEATHER rung is an implementation detail while 3D +
-- Fronts is selected. Keep that hidden pipeline alive at AUTO (level 1), but do
-- not overwrite the player's saved manual ACTIVE WEATHER choice; it is restored
-- if they switch back to 2D/plain 3D. This closes the second weather-authority
-- path exposed by the host OPTIONS pipeline row/hotkey.
function Settings.frontDirectorLevel(level)
  if Settings.frontStyleEnabled and Settings.frontStyleEnabled() then return 1 end
  return level
end

function Settings.groupVisibleForStyle(group,style)
  if not group then return false end
  if group.when then local ok,v=pcall(group.when); if not ok or not v then return false end end
  local styles=group.styles
  if not styles then return true end
  style=style or Settings.weatherStyle()
  for _,v in ipairs(styles) do if v==style then return true end end
  return false
end

function Settings.groupsForStyle(style)
  style=style or Settings.weatherStyle()
  local out={}
  for _,g in ipairs(Settings.GROUPS) do if Settings.groupVisibleForStyle(g,style) then out[#out+1]=g end end
  return out
end

-- Static style views are useful to the UI and regression tooling. They contain
-- references to canonical group objects; they never copy a setting value.
Settings.STYLE_VIEWS={}
for _,style in ipairs(Settings.STYLE_ORDER) do
  local groups={}
  for _,g in ipairs(Settings.GROUPS) do
    local styles=g.styles; local eligible=not styles
    if styles then for _,v in ipairs(styles) do if v==style then eligible=true;break end end end
    if eligible then groups[#groups+1]=g end
  end
  Settings.STYLE_VIEWS[style]={id=style,label=Settings.STYLE_LABELS[style],groups=groups}
end

-- S559: one supported Fronts pipeline. Old saved experiment switches remain
-- readable by legacy modes, but cannot silently disable the Fronts renderer.
local FRONT_PIPELINE559={directorClouds="on",frontOrganizedStorms="on",stormStructure548="on",
  stormCores549="on",stormRender549="on",stormAppearance550="on",
  stormPassage551="on",stormPassage552="on",s553StormLightFoot="on",
  s554StormLightReuse="on",frontCloudVariation555="on",frontRegionalStormSize="on",
  frontScBankPreview="sheared",cloudShowcase="best",cloudFamilyPreview="director",
  allCloudVolumesResearch="off",allCloudRaySamplesResearch="off",cloudSculptPreview="off",
  cloudSkyPreview="off",cloudDefinitionPreview="off",cloudFamilyFinishPreview="off",
  cloudS246FamilyAnatomyPreview="off",cloudS247StructuralReliefPreview="off",
  cloudS249UndercutPreview="off",cloudS250ChannelPreview="off",
  cloudTrue3DDetailPreview="off",cloudWeatherColorPreview="off"}
function Settings.frontInternalOption(key) return FRONT_PIPELINE559[key]~=nil end

function Settings.layoutAudit()
  local report={schemaCount=0,uniqueSchema=0,duplicateSchema={},unknownRefs={},styleDuplicates={},unreachable={}}
  local schema,seen={},{}
  for _,row in ipairs(Settings.SCHEMA or {}) do
    report.schemaCount=report.schemaCount+1
    if row.key then
      if seen[row.key] then report.duplicateSchema[#report.duplicateSchema+1]=row.key else seen[row.key]=true;schema[row.key]=row;report.uniqueSchema=report.uniqueSchema+1 end
    end
  end
  local reachable={}
  for _,k in ipairs(Settings.ROOT_KEYS or {}) do reachable[k]=true end
  for style,view in pairs(Settings.STYLE_VIEWS or {}) do
    local localSeen={}
    for _,g in ipairs(view.groups or {}) do
      for _,k in ipairs(g.keys or {}) do
        if not schema[k] then report.unknownRefs[#report.unknownRefs+1]=style..":"..tostring(k) end
        if schema[k] and Settings.optionVisibleForStyle(schema[k],style) then
          if localSeen[k] then report.styleDuplicates[#report.styleDuplicates+1]=style..":"..k else localSeen[k]=true end
          reachable[k]=true
        end
      end
    end
  end
  for k,row in pairs(schema) do
    if not row.hidden and not reachable[k] and not Settings.frontInternalOption(k) then report.unreachable[#report.unreachable+1]=k end
  end
  table.sort(report.duplicateSchema);table.sort(report.unknownRefs);table.sort(report.styleDuplicates);table.sort(report.unreachable)
  report.ok=#report.duplicateSchema==0 and #report.unknownRefs==0 and #report.styleDuplicates==0 and #report.unreachable==0
  return report
end

-- Allowed values / defaults for Settings.get (must exist before define runs).
local defaults = {}
local valid = {}
local normalized677 = {}

-- The host may request the same option schema several times between
-- startup and the first frame. Only rebuild normalization tables if a
-- choice changed, including in-place edits and late weather registrations.
local previousChoices = {}
local function unchanged(row,choices)
  local keys=previousChoices[row.key]
  if not keys or keys.count~=#choices then return false end
  for i,choice in ipairs(choices) do
    if type(choice)~="table" or keys[2*i-1]~=choice[1] or keys[2*i]~=choice[2] then return false end
  end
  return true
end

local function indexChoices(row,choices)
  local keys={count=#choices}
  local set = {}
  -- label -> stored value (host UI may persist "OFF" instead of "off")
  local labels = {}
  -- Any case-compatible representation -> EXACT DECLARED STORED VALUE.
  -- This matters for WEATHER ids such as RAIN_LIGHT: returning rain_light
  -- makes Types.byId and the engine ladder reject a perfectly valid choice.
  local canonical = {}
  for i, choice in ipairs(choices) do
    if type(choice)=="table" then keys[2*i-1],keys[2*i]=choice[1],choice[2] end
    if type(choice) == "table" and choice[2] ~= nil then
      local val = choice[2]
      local text = tostring(val)
      set[val] = true
      set[text] = true
      set[text:lower()] = true
      set[text:upper()] = true
      canonical[text] = val
      canonical[text:lower()] = val
      canonical[text:upper()] = val
      if choice[1] ~= nil then
        labels[choice[1]] = val
        labels[tostring(choice[1])] = val
        labels[tostring(choice[1]):lower()] = val
        labels[tostring(choice[1]):upper()] = val
      end
    end
  end
  valid[row.key] = set
  -- Keep only declared strings. An edited schema must forget every old mapping.
  normalized677[row.key] = {}
  valid[row.key .. "__labels"] = labels
  valid[row.key .. "__values"] = canonical
  previousChoices[row.key]=keys
end

local function rebuildValid()
  -- ALWAYS choices from catalogue (safe even if Types loads late).
  for _, row in ipairs(Settings.SCHEMA) do
    if row.key == "always" then
      local choices = { { "OFF", "off" }, { "RANDOM", "auto" }, { "CYCLE", "cycle" } }
      if Types and Types.PINNED then
        for _, id in ipairs(Types.PINNED) do
          local def = Types.get(id)
          if def and def.label then
            choices[#choices + 1] = { def.label, id }
          end
        end
      end
      row.choices = choices
    end
  end
  for _, row in ipairs(Settings.SCHEMA) do
    defaults[row.key] = row.default
    local choices=row.choices or {}
    if not unchanged(row,choices) then indexChoices(row,choices) end
  end
end

rebuildValid()

Settings._optionRevision = tonumber(Settings._optionRevision) or 0
Settings._keyRevision = Settings._keyRevision or {}
Settings._lastChangedKey = Settings._lastChangedKey or nil
function Settings.optionRevision() return tonumber(Settings._optionRevision) or 0 end
function Settings.keyRevision(key) return tonumber(Settings._keyRevision and Settings._keyRevision[key]) or 0 end
function Settings.lastChangedKey() return Settings._lastChangedKey end

-- The custom menu has already applied this edit locally. Publish it to
-- every host observer but ignore our own synchronous echo. A nested edit,
-- an external event or a later replay still follows the ordinary path.
local menuEvent686
function Settings.publishMenuEdit686(bus,key,value)
  if not bus or type(bus.emit)~="function" then return end
  local previous=menuEvent686
  menuEvent686={mod=mod.id,key=key,value=value}
  pcall(bus.emit,bus,"mod.options_changed",menuEvent686)
  menuEvent686=previous
end

function Settings.define()
  -- Host option tables can be rebuilt more than once during boot/save restore.
  -- Do NOT throw away live mirrors when that happens: the custom OPTIONS
  -- submenu may have already changed a value while mod.options:get() is still
  -- backed by an older loader cache. Opening Mod Manager refreshes that cache,
  -- which used to make a setting appear to "wake up" only after visiting it.
  Settings._runtimeValues = Settings._runtimeValues or {}
  rebuildValid()
  if not mod or not mod.options or type(mod.options.define) ~= "function" then
    pcall(function() mod.log:warn("settings define skipped: mod.options unavailable") end)
    return nil
  end
  -- Build the host fallback list in the same professional category order as
  -- the in-game style-aware submenu. This keeps every player-facing surface consistent
  -- even on hosts that cannot open Weather FX's grouped screen.
  local rows, ordered, seen = {}, {}, {}
  -- V56 authority contract: the host fallback page must mirror the custom menu.
  -- In 3D Fronts there is no player-facing ACTIVE WEATHER row at all; the
  -- Weather Director is the sole weather selector. Re-defining after a style
  -- change restores this row only for 2D/plain 3D.
  local style=Settings.weatherStyle()
  local frontMode=style=="front3d"
  local function offer(key)
    if seen[key] or (frontMode and (key=="always" or key=="debugRain" or Settings.frontInternalOption(key))) then return end
    local row=Settings.row(key)
    if not row or row.hidden or not Settings.optionVisibleForStyle(row,style) then return end
    seen[key]=true
    ordered[#ordered+1]=row
  end
  for _,key in ipairs(Settings.ROOT_KEYS) do offer(key) end
  -- Use the static style view to keep conditional pages available to a
  -- non-refreshing manager. Never append the schema from the other styles.
  for _,group in ipairs(Settings.STYLE_VIEWS[style].groups) do
    for _,key in ipairs(group.keys or {}) do offer(key) end
  end
  for _, row in ipairs(ordered) do
    if row and row.key and row.type and row.choices and #row.choices > 0 then
      local label,help=Settings.optionText(row,frontMode)
      rows[#rows + 1] = {
        key = row.key,
        label = label,
        type = row.type,
        default = row.default,
        choices = row.choices,
        help = help,
      }
    end
  end
  if #rows == 0 then
    pcall(function() mod.log:warn("settings define: SCHEMA produced 0 rows") end)
    return nil
  end
  local ok, result = pcall(function()
    return mod.options:define(rows)
  end)
  if not ok then
    pcall(function()
      mod.log:warn("settings define failed: %s", tostring(result))
    end)
    -- Fallback: register a minimal schema so the mod page is never empty.
    pcall(function()
      mod.options:define({
        {
          key = "quality", label = "QUALITY", type = "choice", default = "auto",
          choices = {
            { "AUTO", "auto" }, { "MAX", "max" }, { "HIGH", "high" },
            { "MEDIUM", "medium" }, { "LOW", "low" }, { "POTATO", "potato" },
          },
        },
        {
          key = "rainIntensity", label = "RAIN INTENSITY", type = "choice", default = "100",
          choices = { { "OFF", "off" }, { "50%", "50" }, { "100%", "100" }, { "200%", "200" } },
        },
        {
          key = "snowIntensity", label = "SNOW INTENSITY", type = "choice", default = "100",
          choices = {
            { "OFF", "off" }, { "50%", "50" }, { "100%", "100" }, { "200%", "200" }, { "500%", "500" },
          },
        },
        {
          key = "snowAccumulation", label = "SNOW ACCUMULATION", type = "choice", default = "on",
          choices = { { "ON", "on" }, { "OFF", "off" } },
        },
        {
          key = "weatherRenderDistance", label = "3D FALLING WEATHER DISTANCE", type = "choice", default = "100",
          choices = { { "25%", "25" }, { "50%", "50" }, { "75%", "75" }, { "100%", "100" } },
        },
        {
          key = "fogIntensity", label = "FOG INTENSITY", type = "choice", default = "100",
          choices = {
            { "OFF", "off" }, { "100%", "100" }, { "300%", "300" }, { "500%", "500" },
          },
        },
        {
          key = "sandIntensity", label = "SAND INTENSITY", type = "choice", default = "100",
          choices = {
            { "OFF", "off" }, { "100%", "100" }, { "300%", "300" }, { "500%", "500" },
          },
        },
        {
          key = "dustIntensity", label = "DUST INTENSITY", type = "choice", default = "100",
          choices = {
            { "OFF", "off" }, { "100%", "100" }, { "300%", "300" }, { "500%", "500" },
          },
        },
        {
          key = "debug", label = "DEBUG HUD", type = "choice", default = "off",
          choices = { { "OFF", "off" }, { "ON", "on" } },
        },
      })
    end)
    return nil
  end
  pcall(function()
    mod.log:info("Weather FX mod menu: %d options registered", #rows)
  end)
  Settings._defined = true
  Settings._rowCount = #rows
  -- Preset and recorder choices are commands on a live change. A host may
  -- broadcast every saved value again when it builds its options page.
  if not Settings._lastActionValue then
    Settings._lastActionValue={weatherPreset=Settings.get("weatherPreset"),weatherReplay=Settings.get("weatherReplay")}
  end
  -- A define can make persisted values visible after an early Config load.
  -- Bump the revision so Config's player-facing overlay is re-applied once.
  Settings._optionRevision = (tonumber(Settings._optionRevision) or 0) + 1

  -- CURRENT HOST API: option changes are announced through mod.options_changed.
  -- Do not rely on an options:set method existing; current Gen1Recomp exposes
  -- define/get and emits the event after the persisted value has changed.
  pcall(function()
    if Settings._optionsEventBound then return end
    if not (mod.events and type(mod.events.on) == "function") then return end
    mod.events:on("mod.options_changed", function(payload)
      if menuEvent686 and payload==menuEvent686 then return end
      if Settings.handleOptionChanged then Settings.handleOptionChanged(payload) end
    end)
    Settings._optionsEventBound = true
  end)

  -- Compatibility fallback for older/forked hosts that still expose set().
  pcall(function()
    if Settings._optionsEventBound then return end
    if not mod.options or Settings._optionsSetWrapped then return end
    local rawSet = mod.options.set
    if type(rawSet) ~= "function" then return end
    Settings._optionsRawSet = rawSet
    mod.options.set = function(self, key, value, ...)
      local ret = rawSet(self, key, value, ...)
      if Settings.handleOptionChanged then
        Settings.handleOptionChanged({ mod = mod.id, key = key, value = value })
      end
      return ret
    end
    Settings._optionsSetWrapped = true
  end)
  return result
end

function Settings.beginFrame()
  -- Most option reads are repeated by several independent presentation,
  -- simulation and audio paths in the same rendered frame. Cache only within
  -- that frame; handleOptionChanged invalidates an edited key immediately.
  Settings._frameSerial=(tonumber(Settings._frameSerial) or 0)+1
  Settings._frameValues=Settings._frameValues or {}
  Settings._frameStamps=Settings._frameStamps or {}
  return Settings._frameSerial
end

-- Keep host lookup inside pcall, including the lookup of options itself.
-- Reuse the function instead of allocating a closure for each first frame read.
local function readHost677(key)
  return mod.options:get(key)
end
-- One in-memory launch profile per mod instance. Saved host options remain
-- available for other styles, rollback and explicit changes in this session.
-- Do not rearm on save.loaded, menu rebuild or connected travel.
local function minimum697()
  -- Follow the graphics tier for texture, distance and simulation. Keep
  -- reflections independent so raising cloud detail does not compile SKY
  -- then FULL water programs. The player can explicitly opt back into
  -- FOLLOW QUALITY, SKY or FULL, or end this overlay with Recommended.
  local low={
    quality="potato",textureDetail="quality",reflectionDetail="simple",
    effectDistance="quality",simulationDetail="quality",particleCap="2000",
    cloudDensity="low",frontCloudRaySamples="12",frontAtmosDetails="off",
    advancedCloudShapes="off",rareSkyOptics="off",
    weatherRenderDistance="25",screenEffects="off",celestialRealism="basic",
    tornadoRealism="low",rainRippleDetail="off",iceSurfaceDetail="off",
    waterWeatherDetail="low",particleRealism="basic",expEarlyCloudCull="off",
  }
  for _,family in ipairs({"rain","snow","hail","sleet","sand","dust","ash","debris"}) do
    low[family.."Realism"]="follow"
  end
  -- Keep physical weather, compact volume ownership, smaller shaders and
  -- background preparation. Leave optional high-cost rendering trials off.
  local keep={expS607=true,expS614=true,expS631=true,expS640=true,expS657=true,
    expS660=true,expS661=true,expS665=true,expS667=true,expS669=true}
  for _,r in ipairs(Experiments606.rows) do low[r.key]=keep[r.key] and "on" or "off" end
  return low
end

function Settings.minimumChoices697()
  local rows={}
  for k,v in pairs(minimum697()) do rows[#rows+1]={k,v} end
  return rows
end

local function applyMinimum697(game,explicit)
  local mods=game and game.mods
  local loader=mods and (mods.loader or mods)
  if not loader or (loader.cartReport and loader.cartReport.enforced) then return false end
  Settings._started685=true
  local low=minimum697()
  local old={}
  Settings.beginFrame()
  for k,v in pairs(low) do
    local current=Settings.get(k)
    -- Untouched overrides must keep their original underlying values.
    -- A refresh from the host after a reset must not rearm heavy trials.
    old[k]=Settings._minimum685 and Settings._minimum685[k]~=nil and Settings._prior685[k] or current
    if explicit and current~=v then Settings._keyRevision[k]=(Settings._keyRevision[k] or 0)+1 end
  end
  Settings._minimum685,Settings._prior685=low,old
  Settings._optionRevision=(Settings._optionRevision or 0)+1
  Settings.beginFrame()
  if V.peek then
    local quality=explicit and V.peek("Quality")
    if quality and quality.reset then quality.reset() end
    Experiments606.syncLoaded(Settings,V.peek)
  end
  return true
end

function Settings.startFrontLaunch685(game)
  if Settings._started685 then return false end
  return applyMinimum697(game,false)
end

-- One in-memory edit, including cleanup of active contact and fragment
-- resources. Do not write options or restart the world's clear interval.
function Settings.restoreMinimum697(game)
  return Settings.frontStyleEnabled() and applyMinimum697(game,true)
end

function Settings.endFrontLaunch685()
  if not Settings._minimum685 then return end
  Settings._minimum685,Settings._prior685=nil,nil
  Settings._optionRevision=(Settings._optionRevision or 0)+1
  Settings.beginFrame()
end

function Settings.get(key)
  if FRONT_PIPELINE559[key]~=nil and Settings.frontStyleEnabled() then return FRONT_PIPELINE559[key] end
  local serial=tonumber(Settings._frameSerial) or 0
  local stamps=Settings._frameStamps
  local values=Settings._frameValues
  if serial>0 and stamps and values and stamps[key]==serial then return values[key] end

  local low=Settings._minimum685
  if low and low[key]~=nil and Settings.frontStyleEnabled() then
    if serial>0 and values and stamps then values[key],stamps[key]=low[key],serial end
    return low[key]
  end
  local runtime=Settings._runtimeValues and Settings._runtimeValues[key]
  local ok,value
  if runtime~=nil then ok,value=true,runtime else ok,value=pcall(readHost677,key) end
  -- 8.5.6 snow settings split: SNOW SHAPE is BALL/FLAKE again, while the
  -- five visual-detail levels live in SNOW REALISM. A short-lived 8.5.6 WIP
  -- incorrectly stored BASIC..REALISTIC in snowShape; preserve that choice by
  -- reading it as the realism override while restoring FLAKE as its base shape.
  if key=="snowRealism" and (value==nil or tostring(value):lower()=="follow") then
    local okLegacy,legacy=pcall(readHost677,"snowShape")
    legacy=okLegacy and tostring(legacy or ""):lower() or ""
    if legacy=="basic" or legacy=="enhanced" or legacy=="detailed" or legacy=="advanced" or legacy=="realistic" then
      value=legacy
    end
  elseif key=="snowShape" and type(value)=="string" then
    local legacy=value:lower()
    if legacy=="basic" or legacy=="enhanced" or legacy=="detailed" or legacy=="advanced" or legacy=="realistic" or legacy=="follow" then value="flake" end
  end
  -- Earlier Director and Normal heights both used 1.25. Map the removed
  -- label on read, without overwriting a profile needed for rollback.
  if key=="cloudHeight" and type(value)=="string" and value:lower()=="director" then value="normal" end
  local allowed=valid[key]
  local result
  if not ok or value==nil then
    result=defaults[key]
  elseif allowed and allowed[value] then
    local decoded=normalized677[key]
    result=decoded and decoded[value]
    if result==nil and type(value)=="string" then
      result=value
      local labels=valid[key.."__labels"]
      local lo,up=value:lower(),value:upper()
      if labels then result=labels[value] or labels[lo] or labels[up] or result end
      if result==value then
        local canonical=valid[key.."__values"]
        if canonical then
          local mapped=canonical[value] or canonical[lo] or canonical[up]
          if mapped~=nil then result=mapped end
        end
      end
      if decoded then decoded[value]=result end
    elseif result==nil then result=value end
  elseif type(value)=="string" then
    local labels=valid[key.."__labels"]
    if labels then result=labels[value] or labels[value:lower()] or labels[value:upper()] end
    if result==nil then result=defaults[key] end
  else
    result=defaults[key]
  end

  -- A manual weather choice in legacy styles stores FRONTS=OFF. When the
  -- player explicitly switches to 3D Fronts, this must not veto cloud,
  -- storm or precipitation routing. Keep the legacy value in both stores.
  if key=="fronts" and result=="off" and explicitWeatherStyle()=="front3d" then
    result="on"
  end
  if serial>0 then
    Settings._frameValues=values or {}; Settings._frameStamps=stamps or {}
    Settings._frameValues[key]=result; Settings._frameStamps[key]=serial
  end
  return result
end


-- Overworld presentation is derived from the single player-facing WEATHER
-- STYLE selector. `present` remains a hidden legacy save key only.
function Settings.presentMode()
  return Settings.weatherStyle()=="2d" and "2d" or "3d"
end

-- Celestial presentation is independently selectable from precipitation/weather.
-- This lets players keep classic 2D weather cards while retaining the true
-- world-space 3D sun/moon/stars/planets. MATCH preserves historical behavior.
function Settings.celestialPresentMode()
  return Settings.get("celestialRendering") or "match"
end

function Settings.use3dCelestial()
  -- Explicit celestial presentation is player authority in every camera mode.
  -- In particular, 2D SKY must stay 2D even in first-person/voxel views, while
  -- 3D WORLD remains available over 2D weather. MATCH WEATHER alone follows
  -- the weather presentation policy below.
  local m=Settings.celestialPresentMode()
  if m=="3d" then return true end
  if m=="2d" then return false end
  if Settings.force2dPresent and Settings.force2dPresent() then return false end
  if Settings.force3dPresent and Settings.force3dPresent() then return true end
  return Settings.allow3dPresent and Settings.allow3dPresent() or Settings.presentMode()~="2d"
end

function Settings.use2dCelestial()
  return not Settings.use3dCelestial()
end

-- Connected hydrosphere ownership. ORIGINAL is deliberately a hard visual /
-- gameplay presentation handoff to the voxel host rather than a cosmetic skin:
-- hidden Weather FX ice must never leave the player walking on apparently
-- liquid native water. The thermal simulation may keep progressing internally
-- so switching back does not require rebuilding world state from scratch.
function Settings.waterStyle()
  return Settings.get("waterStyle") or "weatherfx"
end
function Settings.weatherFxWaterEnabled()
  return Settings.waterStyle() ~= "original"
end

-- Pure presentation multiplier; the native host owns Surf movement and
-- collision. The default preserves the prior 8.5.5 bob exactly.
local SURF_MOTION_SCALE = { full = 1, easy = 0.55, gentle = 0.22, off = 0 }
function Settings.surfMotionScale()
  return SURF_MOTION_SCALE[Settings.get("surfMotion")] or 1
end

-- Detect host first-person (Dramaless / Potato "1ST" mode).
-- Cached module pointer; engaged() is polled every call.
Settings._fpMod = nil
Settings._fpTried = false
function Settings.resolveFirstPersonMod()
  if Settings._fpTried and Settings._fpMod then return Settings._fpMod end
  Settings._fpTried = true
  pcall(function()
    if not (mod and mod.find) then return end
    local hosts = {
      "BATTLE_ART_VOXEL_GEN2", "BATTLE_ART_VOXEL_FORK", "DRAMATIC_SHAPE", "DRAMALESS_SHAPE",
      "Gen2Recomped-DramaticShapes",
      "potato_voxel", "POTATO_VOXEL", "PotatoVoxel",
      "STADIUM2_OVERWORLD_MODELS",
    }
    for i = 1, #hosts do
      local ok, host = pcall(mod.find, mod, hosts[i])
      if ok and host then
        local req = host.require
        local owner = host
        if type(req) ~= "function" then
          local lib = host.exports and host.exports.lib
          if lib and type(lib.require) == "function" then req, owner = lib.require, lib end
        end
        if type(req) == "function" then
          local ok2, FP = pcall(req, owner, "FirstPerson")
          if not ok2 or type(FP) ~= "table" then
            ok2, FP = pcall(req, "FirstPerson")
          end
          if ok2 and type(FP) == "table" then
            Settings._fpMod = FP
            break
          end
        end
      end
    end
  end)
  return Settings._fpMod
end

function Settings.isFirstPerson()
  local FP = Settings.resolveFirstPersonMod()
  if type(FP) ~= "table" then return false end
  if type(FP.engaged) == "function" then
    local ok, e = pcall(FP.engaged)
    if ok and e then return true end
  elseif FP.engaged == true then
    return true
  end
  -- Soft fallback: card blend / hide player are FPV signals on Dramaless.
  if type(FP.cardBlend) == "function" then
    local ok, b = pcall(FP.cardBlend)
    if ok and type(b) == "number" and b > 0.45 then return true end
  end
  if type(FP.hidePlayer) == "function" then
    local ok, h = pcall(FP.hidePlayer)
    if ok and h then return true end
  end
  return false
end

-- Enter (true) or exit (false) host first-person. Used so Anime Realism battles
-- can force a third-person overworld camera for the fight, then restore FPV.
-- Tries several FirstPerson APIs used across Dramaless / Potato / Stadium forks.
function Settings.setFirstPersonEngaged(want)
  want = want and true or false
  local FP = Settings.resolveFirstPersonMod()
  if type(FP) ~= "table" then return false end
  -- VERIFY, DO NOT ASSUME.
  --
  -- This used to be `return ok and (res ~= false)` -- "it did not throw, so it
  -- worked". Almost every setter here returns nil, and nil ~= false, so the
  -- FIRST candidate that merely EXISTS reported success and the chain stopped.
  --
  -- That is exactly how a host with, say, a `setEngaged(self, want)` method
  -- silently swallows a `setEngaged(want)` call: no error, no effect, and this
  -- function returns true. The Anime Realism battle switch then believed it had
  -- dropped first person when it had not, which is why the check looked like it
  -- was not running.
  --
  -- Now every attempt is checked against the host's own reported state, and the
  -- chain keeps trying until the state actually changes.
  local function try(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok = pcall(fn, ...)
    if not ok then return false end
    local now = Settings.isFirstPerson()
    return (now and true or false) == want
  end
  -- Preferred explicit APIs
  if try(FP.setEngaged, want) then return true end
  if try(FP.setEngaged, FP, want) then return true end
  if want then
    if try(FP.engage) or try(FP.engage, FP) then return true end
    if try(FP.enable) or try(FP.enable, FP) then return true end
    if try(FP.enter) or try(FP.enter, FP) then return true end
  else
    if try(FP.disengage) or try(FP.disengage, FP) then return true end
    if try(FP.disable) or try(FP.disable, FP) then return true end
    if try(FP.exit) or try(FP.exit, FP) then return true end
  end
  if try(FP.setEnabled, want) or try(FP.setEnabled, FP, want) then return true end
  if try(FP.setActive, want) or try(FP.setActive, FP, want) then return true end
  if try(FP.set, want) or try(FP.set, FP, want) then return true end
  if type(FP.setMode) == "function" then
    local mode = want and "first" or "third"
    if try(FP.setMode, mode) or try(FP.setMode, FP, mode) then return true end
    mode = want and "1st" or "3rd"
    if try(FP.setMode, mode) or try(FP.setMode, FP, mode) then return true end
    mode = want and "fpv" or "third"
    if try(FP.setMode, mode) or try(FP.setMode, FP, mode) then return true end
  end
  -- Direct field writes (some hosts poll these every frame)
  local wrote = false
  for _, key in ipairs({ "engaged", "active", "enabled", "on", "fpv" }) do
    if FP[key] ~= nil then
      pcall(function() FP[key] = want end)
      wrote = true
    end
  end
  if wrote then return true end
  return false
end

-- True when the player explicitly wants the original Weather FX 2D overlays.
-- Explicit presentation choices are authoritative even in first-person. AUTO
-- may still select 3D there, but choosing 2D OVERLAY must never be overridden
-- by camera state.
function Settings.force2dPresent()
  return Settings.presentMode() == "2d"
end

-- True when the player explicitly requires the 3D presentation. AUTO is not
-- included here: AUTO may still use 2D as a safety fallback if a 3D family or
-- host pass fails, while explicit 3D must never stack the flat 2D compositor
-- over a healthy voxel atmosphere.
function Settings.force3dPresent()
  return Settings.presentMode() == "3d"
end

-- DEBUG HUD tier.  "on" is kept as an alias of "full" so older saves and
-- muscle memory still work.
function Settings.debugHudMode(config)
  -- Folder installs historically exposed config.debug/config.debugRain before
  -- the mod-manager row existed. Keep those real: either one forces FULL.
  if config and config.get then
    local ok, cfg = pcall(config.get)
    if ok and cfg and (cfg.debug or cfg.debugRain) then return "full" end
  end
  local v = Settings.get("debug")
  if v == "on" then return "full" end
  if v == "simple" or v == "full" or v == "3d" then return v end
  return "off"
end

function Settings.debugHudOn(config)
  return Settings.debugHudMode(config) ~= "off"
end



-- True when the player allows 3D (AUTO or explicit 3D). Camera mode does
-- not override an explicit 2D choice; first-person influences AUTO through the
-- active voxel-host path instead.
function Settings.allow3dPresent()
  local m = Settings.presentMode()
  return m == "3d"
end

-- The weather the WEATHER row is pinning, or nil.  Same pin as the OPTIONS
-- weather ladder when they are in sync. Validated against the catalogue.
function Settings.alwaysWeather()
  -- 3D Fronts has one weather authority: the Weather Director. A stale
  -- manual selector value from 2D/plain 3D must never pin the front world.
  if Settings.frontStyleEnabled and Settings.frontStyleEnabled() then return nil end
  local v = Settings._runtimeAlways
  if v == nil then v = Settings.get("always") end
  if not v or v == "off" or v == "auto" or v == "cycle" then return nil end
  if not Types.byId[v] then return nil end
  return v
end

-- Hard-disable authority shared by 2D, 3D, audio, lightning and cloud passes.
-- This is intentionally distinct from AUTO: OFF means no Weather FX weather.
function Settings.weatherDisabled()
  -- ACTIVE WEATHER is not a front-mode control. Switching into 3D Fronts
  -- must not inherit an old OFF value and silently kill the Director world.
  if Settings.frontStyleEnabled and Settings.frontStyleEnabled() then return false end
  local v = Settings._runtimeAlways
  if v == nil then v = Settings.get("always") end
  return tostring(v or ""):lower() == "off"
end

-- A named WEATHER selection is a direct player authority.  Fronts are a
-- competing weather authority, so the two are intentionally mutually exclusive:
-- choosing RAIN/STORM/SNOW/etc. turns WEATHER FRONTS off instead of leaving a
-- hidden front simulation able to replace the player's explicit choice later.
function Settings.manualWeatherSelected()
  if Settings.frontStyleEnabled and Settings.frontStyleEnabled() then return nil end
  local v = Settings._runtimeAlways
  if v == nil then v = Settings.get("always") end
  if not v then return nil end
  local lo=tostring(v):lower()
  if lo=="off" or lo=="auto" or lo=="cycle" then return nil end
  local d=Types.byId and Types.byId[v] or nil
  if not d and Types.get then
    local ok,res=pcall(Types.get,v)
    if ok and res and res.id and tostring(res.id):upper()==tostring(v):upper() then d=res end
  end
  return d and (d.id or v) or nil
end

-- Persist a dependent option change without requiring the host to expose a
-- public options:set() method.  Current Gen1Recomp stores mod options in the
-- save backing table; older/forked hosts may also expose set(). Runtime mirrors
-- are updated synchronously so Config.get() sees the new authority this frame.
local function persistDependentOption(key,value)
  Settings._runtimeValues=Settings._runtimeValues or {}
  Settings._runtimeValues[key]=value
  if Settings._frameStamps then Settings._frameStamps[key]=nil end
  Settings._optionRevision=(tonumber(Settings._optionRevision) or 0)+1
  Settings._keyRevision=Settings._keyRevision or {}
  Settings._keyRevision[key]=(tonumber(Settings._keyRevision[key]) or 0)+1

  pcall(function()
    local Game=package.loaded["src.core.Game"]
    if not Game then local ok,g=pcall(require,"src.core.Game");if ok then Game=g end end
    local opts=Game and Game.save and Game.save.options
    if opts then
      opts.modOptions=opts.modOptions or {}
      opts.modOptions[mod.id]=opts.modOptions[mod.id] or {}
      opts.modOptions[mod.id][key]=value
    end
    local loader=Game and Game.mods
    if loader then
      loader.modOptions=loader.modOptions or {}
      loader.modOptions[mod.id]=loader.modOptions[mod.id] or {}
      loader.modOptions[mod.id][key]=value
      if loader.loader then
        loader.loader.modOptions=loader.loader.modOptions or {}
        loader.loader.modOptions[mod.id]=loader.loader.modOptions[mod.id] or {}
        loader.loader.modOptions[mod.id][key]=value
      end
    end
  end)

  pcall(function()
    local raw=Settings._optionsRawSet
    if type(raw)=="function" then raw(mod.options,key,value) end
  end)
  return true
end

function Settings.disableFrontsForManualWeather()
  if not Settings.manualWeatherSelected() then return false end
  -- WEATHER STYLE is now the one visible authority. A named weather may take
  -- priority inside 3D FRONTS without silently switching the player's style.
  if Settings.frontStyleEnabled and Settings.frontStyleEnabled() then return false end
  -- Keep the dependent authority choice durable as well as immediate. Without
  -- this, a named manual weather wins only until reload, when a persisted
  -- FRONT=ON can silently reintroduce the competing regional authority.
  persistDependentOption("fronts","off")
  return true
end

-- OPTIONS ladder levels: OFF=0, AUTO=1, CYCLE=2, named weather thereafter.
function Settings.ladderLevelForWeather(id)
  local State = V.require("WeatherState")
  if id == false then return 0 end
  if id == nil then return 1 end
  local text=tostring(id)
  local lo=text:lower()
  if lo == "off" then return 0 end
  if lo == "auto" then return 1 end
  if lo == "cycle" then return 2 end
  for i, rung in ipairs(State.LEVEL_IDS or {}) do
    if rung == id or tostring(rung):upper() == text:upper() then return i - 1 end
  end
  return 1
end

function Settings.weatherIdForLadderLevel(level)
  local State = V.require("WeatherState")
  local rung = State.LEVEL_IDS and State.LEVEL_IDS[(tonumber(level) or 0) + 1]
  if rung == false or rung == nil then return "off" end
  if rung == "AUTO" then return "auto" end
  if rung == "CYCLE" then return "cycle" end
  return rung
end

-- Write the shared WEATHER value without re-entering options:set recursion.
-- Both player-facing selectors (the engine OPTIONS ladder and the Weather FX
-- Mod Manager row) are views of this one value.  Mirroring only the persisted
-- backing store is not enough because Settings.get() intentionally prefers the
-- live runtime cache; keep every cache/save surface synchronized in the same
-- call so neither menu can display or reassert a stale weather on the next
-- frame.
Settings._writingAlways = false
function Settings.writeAlwaysOption(value, game)
  value = value or "off"
  Settings._runtimeValues = Settings._runtimeValues or {}
  Settings._runtimeValues.always = value
  Settings._runtimeAlways = value
  if Settings._frameStamps then Settings._frameStamps.always = nil end

  pcall(function()
    local G = game or package.loaded["src.core.Game"]
    if not G then local ok,g=pcall(require,"src.core.Game"); if ok then G=g end end
    local opts = G and G.save and G.save.options
    if opts then
      opts.modOptions = opts.modOptions or {}
      opts.modOptions[mod.id] = opts.modOptions[mod.id] or {}
      opts.modOptions[mod.id].always = value
    end
    local loader = G and G.mods
    if loader then
      loader.modOptions = loader.modOptions or {}
      loader.modOptions[mod.id] = loader.modOptions[mod.id] or {}
      loader.modOptions[mod.id].always = value
      if loader.loader then
        loader.loader.modOptions = loader.loader.modOptions or {}
        loader.loader.modOptions[mod.id] = loader.loader.modOptions[mod.id] or {}
        loader.loader.modOptions[mod.id].always = value
      end
    end
  end)

  if Settings._writingAlways then return value end
  Settings._writingAlways = true
  pcall(function()
    local raw = Settings._optionsRawSet
    if type(raw) == "function" then
      raw(mod.options, "always", value)
    elseif mod and mod.options and type(mod.options.set) == "function" then
      mod.options:set("always", value)
    end
  end)
  Settings._writingAlways = false
  return value
end

-- Push mod-menu WEATHER → OPTIONS pipeline ladder.
function Settings.pushWeatherToLadder(value)
  -- Game3 disables render_pipelines at the schema level. Never queue an
  -- impossible pipeline setLevel or try to store Gen1 Game.save.options.
  -- input.step reads the mod option directly on the next fixed tick.
  local okH, Host = pcall(V.require, "HostRuntime")
  if okH and Host and Host.isGen3 and Host.isGen3() then
    Settings._pendingLadderLevel=nil
    Settings._pendingLadderPin=nil
    return Settings.ladderLevelForWeather(value)
  end
  if Settings._syncingWeather then return nil end
  Settings._syncingWeather = true
  local level=nil
  pcall(function()
    local id = value
    if type(id) == "string" then
      local labels = valid["always__labels"]
      if labels and labels[id] then id = labels[id] end
      id = tostring(id)
      if id:lower() == "off" then id = "off" end
    end
    level = Settings.ladderLevelForWeather(id)
    -- Keep a pending authority until the engine reports this exact rung back.
    -- This is what makes OFF -> AUTO/named weather reversible even on hosts
    -- where the render pipeline's live module is temporarily unavailable.
    Settings._pendingLadderLevel = level
    Settings._pendingLadderPin = id
    local Game = package.loaded["src.core.Game"] or (function()
      local ok, g = pcall(require, "src.core.Game"); return ok and g or nil
    end)()
    local opts = Game and Game.save and Game.save.options or nil
    if opts then
      opts.pipelines = opts.pipelines or {}
      opts.pipelines.weather = level
    end
    local P = package.loaded["src.render.Pipelines"]
    if not P then
      local ok, modP = pcall(require, "src.render.Pipelines")
      if ok then P = modP end
    end
    if P then
      local observed=nil
      if type(P.level)=="function" then
        local okRead,cur=pcall(P.level,"weather")
        if okRead then observed=tonumber(cur) end
      end
      -- Re-applying the SAME pipeline rung is not harmless on every host: some
      -- render-pipeline implementations rebuild/invalidate the stage when
      -- setLevel is called. A repeated mod.options_changed broadcast could then
      -- visibly restart classic 2D rain/snow every few seconds. Stable authority
      -- is therefore read-only; only a genuinely different rung is pushed.
      if observed==level then
        Settings._pendingLadderLevel=nil;Settings._pendingLadderPin=nil
      elseif type(P.setLevel) == "function" then
        local okSet=pcall(P.setLevel,"weather",level)
        if okSet and opts and type(P.syncOptions) == "function" then pcall(P.syncOptions, opts) end
        if okSet then
          if type(P.level)=="function" then
            local okRead,cur=pcall(P.level,"weather")
            if okRead and tonumber(cur)==level then Settings._pendingLadderLevel=nil;Settings._pendingLadderPin=nil end
          else
            -- setLevel itself is the host's live authority on older/test hosts.
            Settings._pendingLadderLevel=nil;Settings._pendingLadderPin=nil
          end
        end
      end
    end
    Settings._lastLadderLevel = level
    Settings._lastMenuPin = (id == "off" or not id) and "off" or id
  end)
  Settings._syncingWeather = false
  return level
end

-- Reconcile a player menu request before the WeatherState tick. Pipelines.update
-- is allowed to tick a record at rung 0 on current hosts; applying the pending
-- rung here means the same frame can become render-eligible again. The return
-- value is also used as State.update's level so runtime state cannot be pinned
-- OFF merely because a stale engine/save mirror lagged behind one frame.
function Settings.reconcileWeatherLadder(P, opts, currentLevel)
  local wanted=Settings._pendingLadderLevel
  if wanted==nil then return currentLevel end
  wanted=tonumber(wanted) or 0
  if opts then
    opts.pipelines=opts.pipelines or {}
    opts.pipelines.weather=wanted
  end
  local observed=tonumber(currentLevel)
  -- If the engine already reports the requested rung, reconciliation is done.
  -- Calling setLevel again can invalidate/recreate a host pipeline and restart
  -- an otherwise continuous 2D weather effect.
  if observed==wanted then
    Settings._pendingLadderLevel=nil;Settings._pendingLadderPin=nil
    return wanted
  end
  if P and type(P.setLevel)=="function" then
    pcall(P.setLevel,"weather",wanted)
    if opts and type(P.syncOptions)=="function" then pcall(P.syncOptions,opts) end
    if type(P.level)=="function" then local ok,v=pcall(P.level,"weather");if ok then observed=tonumber(v) or observed end end
  end
  if observed==wanted then Settings._pendingLadderLevel=nil;Settings._pendingLadderPin=nil end
  return wanted
end

-- A stable manual rung can be held for thousands of ticks. Rewriting its
-- hidden dependency bumps optionRevision and rebuilds every derived setting.
-- Check each live backing store so a late save load, loader swap or stale
-- backing value still gets the normal repair on the next tick.
local function hasFrontsOff(owner)
  if not owner then return true end
  local t=owner.modOptions and owner.modOptions[mod.id]
  return t and t.fronts=="off"
end

local function manualBackingCurrent()
  if Settings._runtimeValues.fronts~="off" then return false end
  local game=package.loaded["src.core.Game"]
  local mods=game and game.mods
  if not hasFrontsOff(game and game.save and game.save.options)
      or not hasFrontsOff(mods) or not hasFrontsOff(mods and mods.loader) then return false end
  -- Older hosts can have a separate store behind options:set().
  if Settings._optionsRawSet then return readHost677("fronts")=="off" end
  return true
end

-- Pull OPTIONS ladder → Mod Manager WEATHER.  This is also the immediate
-- player-action path used by the OPTIONS row wrapper, so it updates the live
-- cache, persisted mod option, dependent FRONT authority and revision counters
-- in one place.
function Settings.syncWeatherFromLadder(level, game)
  -- 3D Fronts deliberately has no manual weather selector. Ignore host
  -- pipeline ladder/hotkey edits completely so they cannot become a hidden
  -- competing authority or overwrite the manual value saved for other styles.
  if Settings.frontStyleEnabled and Settings.frontStyleEnabled() then
    Settings._pendingLadderLevel = 1
    Settings._pendingLadderPin = nil
    Settings._menuPinDirty = false
    return false
  end
  level = tonumber(level) or 0
  if Settings._pendingLadderLevel ~= nil then
    local pending=tonumber(Settings._pendingLadderLevel) or 0
    if level==pending then
      Settings._pendingLadderLevel=nil;Settings._pendingLadderPin=nil
    else
      -- The Mod Manager edit is newer than this stale engine rung. Never mirror
      -- the stale rung back while reconciliation is still pending.
      return false
    end
  end
  if Settings._syncingWeather or Settings._menuPinDirty then
    -- Mod Manager just changed; its ladder push owns this frame. Runtime/cache
    -- mirrors were already updated synchronously by handleOptionChanged().
    Settings._menuPinDirty = false
    return false
  end

  local want = Settings.weatherIdForLadderLevel(level)
  local prior = Settings._runtimeAlways
  if prior == nil then prior = Settings.get("always") or "off" end

  -- Update BOTH runtime mirrors before any WeatherState OFF/forced-weather gate
  -- can inspect them. This is the critical fix for OPTIONS OFF -> AUTO/named.
  Settings._runtimeAlways = want
  Settings._runtimeValues = Settings._runtimeValues or {}
  Settings._runtimeValues.always = want
  if Settings._frameStamps then Settings._frameStamps.always = nil end

  if prior ~= want then
    Settings._optionRevision = (tonumber(Settings._optionRevision) or 0) + 1
    Settings._keyRevision = Settings._keyRevision or {}
    Settings._keyRevision.always = (tonumber(Settings._keyRevision.always) or 0) + 1
    Settings._lastChangedKey = "always"
  end

  -- A named selection made through the engine OPTIONS ladder has exactly the
  -- same authority as the Mod Manager WEATHER row.
  if want ~= "off" and want ~= "auto" and want ~= "cycle" then
    local ok,current
    if prior==want then ok,current=pcall(manualBackingCurrent) end
    if not (ok and current) then pcall(Settings.disableFrontsForManualWeather) end
  end

  if prior ~= want then
    Settings._syncingWeather = true
    local ok=pcall(Settings.writeAlwaysOption,want,game)
    Settings._syncingWeather = false
    if not ok then return true end
  end
  Settings._lastLadderLevel = level
  Settings._lastMenuPin = want
  return prior ~= want
end

-- Explicit OPTIONS-row action.  The row itself calls this immediately after
-- the engine changes its weather rung; State.update also calls the same mirror
-- as a safety net for hotkeys/hosts that change the pipeline outside the menu.
function Settings.handleWeatherLadderChanged(level, game)
  Settings._pendingLadderLevel = nil
  Settings._pendingLadderPin = nil
  Settings._menuPinDirty = false
  return Settings.syncWeatherFromLadder(level, game)
end

-- Poll the engine WEATHER ladder from an always-running host seam. OPTIONS-row
-- wrappers are useful for same-menu feedback, but they are not a safe sole
-- authority: UI mods and generation-specific option builders can copy/replace
-- the row and bypass our decorated step callback. render.hud calls this once per
-- frame, so a base OPTIONS WEATHER edit is observed even when the row wrapper
-- never ran. A pending Mod Manager edit still wins until its requested rung is
-- actually visible, preventing a stale ladder read from undoing the newer edit.
function Settings.pollWeatherLadder(game)
  -- Host OPTIONS WEATHER is not a control in 3D Fronts. Do not even poll it,
  -- because some hosts/hotkeys can mutate the hidden pipeline rung directly.
  if Settings.frontStyleEnabled and Settings.frontStyleEnabled() then return false end
  local okH, Host = pcall(V.require, "HostRuntime")
  if okH and Host and Host.isGen3 and Host.isGen3() then return false end
  local P = package.loaded["src.render.Pipelines"]
  if not P then
    local ok,p=pcall(require,"src.render.Pipelines")
    if ok then P=p end
  end
  if not P then return false end

  local opts=nil
  pcall(function()
    local G=game or package.loaded["src.core.Game"]
    if not G then local ok,g=pcall(require,"src.core.Game");if ok then G=g end end
    opts=G and G.save and G.save.options or nil
  end)

  local level=nil
  if type(P.level)=="function" then
    local ok,v=pcall(P.level,"weather")
    if ok then level=tonumber(v) end
  end
  if level==nil and opts and opts.pipelines then level=tonumber(opts.pipelines.weather) end
  if level==nil then return false end

  if Settings._pendingLadderLevel~=nil then
    local wanted=tonumber(Settings._pendingLadderLevel) or 0
    if level~=wanted then
      Settings.reconcileWeatherLadder(P,opts,level)
      return true
    end
    Settings._pendingLadderLevel=nil;Settings._pendingLadderPin=nil
  end

  local last=tonumber(Settings._lastLadderLevel)
  local want=Settings.weatherIdForLadderLevel(level)
  local live=Settings._runtimeAlways
  if live==nil then live=Settings.get("always") or "off" end
  if last~=level or tostring(live)~=tostring(want) then
    Settings.handleWeatherLadderChanged(level,game)
    return true
  end
  return false
end

function Settings.is(key, value)
  return Settings.get(key) == value
end

local function runOptionAction(key,value)
  if key=="weatherPreset" then
    if value=="custom" or Settings._resettingPreset then return true end
    local menu=V.require("SettingsMenu")
    return menu.applyPreset(Settings._actionGame or package.loaded["src.core.Game"],value)
  end
  local replay=V.require("WeatherReplay")
  if value=="record" then replay.start(os and os.time and os.time() or 1)
  elseif value=="replay" then
    if not replay.play() then replay.stop() end
  elseif value=="off" then replay.stop() end
  return true
end

-- Handle a live mod-manager option change. Current Gen1Recomp emits this
-- after persistence, so Settings.get() sees the new value immediately.
function Settings.handleOptionChanged(payload)
  if type(payload) ~= "table" then return false end
  if payload.mod ~= nil and tostring(payload.mod) ~= tostring(mod.id) then return false end
  local key = tostring(payload.key or "")
  if key == "" then return false end
  -- A preset can rebuild the style schema while its children are being
  -- persisted. Ignore the resulting synchronous echo of action rows.
  if Settings._runningOptionAction and (key=="weatherPreset" or key=="weatherReplay") then return false end
  -- V56: ACTIVE WEATHER has no authority and no editable state while Fronts is
  -- selected. Reject stale host/menu broadcasts before they can even modify the
  -- preserved 2D/plain-3D selection that will be restored when Fronts is left.
  if Settings.frontStyleEnabled and Settings.frontStyleEnabled() then
    if Settings.frontInternalOption(key) then return false end
    if key=="always" then
      Settings._pendingLadderLevel=1
      Settings._pendingLadderPin=nil
      Settings._menuPinDirty=false
      return false
    elseif key=="debugRain" then
      -- TEST RAIN is a manual weather-forcing diagnostic. In 3D + Fronts the
      -- Weather Director is the only active-weather publisher, so even stale
      -- host/config testing events must be dormant. Preserve the saved value
      -- for 2D/plain-3D instead of mutating it behind the player's back.
      return false
    end
  end
  if Settings._frameStamps then
    Settings._frameStamps[key]=nil
    if key=="weatherStyle" then Settings._frameStamps.fronts=nil end
    if Settings._minimum685 and (key=="weatherStyle" or key=="present" or key=="fronts") then
      Settings.beginFrame()
    end
  end
  Settings._runtimeValues=Settings._runtimeValues or {}
  -- Keep the pre-event runtime authority so duplicate host broadcasts can be
  -- recognized before they bump revisions or touch the render-pipeline ladder.
  local priorRuntimeValue=Settings._runtimeValues[key]
  local priorWeatherValue=(key=="always") and Settings._runtimeAlways or nil
  local priorLaunch=Settings._minimum685 and Settings._minimum685[key]
  local normalizedPayload=nil
  if payload.value~=nil then
    -- Normalize event payloads through the same declared choice map used by
    -- Settings.get(). Some host/custom menu paths report display labels (MAX)
    -- while others report stored values (max). Runtime consumers must see one
    -- canonical stored value immediately, regardless of which path changed it.
    local raw=payload.value
    local canonical=valid[key.."__values"]
    local labels=valid[key.."__labels"]
    local norm=raw
    if type(raw)=="string" then
      local lo,up=raw:lower(),raw:upper()
      if labels then norm=labels[raw] or labels[lo] or labels[up] or norm end
      if norm==raw and canonical then norm=canonical[raw] or canonical[lo] or canonical[up] or norm end
      -- 8.2.14 removed the former RAVE weather.  Old saves can still replay
      -- that persisted WEATHER choice during boot; migrate it to AUTO so the
      -- removed mode can never survive invisibly in the runtime mirror.
      if key=="cloudHeight" and lo=="director" then norm="normal" end
      if key=="always" and tostring(norm):upper()=="RAVE" then norm=defaults.always or "auto" end
      -- Match Settings.get() for the 8.5.6 snow settings split. Old interim
      -- snowShape realism values are migrated into snowRealism while BALL/FLAKE
      -- remain genuine shape choices.
      if key=="snowShape" then
        local legacy=tostring(norm):lower()
        if legacy=="basic" or legacy=="enhanced" or legacy=="detailed" or legacy=="advanced" or legacy=="realistic" or legacy=="follow" then
          Settings._runtimeValues.snowRealism=legacy
          norm="flake"
        end
      end
    end
    local low=Settings._minimum685
    if low and low[key]~=nil and valid[key] and valid[key][norm] then
      -- Remember edits in other styles so a later refresh of the saved
      -- value cannot silently raise the Fronts launch budget.
      if not Settings.frontStyleEnabled() then
        Settings._prior685[key]=norm
      elseif payload.menu685 or norm~=Settings._prior685[key] then
        low[key]=nil
      end
    end
    Settings._runtimeValues[key]=norm
    normalizedPayload=norm
  end

  -- A host can replay the persisted choices after the custom menu has
  -- already applied them. Replaying the same canonical setting must not
  -- restart AUTO, invalidate precipitation budgets, or resync all trials.
  -- A menu action or release of the low launch overlay is still a real edit,
  -- even if the hidden stored value and the incoming selection are equal.
  if not payload.menu685 and normalizedPayload~=nil and normalizedPayload==priorRuntimeValue
      and priorLaunch==(Settings._minimum685 and Settings._minimum685[key])
      and (key=="quality" or key=="autoPerformance" or key=="particleCap" or
        key=="clouds" or key=="expEarlyCloudCull" or Experiments606.byKey[key]) then
    return false
  end

  -- Current/forked hosts can rebroadcast persisted mod options during save or
  -- menu-cache refresh. For WEATHER, receiving the exact same canonical value
  -- is NOT a player edit and must be a strict no-op. In 8.1.88 each duplicate
  -- event called pushWeatherToLadder(), and hosts that rebuild a pipeline on
  -- setLevel() visibly restarted 2D weather from frame zero on every broadcast.
  if key=="always" and normalizedPayload~=nil then
    local prior=priorWeatherValue
    if prior==nil then prior=priorRuntimeValue end
    if prior~=nil and tostring(prior)==tostring(normalizedPayload) then
      Settings._runtimeAlways=normalizedPayload
      return false
    end
  end

  if key=="weatherPreset" or key=="weatherReplay" then
    if payload.value==nil then
      Settings._runtimeValues[key]=nil
      normalizedPayload=Settings.get(key)
    end
    if not valid[key][normalizedPayload] then
      Settings._runtimeValues[key]=priorRuntimeValue
      return false
    end
    local last=Settings._lastActionValue or {}
    Settings._lastActionValue=last
    if last[key]==normalizedPayload then return false end
    -- Claim the edge before the first profile write. Wrapped options:set,
    -- direct persistence and host events may all report this same edit.
    last[key]=normalizedPayload
    Settings._runningOptionAction=true
    local ok,result=pcall(runOptionAction,key,normalizedPayload)
    Settings._runningOptionAction=nil
    if not ok or not result then
      pcall(function() mod.log:warn("Weather FX action failed %s (%s)",key,tostring(result)) end)
      return false
    end
  end

  Settings._optionRevision = (tonumber(Settings._optionRevision) or 0) + 1
  Settings._keyRevision=Settings._keyRevision or {}
  Settings._keyRevision[key]=(tonumber(Settings._keyRevision[key]) or 0)+1
  Settings._lastChangedKey=key

  if key == "always" and not Settings._syncingWeather and not Settings._writingAlways then
    Settings._menuPinDirty = true
    Settings._runtimeAlways = Settings.get("always") or payload.value or "off"
    if not (Settings.frontStyleEnabled and Settings.frontStyleEnabled()) then
      pcall(Settings.pushWeatherToLadder, Settings._runtimeAlways)
    end
    -- Explicit named weather and moving fronts cannot both own the sky.  Make
    -- the player's named selection authoritative by turning fronts OFF now.
    pcall(Settings.disableFrontsForManualWeather)
  elseif key == "weatherStyle" then
    if Settings.frontStyleEnabled and Settings.frontStyleEnabled() then
      -- Force only the hidden engine pipeline rung, not the saved manual weather.
      Settings._pendingLadderLevel = 1
      Settings._pendingLadderPin = nil
      Settings._menuPinDirty = false
    else
      -- Leaving Fronts restores the player's preserved 2D/plain-3D selector.
      local saved = Settings._runtimeAlways
      if saved == nil then saved = Settings.get("always") or "auto" end
      pcall(Settings.pushWeatherToLadder, saved)
    end
    -- Host fallback option pages are statically defined. Rebuild their schema
    -- on a style switch so ACTIVE WEATHER is truly absent in Fronts and returns
    -- only when 2D/plain 3D owns weather selection again.
    pcall(Settings.define)
  elseif key == "fronts" then
    -- If a named weather is still selected, an attempted FRONT=ON edit cannot
    -- silently steal authority back.  The player must return WEATHER to AUTO
    -- or CYCLE first, then enable fronts.
    pcall(Settings.disableFrontsForManualWeather)
  end


  -- 2D may never enter the 3D renderer again. Apply effective flag changes
  -- to loaded owners now, preserving preferences for when Fronts resumes.
  if V.peek and (key=="weatherStyle" or key=="fronts" or key=="present" or
      key=="clouds" or key=="expEarlyCloudCull" or Experiments606.byKey[key]) then
    Experiments606.syncLoaded(Settings,V.peek)
  end

  -- WATER STYLE is a live renderer-ownership switch. Notify the 3D bridge
  -- immediately so ORIGINAL restores host wave uniforms even if the player is
  -- standing still and no subsequent Weather FX state transition occurs.
  if key == "waterStyle" then
    pcall(function()
      local A=V.require("DramalessAtmos")
      if A and A.onWaterStyleChanged then A.onWaterStyleChanged(Settings.get("waterStyle")) end
    end)
  end

  -- Returning to AUTO or changing its policy should not resume a stale tier
  -- from a much earlier play session. Start from the documented device-friendly
  -- tier, then let sustained load move it. Manual quality choices are immediate
  -- because every consumer resolves the live profile at call time.
  if key=="quality" or key=="autoPerformance" then
    pcall(function() local Q=V.require("Quality");if Q and Q.reset then Q.reset() end end)
  end

  return true
end

-- The debug-rain switch, from EITHER source.  Two places to set one thing
-- is normally a smell, but these two reach different people: the file is
-- for a folder install and a considered playthrough, the row is for a
-- packed .modpkg on a handheld with no text editor.
function Settings.debugRain(config)
  -- TEST RAIN is deliberately a manual weather-forcing diagnostic, so it has
  -- no authority in 3D + Fronts. The Director remains the only active-weather
  -- publisher there, exactly like ACTIVE WEATHER/config force/location pins.
  if Settings.frontStyleEnabled and Settings.frontStyleEnabled() then return false end
  if config and config.get().debugRain then return true end
  return Settings.is("debugRain", "on")
end

-- ------- derived numbers the draw path wants

local INTENSITY = { soft = 0.45, normal = 1.0, heavy = 1.50, extreme = 2.25 }
function Settings.intensity()
  local v = INTENSITY[Settings.get("intensity")]
  if v then return v end
  return 1                      -- "auto" scales per family instead; see below
end

-- Rainfall-only multiplier. Density/count only; fall-speed channels are separate.
local RAIN_INTENSITY = { off=0.0, ["25"]=0.25, ["50"]=0.50, ["75"]=0.75,
  ["100"]=1.00, ["125"]=1.25, ["150"]=1.50, ["200"]=2.00 }
function Settings.rainIntensity()
  local k=Settings.get("rainIntensity"); if k==nil then return 1 end
  local v=RAIN_INTENSITY[k] or RAIN_INTENSITY[tostring(k)]
  if v==nil and type(k)=="number" then v=RAIN_INTENSITY[tostring(math.floor(k))] end
  return v==nil and 1 or v
end
function Settings.rainOff() return Settings.rainIntensity() <= 0 end

-- Player-facing wind strength multiplier. This scales the gust channel only;
-- it never touches dt, particle fall speed, weather dwell time or game speed.
local WIND_INTENSITY = { ["25"]=0.25, ["50"]=0.50, ["75"]=0.75, ["100"]=1.00,
  ["125"]=1.25, ["150"]=1.50, ["200"]=2.00 }
function Settings.windIntensity() return WIND_INTENSITY[Settings.get("windIntensity")] or 1 end

local LIGHTNING_FLASH = { off=0.0, low=0.50, normal=1.00, high=1.35 }
function Settings.lightningFlashScale() return LIGHTNING_FLASH[Settings.get("lightningFlash")] or 1 end

-- Bolt presentation override for explicitly selected 2D overworld weather.
-- This does not change precipitation/fog/cloud presentation and is ignored by
-- the normal 3D-weather path. If no healthy voxel lightning pass exists, Draw
-- fails open to the classic 2D bolt so selecting 3D can never make strikes vanish.
function Settings.weather2dLightningMode()
  local v=tostring(Settings.get("weather2dLightning") or "2d"):lower()
  return v=="3d" and "3d" or "2d"
end

function Settings.wants3dLightningWith2dWeather()
  return Settings.force2dPresent and Settings.force2dPresent()
      and Settings.weather2dLightningMode()=="3d"
end

local LIGHTNING_FREQUENCY = { rare=0.45, low=0.70, normal=1.00, high=1.50, extreme=2.25 }
function Settings.lightningFrequencyScale() return LIGHTNING_FREQUENCY[Settings.get("lightningFrequency")] or 1 end

local SCREEN_EFFECTS = { off=0.0, reduced=0.50, full=1.00 }
function Settings.screenEffectsScale() return SCREEN_EFFECTS[Settings.get("screenEffects")] or 1 end


local TORNADO_DURATION = { short=0.50, normal=1.00, long=1.75 }
function Settings.tornadoDurationScale() return TORNADO_DURATION[Settings.get("tornadoDuration")] or 1 end

local NIGHT_SKY_BRIGHTNESS = { low=0.65, normal=1.00, high=1.30 }
function Settings.nightSkyBrightnessScale() return NIGHT_SKY_BRIGHTNESS[Settings.get("nightSkyBrightness")] or 1 end

local PUDDLE_AMOUNT = { off=0.0, low=0.50, on=1.00, high=1.35, config=1.00 }
function Settings.puddleAmountScale() return PUDDLE_AMOUNT[Settings.get("puddles")] or 1 end

local CLOUD_DENSITY = { low=0.72, normal=1.00, high=1.22, veryhigh=1.45 }
local CLOUD_GATE_BIAS = { low=0.14, normal=0.00, high=-0.08, veryhigh=-0.14 }
function Settings.cloudDensityScale() return CLOUD_DENSITY[Settings.get("cloudDensity")] or 1 end
function Settings.cloudDensityGateBias() return CLOUD_GATE_BIAS[Settings.get("cloudDensity")] or 0 end

function Settings.cloudShowcaseMode()
  -- S133: this is a Field8-only material A/B, not a new Director authority.
  if Settings.weatherStyle() ~= "front3d" then return "best" end
  return Settings.get("cloudShowcase") or "best"
end

function Settings.cloudBankStyle()
  -- V79 tier contract: both 3D tiers use the volumetric cloud renderer. Plain
  -- 3D keeps the original single bank; Fronts adds the high-end cloud
  -- architecture. The old BLOCKY value remains in the schema only so legacy
  -- saves round-trip safely, but it no longer changes production rendering.
  return "volumetric"
end

local STORM_DARKNESS = { off=0.0, low=0.60, normal=1.00, high=1.35 }
function Settings.stormDarknessScale() return STORM_DARKNESS[Settings.get("stormDarkness")] or 1 end

local TORNADO_PICKUP = { off=0.0, rare=0.03, normal=0.10, frequent=0.25 }
function Settings.tornadoPickupChance() return TORNADO_PICKUP[Settings.get("tornadoPickup")] or 0.10 end

local THUNDER_VOLUME = { ["25"]=0.25, ["50"]=0.50, ["75"]=0.75, ["100"]=1.00,
  ["125"]=1.25, ["150"]=1.50 }
function Settings.thunderVolumeScale() return THUNDER_VOLUME[Settings.get("thunderVolume")] or 1 end

-- Snowfall-only multiplier. Unlike FOG INTENSITY this is deliberately linear:
-- the percentage printed in the menu is the actual snow-channel multiplier.
local SNOW_INTENSITY = {
  off=0.0, ["10"]=0.10, ["25"]=0.25, ["50"]=0.50, ["75"]=0.75,
  ["100"]=1.00, ["125"]=1.25, ["150"]=1.50, ["200"]=2.00,
  ["250"]=2.50, ["300"]=3.00, ["400"]=4.00, ["500"]=5.00,
  low=0.50, normal=1.00, high=1.50, max=5.00,
}
function Settings.snowIntensity()
  local k=Settings.get("snowIntensity")
  if k==nil then return 1 end
  local v=SNOW_INTENSITY[k] or SNOW_INTENSITY[tostring(k)]
  if v==nil and type(k)=="number" then v=SNOW_INTENSITY[tostring(math.floor(k))] end
  return v==nil and 1 or v
end
function Settings.snowOff()
  return Settings.snowIntensity() <= 0
end
function Settings.snowAccumulationEnabled()
  return Settings.get("snowAccumulation") ~= "off"
end
local WEATHER_RENDER_DISTANCE = { ["25"]=0.25, ["50"]=0.50, ["75"]=0.75, ["100"]=1.00 }
function Settings.weatherRenderDistanceScale()
  local k=Settings.get("weatherRenderDistance")
  local v=WEATHER_RENDER_DISTANCE[tostring(k or "100")] or 1.00
  if v<0.01 then v=0.01 elseif v>1.00 then v=1.00 end
  return v
end

-- Fog/veil only. Independent of INTENSITY so the two dials do not fight.
-- Nonlinear curve (not 1:1 with the label %): low end is a light mist,
-- 300% is intentionally extreme so you can get lost in it.
local FOG_INTENSITY = {
  off     = 0.00,
  ["10"]  = 0.06,
  ["25"]  = 0.12,
  ["50"]  = 0.35,
  ["100"] = 1.00,
  ["150"] = 2.25,
  ["200"] = 4.00,
  ["250"] = 6.50,
  ["300"] = 10.0,
  ["350"] = 12.5,
  ["400"] = 15.0,
  ["450"] = 17.5,
  ["500"] = 20.0,   -- maximum whiteout
  -- legacy keys
  low = 0.35, normal = 1.00, high = 2.25, max = 20.0,
}
function Settings.fogIntensity()
  local k = Settings.get("fogIntensity")
  if k == nil then return 1 end
  local v = FOG_INTENSITY[k]
  if v == nil then v = FOG_INTENSITY[tostring(k)] end
  -- Host UIs sometimes persist numeric choice values as numbers.
  if v == nil and type(k) == "number" then v = FOG_INTENSITY[tostring(math.floor(k))] end
  if v == nil then return 1 end
  return v
end

--- True when fog/veil should not draw at all.
function Settings.fogOff()
  return Settings.fogIntensity() <= 0
end

--- Cloud banks (3D sky). Default ON. OFF only hides clouds, not precipitation.
function Settings.cloudsOn()
  return Settings.get("clouds") ~= "off"
end

-- Strict-3D cloud altitude relative to the original pre-8.1.22 deck.
-- RAISED is the 8.1.22 default (150%); ORIGINAL is exactly 100%.
-- This is geometry/column height only and must never be used as a time scale.
local CLOUD_HEIGHT_SCALE = { verylow=0.72, original=1.00, normal=1.25, raised=1.50, veryhigh=1.82 }
function Settings.cloudHeightScale()
  -- Variable deck altitude/depth is a Fronts feature. Plain 3D keeps the
  -- historical raised single deck regardless of stale saved cloudHeight data.
  if not (Settings.frontStyleEnabled and Settings.frontStyleEnabled()) then return 1.50 end
  local v=Settings.get("cloudHeight")
  return CLOUD_HEIGHT_SCALE[v] or 1.50
end

function Settings.leafColor()
  local v = Settings.get("leafColor")
  if v == "yellow" or v == "orange" or v == "brown" or v == "green" then
    return v
  end
  -- SEASONAL is the default. Resolve lazily to avoid a Settings <-> Seasons
  -- load-time cycle: Seasons itself reads Settings for hemisphere/enabled.
  local season = "SPRING"
  local ok, Se = pcall(V.require, "Seasons")
  if ok and Se then
    if type(Se.current) == "function" then
      local ok2, id = pcall(Se.current)
      if ok2 and type(id) == "string" then season = id:upper() end
    elseif type(Se.id) == "string" then
      season = Se.id:upper()
    end
  end
  if season == "AUTUMN" then return "orange" end
  if season == "WINTER" then return "brown" end
  return "green"
end

local REALISM_LEVEL = { basic=1, enhanced=2, detailed=3, advanced=4, realistic=5, photoreal=5 }
local function realismName(key)
  local v=tostring(Settings.get(key) or "follow"):lower()
  if v=="follow" then v=tostring(Settings.get("particleRealism") or "detailed"):lower() end
  if not REALISM_LEVEL[v] then v="detailed" end
  return v
end
function Settings.particleRealism(family)
  local key=({rain="rainRealism",snow="snowRealism",hail="hailRealism",sleet="sleetRealism",sand="sandRealism",dust="dustRealism",ash="ashRealism",debris="debrisRealism",leaf="debrisRealism"})[tostring(family or ""):lower()]
  local name=key and realismName(key) or realismName("particleRealism")
  return REALISM_LEVEL[name] or 3,name
end
function Settings.celestialRealism()
  local name=tostring(Settings.get("celestialRealism") or "detailed"):lower()
  if name=="realistic" then name="photoreal" end
  local level=({basic=1,enhanced=2,detailed=3,advanced=4,photoreal=5})[name] or 3
  return level,name
end

local SUN_LENS_FLARE = { off=0.0, low=0.55, normal=1.0, enhanced=1.35, strong=1.75 }
function Settings.sunLensFlareScale()
  return SUN_LENS_FLARE[tostring(Settings.get("sunLensFlare") or "enhanced"):lower()] or 1.35
end

local CINEMATIC_COLOR = { off=0.0, subtle=0.45, film=0.78, rich=1.0 }
local CINEMATIC_LIGHTING = { off=0.0, soft=0.45, film=0.76, dramatic=1.0 }
local CINEMATIC_CONTRAST = { off=0.0, soft=0.38, film=0.70, strong=1.0 }
local CINEMATIC_VIGNETTE = { off=0.0, subtle=0.34, medium=0.68, strong=1.0 }
function Settings.cinematicLookMode()
  local v=tostring(Settings.get("cinematicLook") or "normal"):lower()
  if v~="cinematic" and v~="custom" then v="normal" end
  return v
end
function Settings.cinematicPresentationActive()
  return Settings.cinematicLookMode()~="normal"
end
function Settings.cinematicColorScale()
  local mode=Settings.cinematicLookMode(); if mode=="normal" then return 0 end
  if mode=="cinematic" then return .78 end
  return CINEMATIC_COLOR[tostring(Settings.get("cinematicColor") or "film"):lower()] or .78
end
function Settings.cinematicLightingScale()
  local mode=Settings.cinematicLookMode(); if mode=="normal" then return 0 end
  if mode=="cinematic" then return .76 end
  return CINEMATIC_LIGHTING[tostring(Settings.get("cinematicLighting") or "film"):lower()] or .76
end
function Settings.cinematicContrastScale()
  local mode=Settings.cinematicLookMode(); if mode=="normal" then return 0 end
  if mode=="cinematic" then return .70 end
  return CINEMATIC_CONTRAST[tostring(Settings.get("cinematicContrast") or "film"):lower()] or .70
end
function Settings.cinematicVignetteScale()
  local mode=Settings.cinematicLookMode(); if mode=="normal" then return 0 end
  if mode=="cinematic" then return .34 end
  return CINEMATIC_VIGNETTE[tostring(Settings.get("cinematicVignette") or "subtle"):lower()] or .34
end
function Settings.cinematicMovieModeOn()
  return tostring(Settings.get("cinematicMovieMode") or "off"):lower()=="on"
end
function Settings.cinematicMovieSpeed()
  if not Settings.cinematicMovieModeOn() then return 1 end
  local v=tostring(Settings.get("cinematicMovieSpeed") or "4x"):lower()
  return ({["2x"]=2,["4x"]=4,["8x"]=8})[v] or 4
end
function Settings.snowShape()
  local v=tostring(Settings.get("snowShape") or "flake"):lower()
  if v~="ball" and v~="flake" then v="flake" end
  return v
end
function Settings.cloudType()
  -- Real cloud-family selection belongs exclusively to 3D Fronts and is owned
  -- by the Weather Director. Legacy manual values remain stored for migration
  -- compatibility but are intentionally dormant in production.
  return "director"
end
function Settings.directorFull() return Settings.get("directorMode")~="custom" end
function Settings.directorOwns(channel)
  channel=tostring(channel or ""):lower()
  -- Cloud geography is never delegated back to the ordinary 3D cloud selector
  -- while 3D Fronts is active. CUSTOM may still tune other channels.
  if Settings.frontStyleEnabled and Settings.frontStyleEnabled() and channel=="clouds" then return true end
  if Settings.directorFull() then return true end
  local key=({intensity="directorIntensity",clouds="directorClouds",wind="directorWind",fog="directorFog",lightning="directorLightning",temperature="directorTemperature",environment="directorEnvironment"})[channel]
  return key and Settings.get(key)~="off" or false
end
function Settings.allowSevereWeather() return Settings.get("allowSevere")~="off" end
function Settings.frontAtmosDetailScale()
  local v=tostring(Settings.get("frontAtmosDetails") or "normal"):lower()
  return ({off=0,low=.45,normal=.75,high=1})[v] or .75,v
end
function Settings.rareSkyOpticsOn() return Settings.get("rareSkyOptics")~="off" end
function Settings.advancedCloudShapesOn() return Settings.get("advancedCloudShapes")~="off" end

local function scaleChoice(key,map,default)
  local v=tostring(Settings.get(key) or default):lower()
  return map[v] or map[default] or 1,v
end
function Settings.rainAccumulationScale() return scaleChoice("rainAccumulation",{off=0,low=.55,normal=1,high=1.60},"normal") end
function Settings.puddleGrowthScale() return scaleChoice("puddleGrowth",{off=0,slow=.50,normal=1,fast=1.75},"normal") end
function Settings.puddleSizeVariation() return scaleChoice("puddleSizeMix",{uniform=0,mixed=.55,wide=1},"mixed") end
function Settings.rainRippleScale() return scaleChoice("rainRippleDetail",{off=0,low=.45,normal=.75,high=1},"normal") end
function Settings.waterFreezingScale() return scaleChoice("waterFreezing",{off=0,slow=.55,normal=1,fast=1.70},"normal") end
function Settings.iceSurfaceDetailScale() return scaleChoice("iceSurfaceDetail",{off=0,low=.40,normal=.75,high=1},"normal") end
function Settings.waterWeatherDetailScale() return scaleChoice("waterWeatherDetail",{low=.55,normal=.80,high=1},"normal") end
function Settings.snowPackShape() local v=tostring(Settings.get("snowPackShape") or "natural"):lower();if v~="classic" and v~="natural" and v~="realistic" then v="natural" end;return v end
function Settings.dustDevilScale() return scaleChoice("dustDevils",{off=0,rare=.35,normal=.70,frequent=1},"normal") end
function Settings.freezingFogBloomScale() return scaleChoice("freezingFogBloom",{off=0,low=.45,normal=.75,high=1},"normal") end
function Settings.celestialShaftMode() local v=tostring(Settings.get("celestialShafts") or "sunmoon"):lower();if v~="off" and v~="sun" and v~="sunmoon" then v="sunmoon" end;return v end
function Settings.sunsetOpticsScale() return scaleChoice("sunsetOptics",{off=0,subtle=.45,normal=.75,high=1},"normal") end
function Settings.npcColdBreathOn() return Settings.get("npcColdBreath")~="off" end


-- Same extreme curve as FOG_INTENSITY (shared dial feel).
local SAND_DUST_INTENSITY = FOG_INTENSITY

local function intensityFromMap(map, keyName)
  local k = Settings.get(keyName)
  if k == nil then return 1 end
  local v = map[k]
  if v == nil then v = map[tostring(k)] end
  if v == nil and type(k) == "number" then v = map[tostring(math.floor(k))] end
  if v == nil then return 1 end
  return v
end

function Settings.sandIntensity()
  return intensityFromMap(SAND_DUST_INTENSITY, "sandIntensity")
end

function Settings.dustIntensity()
  return intensityFromMap(SAND_DUST_INTENSITY, "dustIntensity")
end

function Settings.sandOff()
  return Settings.sandIntensity() <= 0
end

function Settings.dustOff()
  return Settings.dustIntensity() <= 0
end

-- Map sand/dust intensity dial → remaining scene visibility (1 = clear, 0.25 = 25%).
-- Uses the menu % label so 500% is exactly 25% visibility.
local VIS_PCT = {
  off = 0, ["10"] = 10, ["25"] = 25, ["50"] = 50, ["100"] = 100,
  ["150"] = 150, ["200"] = 200, ["250"] = 250, ["300"] = 300,
  ["350"] = 350, ["400"] = 400, ["450"] = 450, ["500"] = 500,
  low = 50, normal = 100, high = 150, max = 500,
}

local function visibilityFromKey(keyName)
  local k = Settings.get(keyName)
  if k == nil then return 1.0 end
  local pct = VIS_PCT[k] or VIS_PCT[tostring(k)]
  if pct == nil and type(k) == "number" then pct = VIS_PCT[tostring(math.floor(k))] end
  if pct == nil then
    -- Fallback from intensity multiplier curve
    local mul = intensityFromMap(SAND_DUST_INTENSITY, keyName)
    if mul <= 0 then return 1.0 end
    return 1.0 - math.min(1.0, mul / 20.0) * 0.75
  end
  if pct <= 0 then return 1.0 end
  -- Linear: 0%→100% vis, 500%→25% vis
  return 1.0 - (pct / 500.0) * 0.75
end

function Settings.sandVisibility()
  return visibilityFromKey("sandIntensity")
end

function Settings.dustVisibility()
  return visibilityFromKey("dustIntensity")
end

-- Haze strength for dens/veil: 0 at OFF, 1 at 500% (25% visibility).
function Settings.sandHaze()
  return 1.0 - Settings.sandVisibility()
end

function Settings.dustHaze()
  return 1.0 - Settings.dustVisibility()
end

-- ------- AUTO intensity
--
-- Real weather is not a constant.  A downpour has heavier and lighter
-- minutes inside it, and a storm's strikes cluster and then go quiet.  On
-- the fixed settings this mod picks one number and holds it for the whole
-- spell, which is the single thing that most gives away that the sky is a
-- particle system.
--
-- AUTO fixes that WITHOUT touching the weather itself: the type still says
-- "heavy rain", the state machine still eases toward the same targets, and
-- only the final multiplier breathes.  So nothing downstream -- the battle
-- layer, the AUTO scheduler, the save -- can tell the difference.
--
-- EACH FAMILY GETS ITS OWN RHYTHM, which is the part that matters.  If one
-- oscillator drove everything, the rain, the fog and the lightning would
-- swell and fade in lockstep and read as the brightness being turned up
-- and down.  Five families on unrelated periods, with different phases,
-- never line up for long:
--
--   wet     rain and its splashes
--   frozen  snow
--   grain   hail, sand, blown debris
--   haze    fog banks and the flat veil
--   light   lightning strike rate
--
-- Two sines per family at incommensurable periods -- so the pattern does
-- not repeat on any timescale a player would notice -- mapped into the
-- configured min..max range.

local AUTO_FAMILIES = {
  wet    = { p1 = 37.0, p2 = 13.7, phase = 0.0 },
  frozen = { p1 = 43.0, p2 = 17.3, phase = 1.3 },
  grain  = { p1 = 29.0, p2 = 11.1, phase = 2.6 },
  haze   = { p1 = 61.0, p2 = 23.9, phase = 3.9 },
  light  = { p1 = 23.0, p2 =  8.3, phase = 5.2 },
}

Settings.AUTO_FAMILIES = AUTO_FAMILIES

-- Which family a channel belongs to.  Channels absent from this map do not
-- breathe at all -- deliberately: the grade channels (dim, cool, warm,
-- glare) drive a full-screen multiply, and a full-screen multiply that
-- pulses does not read as weather, it reads as a fault.
Settings.CHANNEL_FAMILY = {
  rain = "wet", splash = "wet",
  snow = "frozen",
  hail = "grain", sand = "grain", debris = "grain",
  fog = "haze", veil = "haze",
  strike = "light",
}

-- `t` is the weather clock in seconds.  Returns the multiplier for one
-- family, or 1 when AUTO is not selected -- so the caller needs no branch.
function Settings.autoScale(family, t, config)
  if Settings.get("intensity") ~= "auto" then return 1 end
  local f = AUTO_FAMILIES[family or ""]
  if not f then return 1 end
  local cfg = config and config.get().autoIntensity
  local lo = (cfg and cfg.min) or 0.5
  local hi = (cfg and cfg.max) or 1.4
  local rate = (cfg and cfg.seconds) or 1
  if rate <= 0 then rate = 1 end
  t = (tonumber(t) or 0) / rate
  -- 0.7/0.3 weighting: a long swell with a shorter ripple on top, rather
  -- than two equal waves, which would read as a beat frequency
  local a = math.sin((t / f.p1) * 2 * math.pi + f.phase) * 0.7
  local b = math.sin((t / f.p2) * 2 * math.pi + f.phase * 1.7) * 0.3
  local unit = (a + b + 1) * 0.5          -- -1..1 -> 0..1
  if unit < 0 then unit = 0 elseif unit > 1 then unit = 1 end
  return lo + (hi - lo) * unit
end

-- Weather lifetime multiplier. Values below 1 expire the current weather sooner.
-- This scalar is consumed only by dwell/lifetime scheduling; it must never be
-- used for particles, wind, clouds, audio, game time or transition animation.
local SPEED = { normal = 1.0, ["2x"] = 0.50, ["4x"] = 0.25,
                ["10x"] = 0.10, ["20x"] = 0.05 }
function Settings.speedScale()
  return SPEED[Settings.get("speed")] or 1
end
Settings.weatherLifetimeScale = Settings.speedScale

-- How much the region bias is allowed to suppress an out-of-place
-- weather.  1 means "no suppression at all"; the built-in bias multiplies
-- by 0.2, so this is blended against that rather than replacing it, which
-- keeps the geography meaningful at every setting except OFTEN.
local EXOTIC = { off = 0, rare = 1.0, normal = 3.0, often = 7.0 }
function Settings.exoticScale()
  local v = EXOTIC[Settings.get("exotic")]
  if v == nil then return 3.0 end
  return v
end

-- 0 = no weather in battle, 1 = the same as the overworld.
local BATTLE = { off = 0, subtle = 0.5, full = 1 }
function Settings.battleAnimOn()
  -- 8.1.97: BATTLE WEATHER is the single visual authority. The former
  -- WEATHER VISUALS row duplicated BATTLE WEATHER=OFF, so it is no longer
  -- player-facing. Keep this helper for existing runtime call sites.
  return Settings.battleScale() > 0
end

function Settings.battleDamageOn()
  local v = Settings.get("battleDamage")
  if v == "off" then return false end
  if v == "on" then return true end
  local legacy = nil
  pcall(function() legacy = mod.options:get("battlerules") end)
  if legacy == "off" then return false end
  return true
end

function Settings.battleScale()
  return BATTLE[Settings.get("battles")] or 0.5
end

-- 8.5 feature gates. Keep all of these presentation-only: callers may skip a
-- renderer/reaction/audio coloration, but simulation and game logic continue.
local function enabledChoice(key) return Settings.get(key) ~= "off" end
function Settings.forecastOn() return enabledChoice("weatherForecast") end
function Settings.stormWarningsOn() return Settings.forecastOn() and enabledChoice("stormWarnings") end
function Settings.weatherRadarOn() return Settings.forecastOn() and enabledChoice("weatherRadar") end
function Settings.weatherHistoryOn() return Settings.forecastOn() and enabledChoice("weatherHistory") end
function Settings.surfaceWeatherAudioOn() return enabledChoice("surfaceWeatherAudio") end
function Settings.weatherMaterialsOn() return enabledChoice("weatherMaterials") end
function Settings.pokemonReactionsOn() return enabledChoice("pokemonReactions") end
function Settings.npcWeatherReactionsOn() return enabledChoice("npcWeatherReactions") end
function Settings.surfaceTracksOn() return enabledChoice("surfaceTracks") end
function Settings.seasonalAmbienceOn() return enabledChoice("seasonalAmbience") end
function Settings.locationSeasonBannerOn() return enabledChoice("locationSeasonBanner") and enabledChoice("seasonNotify") end
function Settings.waterspoutsOn() return enabledChoice("waterspouts") end
function Settings.adaptiveSubsystemsOn() return enabledChoice("adaptiveSubsystems") end
function Settings.visualProvenanceOn() return enabledChoice("visualProvenance") end
function Settings.battleAnnouncementMode() return Settings.get("battleAnnouncements") or "change" end
function Settings.replayMode() return Settings.get("weatherReplay") or "off" end

function Settings.set(key, value)
  -- Soft write into live config for host-driven defaults (e.g. daytime off on Dramaless).
  pcall(function()
    local Config = V.require("Config")
    local c = Config.get()
    if not c then return end
    if key == "daytime" and c.time then
      -- DAY/NIGHT OFF is handled by TimeOfDay.menuDaytimeOn; do not overwrite clock source.
      c.time.source = c.time.source or "auto"
    end
  end)
end

return Settings
