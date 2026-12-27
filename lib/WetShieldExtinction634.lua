-- S634: optical material calibration for ordinary nonconvective rain shields.
-- WMO Ns is thick enough to hide the Sun/Moon; S633 trace of real shield
-- material at a full lunar disc measured tau ~= 1.1 (33% direct leakage).
-- The cloud water extinction relation sigma = 3 LWC/(2 rho_w r_eff)
-- provides a reference normalization, not a claim of SI-calibrated game weather.
-- Illustrative 0.064 g/m^3 at unit procedural material, r_eff=12um,
-- 20 metres per game length => 0.16 per game unit at unit material.
-- Multiply by the EXISTING per-owner volumeOpacity. Every view/light sample
-- uses the same coefficient. No disc/sky multiplier, opacity floor, density
-- shape change, weather-class override or camera-linked mask.
local M={referenceLWC=0.000064,waterDensity=1000,effectiveRadius=12e-6,metresPerUnit=20}
M.sigma=3*M.referenceLWC*M.metresPerUnit/(2*M.waterDensity*M.effectiveRadius)
local function once(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s,mode)
 if type(s)~='string' or (mode~=33 and mode~=34 and mode~=35) then return nil end
 if not s:find('s594Eligible',1,true) or not s:find('s598T*=1.0-stepA598;',1,true) then return nil end
 -- Both S597 fallback tau and S598/S605 ordered integration must agree.
 s=once(s,'shieldOpticalDepth=s594RawColumn*0.032/0.46;',
   'shieldOpticalDepth=s594RawColumn*0.16/0.46;')
 if not s then return nil end
 return once(s,'float sigma598=.032*max(0.0,volumeOpacity);',
   'float sigma598=.16*max(0.0,volumeOpacity);')
end
function M.eligible(rec,mode,requested,dual,trace)
 return requested==true and rec and rec.bindingOnly==true and
  ((dual=='wet' and (mode==33 or mode==34)) or (trace==true and mode==35))
end
return M
