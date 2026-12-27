-- Regional condensate optics for persistent ambient owners. Model coefficients,
-- not measured meteorological LWC, and not a conversion of world units to metres.
-- tau = integral(extinction * normalized 3D condensate * ds). In the geometric
-- optics approximation beta is proportional to condensed mass / effective radius.
-- The reference column is just a fixed unit convention, never a per-cloud
-- normalization against the generated density (which would cancel variation).
local M={reference=32,relaxSeconds=240,sampleSeconds=6}
local min,max,exp=math.min,math.max,math.exp
local function clamp(v,a,b) v=tonumber(v) or a;if v~=v then return a end;return max(a,min(b,v)) end
local function ease(x)x=clamp(x,0,1);return x*x*(3-2*x)end
-- Relative condensate loading and effective particle radius. Sc/Cu are liquid;
-- high ice is thinner with a larger effective radius; As is a mixed-phase proxy.
-- The common scale is calibrated to the pre-existing game's optical unit, not SI.
local material={cumulus={1.00,1.00},stratus={.86,1.00},stratocumulus={1.07,1.05},
 altocumulus={.90,1.12},altostratus={.86,1.30},cirrus={.49,1.78},
 cirrocumulus={.65,1.52},cirrostratus={.57,1.75}}
function M.target(family,humidity)
 local p=material[family];if not p then return nil end
 -- No seed, coverage lottery, lighting, view distance, or camera input.
 local loading=.38+.92*ease((clamp(humidity,0,1)-.15)/.80)
 return M.reference*.032*p[1]/p[2]*loading
end
function M.relaxation695(dt)
 return 1-exp(-max(0,tonumber(dt) or 0)/M.relaxSeconds)
end
function M.advance(current,target,dt,relax695)
 if not target then return current end
 if type(current)~='number' or current~=current or current<0 then return target end
 return current+(target-current)*(relax695 or M.relaxation695(dt))
end
function M.coefficient(owner)
 if not owner or not material[owner.family] then return nil end
 local tau=tonumber(owner.opticalDepth)
 if not tau or tau~=tau or tau<=0 then tau=M.target(owner.family,owner.humidity) end
 return clamp(tau/M.reference,.0001,.06)
end
return M
