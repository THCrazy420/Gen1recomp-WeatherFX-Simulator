-- S520 PRIVATE, ART NO-GO. The 3D ray interval may enclose a source's real
-- member contours without also re-scaling the physical S137 cloud density.
-- World-owned source, same eye/sun material, no extra density or draw.
local M={}
local huge=math.huge
local function finite(n) return type(n)=='number' and n==n and n~=huge and n~=-huge end
function M.select(r,front,mode,s137Active,physicalPath,depthTrial,atlasTrial,occupancyTrial,
                  trial,originalHalfY,rayBoxHalfY)
  if trial~=1 or s137Active~=true or physicalPath~=true or front~=false or
     mode~=5 or depthTrial~=1 and depthTrial~=2 or
     (atlasTrial~=1 and atlasTrial~=2) or occupancyTrial~=1 and occupancyTrial~=2 or
     type(r)~='table' or r.family~='stratocumulus' or
     r.frontOwned or r.stormOwned or r.convective then return 0,false end
  if not finite(originalHalfY) or not finite(rayBoxHalfY) or
     originalHalfY<12 or originalHalfY>76 or
     rayBoxHalfY<=originalHalfY+.00001 then return 0,false end
  if not finite(r.minY) or not finite(r.maxY) or not finite(r.cy) or
     r.minY<45 or r.maxY<=r.minY or
     r.cy<r.minY or r.cy>r.maxY then return 0,false end
  if type(r.members)~='table' or #r.members<2 or
     not finite(r.n) or r.n~=#r.members or not finite(r.coverage) or
     r.coverage<=0 or r.coverage>1 or not finite(r.optical) or
     r.optical<=0 or not finite(r.visibility) or r.visibility<=0 then
       return 0,false end
  return originalHalfY,true
end
return M
