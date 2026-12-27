-- FireRed Gen3 native battle WEATHER FX presentation adapter.
-- No battle writes; the Gen3 engine alone owns turns, modifiers and ability suppression.
-- Gen3 has no battle.overlay or render_pipelines target in v0.2.64. The caller
-- draws here in the final render.hud hook over the native Display.fit rectangle.
local V = ...
local Visual = { kind=nil, opacity=0, elapsed=0, active=false, particles=0 }
local batch = {}
local owner = nil

-- Coordinates are native Game3 Display.W/H (240x160). Reserve both HP panels,
-- the entire bottom command/message region, and all pixels outside the field.
-- This is conservative by design: never rain over battle text or move choices.
Visual.FIELD = {
  { x=116, y=4,   w=124, h=36 },
  { x=0,   y=40,  w=240, h=23 },
  { x=0,   y=63,  w=125, h=46 },
}

local function nativeBattle()
  local ok, battle = pcall(require, 'src.core.game3.battle.init')
  if not ok or type(battle) ~= 'table' or not battle.isActive or not battle.getState
      or not battle.isActive() then return nil end
  local state = battle.getState()
  if type(state) ~= 'table' then return nil end
  return battle, state
end

local function nativeKind(battle, state)
  local ok, rules = pcall(require, 'src.core.game3.battle.rules')
  if not ok or type(rules) ~= 'table' or not rules.weather
      or type(rules.weather.effective) ~= 'function' then return nil end
  -- No direct state.weather fallback: native Cloud Nine / Air Lock must also
  -- suppress weather *visuals* when the game suppresses its effective weather.
  local good, kind = pcall(rules.weather.effective, state, battle._adapter)
  if not good then return nil end
  if kind == 'RAIN' or kind == 'SUN' or kind == 'SAND' or kind == 'HAIL' then
    return kind
  end
  return nil
end

local function allowed()
  local settings = V.require('Settings')
  local config = V.require('Config')
  if not settings or not settings.battleAnimOn or not settings.battleAnimOn() then return false end
  if not config or not config.visual or not config.visual('battleWeather') then return false end
  return true
end

function Visual.reset()
  owner, Visual.kind, Visual.opacity, Visual.active = nil, nil, 0, false
  Visual.elapsed, Visual.particles = 0, 0
end

function Visual.sample()
  local battle, state = nativeBattle()
  if not battle or not allowed() then
    Visual.reset()
    return nil
  end
  if owner ~= state then
    owner = state
    Visual.elapsed, Visual.opacity = 0, 0
  end
  Visual.kind = nativeKind(battle, state)
  Visual.active = true
  if not Visual.kind then Visual.opacity = 0 end
  return Visual.kind
end

function Visual.tick(dt)
  local kind = Visual.sample()
  if not kind then return end
  dt = math.min(0.1, math.max(0, tonumber(dt) or 1/60))
  Visual.elapsed = Visual.elapsed + dt
  Visual.opacity = math.min(1, Visual.opacity + dt * 3)
end

local function seededParticles()
  if #batch > 0 then return end
  -- Fixed jitter schedule instead of RNG: no extra host RNG consumption or
  -- nondeterminism inside a battle whose turn logic may be replayed/saved.
  for i=1,56 do
    batch[i] = {
      x = (i*67 % 266)-13,
      y = (i*41 % 172)-10,
      v = 0.78 + (i % 7)*0.07,
      len = 1.5 + (i % 5)*0.45,
    }
  end
end

local function fieldDraw(kind, opacity, elapsed, intensity)
  local g = love.graphics
  if kind == 'SUN' then
    g.setColor(1,0.88,0.50,math.min(0.11,opacity*0.10*intensity))
    g.rectangle('fill',0,0,240,109)
    return 0
  end
  local n = math.floor((kind == 'RAIN' and 54 or kind == 'HAIL' and 49 or 48)
      * math.min(1,intensity) * opacity)
  if n < 1 then return 0 end
  seededParticles()
  if kind == 'RAIN' then g.setColor(0.79,0.88,1.0,0.58*opacity)
  elseif kind == 'HAIL' then g.setColor(0.65,0.82,1.0,0.86*opacity)
  else g.setColor(0.83,0.62,0.35,0.72*opacity) end
  local count = 0
  for i=1,math.min(n,#batch) do
    local p=batch[i]
    local speed = kind=='HAIL' and 104 or kind=='RAIN' and 140 or 65
    local vx = kind=='SAND' and 112 or -35
    local x = (p.x + elapsed * vx * p.v) % 266 - 13
    local y = (p.y + elapsed * speed * p.v) % 172 - 10
    if kind == 'RAIN' then
      g.line(x,y,x+2.2*p.len,y-3.8*p.len)
    elseif kind == 'HAIL' then
      g.rectangle('fill',x,y,1.7,1.9)
    else
      g.line(x,y,x+2.9*p.len,y-0.5*p.len)
    end
    count=count+1
  end
  return count
end

function Visual.draw(viewport, game)
  -- Always sample again at draw time: a move can set weather after input.step.
  local kind = Visual.sample()
  if not kind or not Visual.active or not game or game.phase ~= 'field'
      or type(viewport) ~= 'table' or not (love and love.graphics) then return false end
  local okStack, stack = pcall(require,'src.ui.game3.stack')
  if okStack and stack and stack.busy and stack.busy() then return false end
  local x,y,w,h = tonumber(viewport.gameX),tonumber(viewport.gameY),
      tonumber(viewport.gameWidth),tonumber(viewport.gameHeight)
  if not (x and y and w and h and w>0 and h>0) then return false end
  local settings=V.require('Settings')
  local intensity=math.max(0,math.min(1,tonumber(settings.battleScale()) or 0))
  if intensity<=0 then return false end
  local g=love.graphics
  g.push('all')
  -- Scissor coordinates are in WINDOW units even while transformed.
  -- Existing host scissor is preserved by push/pop (render.hud also fences us).
  local total=0
  -- A failing graphics primitive (including another mod's LÖVE wrapper) must
  -- never strand a Game3 scissor/transform over the HP bars or next frame.
  -- Guard the full drawing scope, INCLUDING origin/transform setup. Restore
  -- the exact pre-weather state before bubbling the error to render.hud.
  local drawn, drawError = pcall(function()
    g.origin()
    g.translate(x,y)
    g.scale(w/240,h/160)
    for i=1,#Visual.FIELD do
      local f=Visual.FIELD[i]
      g.setScissor(x+f.x*w/240,y+f.y*h/160,f.w*w/240,f.h*h/160)
      total=total+fieldDraw(kind,Visual.opacity,Visual.elapsed,intensity)
    end
  end)
  g.pop()
  if not drawn then
    Visual.particles=0
    error(drawError, 0)
  end
  Visual.particles=total
  return true
end

return Visual
