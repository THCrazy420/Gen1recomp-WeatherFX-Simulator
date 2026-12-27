local V = ...
-- Deterministic diagnostic incident recorder/replayer. This is presentation
-- tooling only: it never persists into game saves and never mutates cartridge
-- logic. A replay frame can override WeatherState/WeatherSimulation/Lightning,
-- while finalized 3D strike geometry is replayed from immutable snapshots.
local R={mode="idle",frames={},strikes={},maxFrames=720,seed=1,cursor=1,strikeCursor=1,incidentSerial=0}
local function copyFlat(s)
  local o={};for k,v in pairs(s or {}) do if type(v)~="table" then o[k]=v end end;return o
end
local function copyArray(a)
  if type(a)~="table" then return nil end
  local o={};for i=1,#a do
    local v=a[i]
    if type(v)=="table" then local q={};for j=1,#v do q[j]=v[j] end;o[i]=q else o[i]=v end
  end;return o
end
local function copyForks(a)
  if type(a)~="table" then return nil end
  local o={};for i=1,#a do o[i]=copyArray(a[i]) end;return o
end
local function captureCamera(out)
  pcall(function()
    local H=V.require("HostAdapter");local x,z=H.worldPosition and H.worldPosition() or 0,0
    out.playerX,out.playerZ=x,z
    local ok,C=pcall(V.require,"CameraState");if ok and C and C.peek then local q=C.peek();out.yaw=q and q.yaw;out.pitch=q and q.pitch end
  end)
end
local function captureWeather(row)
  local ok,W=pcall(V.require,"WeatherState")
  if ok and W then
    row.weatherState={id=W.id,left=W.left,level=W.level,elapsed=W.elapsed,pinnedBy=W.pinnedBy,mode=W.mode,softFrom=W.softFrom,softTo=W.softTo,softT=W.softT,softDur=W.softDur}
    row.weatherState.ch=copyFlat(W.ch)
    row.weather=W.id
  end
end
local function captureLightning(row)
  local ok,L=pcall(V.require,"Lightning");if not ok or not L then return end
  row.lightning={timer=L.timer,age=L.age,life=L.life,side=L.side,hitX=L.hitX,hitY=L.hitY,birthCamX=L.birthCamX,birthCamY=L.birthCamY,birthScale=L.birthScale,justStruck=L.justStruck,strikeSerial=L.strikeSerial,burstCount=L.burstCount,burstWeather=L.burstWeather,hadRate=L._hadRate}
  row.lightning.bolt=copyArray(L.bolt);row.lightning.fork=copyArray(L.fork);row.lightning.pulses=copyArray(L.pulses)
  row.strikeSerial=tonumber(L.strikeSerial) or 0
end
function R.start(seed)
  R.mode="record";R.frames={};R.strikes={};R.seed=math.floor(tonumber(seed) or 1);R.cursor=1;R.strikeCursor=1;R.incidentSerial=R.incidentSerial+1;return R.incidentSerial
end
function R.stop() R.mode="idle";return #R.frames end
function R.play()
  if #R.frames==0 then return false end
  R.mode="replay";R.cursor=1;R.strikeCursor=1;return true
end
function R.active() return R.mode=="record" or R.mode=="replay" end
function R.update(dt)
  if R.mode=="record" then
    local row={dt=tonumber(dt) or 0,seed=R.seed,index=#R.frames+1}
    captureWeather(row)
    local okS,S=pcall(V.require,"WeatherSimulation");if okS and S and S.peek then row.sim=copyFlat(S.peek()) end
    local okL,L=pcall(V.require,"WeatherLifecycle");if okL and L and L.peek then row.lifecycle=copyFlat(L.peek()) end
    captureLightning(row);captureCamera(row)
    R.frames[#R.frames+1]=row;if #R.frames>=R.maxFrames then R.stop() end
  elseif R.mode=="replay" then
    R.cursor=R.cursor+1;if R.cursor>#R.frames then R.mode="idle" end
  end
end
function R.current() return R.mode=="replay" and R.frames[R.cursor] or nil end
function R.weatherOverride() local f=R.current();return f and f.weatherState or nil end
function R.simOverride() local f=R.current();return f and f.sim or nil end
function R.lightningOverride() local f=R.current();return f and f.lightning or nil end
function R.captureStrike(serial,boltIndex,bolt)
  if R.mode~="record" or type(bolt)~="table" then return false end
  local q={frame=#R.frames+1,serial=tonumber(serial) or 0,boltIndex=tonumber(boltIndex) or 1,class=bolt.class,visibleBolt=bolt.visibleBolt,groundImpact=bolt.groundImpact,x=bolt.x,y=bolt.y,z=bolt.z,lightY=bolt.lightY,topX=bolt.topX,topY=bolt.topY,topZ=bolt.topZ,dist=bolt.dist,zone=bolt.zone,region=bolt.region,cellX=bolt.cellX,cellZ=bolt.cellZ,seed=bolt.seed,power=bolt.power,cloudCharge=bolt.cloudCharge,widthScale=bolt.widthScale,weatherId=bolt.weatherId,sourceX=bolt.sourceX,sourceY=bolt.sourceY,sourceZ=bolt.sourceZ,dx=bolt.dx,dz=bolt.dz,age=bolt.age,life=bolt.life}
  q.pts=copyArray(bolt.pts);q.forks=copyForks(bolt.forks);R.strikes[#R.strikes+1]=q;return true
end
function R.nextStrike(serial,boltIndex)
  if R.mode~="replay" then return nil end
  local q=R.strikes[R.strikeCursor];if not q then return nil end
  -- Prefer serial/index identity; if the scheduler serial differs after a host
  -- reset, ordered replay remains deterministic for this isolated incident.
  local exact=(tonumber(q.serial)==tonumber(serial) and tonumber(q.boltIndex)==tonumber(boltIndex))
  if not exact and tonumber(q.frame or 0)>R.cursor+2 then return nil end
  R.strikeCursor=R.strikeCursor+1
  local o=copyFlat(q);o.pts=copyArray(q.pts);o.forks=copyForks(q.forks);o.age=0;return o
end
function R.snapshot() return {mode=R.mode,count=#R.frames,strikes=#R.strikes,cursor=R.cursor,strikeCursor=R.strikeCursor,seed=R.seed,incidentSerial=R.incidentSerial} end
function R.export() return {incidentSerial=R.incidentSerial,seed=R.seed,frames=R.frames,strikes=R.strikes} end
function R.clear() R.mode="idle";R.frames={};R.strikes={};R.cursor=1;R.strikeCursor=1 end
function R.random(tag,index)
  local s=(R.seed or 1)+(tonumber(index) or R.cursor)*1103515245+#tostring(tag or "")*12345
  s=math.abs(s%2147483647);return s/2147483647
end
return R
