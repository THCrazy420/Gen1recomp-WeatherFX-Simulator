local V=...
local P={}
local state={strength=0,brokenClouds=0,lowMist=0,drips=0,sunShafts=0,rainbowBoost=0,wetGlow=0}
local function clamp(v,a,b)v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end return v end
local function ease(a,b,dt,tau)return a+(b-a)*(1-math.exp(-math.max(0,dt)/math.max(.01,tau))) end
function P.update(dt,surface)
  local ok,L=pcall(V.require,"WeatherLifecycle");local life=ok and L and L.peek and L.peek() or {}
  local surf=surface
  if type(surf)~="table" then
    local okF,F=pcall(V.require,"FrameSnapshot");local snap=okF and F and F.get and F.get() or nil
    surf=snap and snap.surface or nil
  end
  if type(surf)~="table" then
    -- Compatibility fallback only for direct legacy callers outside EngineRuntime.
    local okS,S=pcall(V.require,"EnvironmentSurface");surf=okS and S and S.sample and S.sample(0,0) or {}
  end
  local t=math.max(tonumber(life.aftermath) or 0,tonumber(life.clearing) or 0)
  state.strength=ease(state.strength,t,dt,2.2);local s=state.strength
  state.brokenClouds=clamp(s*.92,0,1);state.lowMist=clamp(s*.62+(tonumber(surf.wet) or 0)*.22,0,1)
  state.drips=clamp(s*(tonumber(surf.wet) or .5),0,1);state.sunShafts=clamp(s*.80,0,1)
  state.rainbowBoost=clamp(s*.55,0,.65);state.wetGlow=clamp((tonumber(surf.wet) or 0)*(.35+.45*s),0,1)
  return state
end
function P.peek() return state end
return P
