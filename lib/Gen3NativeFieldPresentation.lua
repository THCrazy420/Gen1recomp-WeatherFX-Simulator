-- FireRed native-field VISUAL ownership. Game3 keeps every native weather
-- flag, script, map transition, battle mechanic and save byte authoritative.
-- Only a player's explicit Weather FX manual visual pin replaces Game3's
-- independently drawn field precipitation/fog pass. AUTO/OFF pass through.
-- The original FieldWeather.draw function remains available for restoration.
local V = ...
local Host = V.require('HostRuntime')
local Settings = V.require('Settings')
local State = V.require('WeatherState')
local Scene = V.require('Scene')
local Ownership = {}
local source, original, replacement
local skipped, passed = 0, 0

local function ownsVisual()
  if not Host.isGen3() then return false end
  local manual = Settings.manualWeatherSelected()
  if not manual or Settings.weatherDisabled() then return false end
  local sc = Scene.now
  -- Be fail-open until the weather state and outdoor game scene are confirmed;
  -- do not hide native weather on loading frames, in battles or indoors.
  if type(sc) ~= 'table' or sc.visible ~= 'world' or sc.outdoor ~= true then return false end
  if not (tonumber(State.level) and State.level > 0 and State.id == manual) then return false end
  return true
end

function Ownership.install()
  if not Host.isGen3() then return false end
  local ok, fw = pcall(require, 'src.core.game3.field_weather')
  if not ok or type(fw) ~= 'table' or type(fw.draw) ~= 'function' then return false end
  -- Do not overwrite a later wrapper by another mod; its next() may still
  -- call ours, and trying to rewrap it here would form a call cycle.
  if source == fw then return fw.draw == replacement end
  -- A new Game3 loader can swap the module during edition/bootstrap changes.
  if source and source.draw == replacement then source.draw = original end
  local downstream = fw.draw
  source, original = fw, downstream
  replacement = function(...)
    if ownsVisual() then
      skipped = skipped + 1
      return -- visual pass only; no Weather.apply, no particle/state reset
    end
    passed = passed + 1
    return downstream(...)
  end
  fw.draw = replacement
  return true
end

function Ownership.uninstall()
  if source and source.draw == replacement then source.draw = original end
  source, original, replacement = nil, nil, nil
end

function Ownership.diagnostics()
  return { suppressed = skipped, vanilla = passed, installed = source ~= nil and source.draw == replacement }
end

return Ownership
