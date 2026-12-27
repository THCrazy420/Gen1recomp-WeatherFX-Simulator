local V = ...
-- Weather FX S533 PRIVATE/OFF: maps EXISTING celestial/atmospheric irradiance
-- into one primary directional and one hemispheric sky source for the ordinary
-- world-owned R16F cloud ray marcher. Does not set solar position, weather,
-- radiometry, colour grading, cloud density or exposure. No palette keys.
-- The underlying WeatherLightingState is the authority for cloud-facing
-- transmission, aerosol/sunset spectral tint and lunar phase/altitude.
local M={}
local max,min=math.max,math.min
local function safe(x,default)
  x=tonumber(x)
  if not x or x~=x or x==math.huge or x==-math.huge then return default or 0 end
  return x
end
local function clamp(x,a,b) return max(a,min(b,safe(x))) end
local function c3(v,i,default)
  if type(v)~='table' then return default end
  return clamp(v[i] or v[({'r','g','b'})[i]] or default,0,2)
end
function M.resolve(st,mode)
  if type(st)~='table' or (mode~='sun' and mode~='moon' and mode~='none') then
    return nil,'invalid-shared-celestial-state'
  end
  local primary,incident,direction
  if mode=='sun' then
    primary=st.directSunColor
    incident=clamp(st.cloudIncidentSunIntensity,0,1.5)
    direction=st.sunDirection
    -- The shared incident field includes the actual twilight/high-deck path.
    -- Never turn a below-horizon Sun into a fixed bright daytime lamp.
    if safe(st.sunAltitude,-90)<-9 then incident=0 end
  elseif mode=='moon' then
    primary=st.moonlightColor
    incident=clamp(st.cloudIncidentMoonIntensity,0,0.35)
    direction=st.moonDirection
    -- No light from a moon that has not cleared the horizon.
    if type(direction)~='table' or safe(direction[2])<=0 then incident=0 end
  else
    primary={0,0,0};incident=0
  end
  if type(primary)~='table' or (mode~='none' and type(direction)~='table') then
    return nil,'celestial-spectral-source-unavailable'
  end
  local direct={}
  for i=1,3 do direct[i]=c3(primary,i,0)*incident end

  -- The indirect source is the already composed world-space sky irradiance.
  -- Its colour is informed by Sun, Moon, aerosol and atmospheric visibility;
  -- these factors never recolour the water/ice droplet as a material pigment.
  local alt=safe(st.sunAltitude,-90)
  local daylight=clamp((alt+15)/32,0,1)
  local lunar=clamp(st.moonIntensity,0,1)
  local receiverAmbient=clamp(st.receiverAmbientIntensity,0,1.5)
  local celestialSky=clamp(0.018+0.88*daylight+0.22*lunar,0,1.15)
  local skyScale=receiverAmbient*celestialSky
  local diffuse={}
  for i=1,3 do diffuse[i]=c3(st.skyAmbientColor,i,0)*skyScale end
  return {mode=mode,directRGB=direct,diffuseRGB=diffuse,
    incidentIntensity=incident,skyEnergy=skyScale}
end
return M
