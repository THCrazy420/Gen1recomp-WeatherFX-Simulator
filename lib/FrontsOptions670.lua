-- Only presentation lives here. Keep the original option keys in the loader
-- so a mixed profile, an older host and a downgrade all see the same values.
local V=...
local X=V.require("ExperimentalSettings606")
local S=V.require("Settings")
local pages={byId={},controls={},owner={},root={}}
local function control(id,label,ids,help,kind)
  local c={id=id,label=label,keys={},help=help,kind=kind}
  assert(not pages.controls[id] and #label<=17,id)
  pages.controls[id]=c
  for token in ids:gmatch("%S+") do
    local key=token=="cull" and "expEarlyCloudCull" or "expS"..token
    assert((X.byKey[key] or token=="cull") and not pages.owner[key],key)
    c.keys[#c.keys+1]=key
    pages.owner[key]=c
  end
end

control("forecast","REGIONAL WINDS","657 665 614",
  "Seed clouds in the world and steer each layer with regional winds and local gusts. Simulation continues with clouds hidden.","world")
control("tracks","STORM TRACKS","660 667 661",
  "Track regional storms, moving rain bands and where precipitation reaches the ground.","world")
control("drift","BACKUP DRIFT","591",
  "Integrate motion when regional winds are unavailable. Regional winds already include this.","world")
control("shape","CLOUD SHAPES","658 668 671 672Layers 584 590 621",
  "Build varied crowns, sculpted edges, high ice layers and relief from each cloud seed. Fine detail builds on this.")
control("banks","LOW CLOUD BANKS","640 643 645",
  "Keep low banks in place as they drift, with different rolls and moist cores. Also supports bank lighting and splits.")
control("wisps","FADING WISPS","608Ambient 644",
  "Thin the outer edges as clouds fade. Leaves small wisps on the parent cloud. Split clouds use this too.")
control("fine","FINE DETAIL","624 625",
  "Add higher resolution cumulus and folded edges. Increases CPU and memory use. Cloud mixing also uses this.")
control("light","SUN AND MOON","629 632 662 669B 642",
  "Light cloud layers from dawn through night. Includes smooth sampling and light inside low banks on supported shaders.")
control("shadow","MOVING SHADOWS","666",
  "Cast moving shadows from upper clouds across lower layers on supported shaders.")
control("sun","BACKUP SUN RAYS","588",
  "Extra sunlight samples in mid-level clouds when day and night lighting is off.")
control("rain","RAIN BANK DETAIL","592 593 595 596 597 598 600 599 601 602 603 604 605 630 634 635 636 637 638",
  "Shape layered rain banks and their ragged bases. Match depth, light and terrain on supported shaders. Rain amount is separate.")
control("background","BACKGROUND BUILD","669",
  "Prepare approaching clouds in the background when supported. Saves time at the cost of extra memory.")
control("memory","COMPACT SHADERS","631",
  "Cloud Shader Memory Fix. Use smaller shaders where supported. Keep on for lighting and wisps. If compilation fails, turn off and restart.")
control("depth","TERRAIN CLIPPING","607",
  "Use scene depth to keep clouds behind terrain. Turning this off does not disable ordinary turn coverage.")
control("gpu","DESKTOP SHADERS","671GPU",
  "Test extra cloud lighting on supported OpenGL 4.1 graphics cards. First use can pause. Software rendering has its own path.","test")
control("half","HALF SIZE LIGHT","695",
  "Test reduced lighting resolution on nearby banks at 12 or 24 steps. Can slow turns. Cloud splits pause this test.","test")
control("stride","SHARED LIGHT","696",
  "Test shared lighting at 48 steps or higher. Retains density samples but may soften shadows. Cloud splits pause this test.","test")
control("decay","STORM DECAY","608Front 609 610 612 613",
  "Test uneven clearing and thinning at the edge of a dying storm.","test")
control("contact","CLOUD MIXING","615 617Source 617Upload 618 619Fine 619Optics 620 622 623 626 627 628 659",
  "Test mixing between cloud pairs. Adds fine detail, costs CPU and memory and pauses extra shader edge detail. Use a test save.","test")
control("split","CLOUD SPLITS","646 647 648 649 650 651 652 653 654 655 664 656",
  "Test low banks splitting into persistent clouds. Saves fragments and pauses lighting tests. Use a test save. Off clears unsaved fragments.","test")
control("cull","EARLY CULLING","cull",
  "Older speed test. Can hide clouds when turning and block splits. Turn off to retire it from this menu.","retired")
for _,key in ipairs(X.keys) do assert(pages.owner[key],"Missing Fronts control "..key) end

-- Plain tokens are single preferences. @ imports a shared group, > links
-- to a page, + uses the control above and ! names an explicit action.
local function page(id,label,help,spec)
  local p={id="fronts_"..id,label=label,help=help,frontPage=true,items={},keys={}}
  assert(not pages.byId[id] and #label<=17,id)
  pages[#pages+1]=p
  pages.byId[id]=p
  local function add(item)
    p.items[#p.items+1]=item
    if item:match("^%w") then
      assert(S.row(item),item)
      p.keys[#p.keys+1]=item
    end
  end
  for token in spec:gmatch("%S+") do
    if token:sub(1,1)=="@" then
      for _,key in ipairs(assert(S.group(token:sub(2)),token).keys) do add(key) end
    else add(token) end
  end
  return p
end
local function section(...) pages.root[#pages.root+1]=page(...) end
section("clouds","CLOUDS AND LIGHT","Choose the cloud look, lighting and ray detail.",
  "clouds !cinematic frontCloudRaySamples +shape +light +shadow +rain >detail")
section("weather","STORM SETTINGS","Set strength, storm behavior, rain, wind and lightning.",
  "intensity >region >director >precip >storms >tornado >behavior >forecast")
section("world","WORLD AND SOUND","Change time, seasons, the sky, surfaces, sound and gameplay.",
  ">sky >time >effects >cinema >sound >water >ice >living >battle")
section("performance","PERFORMANCE","Tune automatic quality or choose a graphics tier on the main menu.",
  "!minimum autoPerformance performanceTarget adaptiveSubsystems >render >shaders")
section("advanced","ADVANCED","Find optional cloud tests, diagnostics and resets.",
  ">tests >diagnostics !recommended !restore")
page("detail","CLOUD DETAIL","Adjust layers, height, fine detail and unusual cloud formations.",
  "+fine +banks +wisps advancedCloudShapes cloudHeight cloudDensity")
page("region","FRONT MOVEMENT","Control regional reach, cloud drift and storm paths.",
  "@front_behavior +forecast +tracks +drift")
page("director","STORM CONTROL","Choose severe events or customize which conditions the Director controls.",
  "allowSevere frontPrimalEvents555 directorMode directorIntensity directorWind directorFog directorLightning directorTemperature directorEnvironment")
page("precip","RAIN AND SNOW","Choose the amount and detail of falling weather.",
  "particleRealism rainIntensity snowIntensity snowShape snowAccumulation sandIntensity dustIntensity splash weatherRenderDistance >particles")
page("particles","PARTICLE DETAIL","Keep Follow Master or override detail for specific particles.",
  "rainRealism snowRealism hailRealism sleetRealism sandRealism dustRealism ashRealism debrisRealism")
page("storms","LIGHTNING","Adjust lightning, flashes and storm darkness.","@3d_storms")
page("tornado","TORNADOES","Adjust funnels, waterspouts and pickup.","@3d_tornado")
page("behavior","WEATHER CYCLE","Change weather timing and overall presets. Some presets switch weather style.","@behavior")
page("forecast","FORECASTS","Set the forecast, radar and severe weather alerts.","@forecast")
page("sky","SKY AND STARLIGHT","Choose the sun, moon, stars, skies and light shafts.",
  "celestialRendering celestialRealism nightSkyBrightness celestialEvents celestialMotion smoothSky sunLensFlare godRays celestialShafts sunsetOptics")
page("time","TIME AND SEASONS","Adjust the clock and annual cycle.",
  "daytime timeSource dayLength seasons seasonMode seasonLength hemisphere seasonNotify locationSeasonBanner")
page("effects","WIND AND AIR","Control wind, fog, haze, rare optics and effects.",
  "frontAtmosDetails rareSkyOptics fogIntensity windIntensity windWalk rainbows dustDevils freezingFogBloom leafColor screenEffects indoors")
page("cinema","CAMERA AND COLOR","Choose a color treatment, exposure and movie speed.","@cinematic")
page("sound","SOUND","Adjust weather sounds, wind and thunder.","@sound")
page("water","WATER AND SURF","Set water detail, puddles and surf motion.","@water")
page("ice","SURFACES AND ICE","Control wet ground, ice and snow cover.","@surface_realism snowPackShape")
page("living","LIVING WORLD","Choose reactions, tracks and encounters.","@living")
page("battle","BATTLES","Change weather effects in battle.","@battle")
page("render","DETAIL LIMITS","Follow Graphics Quality or set individual rendering limits.",
  "textureDetail reflectionDetail effectDistance simulationDetail particleCap")
page("shaders","CLOUD RENDERING","Tune preparation, memory use and depth.",
  "+background +memory +depth +cull")
page("tests","CLOUD TESTS","Optional, higher risk changes. Use a test save. Some choices depend on ray steps.",
  "+gpu +half +stride +decay +contact +split +sun")
page("diagnostics","DIAGNOSTICS","Use Full for individual diagnostic channels.","@diagnostics")

pages.short={
  debrisRealism="LEAVES AND DEBRIS",lightningFrequency="FLASH RATE",npcLightning="CHARACTER STRIKES",
  transitionSpeed="TRANSITION SPEED",pauseMenuWeather="WEATHER ON PAUSE",nightSkyBrightness="NIGHT BRIGHTNESS",
  sunsetOptics="DAWN AND DUSK",locationSeasonBanner="AREA AND SEASON",windWalk="WIND PUSH",
  freezingFogBloom="ICE FOG BLOOM",screenEffects="SCREEN EFFECTS",indoors="INDOOR LIGHTING",
  surfaceWeatherAudio="GROUND SOUNDS",indoorAudio="INDOOR VOLUME",puddles="WET GROUND",
  waterWeatherDetail="WATER RESPONSE",rainAccumulation="RAIN BUILDUP",puddleGrowth="PUDDLE GROWTH",
  puddleSizeMix="PUDDLE SIZES",rainRippleDetail="RAIN RIPPLES",waterFreezing="FREEZING WATER",
  iceSurfaceDetail="ICE DETAIL",livingWorld="WORLD REACTIONS",surfaceTracks="FOOTPRINTS",
  weatherMaterials="SURFACE LOOK",weatherEncounters="ENCOUNTERS",followerChip="FOLLOWER DAMAGE",
  battleAnnouncements="WEATHER NOTICE",battleDamage="WEATHER DAMAGE",amplified="STRONGER WEATHER",
  backdrops="BACKGROUNDS",effectDistance="EFFECT DISTANCE",particleCap="PARTICLE LIMIT",
  visualProvenance="EFFECT OWNERS",weatherReplay="RECORD REPLAY",diagWorldEvents="DEBUG EVENTS",
  diagLivingWorld="DEBUG REACTIONS",
  celestialMotion="SUN AND MOON PATH",tornadoPickup="PICKUP CHANCE",
  clouds="SHOW CLOUDS",frontCloudRaySamples="CLOUD RAY STEPS",advancedCloudShapes="RARE SHAPES",
  frontStrength="FRONT REACH",mesoscale="LOCAL WEATHER",mesoscaleStrength="LOCAL STRENGTH",
  directorMode="AUTO CONTROL",allowSevere="SEVERE WEATHER",frontPrimalEvents555="PRIMAL EVENTS",
  directorIntensity="AUTO STRENGTH",directorWind="AUTO WIND",directorFog="AUTO FOG",
  directorLightning="AUTO LIGHTNING",directorTemperature="AUTO TEMPERATURE",directorEnvironment="AUTO ENVIRONMENT",
  frontAtmosDetails="AIR DETAIL",particleRealism="PARTICLE QUALITY",weatherRenderDistance="PARTICLE RANGE",
  godRays="SUN GLARE",celestialShafts="LIGHT SHAFTS",celestialRendering="SKY STYLE",
  weatherPreset="WEATHER PRESET",autoPerformance="AUTO TUNING",adaptiveSubsystems="ADAPT EFFECTS",
  textureDetail="TEXTURE DETAIL",reflectionDetail="REFLECTIONS",simulationDetail="SIMULATION DETAIL",
}
-- Preserve the full choice text in the saved-option decoder. The handheld
-- font lacks percent, plus, ampersand and bullet glyphs.
local compact={
  tornadoRealism={low="CLASSIC",medium="DYNAMIC",hyper="CINEMATIC"},
  autoPerformance={aggressive="FAVOR SPEED"},
  cinematicLook={normal="ORIGINAL"},
  celestialShafts={sunmoon="SUN AND MOON"},
  reflectionDetail={sky="SKY AND SUN/MOON"},
}
function pages.display(key,value,text)
  if key=="frontCloudRaySamples" then return value.." STEPS" end
  local short=compact[key]
  return short and short[value] or (text:gsub("%%"," PCT"))
end
return pages
