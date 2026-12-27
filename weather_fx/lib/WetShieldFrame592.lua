-- Private R02/R03: physical liquid-front owner coordinates, not a weather generator.
-- Radii are GAME world units. Bounds are support envelopes, not measured optical depth.
local M={}
local eligible={RAIN_LIGHT=true,RAIN_HEAVY=true,VERDANT_RAIN=true}
local function finite(n)return type(n)=='number' and n==n and math.abs(n)<math.huge end
function M.eligible(a)
 return type(a)=='table' and a.worldOwned==true and type(a.sourceKey)=='string'
  and a.sourceKey~='' and eligible[a.weather]==true and finite(a.id) and finite(a.cloudSeed)
  and finite(a.x) and finite(a.z) and finite(a.rx) and a.rx>0 and finite(a.rz) and a.rz>0
end
function M.frame(a,toLocal,mapId)
 if not M.eligible(a) then return nil end
 local x,z=toLocal(a.x,a.z,mapId)
 if not finite(x) or not finite(z) then return nil end
 local visual=a._s608Visual
 return {key=tostring(a.id)..':'..tostring(a.cloudSeed),x=x,z=z,rx=visual and visual.rx or a.rx,rz=visual and visual.rz or a.rz,
   sourceKey=a.sourceKey,reach=finite(a.cloudReachMax) and a.cloudReachMax or nil}
end
function M.apply(r,frame,alongHalf,crossHalf,bounds)
 if not frame or r.key~=frame.key or r.family~='nimbostratus' or r.front~=true then return alongHalf,crossHalf,false end
 r.cx,r.cz=frame.x,frame.z
 -- Preserve existing larger support, and use the canonical cloud precursor
 -- reach of this very cell, not a screen/far-plane/brightness adjustment.
 if bounds and frame.reach and frame.reach>=1 then
  alongHalf=math.max(alongHalf,frame.rx*frame.reach)
  crossHalf=math.max(crossHalf,frame.rz*frame.reach)
 end
 r._s592SourceKey=frame.sourceKey;r._s592Frame=frame
 return alongHalf,crossHalf,true
end
return M
