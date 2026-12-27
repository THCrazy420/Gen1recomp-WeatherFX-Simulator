-- Regional dry air and rare intensification of existing 3D Fronts spells.
local V=...
local Config=V.require("Config")
local Settings=V.require("Settings")
local Types=V.require("Types")
local M={}
local dry={MIST=true,FOG=true,SUNNY=true,HEATWAVE=true,HARSH_SUN=true}
function M.dryAir(id)
  if dry[id] and Config.weatherEnabled(id) then return id end
end
function M.allowed(id)
  return Settings.get("frontPrimalEvents555")=="on"
    and Settings.frontStyleEnabled() and Settings.allowSevereWeather()
    and Config.weatherEnabled(id)
end

local lineage={
  SUNNY="HARSH_SUN",HEATWAVE="HARSH_SUN",
  RAIN_HEAVY="HEAVY_RAIN",STORM="HEAVY_RAIN",
  GALE="STRONG_WINDS",BRAWL_WIND="STRONG_WINDS",
}
function M.evolution(previous,forecast,sunForbidden)
  local id=lineage[previous]
  if not id or lineage[forecast]~=id or not M.allowed(id) then return nil end
  if Types.get(id).sunny and sunForbidden and sunForbidden() then return nil end
  local seasons=V.require("Seasons")
  if seasons.multiplier(Types.get(id))<=0 then return nil end
  -- One trial at the boundary between two compatible spells. Repeated draws,
  -- walking, and the number of visible cells never supply another chance.
  local roll=love and love.math and love.math.random or math.random
  if roll()<.10 then return id end
end
return M
