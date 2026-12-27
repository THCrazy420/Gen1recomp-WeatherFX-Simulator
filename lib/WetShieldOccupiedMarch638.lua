-- S638: march the occupied Ns trace interval, not the padded storm AABB.
-- Same owner, source density, extinction and light transport. Adaptive
-- step budget in layer-relative world units; no density or exposure gain.
-- Exact audited ordinary wet software modes only. No early transmittance
-- termination: preserve the full column in the optical diagnostic.
local M={minSteps=24,maxSteps=48}
local function once(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s,mode)
 if type(s)~='string' or (mode~=33 and mode~=34 and mode~=35) then return nil end
 if not s:find('float pocket637=',1,true) or not s:find('float sigma598=.16*max(0.0,volumeOpacity);',1,true) then return nil end
 s=once(s,'    float s236ExecutedViewSteps=0.0;',[[    // Spend the whole view budget on the physical clipped rain layer.
    float start638=enter,span638=pathLen;
    if(s594Eligible){
      start638=shieldTraceLo;
      span638=shieldTraceHi-shieldTraceLo;
      if(span638<=.0005) discard;
      float depth638=max(1.0,shieldLayerTop-shieldLayerBase);
      marchSteps=clamp(ceil(span638/max(1.0,depth638*.05)),24.0,48.0);
      // Mild near-entry bias, same complete physical interval.
      nearWarp=.35;
    }
    float s236ExecutedViewSteps=0.0;]])
 if not s then return nil end
 s=once(s,[[float segLo=enter+w0*pathLen;
      float segHi=enter+w1*pathLen;
      float segDt=max(0.001,segHi-segLo);]],
   [[float segLo=start638+w0*span638;
      float segHi=start638+w1*span638;
      float segDt=s594Eligible ? max(0.0,segHi-segLo) : max(0.001,segHi-segLo);]])
 if not s then return nil end
 -- Rain-only transfer evaluates one density and its lighting at exactly
 -- the same point. Legacy paired macro sampling remains unchanged elsewhere.
 return once(s,'if (macroPotential>0.025) {','if (macroPotential>0.025 && !s594Eligible) {')
end
return M
