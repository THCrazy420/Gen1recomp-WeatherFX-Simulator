local V = ...

-- Developer/release telemetry for research 426/432 first-use readiness.
-- Hot paths never allocate: records are created only when a resource family is
-- first requested/constructed/used. Snapshot allocation happens only on an
-- explicit diagnostic query (EngineRuntime.stats / tests / DEBUG tooling).
local W={}
local records={}
local currentFrame=0
local gameplayStarted=false
local gameplayFrame=nil
local gameplayAt=nil
local nowFn=(love and love.timer and love.timer.getTime) or os.clock

local function now()
  local ok,v=pcall(nowFn)
  return (ok and tonumber(v)) or 0
end

local function rec(name)
  name=tostring(name or 'unknown')
  local r=records[name]
  if not r then
    r={name=name,state='UNSEEN',requests=0,creations=0,creationsAfterGameplay=0,
      invalidations=0,lateRequests=0,uses=0,coldFirstUses=0,coldFirstUsesAfterGameplay=0,creationsAfterFirstUse=0,
      warmCount=0,warmSeconds=0,maxWarmSeconds=0,
      firstRequestFrame=nil,firstUseFrame=nil,firstReadyFrame=nil,lastRequestAt=nil,
      lastCreateAt=nil,lastReadyAt=nil,lateNoted=false}
    records[name]=r
  end
  return r
end

function W.frame(frame, gameplay)
  currentFrame=math.max(0,math.floor(tonumber(frame) or currentFrame or 0))
  if gameplay and not gameplayStarted then
    gameplayStarted=true;gameplayFrame=currentFrame;gameplayAt=now()
  end
end

function W.request(name)
  local r=rec(name);r.requests=r.requests+1
  if not r.firstRequestFrame then r.firstRequestFrame=currentFrame end
  r.lastRequestAt=now()
  if r.state=='UNSEEN' or r.state=='FAILED' then r.state='QUEUED' end
  return r.state
end

-- Called only on a cold getter (shader/mesh state nil), never every draw.
function W.firstUse(name)
  local r=rec(name);r.uses=r.uses+1
  if not r.firstUseFrame then r.firstUseFrame=currentFrame end
  if r.state~='GPU_READY' and r.state~='PLAYBACK_READY' then
    r.coldFirstUses=r.coldFirstUses+1
    if gameplayStarted then r.coldFirstUsesAfterGameplay=r.coldFirstUsesAfterGameplay+1 end
    if not r.lateNoted and r.requests==0 then
      r.lateRequests=r.lateRequests+1;r.lateNoted=true
    end
    if r.state=='UNSEEN' then r.state='QUEUED' end
  end
  return r.state
end

function W.created(name, ok)
  local r=rec(name);r.creations=r.creations+1;r.lastCreateAt=now()
  if gameplayStarted then r.creationsAfterGameplay=r.creationsAfterGameplay+1 end
  if r.firstUseFrame and not r.firstReadyFrame then r.creationsAfterFirstUse=r.creationsAfterFirstUse+1 end
  local t0=r.lastRequestAt or r.lastCreateAt
  local t=math.max(0,r.lastCreateAt-t0)
  if ok~=false then
    r.state='GPU_READY';r.warmCount=r.warmCount+1;r.warmSeconds=r.warmSeconds+t
    if t>r.maxWarmSeconds then r.maxWarmSeconds=t end
    r.lastReadyAt=r.lastCreateAt
    if not r.firstReadyFrame then r.firstReadyFrame=currentFrame end
  else
    r.state='FAILED'
  end
  return r.state
end

-- For non-shader resources (instance buffers etc.) whose constructor is owned
-- by another helper. Duration is measured from the latest request.
function W.ready(name, ok)
  local r=rec(name);local t1=now();local t0=r.lastRequestAt or t1;local t=math.max(0,t1-t0)
  if ok~=false then
    r.state='GPU_READY';r.warmCount=r.warmCount+1;r.warmSeconds=r.warmSeconds+t
    if t>r.maxWarmSeconds then r.maxWarmSeconds=t end
    r.lastReadyAt=t1;if not r.firstReadyFrame then r.firstReadyFrame=currentFrame end
  else r.state='FAILED' end
  return r.state
end

function W.invalidate(name)
  local r=rec(name);r.invalidations=r.invalidations+1;r.state='UNSEEN'
  r.lastRequestAt=nil;r.lastCreateAt=nil;r.lastReadyAt=nil;r.lateNoted=false
  return true
end

function W.snapshot()
  local out={frame=currentFrame,gameplayStarted=gameplayStarted,gameplayFrame=gameplayFrame,
    gameplaySeconds=gameplayStarted and math.max(0,now()-(gameplayAt or now())) or 0,
    totals={families=0,requests=0,creations=0,creationsAfterGameplay=0,creationsAfterFirstUse=0,
      lateRequests=0,coldFirstUses=0,coldFirstUsesAfterGameplay=0,invalidations=0,warmSeconds=0,maxWarmSeconds=0},families={}}
  local names={};for name in pairs(records) do names[#names+1]=name end;table.sort(names)
  for i=1,#names do
    local r=records[names[i]];local c={}
    for k,v in pairs(r) do c[k]=v end
    out.families[names[i]]=c
    local t=out.totals;t.families=t.families+1;t.requests=t.requests+r.requests;t.creations=t.creations+r.creations
    t.creationsAfterGameplay=t.creationsAfterGameplay+r.creationsAfterGameplay
    t.creationsAfterFirstUse=t.creationsAfterFirstUse+r.creationsAfterFirstUse
    t.lateRequests=t.lateRequests+r.lateRequests;t.coldFirstUses=t.coldFirstUses+r.coldFirstUses
    t.coldFirstUsesAfterGameplay=t.coldFirstUsesAfterGameplay+r.coldFirstUsesAfterGameplay
    t.invalidations=t.invalidations+r.invalidations;t.warmSeconds=t.warmSeconds+r.warmSeconds
    if r.maxWarmSeconds>t.maxWarmSeconds then t.maxWarmSeconds=r.maxWarmSeconds end
  end
  return out
end

function W.reset()
  for k in pairs(records) do records[k]=nil end
  currentFrame=0;gameplayStarted=false;gameplayFrame=nil;gameplayAt=nil
end

return W
