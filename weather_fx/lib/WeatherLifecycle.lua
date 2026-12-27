local V = ...

-- WeatherLifecycle
-- ----------------
-- One physical lifecycle shared by clouds, wind, pressure, precipitation,
-- lightning and the clearing aftermath.  WeatherState/SynopticTransition keep
-- authority over WHAT the weather is; this module names WHERE the incident is
-- in its life and publishes smooth envelopes that every presentation system
-- can consume without inventing its own thresholds.
local L = {}
local STAGES={"formation","approach","arrival","mature","weakening","clearing"}
local state={stage="mature",stageIndex=4,u=1,incidentU=1,serial=0,age=0,
  formation=0,approach=0,arrival=0,mature=1,weakening=0,clearing=0,
  cloud=1,wind=1,pressure=1,precip=1,convection=1,aftermath=0,
  from="CLEAR",to="CLEAR",kind="none"}
local lastTransitionSerial=-1

local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end return v end
local function smooth(v) v=clamp(v,0,1);return v*v*(3-2*v) end
local function span(u,a,b)
  if u<=a then return 0 elseif u>=b then return 1 end
  return smooth((u-a)/(b-a))
end
local function pulse(u,a,b,c,d)
  return span(u,a,b)*(1-span(u,c,d))
end
local function pickStage(u,kind)
  if kind=="clearing" or kind=="weaken" then
    if u<.30 then return "weakening",5,span(u,0,.30) end
    return "clearing",6,span(u,.30,1)
  end
  if u<.14 then return "formation",1,span(u,0,.14) end
  if u<.33 then return "approach",2,span(u,.14,.33) end
  if u<.52 then return "arrival",3,span(u,.33,.52) end
  if u<.82 then return "mature",4,span(u,.52,.82) end
  if u<.94 then return "weakening",5,span(u,.82,.94) end
  return "clearing",6,span(u,.94,1)
end

function L.update(dt)
  dt=math.max(0,tonumber(dt) or 0);state.age=state.age+dt
  local ok,T=pcall(V.require,"SynopticTransition")
  local tr=ok and T and T.peek and T.peek() or nil
  if type(tr)~="table" or tr.active~=true then
    -- Stable spells are mature. A short aftermath envelope is intentionally
    -- left to EnvironmentSurface/Hydrology; this module never erases memory.
    state.stage,state.stageIndex,state.u="mature",4,1
    state.incidentU=1;state.formation,state.approach,state.arrival=0,0,0
    state.mature,state.weakening,state.clearing=1,0,0
    state.cloud,state.wind,state.pressure,state.precip,state.convection=1,1,1,1,1
    state.aftermath=math.max(0,(state.aftermath or 0)-dt/45)
    return state
  end
  local serial=tonumber(tr.serial) or 0
  if serial~=lastTransitionSerial then
    lastTransitionSerial=serial;state.serial=serial;state.age=0
    state.from,state.to,state.kind=tr.from or state.from,tr.to or state.to,tr.kind or "shift"
  end
  local u=clamp(tr.u,0,1);state.incidentU=u
  local stage,idx,su=pickStage(u,tostring(tr.kind or ""))
  state.stage,state.stageIndex,state.u=stage,idx,su
  state.formation=pulse(u,0,.04,.14,.24)
  state.approach=pulse(u,.08,.18,.31,.43)
  state.arrival=pulse(u,.27,.38,.50,.62)
  state.mature=pulse(u,.45,.58,.77,.88)
  state.weakening=pulse(u,.72,.82,.91,.97)
  state.clearing=span(u,.86,1)
  -- Perceptual channel authority. These mirror the transition plan but remain
  -- useful to systems that should not know the internal SynopticTransition API.
  state.cloud=clamp(tr.cloudU or u,0,1)
  state.wind=clamp(tr.windU or u,0,1)
  state.pressure=clamp(tr.atmosU or u,0,1)
  state.precip=clamp(tr.precipU or u,0,1)
  state.convection=clamp(tr.stormU or u,0,1)
  if stage=="clearing" then state.aftermath=math.max(state.aftermath or 0,1-su*.55)
  else state.aftermath=math.max(0,(state.aftermath or 0)-dt/60) end
  return state
end
function L.peek() return state end
function L.sample() local o={};for k,v in pairs(state) do o[k]=v end;return o end
function L.stage() return state.stage,state.u end
function L.stages() return STAGES end
function L.reset() lastTransitionSerial=-1;state.stage="mature";state.stageIndex=4;state.u=1;state.serial=0;state.age=0;state.aftermath=0 end
function L.describe() return string.format("%s %d%% %s>%s",string.upper(state.stage or "mature"),math.floor((state.u or 0)*100+.5),tostring(state.from),tostring(state.to)) end
return L
