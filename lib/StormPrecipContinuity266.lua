-- Weather FX S266 private source-recovery research; NOT recovered original S264/S265 bytes.
-- Per-StormCell geometric / optical handoff, with no second weather simulation.
-- Opt-in from CinematicAtmos._S266PrecipContinuityTrial (default false).
local V=...
local M={}
local min,max,sqrt=math.min,math.max,math.sqrt
local function clamp(x,a,b) return min(b,max(a,tonumber(x) or 0)) end
local function smooth(x) x=clamp(x,0,1); return x*x*(3-2*x) end
function M.smooth(a,b,x)
  if b<=a then return x>=b and 1 or 0 end
  return smooth(((tonumber(x) or 0)-a)/(b-a))
end
function M.trial(C) return C and C._S266PrecipContinuityTrial==true end
function M.core(nx,nz)
  local dx=(nx-.10)/.62; local dz=(nz-.08)/.58
  local r=sqrt(dx*dx+dz*dz)
  return 1-M.smooth(.10,1.03,r)
end
function M.rainSize(seed) return .55+clamp(seed,0,1)*1.50 end
function M.rainLod(distance,trial)
  return trial and 1 or (1+1.15*M.smooth(180,760,distance))
end
function M.selectedSnowShare(localPrecip,trial)
  if not trial then return nil end
  -- One physical owner: transitioning smoothly by *that owner's* sample.
  -- Remote snow is retired well before fully established nearby flakes.
  return 1-M.smooth(.015,.16,localPrecip)
end
function M.remoteVeilShare(distance,localPrecip,farPlane)
  local f=M.smooth(60,580,distance)*(1-M.smooth(.015,.24,localPrecip))
  local usefulFar=max(120,(tonumber(farPlane) or 900))
  -- No discontinuity at the original .90*far hard visibility threshold.
  -- Match the far-ray transfer exactly: the two remote representations
  -- sum to one once the unresolved distant veil reaches full strength.
  return f*(1-M.farOpticShare(distance,usefulFar))
end
function M.farOpticShare(distance,farPlane)
  local f=max(120,tonumber(farPlane) or 900)
  return M.smooth(f*.69,f*.93,distance)
end
function M.material(kind)
  if kind=='rain' or kind==0 then return .42,.49,.58 end
  if kind=='snow' or kind==1 then return .76,.80,.86 end
  return .84,.88,.94
end
function M.tint(kind)
  local r,g,b=M.material(kind)
  local ok,W=pcall(V.require,'WorldPrecip')
  if ok and W and W._lightingTint then
    local okT,tr,tg,tb=pcall(W._lightingTint,(kind==0 and 'rain') or (kind==1 and 'snow') or (kind==2 and 'snow') or (kind=='blizzard' and 'snow') or kind,r,g,b)
    if okT and type(tr)=='number' then return clamp(tr,0,1.5),clamp(tg,0,1.5),clamp(tb,0,1.5) end
  end
  return r,g,b
end
-- Pure physical line integral using the EXACT authoritative StormCells.influenceInto
-- point sampler. Performance only permits this in QA; GPU draw uses a matched
-- bounded ellipse approximation and is not asserted to be pixel exact.
function M.referenceOpticalDepth(S,cell,eye,ray,startDistance,endDistance,stepCount)
  if not(S and S.influenceInto and cell and eye and ray) then return 0 end
  local n=max(1,min(256,math.floor(tonumber(stepCount) or 24)))
  local t0=max(0,tonumber(startDistance) or 0)
  local t1=max(t0,tonumber(endDistance) or t0)
  local dt=(t1-t0)/n
  local q={};local tau=0
  local yTop=tonumber(cell.visualPrecipTop) or 80
  local yBottom=tonumber(cell.precipBottom) or 1.5
  for i=1,n do
    local t=t0+(i-.5)*dt
    local y=(tonumber(eye[2]) or 0)+(tonumber(ray[2]) or 0)*t
    if y>=yBottom and y<=yTop then
      local x=(tonumber(eye[1]) or 0)+(tonumber(ray[1]) or 0)*t
      local z=(tonumber(eye[3]) or 0)+(tonumber(ray[3]) or 0)*t
      local v=S.influenceInto(cell,x,z,q)
      tau=tau+clamp(v and v.precip,0,1)*dt*.00095
    end
  end
  return max(0,tau)
end
return M
