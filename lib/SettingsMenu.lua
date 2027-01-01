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
  if (key=="frontStrength") and Settings.weatherStyle and Settings.weatherStyle()~="front3d" then return "DYNAMIC FRONTS ONLY" end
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
local STYLE_LABELS=Settings.STYLE_LABELS or { ["2d"]="2D WEATHER", ["3d"]="STANDARD 3D", front3d="DYNAMIC FRONTS" }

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
  if style=="front3d" then
    if key=="frontPrimalEvents555" and inactiveReason(key) then return false end
    if key=="frontCloudRaySamples" or key=="advancedCloudShapes" then return Settings.get("clouds")~="off" end
    if key=="autoPerformance" then return Settings.get("quality")=="auto" end
    if key=="npcStrikeChance" and Settings.get("npcLightning")=="off" then return false end
    if key=="adaptiveSubsystems" or key=="performanceTarget" then
      return Settings.get("quality")=="auto" and Settings.get("autoPerformance")~="off"
    end
    if (key:match("^diag") or key:match("^cinematic")) and inactiveReason(key) then return false end
  end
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

local frontPages=V.require("FrontsOptions670")

local function link(page)
  return {id=mod.id..":style-group:front3d:"..page.id,label=page.label,
    help=page.help,description=page.help,desc=page.help,value=function() return "OPEN" end,
    activate=function(game)
      local ok,Screens=pcall(require,"src.ui.Screens")
      if ok and Screens and Screens.push then Screens.push(game,GROUP_PREFIX..page.id) end
    end}
end

