-- Weather FX S443 -- private NATIVE-capture matching contract. NO gameplay hook.
-- Compares real scene/camera/owner metadata before screenshot capture; it does
-- not freeze the simulation, synthesize images, or claim pixel attribution.
local M={}
local floor,abs=math.floor,math.abs
local function valid(x)
 return type(x)=='number' and x==x and x>-1e12 and x<1e12
end
local function stableOwners(keys)
 if type(keys)~='table' then return nil end
 local out={}
 for _,key in ipairs(keys) do
  if type(key)~='string' or key=='' then return nil end
  out[#out+1]=key
 end
 table.sort(out)
 for i=2,#out do if out[i]==out[i-1] then return nil end end
 return table.concat(out,'\n'),#out
end
function M.capture(input)
 if type(input)~='table' or
    type(input.map)~='string' or input.map=='' or
    type(input.family)~='string' or input.family=='' or
    type(input.palette)~='string' or input.palette=='' or
    type(input.weather)~='string' or input.weather=='' or
    type(input.timePin)~='string' or input.timePin=='' or
    not (valid(input.worldX) and valid(input.worldZ) and
      valid(input.eyeY) and valid(input.yaw) and valid(input.pitch) and
      valid(input.hour) and valid(input.simTime)) or
    not valid(input.resident) or input.resident<1 or
    input.resident~=floor(input.resident) then
  return nil,'invalid-native-scene-or-camera-state'
 end
 local owners,count=stableOwners(input.ownerKeys)
 if not owners or count~=input.resident then
  return nil,'unmatched-resident-owners-or-duplicate-keys'
 end
 return {map=input.map,family=input.family,palette=input.palette,
  weather=input.weather,timePin=input.timePin,
  worldX=input.worldX,worldZ=input.worldZ,eyeY=input.eyeY,
  yaw=input.yaw,pitch=input.pitch,hour=input.hour,
  simTime=input.simTime,resident=input.resident,ownerKeys=owners,
  sourceKey=input.sourceKey or '',skySourceKey=input.skySourceKey or '',
  pixelProof=false,simulationFrozen=false}
end
function M.compare(reference,current)
 if type(reference)~='table' or type(current)~='table' then
  return false,'missing-reference-or-current'
 end
 for _,k in ipairs({'map','family','palette','weather','timePin',
   'resident','ownerKeys','sourceKey','skySourceKey'}) do
  if reference[k]~=current[k] then return false,'changed-'..k end
 end
 local limits={worldX=0.25,worldZ=0.25,eyeY=0.75,yaw=0.002,
  pitch=0.002,hour=0.01}
 for _,k in ipairs({'worldX','worldZ','eyeY','yaw','pitch','hour'}) do
  if not (valid(reference[k]) and valid(current[k])) then
   return false,'invalid-'..k
  end
  if abs(current[k]-reference[k])>limits[k] then
   return false,'camera-or-time-drift-'..k
  end
 end
 -- The engine clock is not paused by this helper. A 3 s drift budget makes
 -- accidentally long or unmatched native sequences fail rather than pass.
 if not (valid(reference.simTime) and valid(current.simTime)) then
  return false,'invalid-simulation-time'
 end
 local drift=current.simTime-reference.simTime
 if drift < -0.01 or drift>3 then
  return false,'unqualified-simulation-time-drift'
 end
 return true,'matched-pose-owners-with-live-clock',drift
end
return M
