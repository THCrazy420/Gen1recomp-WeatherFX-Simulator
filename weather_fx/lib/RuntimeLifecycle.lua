-- Weather FX runtime lifecycle bridge.
--
-- Gen1Recomp 0.3.20 dev hot reload replaces the Loader (and therefore the
-- mod-owned hook/event buses) before it flushes renderer assets. A mod's old
-- render-pipeline invalidate callback is consequently no longer reachable by
-- the time the flush happens. Keep one process-wide, feature-detected bridge
-- on the engine Assets singleton so the *old* Weather FX instance can retire
-- its resources before a replacement is installed, and so removal/failed
-- reload still gets a final asset-flush cleanup.
--
-- The `current` callback is a WEAK value. The engine bridge therefore never
-- pins an obsolete mod namespace after its Loader has gone away.
local V=...
local Lifecycle={}
local KEY="_weatherFxRuntimeLifecycleBridgeV1"
local cachedBridge=false
local Runtime=nil
local liveGame=nil
do local ok,r=pcall(require,"src.mods.Runtime");if ok and type(r)=="table" then Runtime=r end end

local function bridge()
  if cachedBridge~=false then return cachedBridge or nil end
  local ok,Assets=pcall(require,"src.render.Assets")
  if not ok or type(Assets)~="table" then cachedBridge=nil;return nil end
  local b=rawget(Assets,KEY)
  if type(b)~="table" then
    b=setmetatable({registered=false},{__mode="v"})
    rawset(Assets,KEY,b)
  end
  if not b.registered and type(Assets.register)=="function" then
    b.registered=true
    Assets.register(function()
      local fn=b.current
      if type(fn)=="function" then pcall(fn,"assets.invalidate") end
    end)
  end
  cachedBridge=b
  return b
end

local function ownerLive()
  -- The live Game object is the strongest identity oracle. A failed hot reload
  -- can replace Game.mods before Loader:load reaches Runtime.install, leaving
  -- Runtime temporarily pointed at the OLD event/hook buses. Comparing the
  -- currently published Weather FX export therefore catches both successful
  -- replacement and this failed-reload half-state.
  if liveGame and liveGame.mods then
    local exports=liveGame.mods.exports
    local wx=type(exports)=="table" and exports.weather_fx or nil
    if not (wx and wx.lib==V) then return false end
  end
  -- On current hosts Weather FX always subscribes game.ready after load. When
  -- a failed hot reload replaces Runtime with a new empty Loader while stale
  -- merged pipeline records remain in Data, this owner probe flips false and
  -- those stale callbacks can no longer update/draw/reacquire resources.
  if not (Runtime and Runtime.events and Runtime.events.listeners) then return true end
  local list=Runtime.events.listeners["game.ready"]
  if type(list)~="table" then return false end
  local id=(V and V.mod and V.mod.id) or "weather_fx"
  for i=1,#list do if list[i] and list[i].owner==id then return true end end
  return false
end

function Lifecycle.bindGame(game)
  if game~=nil then liveGame=game end
  return liveGame~=nil
end

function Lifecycle.retirePrevious()
  local b=bridge()
  if not b then return false,"assets-unavailable" end
  local previous=b.current
  if type(previous)~="function" then return true,"none" end
  -- Remove the bridge reference before invoking user code so a nested flush
  -- cannot recursively call the same teardown.
  b.current=nil
  local ok,err=pcall(previous,"runtime-replaced")
  if not ok then return false,err end
  return true,"retired"
end

function Lifecycle.bind(fn)
  if type(fn)~="function" then return false,"cleanup-required" end
  local b=bridge()
  if not b then return false,"assets-unavailable" end
  b.current=fn
  return true
end

function Lifecycle.isCurrent(fn)
  local b=bridge()
  if not b or b.current~=fn then return false end
  return ownerLive()
end

function Lifecycle.unbind(fn)
  local b=bridge()
  if not b then return false end
  if fn==nil or b.current==fn then b.current=nil; return true end
  return false
end

function Lifecycle.snapshot(fn)
  local b=bridge()
  return {available=b~=nil,registered=b and b.registered==true or false,
    bound=b and type(b.current)=="function" or false,current=fn and Lifecycle.isCurrent(fn) or nil}
end

return Lifecycle
