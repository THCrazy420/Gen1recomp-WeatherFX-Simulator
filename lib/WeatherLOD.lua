local V=...
local L={}
local state={near=1,mid=.62,far=.28,nearRadius=140,midRadius=520,farRadius=1800,simulation=1,occlusion=true}
local lastDist,lastP,lastC=nil,nil,nil
local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end return v end
local function inputs()
  local ok,Q=pcall(V.require,"Quality");local dist=ok and Q and Q.effectDistanceScale and Q.effectDistanceScale() or 1
  local okR,R=pcall(V.require,"WorkloadRouter");local p=okR and R and R.scale and R.scale("particles") or 1;local c=okR and R and R.scale and R.scale("clouds") or 1
  return tonumber(dist) or 1,tonumber(p) or 1,tonumber(c) or 1
end
local function refresh(force)
  local dist,p,c=inputs()
  if not force and dist==lastDist and p==lastP and c==lastC then return state end
  lastDist,lastP,lastC=dist,p,c
  state.near=1;state.mid=clamp(.48+.32*math.min(p,c),.42,.82);state.far=clamp(.12+.30*math.min(p,c),.12,.48)
  state.nearRadius=140*dist;state.midRadius=520*dist;state.farRadius=1800*dist
  -- Simulation is intentionally invariant: performance only changes presentation.
  state.simulation=1;return state
end
-- Public compatibility: callers may still explicitly update. Production no longer
-- dispatches this pass every frame because no live renderer consumes it.
function L.update() return refresh(true) end
function L.peek() return refresh(false) end
function L.weight(distance)
  refresh(false);distance=math.max(0,tonumber(distance) or 0)
  if distance<=state.nearRadius then return state.near,"near" end
  if distance<=state.midRadius then return state.mid,"mid" end
  if distance<=state.farRadius then return state.far,"far" end
  return 0,"culled"
end
return L
