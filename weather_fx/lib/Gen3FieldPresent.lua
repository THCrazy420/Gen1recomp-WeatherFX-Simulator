-- FireRed Game3 post-frame weather presentation. The host has no registered
-- render_pipelines target, so render.hud sees the *finished* native field/UI.
-- A failed weather or popup primitive must never leak its graphics transform,
-- clipping, shader or blend mode into the next native frame. Gen1/Gen2 do not
-- load this module.
local Present = {}

local function isolated(fn)
  local g = love and love.graphics
  if not g then return false end
  -- Push a complete snapshot, not just transform. Draw.frame's own scissor
  -- restoration is insufficient if a wrapped LÖVE primitive throws.
  g.push('all')
  local ok, result = pcall(fn)
  -- Restore even on errors. Propagate afterwards to the existing protected
  -- render.hud call so the host still logs the failure normally.
  local restored, popError = pcall(g.pop)
  if not restored then error(popError, 0) end
  if not ok then error(result, 0) end
  return result
end

function Present.draw(vp, weatherPass)
  if type(vp) ~= 'table' or type(weatherPass) ~= 'function' then return false end
  local x, y, w, h = tonumber(vp.x), tonumber(vp.y), tonumber(vp.w), tonumber(vp.h)
  if not (x and y and w and h and w > 0 and h > 0) then return false end
  local drew = isolated(weatherPass)
  if not drew then return false end

  -- Original map-name UI is already painted by the native host. Weather FX
  -- redraws ONLY that active popup above its final weather overlay. Never
  -- re-enter a popup under the weather graphics state or copy the whole HUD.
  local okPopup, Popup = pcall(require, 'src.ui.game3.map_name_popup')
  if not okPopup or type(Popup) ~= 'table' or type(Popup.isActive) ~= 'function'
      or type(Popup.draw) ~= 'function' then return true end
  local okActive, active = pcall(Popup.isActive)
  if not okActive or not active then return true end
  isolated(function()
    local g = love.graphics
    g.origin()
    g.translate(x, y)
    g.scale(w / 240, h / 160)
    Popup.draw()
  end)
  return true
end

return Present
