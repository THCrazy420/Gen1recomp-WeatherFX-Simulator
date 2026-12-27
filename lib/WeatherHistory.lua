local V=...
local H={}
local recent={};local state={current="CLEAR",next=nil,warning=nil,warningAge=99,serial=0,lastChange=0,radar={}}
local lastId=nil;local time=0;local radarPool={};local radarBuilds=0
local function push(id)
  if not id or recent[1] and recent[1].id==id then return end
  table.insert(recent,1,{id=id,at=time});while #recent>8 do table.remove(recent) end
end
local function nextWeather()
  -- V90: forecast history is shared by all tiers, but regional Fronts are not.
  -- Check the lightweight style authority first so a 2D/plain-3D history tick
  -- cannot instantiate the Front world merely to ask what might come next.
  local okSet,Settings=pcall(V.require,"Settings")
  local frontStyle=false
  if okSet and Settings and Settings.frontStyleEnabled then
    local okStyle,v=pcall(Settings.frontStyleEnabled);frontStyle=okStyle and v==true
  end
  if frontStyle then
    local ok,F=pcall(V.require,"Fronts");if ok and F then
      if F.nextWeather then local ok2,v=pcall(F.nextWeather);if ok2 and v then return v end end
      if F.peek then local q=F.peek();if type(q)=="table" then return q.target or q.nextId or q.weather end end
    end
  end
  local okS,S=pcall(V.require,"WeatherState");if okS and S then return S.softTo end
end
local function severity()
  local ok,S=pcall(V.require,"SevereWeather");local q=ok and S and S.peek and S.peek() or nil
  return q and tostring(q.type or "none") or "none",q and tonumber(q.severity) or 0
end
local function buildRadar()
  -- V91: radar StormCells are a Fronts-only advisory source. A lower-tier
  -- forecast query returns an empty radar without instantiating StormCells.
  local okSet,Settings=pcall(V.require,"Settings")
  local frontStyle=false
  if okSet and Settings and Settings.frontStyleEnabled then local ok,v=pcall(Settings.frontStyleEnabled);frontStyle=ok and v==true end
  if not frontStyle then
    for i=1,#radarPool do radarPool[i]=nil end
    state.radar=radarPool;state.radarCount=0;return radarPool,0
  end
  local n=0;local ok,C=pcall(V.require,"StormCells");local cells=ok and C and C.cells and C.cells() or nil
  if type(cells)=="table" then
    for i=1,math.min(#cells,12) do local c=cells[i];n=n+1;local r=radarPool[n] or {};radarPool[n]=r;r.id=c.id;r.x=c.x;r.z=c.z;r.rx=c.rx;r.rz=c.rz;r.weather=c.weather;r.charge=c.charge;r.vx=c.vx;r.vz=c.vz end
  end
  for i=n+1,#radarPool do radarPool[i]=nil end
  state.radar=radarPool;state.radarCount=n;radarBuilds=radarBuilds+1
  return radarPool,n
end
function H.update(dt)
  dt=math.max(0,tonumber(dt) or 0);time=time+dt;state.warningAge=(state.warningAge or 0)+dt
  local ok,W=pcall(V.require,"WeatherState");local id=ok and W and W.id or state.current
  if id~=lastId then push(lastId);lastId=id;state.current=id;state.lastChange=time;state.serial=state.serial+1 end
  state.next=nextWeather()
  local typ,sev=severity();local nextId=tostring(state.next or ""):upper()
  local place=""
  do local okSc,Scene=pcall(V.require,"Scene");local sc=okSc and Scene and Scene.sample and Scene.sample() or nil;local id=sc and sc.mapId;if id then place=" "..tostring(id):gsub("_"," ") end end
  local warning=nil
  if typ=="supercell" or typ=="squall" then warning="SEVERE STORM APPROACHING"..place
  elseif typ=="blizzard" then warning="BLIZZARD CONDITIONS APPROACHING"..place
  elseif nextId=="STORM" or nextId=="THUNDERSNOW" or nextId=="DRAGONSTORM" then warning="THUNDERSTORM APPROACHING"..place
  end
  if warning and warning~=state.warning then state.warning=warning;state.warningAge=0;state.warningSerial=(state.warningSerial or 0)+1
  elseif not warning and state.warningAge>12 then state.warning=nil end
  state.severity=sev;return state
end
function H.peek() return state end
function H.recent() return recent end
function H.warning() return state.warning,state.warningAge,state.warningSerial end
function H.warningSerial() return tonumber(state.warningSerial) or 0 end
function H.forecast()
  -- Radar descriptors are presentation/advisory data. Build them only for an
  -- actual forecast consumer instead of cloning StormCells every history tick.
  buildRadar()
  return {current=state.current,next=state.next,recent=recent,warning=state.warning,radar=state.radar,radarCount=state.radarCount}
end
function H.stats() return {serial=state.serial,warningSerial=tonumber(state.warningSerial) or 0,radarBuilds=radarBuilds,radarCount=tonumber(state.radarCount) or 0} end
function H.reset() recent={};lastId=nil;time=0;state.current="CLEAR";state.next=nil;state.warning=nil;state.serial=0;state.warningSerial=0;state.radar={};state.radarCount=0;radarPool={};radarBuilds=0 end
return H
