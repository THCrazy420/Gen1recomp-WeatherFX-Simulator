-- Settings live in the host profile, independently of character progress.
-- Inspect raw buckets. The public getter supplies defaults even on a new install.
local V=...
local M={}
local marker="_recommended675"

local function restore(options,mods,loader,S)
  local saved={}
  local function read(owner)
    local bucket=owner.modOptions and owner.modOptions[V.mod.id]
    if type(bucket)=="table" then
      for k,v in pairs(bucket) do saved[k]=v end
    end
  end
  read(mods)
  if loader~=mods then read(loader) end
  read(options)
  local rung=options.pipelines and options.pipelines.weather
  if not next(saved) and rung==nil then return false end

  -- Keep missing keys on schema defaults. Leave every persisted record intact,
  -- including obsolete keys, non-string values and the old install marker.
  S._runtimeValues=saved
  S.beginFrame()
  if saved.weatherStyle~=nil then saved.weatherStyle=S.get("weatherStyle") end
  local pin
  if saved.always~=nil then
    pin=S.get("always")
  elseif tonumber(rung) then
    pin=S.weatherIdForLadderLevel(tonumber(rung))
  end
  -- Old releases had PRESENT and FRONTS instead of WEATHER STYLE. A manual
  -- weather (including OFF) must not disappear behind the new Director.
  if not saved.weatherStyle and pin and pin~="auto" and S.get("present")~="2d"
      and (pin~="cycle" or S.get("fronts")~="on") then
    saved.weatherStyle="3d"
  end
  S.beginFrame()
  pin=pin or S.get("always") or "auto"
  saved.always=pin
  S._runtimeAlways=pin
  S._lastMenuPin=pin
  S._menuPinDirty=false
  S._pendingLadderPin=nil
  -- A name survives insertion of new weather types into the numerical list.
  -- Resolve it before either the HUD or simulation sees the host's default OFF.
  S._pendingLadderLevel=S.frontStyleEnabled() and 1 or S.ladderLevelForWeather(pin)
  S._lastActionValue={weatherPreset=S.get("weatherPreset"),weatherReplay=S.get("weatherReplay")}
  return true
end

function M.reload(game,S)
  local options=game.save and game.save.options
  local mods=game.mods
  if not options or not mods then return end
  local loader=mods.loader or mods
  if loader.cartReport and loader.cartReport.enforced then return end
  restore(options,mods,loader,S)
end

function M.apply(game,S,explicit)
  local options=game.save and game.save.options
  local mods=game.mods
  local id=V.mod.id
  local canWrite=type(game.writeOptions)=="function"
  if not options or not mods then return false end
  local loader=mods.loader or mods
  if loader.cartReport and loader.cartReport.enforced then return false end
  local prior=options.modOptions and options.modOptions[id]
  if not explicit and (restore(options,mods,loader,S) or not canWrite) then return false end

  local choices=S.recommendedFronts()
  if not explicit then
    -- Seed the low-cost defaults once, so a real edit survives the next boot.
    local low={}
    for _,item in ipairs(S.minimumChoices697()) do low[item[1]]=item[2] end
    for _,item in ipairs(choices) do item[2]=low[item[1]] or item[2] end
  end
  local changed={}
  if explicit then
    for _,item in ipairs(choices) do changed[item[1]]=S.get(item[1])~=item[2] end
  end

  -- Stage the whole profile before committing. Per-row option events would
  -- initialize and tear down trial dependencies on a half-applied preset.
  local nextValues={}
  for k,v in pairs(prior or {}) do nextValues[k]=v end
  for _,item in ipairs(choices) do nextValues[item[1]]=item[2] end
  nextValues[marker]=true
  local oldRoot=options.modOptions
  options.modOptions=oldRoot or {}
  options.modOptions[id]=nextValues
  -- The engine's OPTIONS weather slider is a separate persisted selector.
  -- Stage its AUTO rung with the mod's RANDOM/auto and roll both back together.
  local oldPipelines=options.pipelines
  local oldLevel=oldPipelines and oldPipelines.weather
  options.pipelines=oldPipelines or {}
  options.pipelines.weather=1
  local ok,result=true,nil
  if canWrite then ok,result=pcall(game.writeOptions,game) end
  if not ok or result==false then
    if oldRoot then oldRoot[id]=prior end
    options.modOptions=oldRoot
    if oldPipelines then oldPipelines.weather=oldLevel end
    options.pipelines=oldPipelines
    error("Could not save Weather FX settings")
  end

  -- Only a successful, deliberate Recommended action ends minimum mode.
  if explicit and S.endFrontLaunch685 then S.endFrontLaunch685() end
  -- Preserve references held by open menus and the loader.
  if prior then
    for k,v in pairs(nextValues) do prior[k]=v end
    options.modOptions[id]=prior
  end

  -- The public options getter reads a different loader cache on 0.4.12.
  -- Keep both host shapes current, including legacy PRESENT / FRONTS users.
  local function mirror(owner)
    owner.modOptions=owner.modOptions or {}
    local bucket=owner.modOptions[id] or {}
    for _,item in ipairs(choices) do bucket[item[1]]=item[2] end
    bucket[marker]=true
    owner.modOptions[id]=bucket
  end
  mirror(mods)
  if loader~=mods then mirror(loader) end
  S._runtimeValues=S._runtimeValues or {}
  for _,item in ipairs(choices) do
    local key=item[1]
    if changed[key] then
      S._keyRevision[key]=(S._keyRevision[key] or 0)+1
    end
    S._runtimeValues[key]=item[2]
  end
  S._optionRevision=S._optionRevision+1
  S._runtimeAlways="auto"
  S._lastMenuPin="auto"
  S._pendingLadderLevel=1
  S._pendingLadderPin=nil
  S._menuPinDirty=false
  -- The host may already have activated the previous profile at game.ready.
  -- Update just this pipeline. The first weather tick retries if unavailable.
  local found,pipeline=pcall(require,"src.render.Pipelines")
  if found and pipeline and pipeline.level and pipeline.setLevel then
    pcall(function()
      if pipeline.level("weather")~=1 then pipeline.setLevel("weather",1) end
    end)
  end
  S.beginFrame()
  -- Do not load renderer or clock dependencies merely to reset them.
  if V.peek then
    local clock=V.peek("TimeOfDay")
    if clock and clock.resumeCycle then clock.resumeCycle() end
    local quality=V.peek("Quality")
    if quality and quality.reset then quality.reset() end
    S.experimentalRegistry.syncLoaded(S,V.peek)
  end
  return true
end
return M
