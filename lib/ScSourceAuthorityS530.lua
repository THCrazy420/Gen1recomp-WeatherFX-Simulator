-- Private S530 source-authority experiment. CPU parity for original shader.
-- 3D source B/RG/A; all inputs are genuine source-space (never screen-space).
-- This NEVER creates a second cloud or changes the existing world owner.
local M={_S530ScSourceAuthorityTrial=0}
local min,max=math.min,math.max
local function finite(v) return type(v)=='number' and v==v and v<1e12 and v>-1e12 end
local function clamp(x,a,b)return max(a,min(b,x))end
local function smooth(a,b,x)
 local t=clamp((x-a)/(b-a),0,1);return t*t*(3-2*t)
end
-- Same shader inputs: original rho, source RG/B occupancy, bounded Y, slab.
-- When mode=0 the caller must use the exact original S524 max(rho,sourceRho).
function M.transfer(rho,b,worldY,lo,hi,sourceMass,slab,mode)
 if mode==0 then return nil end
 if (mode~=1 and mode~=2) or not(finite(rho) and finite(b) and
     finite(worldY) and finite(lo) and finite(hi) and finite(sourceMass) and
     finite(slab)) or rho<0 or b<0 or b>1 or sourceMass<0 or
     sourceMass>1 or slab<0 or slab>1 or hi<=lo+12 then return nil end
 local sy=(worldY-lo)/max(12,hi-lo)
 local support=smooth(.08,.72,b)
 local shell=smooth(-.06,.16,sy)*(1-smooth(.72,1.03,sy))
 local authority=support*shell*(mode==1 and .67 or .86)
 local target=max(rho*.55,sourceMass*slab*(mode==1 and .46 or .64))
 return rho+(target-rho)*authority
end
return M
