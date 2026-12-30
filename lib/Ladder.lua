-- TEST RAIN needs a live pipeline when the saved weather is OFF. Its temporary
-- rung must never be mirrored to ACTIVE WEATHER or saved with unrelated options.
local V = ...
local Settings = V.require("Settings")
local WeatherState = V.require("WeatherState")

local Ladder = {}

Ladder.PIPELINE = "weather"

-- The rung debug rain parks on.  Resolved from the catalogue rather than
-- hardcoded, so adding a weather type ahead of RAIN_HEAVY in Types.PINNED
-- cannot silently point this at the wrong sky.
-- Resolved from the ladder itself rather than from an offset into
-- Types.PINNED: the automatic rungs ahead of the pinned list have changed
-- twice now (AUTO, then AUTO+CYCLE), and an arithmetic offset silently
-- pointed at the wrong sky each time.  Searching the built ladder cannot
-- drift.
Ladder.DEBUG_RUNG = 1                                        -- AUTO, if not found
for i, id in ipairs(WeatherState.LEVEL_IDS) do
  if id == "RAIN_HEAVY" then Ladder.DEBUG_RUNG = i - 1 end
end

function Ladder.enforce(P, wantDebugRain)
  if not P or type(P.level) ~= "function" or type(P.setLevel) ~= "function" then return nil end
  local current = P.level(Ladder.PIPELINE) or 0
  if current ~= Settings._previewRainLevel then Settings._previewRainLevel=nil end
  if wantDebugRain and current <= 0 then
    P.setLevel(Ladder.PIPELINE, Ladder.DEBUG_RUNG)
    Settings._previewRainLevel=Ladder.DEBUG_RUNG
    return Ladder.DEBUG_RUNG
  end
  if not wantDebugRain and Settings._previewRainLevel then
    Settings._previewRainLevel=nil
    P.setLevel(Ladder.PIPELINE, 0)
    return 0
  end
  return current
end

function Ladder.raisedByUs()
  return Settings._previewRainLevel~=nil
end

function Ladder.reset()
  Settings._previewRainLevel=nil
end

return Ladder
