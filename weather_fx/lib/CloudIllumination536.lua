local V = ...
-- S536 PRIVATE / OFF: correct a duplicated day/night illumination envelope.
-- WeatherLightingState.skyAmbientColor has ALREADY been multiplied by
-- clamp(.32+.92*ambientIntensity,0,1.25) in deriveColors().  S533 then
-- multiplied that by receiverAmbientIntensity AND a second ad-hoc solar/
-- lunar altitude ramp.  This opt-in transform first undoes the known sky
-- colour scaling and applies the receiver's *actual* ambient field ONCE.
-- No camera terms, new RGB pigments, fixed minimum, added scattering source,
-- cloud opacity gain, change to the moon phase or sun-shadow sampler.
local M={}
local max,min=math.max,math.min
local function finite(v)
  v=tonumber(v)
  if not v or v~=v or v==math.huge or v==-math.huge then return nil end
  return v
end
local function clamp(x,a,b) return max(a,min(x,b)) end
local function col(v,i)
  if type(v)~='table' then return nil end
  return finite(v[i] or v[({'r','g','b'})[i]])
end
function M.correct(st, packet)
  if type(st)~='table' or type(packet)~='table' or
    type(packet.directRGB)~='table' or type(packet.diffuseRGB)~='table' or
    (packet.mode~='sun' and packet.mode~='moon' and packet.mode~='none') then
    return nil,'missing-physical-light-state'
  end
  local upstream=finite(st.ambientIntensity)
  local receiver=finite(st.receiverAmbientIntensity)
  if not upstream or not receiver or upstream<0 or receiver<0 then
    return nil,'invalid-physical-ambient-energy'
  end
  local skyScale=clamp(.32+.92*clamp(upstream,0,1.5),0,1.25)
  if skyScale<.0001 then return nil,'invalid-sky-normalization' end
  local skyReceiver=clamp(receiver,0,1.5)/skyScale
  local direct,diffuse={},{ }
  for i=1,3 do
    local s=col(st.skyAmbientColor,i)
    local d=finite(packet.directRGB[i])
    if not s or not d or s<0 or d<0 then
      return nil,'invalid-spectral-channel'
    end
    direct[i]=clamp(d,0,2)
    diffuse[i]=clamp(s*skyReceiver,0,2)
  end
  return {
    mode=packet.mode, directRGB=direct,diffuseRGB=diffuse,
    incidentIntensity=packet.incidentIntensity,
    skyEnergy=skyReceiver,
    _s536OriginalDiffuse=packet.diffuseRGB,
    _s536SkyNormalization=skyScale,
    _s536ReceiverAmbient=receiver,
  }
end
return M
