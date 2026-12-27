-- Weather FX S508 PRIVATE: source-anchored 3D stratocumulus support test.
-- WMO Sc sheets may be continuous and corrugated; this experiment tests whether
-- the S507 58-unit vertical AABB leaves insufficient physical relief space.
-- Does not add mass, alter optical coefficients, procedural owners or shape UVs.
local M={}
local huge=math.huge
local function finite(v)
 return type(v)=='number' and v==v and v~=huge and v~=-huge
end
function M.bounds(r,front,mode,volumeActive,physicalOn,trial,parentHy)
 if trial~=1 and trial~=2 then return parentHy,false end
 if volumeActive~=true or physicalOn~=true or front~=false or mode~=5 or
     type(r)~='table' or r.family~='stratocumulus' or r.stormOwned or
     r.frontOwned or r.convective then return parentHy,false end
 if type(r.members)~='table' or #r.members<2 or not finite(r.n) or
    r.n~=#r.members or not finite(r.coverage) or r.coverage<=0 or
    r.coverage>1 or not finite(r.optical) or r.optical<=0 or
    not finite(r.visibility) or r.visibility<=0 then return parentHy,false end
 for _,k in ipairs({'minY','maxY','cy'}) do
   if not finite(r[k]) then return parentHy,false end
 end
 if not finite(parentHy) or parentHy<=0 then return parentHy,false end
 local extent=r.maxY-r.minY
 if extent<12 or extent>210 or r.cy<r.minY or r.cy>r.maxY then return parentHy,false end
 -- Reject ground-adjacent source beds: no expansion toward the terrain from
 -- a plausible overhead cloud base. This is a conservative proxy QA, not an
 -- altitude remap, and never assumes the game has a flat ground elevation.
 if r.minY<45 then return parentHy,false end
 local sourceHalf=math.max(r.maxY-r.cy,r.cy-r.minY)
 local scale=(trial==1 and 1.50 or 2.02)
 local wanted=sourceHalf*scale
 -- Retain only bounded vertical margin around the real source interval and
 -- cap the trial at 110 world units for the severe software-GL renderer.
 local maxSupport=math.min(110,sourceHalf+math.min(44,extent*.76))
 local result=math.max(parentHy,math.min(wanted,maxSupport))
 -- Guarantee the source stays inside the extended AABB, and leave at least
 -- a 25-unit world-height floor from origin for QA in low valleys.
 result=math.min(result,math.max(parentHy,r.cy-25))
 return result,result>parentHy+1e-5
end
return M
