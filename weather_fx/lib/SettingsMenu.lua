local V = ...
local mod = V.mod
local Settings = V.require("Settings")

local Menu = { installed=false }
local ROOT_ID = "WeatherFXSettingsRoot"
local GROUP_PREFIX = "WeatherFXSettingsGroup_"

local function displayFor(row, value)
  value = value == nil and row.default or value
  if row and row.key=="quality" and value=="auto" then
    local ok,Q=pcall(V.require,"Quality")
    if ok and Q and Q.tier then local ok2,t=pcall(Q.tier); if ok2 and t then return "AUTO / "..tostring(t):upper() end end
  end
  -- FOLLOW QUALITY rows show their *effective* live value instead of looking
  -- permanently unchanged when the master preset moves. This makes the preset
  -- relationship obvious to players without destructively overwriting their
  -- advanced overrides.
  if row and value=="quality" then
    local ok,Q=pcall(V.require,"Quality")
    if ok and Q then
      if row.key=="textureDetail" and Q.textureScale then
        local ok2,v=pcall(Q.textureScale);if ok2 and tonumber(v) then return ("FOLLOW / %d%%"):format(math.floor(v*100+.5)) end
      elseif row.key=="reflectionDetail" and Q.reflectionMode then
        local ok2,v=pcall(Q.reflectionMode);if ok2 and v then return "FOLLOW / "..tostring(v):upper() end
      elseif row.key=="effectDistance" and Q.effectDistanceScale then
        local ok2,v=pcall(Q.effectDistanceScale);if ok2 and tonumber(v) then return ("FOLLOW / %d%%"):format(math.floor(v*100+.5)) end
      elseif row.key=="simulationDetail" and Q.simulationIntervalMultiplier then
        local ok2,v=pcall(Q.simulationIntervalMultiplier);if ok2 and tonumber(v) then return ("FOLLOW / %.2fX"):format(v) end
      end
    end
  end
  for _,c in ipairs(row.choices or {}) do
    if c[2] == value or tostring(c[2]) == tostring(value) then return tostring(c[1]) end
  end
  return tostring(value or "-"):upper()
end

local function choiceIndex(row, value)
  local choices=row.choices or {}
  for i,c in ipairs(choices) do
    if c[2]==value or tostring(c[2])==tostring(value) then return i end
  end
  return 1
end

