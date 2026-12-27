-- Physical near-shell rain in the first-person view of a spatial storm.
-- The caller supplies the same live velocity and row-major VP matrix used
-- to submit the drop. These limits never feed back into the particle pool.
local V = ...
local Cells = V.require("StormCells")
local State = V.require("WeatherState")
local Settings = V.require("Settings")
local min, max, sqrt = math.min, math.max, math.sqrt
local M = {}

function M.focalScale(vp, weather)
  if (weather ~= "STORM" and weather ~= "DRAGONSTORM")
    or State.pinnedBy ~= "front_physical" or State._wasIndoors
    or State._frontLocalWeather ~= weather or State._cellWeather ~= weather
    or Settings.get("stormAppearance550") ~= "on" or Settings.get("fronts") == "off"
    or not Settings.frontStyleEnabled() or not Settings.allowSevereWeather() then return nil end
  local q = Cells.peek()
  if not q or not q.worldOwned or not q.sourceKey or q.weather ~= weather
    or (q.precip or 0) <= .008 then return nil end
  if type(vp) ~= "table" then return nil end
  for i=1,16 do
    if type(vp[i]) ~= "number" then return nil end
  end
  -- The desktop/handheld hosts publish the world-to-clip row-major matrix.
  -- Orthographic views have no perspective enlargement.
  local forward = vp[13]^2 + vp[14]^2 + vp[15]^2
  local focal = sqrt(vp[5]^2 + vp[6]^2 + vp[7]^2)
  if forward > .000001 and focal > .0001 then return focal end
end

function M.dimensions(vp, focal, x, y, z, distance, speed, length, halfWidth, alpha)
  if distance >= 96 then return length, halfWidth, alpha end
  local depth = max(0, vp[13]*x + vp[14]*y + vp[15]*z + vp[16])
  local unitsPerHalfView = depth / focal
  -- At 480 rows the full-detail limits subtend about 30 rows in length
  -- and two pixels in width in the central field. The directional projection
  -- of the falling velocity still controls the actual footprint.
  local nearLength = min(length, speed/96, .125*unitsPerHalfView)
  local nearHalfWidth = min(halfWidth, .004*unitsPerHalfView)
  -- Return continuously to the authored middle-distance streak. No change
  -- of population or of the procedural field which fills the larger volume.
  local t = max(0, (distance-48)/48)
  t = t*t*(3-2*t)
  local nearAlpha = min(1, depth/4)
  nearAlpha = nearAlpha*nearAlpha*(3-2*nearAlpha)
  return nearLength + (length-nearLength)*t,
         nearHalfWidth + (halfWidth-nearHalfWidth)*t,
         alpha * (nearAlpha + (1-nearAlpha)*t)
end

return M
