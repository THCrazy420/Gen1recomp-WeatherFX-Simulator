-- Per-world presentation only. Physical time, owners, forecasts and save data
-- continue through entry. Movement between maps does not restart the sky.
local V=...
local M={serial=0,elapsed=0}
local hold,finish=3,6
local inFront,armed,presented,visible,held=false,false,false,false,false
local nextWarm,weight=0,1
local clock,untilClock,nextVariant,epoch=0,0,0,0
local host,gate
local revision,waterReady,waterAfter=nil,{},0
local function spread()
  untilClock=clock+3
end
function M.arm()
  M.serial=M.serial+1
  M.elapsed=0
  armed,presented,visible=true,false,false
  held,weight=inFront,inFront and 0 or 1
  nextWarm,nextVariant=.6,clock
  spread()
end
function M.active() return held end
function M.weight() return weight end

-- Count only frames that got as far as the outdoor renderer. A loading
-- card can keep rendering the world for many seconds during a reload.
function M.present()
  if not armed then return end
  local a=V.peek and V.peek('DramalessAtmos')
  local h=a and a._hostLib
  if h~=host then
    host,gate=h,nil
    if h and h.require then
      local ok,g=pcall(h.require,'VoxelTransitionGate')
      if ok then gate=g end
    end
  end
  if h and h.voxelCardShown then return end
  if gate and gate.status then
    local ok,s=pcall(gate.status)
    if ok and s and s.active then return end
  end
  presented=true
end
function M.update(c,options)
  if not c.front3d then
    inFront,held,armed,presented,weight=false,false,false,false,1
    untilClock,revision=clock,nil
    return
  end
  if not inFront and not armed then M.arm() end
  inFront=true
  local s=c.scene or {}
  local dt=math.min(.1,math.max(0,c.animDt or 0))
  local world=s.visible=='world' and s.outdoor and not s.pauseMenu and not c.animationPaused
  if options~=revision then
    revision=options
    waterAfter=clock+.25
    spread()
  end
  epoch=epoch+1
  if world then clock=clock+dt end
  if not armed then return end
  visible=world and (presented or not c.atmos3d) and dt>0
  presented=false
  if visible then M.elapsed=math.min(finish,M.elapsed+dt) end
  if M.elapsed>=finish-1e-8 then
    M.elapsed,held,armed,weight=finish,false,false,1
    return
  end
  local battle=s.visible=='battle'
  held=not battle and M.elapsed<hold-1e-8
  local t=math.max(0,(M.elapsed-hold)/(finish-hold))
  weight=battle and 1 or t*t*(3-2*t)
  if held then
    spread()
    nextVariant=clock+.05
  end
end
-- Small offsets keep cold surface, cloud, shadow and atmosphere programs
-- off one another's first frame. Delay is relative to the end of clear sky.
function M.ready(offset)
  return not armed or weight==1 or M.elapsed>=hold+offset-1e-8
end
function M.takeWarmSlot()
  if not (held and visible and M.elapsed>=nextWarm and M.elapsed<2.85) then return false end
  nextWarm=M.elapsed+.125
  return true
end

-- Share one cold-program allowance between families. Cache hits and
-- diagnostics do not use it. Avoid consuming wall time in loading/menu UI.
local last
-- Link and first driver submission can both block. Split them only
-- during the initial fade, while the original sky cards own coverage.
-- Use the update epoch, never the number of owners drawn in one frame.
local firstUse,raysStarted
function M.stage722()
  if armed and visible and not held and weight<.25 then return epoch end
end
function M.submit722(staged)
  if not (armed and visible and not held) then return true end
  if staged==epoch then return false end
  if last==epoch and weight<.25 then return false end
  last,firstUse,nextVariant=epoch,epoch,clock+.10
  return true
end
function M.raysReady722()
  if not M.ready(.47) then return false end
  if raysStarted~=M.serial and firstUse==epoch then return false end
  raysStarted=M.serial
  return true
end
function M.limited() return inFront and clock<untilClock end
function M.waterMode(mode)
  if mode=='simple' or not inFront or waterReady[mode] then return mode end
  if M.limited() then
    if clock<waterAfter or last==epoch or clock<nextVariant or
       (held and M.elapsed<.35) then return 'simple' end
    last,nextVariant=epoch,clock+.1
  end
  waterReady[mode]=true
  return mode
end
function M.allowVariant()
  -- A new cloud genus can arrive minutes into a session. Always serialize
  -- cold programs then too. Warm hits never enter this function.
  if not inFront then return true end
  if last==epoch or (M.limited() and clock<nextVariant) then return false end
  last,nextVariant=epoch,clock+.10
  return true
end
return M