-- Public mod.options currently has define/get but no guaranteed set(). The
-- engine save table is the documented backing store, so the custom in-game
-- submenu writes that same table and then dispatches the exact live-change path
-- Settings already uses. Older/forked hosts with options:set still use it.
local function persist(game,key,value)
  local wrote=false
  pcall(function()
    if mod.options and type(mod.options.set)=="function" then
      mod.options:set(key,value); wrote=true
    end
  end)
  pcall(function()
    local opts=game and game.save and game.save.options
    if not opts then
      local ok,G=pcall(require,"src.core.Game")
      opts=ok and G and G.save and G.save.options or nil
    end
    if opts then
      opts.modOptions=opts.modOptions or {}
      opts.modOptions[mod.id]=opts.modOptions[mod.id] or {}
      opts.modOptions[mod.id][key]=value
      wrote=true
    end
  end)
  pcall(function()
    -- Some custom screen hosts pass a lightweight UI/game facade whose `mods`
    -- field is absent even though src.core.Game owns the real loader. Mirror
    -- both objects when they differ. Otherwise the custom OPTIONS submenu can
    -- update the save/runtime value while Mod Manager's loader cache remains
    -- stale; merely opening Mod Manager then refreshes that cache and makes the
    -- setting appear to start working.
    local loaders={}
    if game and game.mods then loaders[#loaders+1]=game.mods end
    local okG,G=pcall(require,"src.core.Game")
    if okG and G and G.mods and G.mods~=(game and game.mods) then loaders[#loaders+1]=G.mods end
    for _,loader in ipairs(loaders) do
      loader.modOptions=loader.modOptions or {}
      loader.modOptions[mod.id]=loader.modOptions[mod.id] or {}
      loader.modOptions[mod.id][key]=value
      -- Current builds may keep the authoritative cache one level deeper on
      -- the loader object. Mirror both shapes so mod.options:get(), the manager
      -- page and this custom OPTIONS submenu cannot disagree until restart.
      if loader.loader then
        loader.loader.modOptions=loader.loader.modOptions or {}
        loader.loader.modOptions[mod.id]=loader.loader.modOptions[mod.id] or {}
        loader.loader.modOptions[mod.id][key]=value
      end
    end
  end)
  -- Update Weather FX synchronously. Then publish through the loader event bus
  -- when a host exposes it so other option observers see the same live change.
  Settings.handleOptionChanged({mod=mod.id,key=key,value=value,menu685=true})
  local mods=game and game.mods
  local outer=mods and mods.events
  local inner=mods and mods.loader and mods.loader.events
  Settings.publishMenuEdit686(outer,key,value)
  if inner~=outer then Settings.publishMenuEdit686(inner,key,value) end
  return wrote and Settings.get(key)==value
end

function Menu.applyOption(game,key,value)
  local row=Settings.row(key)
  if not row then return false,"unknown setting" end
  local found=false
  for _,c in ipairs(row.choices or {}) do if c[2]==value or tostring(c[2])==tostring(value) then found=true;value=c[2];break end end
  if not found then return false,"invalid value" end
  return persist(game,key,value)
end

local function inactiveReason(key)
  if key=="frontPrimalEvents555" and Settings.get("allowSevere")=="off" then return "SEVERE OFF" end
  if (key=="cloudHeight" or key=="cloudDensity" or key=="cloudBankStyle") and Settings.get("clouds")=="off" then return "3D CLOUDS OFF" end
  if key=="thunderVolume" and Settings.get("thunderAudio")=="off" then return "THUNDER AUDIO OFF" end
  if key=="weather2dLightning" and Settings.weatherStyle and Settings.weatherStyle()~="2d" then return "2D WEATHER ONLY" end
  if (key=="hemisphere" or key=="seasonMode") and Settings.get("seasons")=="off" then return "SEASONS OFF" end
  if (key=="frontStrength") and Settings.weatherStyle and Settings.weatherStyle()~="front3d" then return "3D FRONTS STYLE ONLY" end
  if (key=="mesoscaleStrength") and Settings.get("mesoscale")=="off" then return "LOCAL WEATHER OFF" end
  if (key=="tornadoPickup" or key=="tornadoRealism" or key=="tornadoDuration" or key=="tornadoFrequency" or key=="waterspouts") and Settings.get("tornado")=="off" then return "TORNADOES OFF" end
  if key:match("^diag") and Settings.debugHudMode and Settings.debugHudMode()~="full" then return "FULL DIAGNOSTICS ONLY" end
  if (key=="weatherRadar" or key=="weatherHistory" or key=="stormWarnings") and Settings.get("weatherForecast")=="off" then return "FORECAST OFF" end
  if (key=="pokemonReactions" or key=="npcWeatherReactions" or key=="surfaceTracks" or key=="seasonalAmbience" or key=="weatherMaterials") and Settings.get("livingWorld")=="off" then return "LIVING WORLD OFF" end
  if key=="adaptiveSubsystems" and Settings.get("quality")~="auto" then return "AUTO QUALITY ONLY" end
  if (key=="cinematicColor" or key=="cinematicLighting" or key=="cinematicContrast" or key=="cinematicVignette") and Settings.cinematicLookMode and Settings.cinematicLookMode()~="custom" then return "CUSTOM LOOK ONLY" end
  if key=="cinematicMovieSpeed" and Settings.cinematicMovieModeOn and not Settings.cinematicMovieModeOn() then return "MOVIE MODE OFF" end
  return nil
end

local function applyPreset(game,name)
  if name=="custom" then return true end
  local ok,P=pcall(V.require,"WeatherPresets");if not ok or not P or not P.apply then return false end
  local keepFronts=name=="performance" and Settings.frontStyleEnabled()
  local worked=P.apply(name,function(k,v)
    if keepFronts and (k=="weatherStyle" or k=="simulationDetail") then return end
    persist(game,k,v)
  end)
  return worked and true or false
end
Menu.applyPreset=applyPreset

local function applyRecommended(game)
  local profile=V.require("InstallProfile674")
  local ok,applied=pcall(profile.apply,game,Settings,true)
  return ok and applied==true
end

local function resetGroup(game,group)
  for _,key in ipairs(group.keys or {}) do
    local row=Settings.row(key)
    if row and row.default~=nil and (not Settings.optionVisibleForStyle or Settings.optionVisibleForStyle(row,Settings.weatherStyle())) then
      -- A page reset must not apply a whole profile to unrelated pages.
      persist(game,key,key=="weatherPreset" and "custom" or row.default)
    end
  end
  if group.id=="skytime" then
    local clock=V.peek and V.peek("TimeOfDay")
    if clock and clock.resumeCycle then clock.resumeCycle() end
  end
  if game and game.writeOptions then pcall(game.writeOptions,game) end
  return true
end

local function restoreRecommended(game)
  -- Restore the rest of the mod, then commit the same AUTO profile as
  -- USE RECOMMENDED. Avoid publishing dozens of transient trial switches.
  local covered={}
  for _,item in ipairs(Settings.recommendedFronts()) do covered[item[1]]=true end
  for _,row in ipairs(Settings.SCHEMA or {}) do
    if row.key and not covered[row.key] and row.default~=nil and not row.compatibility and not Settings.frontInternalOption(row.key) and row.key~="debugRain" and row.key~="weatherPreset" then persist(game,row.key,row.default) end
  end
  -- Explicit restore always reapplies REALISTIC, including when already selected.
  Settings._resettingPreset=true
  persist(game,"weatherPreset","realistic")
  Settings._resettingPreset=nil
  return applyPreset(game,"realistic") and applyRecommended(game)
end

local function stepRow(row,game,dir)
  if inactiveReason(row.key) then return false end
  local choices=row.choices or {}; if #choices==0 then return false end
  local cur=Settings.get(row.key)
  local i=choiceIndex(row,cur)
  dir=(dir and dir<0) and -1 or 1
  i=((i-1+dir)%#choices)+1
  local value=choices[i][2]
  if row.key=="weatherPreset" or row.key=="weatherReplay" then
    Settings._actionGame=game
    local ok,wrote=pcall(persist,game,row.key,value)
    Settings._actionGame=nil
    return ok and wrote
  end
  persist(game,row.key,value)
  if row.key~="debug" and row.key~="debugRain" and Settings.get("weatherPreset")~="custom" then
    -- A manual choice after applying a profile is CUSTOM; do not disguise it as
    -- the old preset while preserving every actual setting the player chose.
    persist(game,"weatherPreset","custom")
  end
  return true
end

local STYLE_ORDER=Settings.STYLE_ORDER or {"2d","3d","front3d"}
local STYLE_LABELS=Settings.STYLE_LABELS or { ["2d"]="2D WEATHER", ["3d"]="3D WEATHER", front3d="3D FRONTS" }

local function activeStyle()
  if Settings.weatherStyle then return Settings.weatherStyle() end
  return "front3d"
end

local function applyStyle(game,style)
  local valid=false;for _,v in ipairs(STYLE_ORDER) do if v==style then valid=true;break end end
  if not valid then return false end
  return persist(game,"weatherStyle",style)
end

local function stepStyle(game,dir)
  local cur=activeStyle(); local idx=1
  for i,v in ipairs(STYLE_ORDER) do if v==cur then idx=i break end end
  dir=(dir and dir<0) and -1 or 1
  idx=((idx-1+dir)%#STYLE_ORDER)+1
  return applyStyle(game,STYLE_ORDER[idx])
end

local function rowVisible(key)
  local style=activeStyle()
  if Settings.optionVisibleForStyle and not Settings.optionVisibleForStyle(Settings.row(key),style) then return false end
  -- 3D Fronts has no manual weather-family authority. ACTIVE WEATHER is
  -- removed at the root and TEST RAIN must also be absent from diagnostics: both
  -- are manual weather-forcing controls and the Director is the sole publisher.
  if style=="front3d" and (key=="debugRain" or (Settings.frontInternalOption and Settings.frontInternalOption(key))) then return false end
  -- Manual cloud-family controls are equally dormant while Fronts owns clouds.
  if style=="front3d" and (key=="cloudType" or key=="cloudBankStyle" or key=="directorClouds") then return false end
  if (key=="cloudHeight" or key=="cloudDensity" or key=="cloudBankStyle" or key=="cloudType") and Settings.get("clouds")=="off" then return false end
  if key=="thunderVolume" and Settings.get("thunderAudio")=="off" then return false end
  if (key=="hemisphere" or key=="seasonMode" or key=="seasonLength" or key=="seasonNotify") and Settings.get("seasons")=="off" then return false end
  if key=="mesoscaleStrength" and Settings.get("mesoscale")=="off" then return false end
  if (key=="tornadoPickup" or key=="tornadoRealism" or key=="tornadoDuration" or key=="tornadoFrequency" or key=="waterspouts") and Settings.get("tornado")=="off" then return false end
  if (key=="weatherRadar" or key=="weatherHistory" or key=="stormWarnings") and Settings.get("weatherForecast")=="off" then return false end
  if (key=="pokemonReactions" or key=="npcWeatherReactions" or key=="surfaceTracks" or key=="seasonalAmbience" or key=="weatherMaterials") and Settings.get("livingWorld")=="off" then return false end
  if key:match("^director") and key~="directorMode" and Settings.get("directorMode")~="custom" then return false end
  return true
end

-- Trial shortcuts use live option events. USE RECOMMENDED commits the
-- installation profile as one unit, including hidden manual overrides.
local frontPages=V.require("FrontsOptions670")
local function profileAction(id,label,help,selection,needsClouds)
  local armed,failed=false,false
  local function status()
    if activeStyle()~="front3d" then return "FRONTS ONLY" end
    if needsClouds and Settings.get("clouds")=="off" then return "CLOUDS OFF" end
    if id=="lean" and Settings.get("expS627")=="on" and Settings.get("expS624")=="on" then return "S627 ACTIVE" end
    if id=="breakup" and Settings.get("expEarlyCloudCull")=="on" then return "CULL BLOCKS" end
    if failed then return id=="minimum" and "UNAVAILABLE" or "SAVE FAILED" end
    if id=="recommended" then
      -- Fronts masks this legacy preview in Settings.get. Still offer a
      -- reset if the stored preview would return in plain 3D.
      local preview=Settings._runtimeValues and Settings._runtimeValues.cloudFamilyPreview
      if not preview then
        local ok,value=pcall(function() return mod.options:get("cloudFamilyPreview") end)
        if ok then preview=value end
      end
      local clock=V.peek and V.peek("TimeOfDay")
      if (preview and preview~="director") or (clock and clock.pin) then return armed and "A TO CONFIRM" or "APPLY" end
    end
    for _,v in ipairs(selection) do
      if Settings.get(v[1])~=v[2] then return armed and "A TO CONFIRM" or "APPLY" end
    end
    return "ACTIVE"
  end
  help="Press A twice to apply. Move to cancel. "..help
  return {id=mod.id..":enable:"..id,label=label,help=help,description=help,desc=help,
    value=status,disarm=function()armed=false;failed=false end,
    activate=function(game)
      failed=false
      local state=status()
      if state=="APPLY" then armed=true;return false end
      armed=false
      if state~="A TO CONFIRM" then return false end
      if id=="minimum" then
        failed=not Settings.restoreMinimum697(game)
        return not failed
      end
      if id=="recommended" then
        failed=not applyRecommended(game)
        return not failed
      end
      local changed={}
      for _,v in ipairs(selection) do
        local key,wanted=v[1],v[2]
        local old=Settings.get(key)
        if old~=wanted then
          changed[#changed+1]={key,old}
          if not persist(game,key,wanted) then
            for i=#changed,1,-1 do persist(game,changed[i][1],changed[i][2]) end
            failed=true
            return false
          end
        end
      end
      if game and game.writeOptions then pcall(game.writeOptions,game) end
      return true
    end}
end

local function enableTrialSet(id,label,help,ids)
  local X=Settings.experimentalRegistry
  local included,selection={},{}
  local function add(k)
    if not included[k] then
      included[k]=true
      selection[#selection+1]={k,"on"}
    end
  end
  for _,suffix in ipairs(ids) do
    local k="expS"..suffix
    for _,d in ipairs(X.byKey[k].baseNeeds) do add(d) end
    add(k)
  end
  return profileAction(id,label,help,selection,true)
end

local function frontIndex()
  local rows,defaults,off={},Settings.recommendedFronts(),{}
  for _,r in ipairs(Settings.experimentalRegistry.rows) do
    off[#off+1]={r.key,"off"}
  end
  off[#off+1]={"expEarlyCloudCull","off"}
  rows[1]=profileAction("recommended","USE RECOMMENDED",
    "Restore 3D Fronts, clouds, recommended trials and 32 ray steps. Set weather, strength, clock, seasons and quality to AUTO. The voxel clock can hold DAY or NIGHT. Clears manual weather and quality overrides.",defaults)
  for _,page in ipairs(frontPages) do
    local g=page
    local help=g.help.." The count shows selected settings. SELECT on a setting shows its ID and requirements."
    rows[#rows+1]={id=mod.id..":trials:"..g.id,label=g.label,help=help,description=help,desc=help,
      value=function()
        local n=0
        for _,k in ipairs(g.keys) do if Settings.get(k)=="on" then n=n+1 end end
        return n.."/"..#g.keys.." ON"
      end,
      activate=function(game)
        local ok,Screens=pcall(require,"src.ui.Screens")
        if ok and Screens and Screens.push then Screens.push(game,GROUP_PREFIX..g.id) end
      end}
  end
  rows[#rows+1]=profileAction("off","ALL TRIALS OFF",
    "For comparison only. Also disables background work and shader memory savings. To reduce load use RESTORE MINIMUM in Detail & Speed.",off)
  return rows
end

local function makeSettingRows(group)
  local rows={}
  if group.id=="experimental" and activeStyle()=="front3d" then return frontIndex() end
  if group.frontPage then
    if activeStyle()~="front3d" then return rows end
    if group.id=="fronts_split" then
      rows[1]=enableTrialSet("breakup","CLOUD SPLITS","Test bank separation, evaporation, separate motion and saved fragments with all prerequisites. Use a test save and keep Early Culling off.",{653,656,664})
    elseif group.id=="fronts_contact" then
      rows[1]=enableTrialSet("contact","TEST CONTACT","Enable the contact chain, transport, light and mixing for isolated pairs. Adds high detail cumulus. May cause stalls. Use a test save.",{"619Optics",620,623,627,628,659})
    elseif group.id=="fronts_quality" then
      -- Change material and view detail only. Preserve independent weather,
      -- clock, seed, renderer and contact choices. Never silently disable
      -- the fine source needed for an occupied shared grid.
      rows[1]=profileAction("lean","EFFICIENT 24",
        "24 viewing steps and standard source resolution. Keeps seeded edges and lighting as set. Turn off Occupied Grid first if it uses fine cumulus.",
        {{"frontCloudRaySamples","24"},{"expS625","off"},{"expS624","off"}},true)
      rows[2]=profileAction("cinematic","CINEMATIC 48",
        "48 viewing steps with fine cumulus, seeded edges and sheared layers. More generation time and memory. Keeps weather and lighting choices.",
        {{"expS658","on"},{"expS668","on"},{"expS671","on"},{"expS672Layers","on"},{"expS621","on"},
         {"expS624","on"},{"expS625","on"},{"frontCloudRaySamples","48"}},true)
      rows[3]=enableTrialSet("detail","FINE CLOUD DETAIL","Add high resolution and folded boundaries to cumulus. Extra CPU and memory use. This also enables Cumulus Relief.",{625})
      table.insert(rows,1,profileAction("minimum","RESTORE MINIMUM",
        "Return to the launch limits for this session. Uses POTATO, 12 steps, simple water and background jobs. Disables expensive trials. Keeps your saved preferences and current weather.",Settings.minimumChoices697()))
    end
  end
  if group.id=="legacy_info" then
    local function info(id,label,value,help)
      rows[#rows+1]={id=mod.id..":"..id,label=label,value=function() return value end,help=help,description=help,desc=help}
    end
    info("legacy-style","WEATHER RENDERING","WEATHER STYLE","Old PRESENT setting is retained for save migration. Change WEATHER STYLE on the main Weather FX menu.")
    info("legacy-fronts","WEATHER FRONTS","WEATHER STYLE","Old FRONTS toggle is replaced by WEATHER STYLE. 3D FRONTS owns the living regional simulation.")
    info("legacy-bank","CLOUD SHAPE","VOLUMETRIC","Old BLOCKY cloud shape is retained for save compatibility only. Both 3D styles use volumetric cloud presentation.")
    info("legacy-family","CLOUD TYPE","DIRECTOR","Manual cloud type is a dormant compatibility value. Cloud family comes from the living atmosphere and weather owner.")
    info("legacy-director","CLOUD AUTHORITY","DIRECTOR","Fronts always owns cloud geography; CUSTOM still controls other channels.")
    info("legacy-trials","OLDER FRONT TRIALS","BASELINE LOCKED","Earlier storm, bank and material switches used by the supported Fronts pipeline are locked to their retained values. Historical QA-only ablations are not safe player toggles.")
    return rows
  end
  for _,key in ipairs(group.keys or {}) do
    local row=Settings.row(key)
    if row and rowVisible(key) and row.choices and #row.choices>0 then
      local label,help=Settings.optionText(row,activeStyle()=="front3d")
      local trial=Settings.experimentalRegistry.byKey[key]
      if trial and group.short then
        local ids={}
        for _,need in ipairs(trial.needs) do ids[#ids+1]=need:sub(4):upper() end
        help=key:sub(4):upper().."  "..trial.label..". Default "..trial.default:upper()..". "..
          (#ids>0 and ("Needs "..table.concat(ids,", ")..". ") or "")..row.help
      end
      rows[#rows+1]={
        id=mod.id..":"..key,
        label=group.short and group.short[key] or label,
        help=help,description=help,desc=help,
        value=function()
          local why=inactiveReason(row.key)
          if why then
            if row.key=="cinematicColor" or row.key=="cinematicLighting" or row.key=="cinematicContrast" or row.key=="cinematicVignette" then return "CUSTOM ONLY" end
            if row.key=="cinematicMovieSpeed" then return "MOVIE OFF" end
            return "INACTIVE / "..why
          end
          if Settings.experimentalRegistry and (Settings.experimentalRegistry.byKey[row.key] or row.key=="expEarlyCloudCull") then
            return Settings.experimentalStatus(Settings,row.key)
          end
          return displayFor(row,Settings.get(row.key))
        end,
        step=function(game,dir) return stepRow(row,game,dir) end,
      }
    end
  end
  rows[#rows+1]={id=mod.id..":reset:"..tostring(group.id),label=group.frontPage and "RESET THIS PAGE" or "REVERT SUBMENU TO DEFAULT",value=function() return "RESET" end,
    help="Restores every setting in this submenu to its authored default without changing settings in other submenus.",
    description="Restore this submenu to defaults.",desc="Restore this submenu to defaults.",activate=function(game) return resetGroup(game,group) end}
  return rows
end

local function quickSettingRow(key)
  local rows=makeSettingRows({id="quick_"..tostring(key),keys={key}})
  -- Quick rows live on the root screen, so do not include the submenu RESET row.
  return rows[1]
end

local function drawHelp(screen)
  local row=screen.helpRow; if not row then return false end
  local okFont,Font=pcall(require,"src.render.Font")
  local okTB,TextBox=pcall(require,"src.render.TextBox")
  if not (okFont and Font and okTB and TextBox and love and love.graphics) then return false end
  love.graphics.setColor(1,1,1,1); love.graphics.rectangle("fill",0,0,160,144)
  Font.drawBox(0,1,20,3)
  love.graphics.setColor(0,0,0,1); Font.draw(tostring(row.label or "SETTING"),8,16)
  Font.drawBox(0,4,20,13)
  love.graphics.setColor(0,0,0,1)
  local pages=TextBox.paginate((row.help or "No description available."):gsub("\v","\n"),17)
  local pageCount=math.max(1,#pages); screen.helpPage=math.max(1,math.min(pageCount,screen.helpPage or 1))
  local lines=pages[screen.helpPage] or {}
  for i,line in ipairs(lines) do
    if i>10 then break end
    Font.draw(tostring(line),8,32+i*8)
  end
  local footer=(pageCount>1) and ("PAGE %d/%d  B:BACK"):format(screen.helpPage,pageCount) or "B:BACK"
  Font.draw(footer,8,132)
  return true
end

-- The Gen 1 OptionRows helper may be *loadable* on Crystal but is not an
-- authoritative Gen 2 screen dependency: the Gen2Compat layer reports an
-- error for the import. Render this mod-owned four-row panel using the shared
-- Font API on Gen 2, retaining the unmodified Gen 1 helper for Yellow.
local function gen2OptionRows()
  local visible=4
  local rows={}
  function rows.clampScroll(index,scroll,total,bottom)
    if bottom and index>=bottom then return math.max(0,total-visible)
    elseif index<=scroll then return math.max(0,index-1)
    elseif index>scroll+visible then return index-visible end
    return scroll
  end
  function rows.draw(game,items,index,scroll,footer,bottom)
    local okFont,Font=pcall(require,"src.render.Font")
    if not okFont or not Font or not love or not love.graphics then return end
    local G=love.graphics
    G.setColor(1,1,1,1);G.rectangle("fill",0,0,160,144)
    for slot=1,visible do
      local i=scroll+slot;local row=items[i];if not row then break end
      Font.drawBox(0,(slot-1)*4,20,4)
      G.setColor(0,0,0,1)
      local label=tostring(row.label or "")
      local value=row.value and tostring(row.value(game)) or ""
      local okMarquee,Marquee=pcall(require,"src.ui.Marquee")
      if okMarquee and Marquee then
        local key=tostring(row.id or row.label).."/"..value
        label=index==i and Marquee.scroll(label,17,key) or Marquee.clip(label,17)
        value=index==i and Marquee.scroll(value,16,key) or Marquee.clip(value,16)
      else
        label=label:sub(1,17);value=value:sub(1,16)
      end
      Font.draw(label,16,((slot-1)*4+1)*8)
      Font.draw(value,24,((slot-1)*4+2)*8)
      if index==i then Font.drawCode(0xED,8,((slot-1)*4+1)*8) end
    end
    if scroll+visible<#items then Font.drawCode(0xEE,144,128) end
    if footer then
      G.setColor(0,0,0,1)
      Font.draw(footer,16,136)
      if bottom and index==bottom then Font.drawCode(0xED,8,136) end
    end
    G.setColor(1,1,1,1)
  end
  return rows
end

local function screenObject(game,rows,isRoot,rowBuilder)
  local gen2=game and game.world and type(game.world.setMap)=="function"
  local OptionRows
  if gen2 then
    OptionRows=gen2OptionRows()
  else
    local okOR,helper=pcall(require,"src.ui.OptionRows")
    if not okOR or not helper then return nil end
    OptionRows=helper
  end
  local screen={game=game,rows=rows,index=1,scroll=0,isOpaque=true,helpRow=nil,helpPage=1,root=isRoot,rebuildRows=rowBuilder}
  function screen:sgbPalettes(g)
    local ok,P=pcall(require,"src.render.PaletteFX")
    if ok and P and P.wholeNamed then return P.wholeNamed(g.data,"MEWMON") end
  end
  function screen:update(dt)
    local input=self.game and self.game.input; if not input then return end
    if self.helpRow then
      if input:wasPressed("b") or input:wasPressed("a") or input:wasPressed("select") then self.helpRow=nil; self.helpPage=1; return end
      if input:wasPressed("left") then self.helpPage=math.max(1,(self.helpPage or 1)-1) end
      if input:wasPressed("right") then self.helpPage=(self.helpPage or 1)+1 end
      return
    end
    local cancel=#self.rows+1
    local focus=self.rows[self.index]
    if focus and focus.disarm and (input:wasPressed("up") or input:wasPressed("down") or
        input:wasPressed("left") or input:wasPressed("right") or input:wasPressed("select") or
        input:wasPressed("b") or input:wasPressed("start")) then focus.disarm() end
    if input:wasPressed("up") then self.index=self.index>1 and self.index-1 or cancel
    elseif input:wasPressed("down") then self.index=self.index<cancel and self.index+1 or 1
    elseif input:wasPressed("select") then
      local row=self.rows[self.index]; if row and row.help then self.helpRow=row; self.helpPage=1 end
    elseif input:wasPressed("left") or input:wasPressed("right") or input:wasPressed("a") then
      local row=self.rows[self.index]
      local changed
      if row and row.activate then
        if input:wasPressed("a") then changed=row.activate(self.game) end
      elseif row and row.step then
        local dir=input:wasPressed("left") and -1 or 1
        changed=row.step(self.game,dir)
        if changed and self.game.writeOptions then pcall(self.game.writeOptions,self.game) end
      elseif input:wasPressed("a") then self.game.stack:pop() end
      -- A reset can switch styles or hide dependent settings. Refresh the
      -- current screen just as a step does, keeping focus on the same row.
      if changed and self.rebuildRows then
        self.rows=self.rebuildRows(self.game) or self.rows
        cancel=#self.rows+1
        self.index=math.max(1,math.min(self.index,cancel))
        for i,item in ipairs(self.rows) do
          if item.id==row.id then self.index=i;break end
        end
        self.scroll=0
      end
    elseif input:wasPressed("b") or input:wasPressed("start") then self.game.stack:pop() end
    self.scroll=OptionRows.clampScroll(self.index,self.scroll or 0,#self.rows,cancel)
  end
  function screen:draw()
    if self.helpRow and drawHelp(self) then return end
    OptionRows.draw(self.game,self.rows,self.index,self.scroll or 0,self.root and "A:OPEN SEL:HELP" or "SEL:HELP B:BACK",#self.rows+1)
  end
  return screen
end

local function makeGroupScreen(group)
  return function(game)
    local function build() return makeSettingRows(group) end
    return screenObject(game,build(),false,build)
  end
end

local function styleGroups(style)
  if Settings.groupsForStyle then return Settings.groupsForStyle(style) end
  return Settings.GROUPS or {}
end

local function makeRootRows(game)
  local rows={}
  rows[#rows+1]={
    id=mod.id..":weather-style",label="WEATHER STYLE",
    help="Choose the Weather FX system you want to use. 2D WEATHER uses classic screen weather. 3D WEATHER uses world-space voxel weather. 3D WEATHER + FRONTS gives the Weather Director sole authority over active weather and cloud geography. Only settings for the selected style are shown below.",
    description="Choose 2D, 3D, or 3D weather with moving fronts.",desc="Choose 2D, 3D, or 3D weather with moving fronts.",
    value=function() return STYLE_LABELS[activeStyle()] or "3D WEATHER" end,
    step=function(g,dir) return stepStyle(g,dir) end,
  }
  -- Deliberately non-interactive visual divider. WEATHER STYLE is the master
  -- mode switch, so the dashed row makes the boundary between that authority
  -- and every dependent setting unambiguous without creating another option.
  rows[#rows+1]={
    id=mod.id..":weather-style-divider",label="----------",
    value=function() return "" end,
    help="Divider only. WEATHER STYLE above is the master setting for 2D WEATHER, 3D WEATHER, or 3D FRONTS.",
    description="Divider only.",desc="Divider only.",
    activate=function() return false end,
  }
  local style=activeStyle()
  local quick=Settings.ROOT_KEYS or {"weatherStyle","always","intensity","quality","performanceTarget"}
  for _,key in ipairs(quick) do
    -- ACTIVE WEATHER belongs to 2D/plain-3D. In front mode the Director is the
    -- weather selector; hiding the row also prevents a stale saved pin from
    -- looking like it should override regional fronts.
    if key~="weatherStyle" and not (style=="front3d" and key=="always") then
      local row=quickSettingRow(key); if row then rows[#rows+1]=row end
    end
  end
  for _,group in ipairs(styleGroups(style)) do
    local g=group
    rows[#rows+1]={
      id=mod.id..":style-group:"..style..":"..g.id,label=g.label,help=g.help or ("Open "..tostring(g.label).." settings."),description=g.help,desc=g.help,
      value=function() return "OPEN" end,
      activate=function(game2)
        local ok,Screens=pcall(require,"src.ui.Screens")
        if ok and Screens and Screens.push then Screens.push(game2,GROUP_PREFIX..g.id) end
      end,
    }
  end
  rows[#rows+1]={id=mod.id..":restore-recommended",label="RESTORE RECOMMENDED SETTINGS",value=function() return "RESET" end,
    help="Restore Weather FX defaults and 3D Fronts. AUTO controls weather, strength, seasons, time and graphics. The clock follows the voxel host, including fixed DAY or NIGHT, or runs a game cycle without it. Your host settings stay unchanged.",
    description="Restore the recommended Weather FX configuration.",desc="Restore the recommended Weather FX configuration.",activate=restoreRecommended}
  return rows
end

local function makeRootScreen(game)
  return screenObject(game,makeRootRows(game),true,makeRootRows)
end

function Menu.install()
  if Menu.installed then return true end
  if not (mod and mod.content and mod.content.screens and type(mod.content.screens.register)=="function") then return false end
  local ok=pcall(function()
    mod.content.screens:register(ROOT_ID,{new=makeRootScreen})
    -- Register every possible page once. The root only exposes pages relevant
    -- to the currently selected WEATHER STYLE.
    for _,group in ipairs(Settings.GROUPS or {}) do mod.content.screens:register(GROUP_PREFIX..group.id,{new=makeGroupScreen(group)}) end
    for _,group in ipairs(frontPages) do mod.content.screens:register(GROUP_PREFIX..group.id,{new=makeGroupScreen(group)}) end
  end)
  if not ok then return false end

  -- Route the Weather FX card in the normal mod manager to the grouped screen.
  pcall(function()
    if not (mod.events and type(mod.events.once)=="function") then return end
    mod.events:once("mods.loaded",function()
      local okM,ManagerState=pcall(require,"src.mods.ManagerState"); if not okM or not ManagerState then return end
      local routes=rawget(ManagerState,"__modOptionScreenRoutes")
      if not routes then
        routes={}; local openOptions=ManagerState.openOptions
        ManagerState.openOptions=function(self,manifest)
          local screenId=manifest and routes[manifest.id]
          if screenId then
            local okS,Screens=pcall(require,"src.ui.Screens")
            if okS and Screens and Screens.push then return Screens.push(self.game,screenId) end
          end
          return openOptions(self,manifest)
        end
        ManagerState.__modOptionScreenRoutes=routes
      end
      routes[mod.id]=ROOT_ID
    end)
  end)

  -- One discoverable opener in the game's OPTIONS menu. It is a submenu row,
  -- not fifty Weather FX rows, so the base OPTIONS screen stays clean.
  pcall(function()
    if not (mod.hooks and type(mod.hooks.wrap)=="function") then return end
    mod.hooks:wrap("ui.options.rows",function(next,game,rows)
      local out=next(game,rows); if type(out)~="table" then return out end
      for _,r in ipairs(out) do if r.id==mod.id..":settings" then return out end end
      local row={id=mod.id..":settings",label="WEATHER FX",value=function() return "SETTINGS" end,
        activate=function(g) local okS,Screens=pcall(require,"src.ui.Screens"); if okS and Screens and Screens.push then Screens.push(g,ROOT_ID) end end}
      if mod.ui and type(mod.ui.insertBefore)=="function" then return mod.ui.insertBefore(out,"MODS",row) end
      out[#out+1]=row; return out
    end)
  end)
  Menu.installed=true
  return true
end

Menu.ROOT_ID=ROOT_ID
Menu.activeStyle=activeStyle
Menu.applyStyle=applyStyle
Menu.makeRootRows=makeRootRows
Menu.frontPages=frontPages
Menu.makeSettingRows=makeSettingRows
Menu.restoreRecommended=restoreRecommended
return Menu
