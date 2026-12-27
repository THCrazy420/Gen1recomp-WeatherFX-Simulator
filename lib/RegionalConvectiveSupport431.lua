local V=...
-- S431 PRIVATE: validate the exact existing world-owned S429 daughter cell
-- prior to expensive shader-local root/anvil support integration. OFF by
-- default; does not move clouds, alter source VDB or add another draw.
local M={}
local function finite(x) return type(x)=='number' and x==x and x>-math.huge and x<math.huge end
function M.qualified(a,b,front,owner,vdbReady,originalS404Qualified,s430Enabled)
  if not (type(a)=='table' and type(b)=='table' and
    a.worldOwned==true and b.worldOwned==true and
    a.sourceKey==b.sourceKey and a.ownerKey==b.ownerKey and
    type(a.sourceKey)=='string' and #a.sourceKey>0 and
    type(a.ownerKey)=='string' and #a.ownerKey>0 and
    type(front)=='table' and front.front==true and front.mode==2 and
    not front._detachedWispOnly and front.key==a.ownerKey and
    type(owner)=='table' and owner.field==8 and
    vdbReady==true and originalS404Qualified==true and s430Enabled==true and
    type(a.band)=='table' and type(b.band)=='table' and
    #a.band==4 and #b.band==4 and a.band[1]==b.band[1] and
    a.band[2]>=b.band[2]+250 and a.band[3]==b.band[3] and
    a.band[4]==b.band[4] and a.band[4]>.01) then return false end
  for j=1,4 do if not finite(a.band[j]) or not finite(b.band[j]) then return false end end
  if a.band[2]<=a.band[1]+250 then return false end
  for i=0,2 do
    local x,y=a['cell'..i],b['cell'..i]
    if type(x)~='table' or type(y)~='table' or #x~=4 or #y~=4 then return false end
    for j=1,4 do if not finite(x[j]) or x[j]~=y[j] then return false end end
    if x[3]<280 or x[3]>990 or x[4]<=0 or x[4]>1 then return false end
  end
  return true
end
-- The S429 density is evaluated within these two disjoint height supports
-- in local cross/downwind coordinates (x/z in cell radii, y normalized).
-- Bounds are analytically conservative for the S429 width + shear formula.
function M.supports(a,index)
  if type(a)~='table' or type(a.band)~='table' or
     not(index==0 or index==1 or index==2) then return nil end
  local c=a['cell'..index]
  if type(c)~='table' or not finite(c[3]) or c[3]<=0 then return nil end
  local h=a.band[2]-a.band[1]
  return {body={-1.80*c[3],0,-1.80*c[3],1.80*c[3],.58*h,1.80*c[3]},
      anvil={-2.45*c[3],.58*h,-2.40*c[3],2.45*c[3],h,4.45*c[3]}}
end
return M
