local V = ...

local Sim = {}
local state={pressure=1013,humidity=.45,temperature=14,cloud=.15,storm=.0,wind=.12,visibility=1,precip=.0,aerosol=.05,pressureTrend=0,dewPoint=2,dewDepression=12,saturation=0,stormPotential=0,frontPhase=0,freezingRain=0,precipPhase="dry"}
local target={}
local elapsed=0

local function clamp01(v) if v<0 then return 0 elseif v>1 then return 1 end return v end
local function ch(weather,k) if weather and weather.channel then local ok,v=pcall(weather.channel,k); if ok then return tonumber(v) or 0 end end; return weather and weather.ch and tonumber(weather.ch[k]) or 0 or 0 end
local function approach(a,b,dt,tau) local f=1-math.exp(-dt/math.max(.01,tau)); return a+(b-a)*f end
local function mix(a,b,w) return (tonumber(a) or 0)+((tonumber(b) or 0)-(tonumber(a) or 0))*w end

local function directorAllows(weather,channel)
  if weather and weather.directorAllows then
    local ok,v=pcall(weather.directorAllows,channel)
    if ok then return v~=false end
  end
  return true
end
local function seasonalBaselineTemperature()
  local ok,S=pcall(V.require,"Seasons")
  local id=ok and S and ((S.current and S.current()) or S.id) or nil
  id=tostring(id or ""):upper()
  if id=="WINTER" then return -7 end
  if id=="AUTUMN" or id=="FALL" then return 5 end
  if id=="SPRING" then return 9 end
  return 18
end

-- Pure cloud-demand projection shared with CloudArchitecture.  Manual weather
-- handoffs need to know whether the authored target is genuinely cloudier or
-- clearer than the source, but the catalogue deliberately has no synthetic
-- `cloud` channel.  Keep the derivation here, beside the physical simulation
-- that already owns it, so presentation never invents a second weather model.
function Sim.cloudTargetFor(weather)
  local rain,snow,hail=ch(weather,"rain"),ch(weather,"snow"),ch(weather,"hail")
  local fog,dim=ch(weather,"fog"),ch(weather,"dim")
  local precip=clamp01(math.max(rain,snow,hail))
  return clamp01(.10+precip*.72+dim*.55+fog*.22)
end

local function derive(weather)
  local rain,snow,hail=ch(weather,"rain"),ch(weather,"snow"),ch(weather,"hail")
  local fog,veil,dim=ch(weather,"fog"),ch(weather,"veil"),ch(weather,"dim")
  local warm,cool,gust,strike=ch(weather,"warm"),ch(weather,"cool"),ch(weather,"gust"),ch(weather,"strike")
  local precip=clamp01(math.max(rain,snow,hail))
  target.humidity=clamp01(.34+rain*.55+snow*.42+fog*.32)
  if directorAllows(weather,"temperature") then
    target.temperature=14 + warm*16 - cool*15 - snow*9 - hail*5
  else
    -- Front temperature OFF returns the macro thermal baseline to the season.
    -- Microclimate then layers the normal map/water/shelter offsets downstream.
    target.temperature=seasonalBaselineTemperature()
  end
  target.cloud=Sim.cloudTargetFor(weather)
  target.storm=clamp01(strike/36 + dim*.42 + gust*.18)
  target.wind=clamp01(.10+gust*.75+target.storm*.20)
  target.visibility=clamp01(1-fog*.58-veil*.50-precip*.18)
  target.precip=precip
  target.aerosol=clamp01(.04+veil*.42+fog*.22+ch(weather,"ash")*.62+ch(weather,"sand")*.52)
  target.pressure=1018-target.storm*24-precip*9+warm*3
  local wid=tostring(weather and weather.id or ""):upper()
  target.freezingRain=((wid=="FREEZING_RAIN") or (rain>.16 and target.temperature<=1.2 and snow<.16)) and clamp01(rain) or 0
end

local function dewPoint(t,h)
  h=math.max(.01,math.min(1,h)); local a,b=17.27,237.7; local alpha=(a*t)/(b+t)+math.log(h); return (b*alpha)/(a-alpha)
end

