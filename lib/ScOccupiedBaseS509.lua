-- S509 genuine source-density, same-eye/sun Sc lower condensate QA.
local M={}
local huge=math.huge
local function finite(v) return type(v)=='number' and v==v and v~=huge and v~=-huge end
function M.mode(r,front,mode,s137,physical,trial)
 if trial~=1 and trial~=2 then return 0 end
 if s137~=true or physical~=true or front~=false or mode~=5 or
    type(r)~='table' or r.family~='stratocumulus' or r.frontOwned or
    r.stormOwned or r.convective then return 0 end
 if type(r.members)~='table' or #r.members<2 or not finite(r.n) or
    r.n~=#r.members then return 0 end
 for _,k in ipairs({'cx','cy','cz','minY','maxY','coverage','visibility','optical'}) do
  if not finite(r[k]) then return 0 end
 end
 if r.coverage<=0 or r.coverage>1 or r.visibility<=0 or
    r.optical<=0 or r.maxY<=r.minY or r.minY<45 or
    r.cy<r.minY or r.cy>r.maxY then return 0 end
 return trial
end
return M
