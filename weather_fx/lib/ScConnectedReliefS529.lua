-- Weather FX S529 private. Source-only CPU counterpart to the shader's
-- connected member-saddle lower-deck material redistribution.
-- Never creates source water, opaque cards or modified cloud owners.
local M={_S529ScConnectedReliefTrial=0}
local function finite(v) return type(v)=='number' and v==v and v~=math.huge and v~=-math.huge end
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
local function smooth(a,b,v)
 local t=clamp((v-a)/(b-a),0,1);return t*t*(3-2*t)
end
function M.factor(core,y,lo,hi,trial)
 trial=tonumber(trial) or 0
 if trial==0 then return 1 end
 if (trial~=1 and trial~=2) or not(finite(core) and finite(y) and finite(lo) and finite(hi)) or
    not(hi>lo+12) or core<0 or core>1 then return nil end
 local saddle=smooth(.065,.22,core)*(1-smooth(.43,.78,core))
 local q=(y-lo)/math.max(12,hi-lo)
 local lowerBody=smooth(-.075,.095,q)*(1-smooth(.34,.59,q))
 local strength=trial==1 and .26 or .43
 return 1-clamp(strength*saddle*lowerBody,0,.43)
end
return M
