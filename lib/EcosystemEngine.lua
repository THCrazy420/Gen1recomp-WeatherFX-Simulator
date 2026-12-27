local V = ...
-- Non-invasive reaction model. It exposes intent/affinity to companion NPC and
-- encounter mods; it does not rewrite their entities or AI tables.
--
-- 8.5.5 performance: this advisory engine is demand-driven. A real SDK/sample
-- consumer opens a short lease; EngineRuntime then advances the exact historical
-- update equations while the lease is active. When nobody consumes it, no
-- gameplay-frame ecosystem simulation runs. The first consumer after an idle
-- period performs one analytic catch-up against the current shared snapshot.
local E={state={shelter=0,caution=0,activity=1,flyingActivity=1,waterActivity=1,electricActivity=1,iceActivity=1}}
local lease=0;local lastSimTime=nil;local inUpdate=false
local function clamp(v,a,b) if v<a then return a elseif v>b then return b end return v end
local function targetFor(climate,surface,out)
  climate=climate or {};surface=surface or {};out=out or {}
  local storm=clamp(tonumber(climate.storm) or 0,0,1);local precip=clamp(tonumber(climate.precip) or 0,0,1);local wind=clamp(tonumber(climate.wind) or 0,0,1.4);local temp=tonumber(climate.temperature) or 14;local vis=clamp(tonumber(climate.visibility) or 1,0,1)
  out.shelter=clamp(precip*.62+storm*.65+wind*.28,0,1);out.caution=clamp(storm*.72+(1-vis)*.5+(tonumber(surface.ice) or 0)*.35,0,1)
  out.activity=clamp(1-storm*.25-(1-vis)*.12,0,1);out.flyingActivity=clamp(1-storm*.65-wind*.42,0,1)
  out.waterActivity=clamp(.75+precip*.4,0,1.25);out.electricActivity=clamp(.78+storm*.45,0,1.3);out.iceActivity=clamp(.72+math.max(0,4-temp)*.06,0,1.3)
  return out
end
local target={}
function E.update(dt,climate,events,surface)
  inUpdate=true
  local s=E.state;targetFor(climate,surface,target)
  local f=1-math.exp(-math.max(0,tonumber(dt) or 0)/3)
  for k,v in pairs(target) do s[k]=(tonumber(s[k]) or v)+(v-(tonumber(s[k]) or v))*f end
  lease=math.max(0,lease-math.max(0,tonumber(dt) or 0))
  local okF,F=pcall(V.require,"FrameSnapshot");local snap=okF and F and F.get and F.get() or nil;if snap then lastSimTime=tonumber(snap.simTime) or lastSimTime end
  inUpdate=false
  return s
end
local function demand()
  lease=math.max(lease,2.0)
  if inUpdate then return end
  local okF,F=pcall(V.require,"FrameSnapshot");local snap=okF and F and F.get and F.get() or nil
  if not snap then return end
  local now=tonumber(snap.simTime) or 0
  if lastSimTime==nil then lastSimTime=now;return end
  local dt=math.max(0,now-lastSimTime)
  if dt>0 then E.update(dt,snap.microclimate or snap.climate,nil,snap.surface);lease=math.max(lease,2.0) end
  lastSimTime=now
end
function E.active() return lease>0 end
function E.peek() demand();return E.state end
function E.sample() demand();local o={};for k,v in pairs(E.state) do o[k]=v end;return o end
function E.affinity(kind) demand();kind=tostring(kind or ''):lower();local s=E.state;if kind:find('water',1,true) then return s.waterActivity elseif kind:find('electric',1,true) then return s.electricActivity elseif kind:find('ice',1,true) then return s.iceActivity elseif kind:find('flying',1,true) then return s.flyingActivity end;return s.activity end
function E._lease() return lease end
return E