function Sim.update(dt,weather,sourceClimate)
  dt=math.max(0,tonumber(dt) or 0)
  do
    local okR,R=pcall(V.require,"WeatherReplay");local q=okR and R and R.simOverride and R.simOverride() or nil
    if type(q)=="table" then for k,v in pairs(q) do if k~="elapsed" then state[k]=v end end;elapsed=tonumber(q.elapsed) or (elapsed+dt);return state end
  end
  elapsed=elapsed+dt; derive(weather)

  -- Natural AUTO/front handoffs publish a synoptic plan.  It is intentionally
  -- meteorological rather than visual: cloud/humidity/wind can lead rain, and
  -- a clearing deck can linger after precipitation has weakened.  This keeps
  -- the macro climate, cloud field and renderer on the same evolving state.
  local syn=nil
  if weather and weather.synoptic then
    local v=weather.synoptic()
    if type(v)=="table" and v.active then syn=v end
  end
  if syn then
    target.cloud=clamp01(mix(target.cloud,syn.cloudTarget,.82))
    target.humidity=clamp01(mix(target.humidity,syn.humidityTarget,.64))
    target.storm=clamp01(mix(target.storm,syn.stormTarget,.72))
    if directorAllows(weather,"wind") then target.wind=clamp01(mix(target.wind,syn.windTarget,.58)) end
    target.visibility=clamp01(mix(target.visibility,syn.visibilityTarget,.55))
    target.pressure=mix(target.pressure,syn.pressureTarget,.58)
    if directorAllows(weather,"intensity") then target.precip=clamp01(mix(target.precip,syn.precipTarget,.55)) end
  end

  -- S202 PRIVATE atmospheric authority. Source values are supplied ONLY
  -- by 3D Fronts/EngineRuntime from the Director's authoritative region.
  -- Pressure, temperature, moisture and cloud potential arise from the
  -- air masses. Local precipitation/visibility/ice hazards remain driven by
  -- the physical StormCell footprint and existing weather state: a frontal
  -- FORECAST must never make rain appear over an otherwise dry player.
  if type(sourceClimate)=="table" then
    local c=sourceClimate
    if type(c.pressure)=="number" then target.pressure=c.pressure end
    if type(c.temperature)=="number" and directorAllows(weather,"temperature") then
      target.temperature=c.temperature
    end
    if type(c.humidity)=="number" then target.humidity=clamp01(c.humidity) end
    if type(c.stormPotential)=="number" then target.storm=clamp01(c.stormPotential) end
    if type(c.cloudLow)=="number" and type(c.cloudMid)=="number" and type(c.cloudHigh)=="number" then
      target.cloud=clamp01(.45*c.cloudLow+.35*c.cloudMid+.20*c.cloudHigh)
    end
    if directorAllows(weather,"wind") then
      local vx,vz=tonumber(c.windLowX),tonumber(c.windLowZ)
      if vx and vz then target.wind=clamp01(math.sqrt(vx*vx+vz*vz)/1.25) end
    end
    -- A rainy observer with a physically subfreezing source temperature can
    -- legitimately have freezing rain; the forecast itself supplies no rain.
    local localRain,localSnow=ch(weather,"rain"),ch(weather,"snow")
    local wid=tostring(weather and weather.id or ""):upper()
    target.freezingRain=((wid=="FREEZING_RAIN") or
      (localRain>.16 and target.temperature<=1.2 and localSnow<.16))
      and clamp01(localRain) or 0
  end

  local oldPressure=state.pressure
  state.pressure=approach(state.pressure,target.pressure or state.pressure,dt,syn and 12 or 32)
  state.humidity=approach(state.humidity,target.humidity or state.humidity,dt,syn and 7 or 18)
  state.temperature=approach(state.temperature,target.temperature or state.temperature,dt,28)
  state.cloud=approach(state.cloud,target.cloud or state.cloud,dt,syn and 4.5 or 15)
  state.storm=approach(state.storm,target.storm or state.storm,dt,syn and 5.5 or 12)
  state.wind=approach(state.wind,target.wind or state.wind,dt,syn and 5.5 or 9)
  state.visibility=approach(state.visibility,target.visibility or state.visibility,dt,syn and 6 or 12)
  state.precip=approach(state.precip,target.precip or state.precip,dt,syn and 4.5 or 8)
  state.aerosol=approach(state.aerosol,target.aerosol or state.aerosol,dt,18)
  local trend=(state.pressure-oldPressure)/math.max(dt,.001)
  state.pressureTrend=approach(state.pressureTrend,trend,dt,8)
  state.dewPoint=dewPoint(state.temperature,state.humidity)
  state.dewDepression=math.max(0,state.temperature-state.dewPoint)
  state.saturation=clamp01(1-state.dewDepression/7)
  state.freezingRain=approach(state.freezingRain,target.freezingRain or 0,dt,5.5)
  if state.precip<.035 then state.precipPhase="dry"
  elseif state.freezingRain>.18 then state.precipPhase="freezing_rain"
  elseif state.temperature<=-.8 then state.precipPhase="snow"
  elseif state.temperature<=1.8 then state.precipPhase="mixed"
  else state.precipPhase="rain" end
  -- Pressure, humidity and dew point now have explicit downstream authority:
  -- near-saturation increases cloud/fog potential and falling pressure raises
  -- convective potential without creating a second weather scheduler.
  state.cloud=clamp01(state.cloud+state.saturation*.0025*dt)
  state.visibility=clamp01(state.visibility-state.saturation*state.precip*.0018*dt)
  state.stormPotential=clamp01(state.storm*.58+state.humidity*.20+state.saturation*.10+math.max(0,-state.pressureTrend)*.06+state.cloud*.14)
  state.frontPhase=(state.frontPhase+dt*(.004+.012*state.wind))%(math.pi*2)
end

function Sim.peek() return state end
function Sim.sample() local o={}; for k,v in pairs(state) do o[k]=v end; o.elapsed=elapsed; return o end
function Sim.target() local o={}; for k,v in pairs(target) do o[k]=v end; return o end
function Sim.reset() state={pressure=1013,humidity=.45,temperature=14,cloud=.15,storm=0,wind=.12,visibility=1,precip=0,aerosol=.05,pressureTrend=0,dewPoint=2,dewDepression=12,saturation=0,stormPotential=0,frontPhase=0,freezingRain=0,precipPhase="dry"}; elapsed=0 end
function Sim.describe() return string.format("P=%.1fhPa H=%.0f%% T=%.1fC cloud=%.0f%% storm=%.0f%% vis=%.0f%%",state.pressure,state.humidity*100,state.temperature,state.cloud*100,state.storm*100,state.visibility*100) end

return Sim