-- Stage the whole edit in the save before broadcasting a single change.
-- The loader may retain a reference to the previous bucket. Don't break it.
local function commitChoices(game,choices)
  local opts=game and game.save and game.save.options
  local loader=game and game.mods and (game.mods.loader or game.mods)
  if not opts or (loader and loader.cartReport and loader.cartReport.enforced) then return false end
  local root=opts.modOptions
  local prior=root and root[mod.id]
  local staged,changed={},{}
  for key,v in pairs(prior or {}) do staged[key]=v end
  for _,item in ipairs(choices) do
    local key,value=item[1],item[2]
    if Settings.get(key)~=value or (Settings._minimum685 and Settings._minimum685[key]~=nil) then
      changed[#changed+1]=item
      staged[key]=value
    end
  end
  if #changed==0 then return true end
  opts.modOptions=root or {}
  opts.modOptions[mod.id]=staged
  local ok,result=true,nil
  if game.writeOptions then ok,result=pcall(game.writeOptions,game) end
  if not ok or result==false then
    if root then root[mod.id]=prior end
    opts.modOptions=root
    return false
  end
  if prior then
    for _,item in ipairs(changed) do prior[item[1]]=item[2] end
    root[mod.id]=prior
  end
  return Settings.applyTrialSelection721(function()
    local complete=true
    for _,item in ipairs(changed) do
      if not persist(game,item[1],item[2]) then complete=false end
    end
    return complete
  end)
end

local function confirmed(id,label,help,status,apply)
  local armed,failed
  local function disarm() armed=nil;failed=nil end
  local function value()
    if failed then return "SAVE FAILED" end
    if armed then return armed.prompt end
    return (status())
  end
  return {id=mod.id..":"..id,label=label,value=value,disarm=disarm,
    armOff=id:match("^bundle:") and function()
      local current=status()
      if current=="CUSTOM" or current=="PAUSED" then
        armed={target="off",prompt="A TO TURN OFF",manualOff=true,revision=Settings.optionRevision()}
      end
    end or nil,
    help=help,description=help,desc=help,
    activate=function(game)
      if activeStyle()~="front3d" then return false end
      failed=nil
      local _,target,prompt=status()
      if armed and armed.manualOff and armed.revision==Settings.optionRevision() then target="off" end
      if not target then disarm();return false end
      if not armed or armed.target~=target or armed.revision~=Settings.optionRevision() then
        armed={target=target,prompt=prompt or "A TO CONFIRM",revision=Settings.optionRevision()}
        return false
      end
      disarm()
      failed=not apply(game,target)
      return not failed
    end}
end

-- Always include the actual dependency closure, including the conditional
-- light path for the layered rain bank. Off changes only this control.
local function choicesFor(control,on)
  local out,seen,extra,names={},{},{},{}
  local function add(key)
    if seen[key] then return end
    seen[key]=true
    out[#out+1]={key,on and "on" or "off"}
    local other=frontPages.owner[key]
    if other~=control and not extra[other] and Settings.get(key)~="on" then
      extra[other]=true
      names[#names+1]=other.label
    end
  end
  for _,key in ipairs(control.keys) do
    local r=Settings.experimentalRegistry.byKey[key]
    if on and r then
      local lit=control.id=="rain" or Settings.get("expS598")=="on"
      for _,d in ipairs(lit and r.litNeeds or r.baseNeeds) do add(d) end
    end
    add(key)
  end
  return out,names
end

local function selected(key) return Settings.get(key)=="on" end
local function effective(key)
  return selected(key) and not Settings.experimentalRegistry.blocked(Settings,key)
end
local function paused(id)
  if id=="half" or id=="stride" then
    if selected("expS646") then
      -- Restoring compact shaders for this test can resume a dormant
      -- split registry, which disables both sampling variants.
      local nextState={}
      for _,item in ipairs(choicesFor(frontPages.controls[id],true)) do nextState[item[1]]=true end
      local split=true
      for _,k in ipairs(Settings.experimentalRegistry.byKey.expS646.baseNeeds) do
        if not nextState[k] and not selected(k) then split=false;break end
      end
      if split then return "SPLITS" end
    end
    local rays=tonumber(Settings.get("frontCloudRaySamples")) or 32
    if id=="half" and rays>=32 then return "12-24 ONLY" end
    if id=="stride" and rays<48 then return "48-128" end
  elseif id=="split" and selected("expEarlyCloudCull") then return "CULLING" end
end

local function bundleRow(control)
  local id=control.id
  if control.kind~="world" and not selected("clouds") then return end
  -- Preserve old A/B choices without offering a second, ineffective slider.
  if id=="sun" and selected("expS629") then return end
  if id=="drift" and effective("expS665") then return end
  if id=="cull" and not selected("expEarlyCloudCull") then return end
  local single=#control.keys==1 and control.keys[1]
  local hardware=single and Settings.experimentalRegistry.byKey[single]
  local specialized=hardware and (hardware.specialized or id=="gpu")
  local function count()
    local n=0
    for _,k in ipairs(control.keys) do if selected(k) then n=n+1 end end
    return n
  end
  if paused(id) and count()==0 and id~="split" then return end
  local function status()
    local n=count()
    local block=paused(id)
    if block then
      if n>0 then return "ON / "..block,"off","A TO TURN OFF" end
      return "CULLING ON"
    end
    if n==0 then return "OFF","on","A TO TURN ON" end
    if n<#control.keys then return "CUSTOM","on","A FOR FULL" end
    for _,k in ipairs(control.keys) do
      if not effective(k) then return "PAUSED","on","A TO RESTORE" end
    end
    if specialized then
      return Settings.experimentalStatus(Settings,single),"off","A TO TURN OFF"
    end
    return "ON","off","A TO TURN OFF"
  end
  local _,names=choicesFor(control,true)
  local help=control.help
  if specialized or id=="light" or id=="rain" or id=="wisps" then
    help=help.." Some details need Desktop Shaders on supported cards. Fallback keeps ordinary clouds on the standard path."
  end
  if id=="split" and selected("expEarlyCloudCull") then
    help="Turn off Early Culling in Performance, Cloud Rendering first. "..help
  end
  if #names>0 then help=help.." Enabling also uses "..table.concat(names,", ").."." end
  help=help.." Press A twice to confirm. Move to cancel."
  local state=status()
  if state=="CUSTOM" or state=="PAUSED" then
    help=help.." A enables the full effect. Press Left then A to turn it off."
  end
  local function apply(game,target)
    return commitChoices(game,choicesFor(control,target=="on"))
  end
  return confirmed("bundle:"..id,control.label,help,status,apply)
end

local function cinematic()
  -- A visual upgrade should never lower an existing 64/96/128-step choice.
  -- Use the full authored material and lighting chains, leaving optional
  -- device-specific shaders, mixing, splits and scene controls alone.
  local result={{"advancedCloudShapes","on"},{"rareSkyOptics","on"}}
  local seen={}
  for _,name in ipairs({"shape","banks","light","shadow","rain","wisps","fine","depth"}) do
    local choices=choicesFor(frontPages.controls[name],true)
    for _,item in ipairs(choices) do
      if not seen[item[1]] then result[#result+1]=item;seen[item[1]]=true end
    end
  end
  if Settings.get("frontAtmosDetails")~="high" then result[#result+1]={"frontAtmosDetails","high"} end
  if (tonumber(Settings.get("frontCloudRaySamples")) or 0)<48 then result[#result+1]={"frontCloudRaySamples","48"} end
  return result
end

local function action(id)
  local label,help,choices,apply
  if id=="cinematic" then
    if not selected("clouds") then return end
    label="CINEMATIC CLOUDS"
    help="Add sculpted clouds, wisps, rain banks, rare sky effects and sun and moon lighting. Enables compact shaders and terrain clipping. Uses at least 48 steps. Keeps higher steps. Selected tests may resume. May increase load time and memory."
    choices=cinematic()
  elseif id=="minimum" then
    label="MINIMUM SESSION"
    help="Temporarily use Potato, 12 steps and simple water. Keeps your saved settings. Restart to return to them."
    choices=Settings.minimumChoices697()
    apply=Settings.restoreMinimum697
  elseif id=="recommended" then
    label="RECOMMENDED"
    help="Reset the performance and Fronts profile to Auto and 32 steps. Restores weather, clock and seasons to Auto and clears manual weather overrides. Keeps other preferences."
    choices=Settings.recommendedFronts()
    apply=applyRecommended
  else
    assert(id=="restore",id)
    label="RESET WEATHER FX"
    help="Reset all Weather FX styles and preferences to the recommended setup, including sound and gameplay."
    apply=restoreRecommended
  end
  local function status()
    if id=="recommended" then
      local clock=V.peek and V.peek("TimeOfDay")
      local preview=Settings._runtimeValues and Settings._runtimeValues.cloudFamilyPreview
      if not preview then
        local ok,value=pcall(function()return mod.options:get("cloudFamilyPreview")end)
        if ok then preview=value end
      end
      if Settings._minimum685 or (clock and clock.pin) or (preview and preview~="director") then return "APPLY",true end
    end
    if not choices then return "RESET",true end
    for _,item in ipairs(choices) do
      if Settings.get(item[1])~=item[2] then return "APPLY",true end
    end
    return "ACTIVE"
  end
  return confirmed("enable:"..id,label,help.." Press A twice. Move to cancel.",status,
    apply or function(game) return commitChoices(game,choices) end)
end

local function settingRow(key,group)
  local row=Settings.row(key)
  if not row or not rowVisible(key) or not row.choices or #row.choices==0 then return end
  local label,help=Settings.optionText(row,activeStyle()=="front3d")
  if group.frontPage then
    label=frontPages.short[key] or label
    help=help:gsub("%%"," percent"):gsub("&","and"):gsub("%+"," plus "):gsub("•","-")
    if key=="frontCloudRaySamples" then
      help="Set near cloud detail from 12 to 128 steps. Distant clouds use fewer samples. Rain and storms have separate limits. At 12 or 24 steps you can test Half Size Light. At 48 or more you can test Shared Light."
    elseif key=="weatherRenderDistance" then
      help="Adjust the reach of falling particles such as snow. Regional rain and hail follow the storm footprint. Graphics quality can limit distant effects."
    elseif key=="godRays" then
      help="Show glare when looking into unobstructed sunlight. Light Shafts controls sun and moon rays through cloud gaps."
    end
  end
  return {
    id=mod.id..":"..key,label=label,help=help,description=help,desc=help,
    value=function()
      local why=inactiveReason(key)
      if why then
        if why=="CUSTOM LOOK ONLY" then return "CUSTOM ONLY" end
        if key=="cinematicMovieSpeed" then return "MOVIE OFF" end
        return "INACTIVE / "..why
      end
      local value=Settings.get(key)
      local text=displayFor(row,value)
      if group.frontPage then return frontPages.display(key,value,text) end
      return text
    end,
    step=function(game,dir) return stepRow(row,game,dir) end,
  }
end

local function frontItem(token,group)
  local op,name=token:sub(1,1),token:sub(2)
  if op=="+" then return bundleRow(assert(frontPages.controls[name],name)) end
  if op=="!" then return action(name) end
  if op==">" then
    if (name=="detail" or name=="shaders" or name=="tests") and not selected("clouds") then return end
    return link(assert(frontPages.byId[name],name))
  end
  return settingRow(token,group)
end

local function makeSettingRows(group)
  local rows={}
  if group.frontPage then
    if activeStyle()~="front3d" then return rows end
    for _,token in ipairs(group.items) do
      rows[#rows+1]=frontItem(token,group)
    end
    return rows
  end
  -- The original registry is still used by the flat option loader. Never
  -- expose the 84 raw switches through the old submenu route.
  if group.id=="experimental" then
    if activeStyle()=="front3d" then return makeSettingRows(frontPages.byId.advanced) end
    return rows
  end
  if group.id=="legacy_info" then
    local function info(id,label,value,help)
      rows[#rows+1]={id=mod.id..":"..id,label=label,value=function() return value end,help=help,description=help,desc=help}
    end
    info("legacy-style","WEATHER RENDERING","WEATHER STYLE","Old PRESENT setting is retained for save migration. Change WEATHER STYLE on the main Weather FX menu.")
    info("legacy-fronts","WEATHER FRONTS","WEATHER STYLE","Old FRONTS toggle is replaced by WEATHER STYLE. DYNAMIC FRONTS owns the living regional simulation.")
    info("legacy-bank","CLOUD SHAPE","VOLUMETRIC","Old BLOCKY cloud shape is retained for save compatibility only. Both 3D styles use volumetric cloud presentation.")
    info("legacy-family","CLOUD TYPE","DIRECTOR","Manual cloud type is a dormant compatibility value. Cloud family comes from the living atmosphere and weather owner.")
    info("legacy-director","CLOUD AUTHORITY","DIRECTOR","Fronts always owns cloud geography; CUSTOM still controls other channels.")
    info("legacy-trials","OLDER FRONT TRIALS","BASELINE LOCKED","Earlier storm, bank and material switches used by the supported Fronts pipeline are locked to their retained values. Historical QA-only ablations are not safe player toggles.")
    return rows
  end
  for _,key in ipairs(group.keys or {}) do
    rows[#rows+1]=settingRow(key,group)
  end
  rows[#rows+1]={id=mod.id..":reset:"..tostring(group.id),label="REVERT SUBMENU TO DEFAULT",value=function() return "RESET" end,
    help="Restores every setting in this submenu to its authored default without changing settings in other submenus.",
    description="Restore this submenu to defaults.",desc="Restore this submenu to defaults.",activate=function(game) return resetGroup(game,group) end}
  return rows
end

local function quickSettingRow(key)
  return settingRow(key,{})
end

local function helpPages(row,TextBox)
  if row._helpPages then return row._helpPages end
  local pages={}
  -- Yellow wraps long descriptions but only creates a new page at a
  -- form feed. Respect explicit breaks and split overflowing pages too.
  for _,lines in ipairs(TextBox.paginate((row.help or "No description available."):gsub("\v","\n"),17)) do
    for a=1,#lines,10 do
      local part={}
      for i=a,math.min(#lines,a+9) do part[#part+1]=lines[i] end
      pages[#pages+1]=part
    end
  end
  row._helpPages=pages
  return pages
end

local function drawHelp(screen)
  local row=screen.helpRow; if not row then return false end
  local okFont,Font=pcall(require,"src.render.Font")
  local okTB,TextBox=pcall(require,"src.render.TextBox")
  if not (okFont and Font and okTB and TextBox and love and love.graphics) then return false end
  love.graphics.setColor(1,1,1,1); love.graphics.rectangle("fill",0,0,160,144)
  Font.drawBox(0,1,20,3)
  love.graphics.setColor(0,0,0,1); Font.draw(tostring(row.label or "SETTING"):sub(1,18),8,16)
  Font.drawBox(0,4,20,13)
  love.graphics.setColor(0,0,0,1)
  local pages=helpPages(row,TextBox)
  local pageCount=math.max(1,#pages); screen.helpPage=math.max(1,math.min(pageCount,screen.helpPage or 1))
  local lines=pages[screen.helpPage] or {}
  for i,line in ipairs(lines) do
    if i>10 then break end
    Font.draw(tostring(line),8,32+i*8)
  end
  local footer=(pageCount>1) and ("L/R %d/%d  B:BACK"):format(screen.helpPage,pageCount) or "B:BACK"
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
  local screen={revision=Settings.optionRevision(),game=game,rows=rows,index=1,scroll=0,isOpaque=true,helpRow=nil,helpPage=1,root=isRoot,rebuildRows=rowBuilder}
  function screen:sgbPalettes(g)
    local ok,P=pcall(require,"src.render.PaletteFX")
    if ok and P and P.wholeNamed then return P.wholeNamed(g.data,"MEWMON") end
  end
  function screen:update(dt)
    -- A preset in a child page may switch styles or change visibility.
    -- Refresh on return and retain the cursor on the same control.
    local revision=Settings.optionRevision()
    if self.revision and self.revision~=revision and self.rebuildRows then
      local focus=self.rows[self.index]
      self.rows=self.rebuildRows(self.game) or self.rows
      self.index=math.min(self.index,#self.rows+1)
      for i,item in ipairs(self.rows) do
        if focus and item.id==focus.id then self.index=i;break end
      end
      self.scroll=OptionRows.clampScroll(self.index,self.scroll or 0,#self.rows,#self.rows+1)
    end
    self.revision=revision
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
        if input:wasPressed("a") then changed=row.activate(self.game)
        elseif input:wasPressed("left") and row.armOff then row.armOff() end
      elseif row and row.step then
        local dir=input:wasPressed("left") and -1 or 1
        changed=row.step(self.game,dir)
        if changed and self.game.writeOptions then pcall(self.game.writeOptions,self.game) end
      elseif input:wasPressed("a") then self.game.stack:pop() end
      -- A reset can switch styles or hide dependent settings. Refresh the
      -- current screen just as a step does, keeping focus on the same row.
      if changed and self.rebuildRows then
        self.rows=self.rebuildRows(self.game) or self.rows
        self.revision=Settings.optionRevision()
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
    local function build()
      -- The Classic preset changes the entire style from a nested page.
      -- Offer a way back, even on hosts that draw before the next update.
      if group.frontPage and activeStyle()~="front3d" then
        return {{id=mod.id..":return",label="STYLE CHANGED",value=function()return "B TO RETURN"end,
          help="Return to Weather FX for the active style."}}
      end
      return makeSettingRows(group)
    end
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
    help=Settings.row("weatherStyle").help,
    description="Choose 2D Weather, Standard 3D or Dynamic Fronts.",desc="Choose 2D Weather, Standard 3D or Dynamic Fronts.",
    value=function() return STYLE_LABELS[activeStyle()] or "STANDARD 3D" end,
    step=function(g,dir) return stepStyle(g,dir) end,
  }
  if activeStyle()=="front3d" then
    rows[#rows+1]=quickSettingRow("quality")
    for _,page in ipairs(frontPages.root) do rows[#rows+1]=link(page) end
    return rows
  end
  -- Deliberately non-interactive visual divider. WEATHER STYLE is the master
  -- mode switch, so the dashed row makes the boundary between that authority
  -- and every dependent setting unambiguous without creating another option.
  rows[#rows+1]={
    id=mod.id..":weather-style-divider",label="----------",
    value=function() return "" end,
    help="Divider only. WEATHER STYLE above is the master setting for 2D WEATHER, STANDARD 3D, or DYNAMIC FRONTS.",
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
    help="Restore Weather FX defaults and Dynamic Fronts. AUTO controls weather, strength, seasons, time and graphics. The clock follows the voxel host, including fixed DAY or NIGHT, or runs a game cycle without it. Your host settings stay unchanged.",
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
