local V=...
-- Private OFF-by-default S437 3D daughter morphology qualification.
-- Only the existing original Field8 world-owned Ns+Cb physical shader may
-- activate; never infer a weather owner from player/camera/sky condition.
local M={}
local function finite(n)
  return type(n)=='number' and n==n and n>-math.huge and n<math.huge
end
function M.qualified(a,b,front,owner,vdbReady,sourceQualified,s431,s427)
  if not(s431==true and s427==true and vdbReady==true and
    sourceQualified==true and type(a)=='table' and type(b)=='table' and
    a.worldOwned==true and b.worldOwned==true and
    type(a.sourceKey)=='string' and #a.sourceKey>0 and
    a.sourceKey==b.sourceKey and type(a.ownerKey)=='string' and
    #a.ownerKey>0 and a.ownerKey==b.ownerKey and
    type(front)=='table' and front.front==true and front.mode==2 and
    front.key==a.ownerKey and not front._detachedWispOnly and
    type(owner)=='table' and owner.field==8 and
    type(a.band)=='table' and type(b.band)=='table' and
    #a.band==4 and #b.band==4) then return false end
  for i=1,4 do if not finite(a.band[i]) or not finite(b.band[i]) then return false end end
  if a.band[1]~=b.band[1] or a.band[2]<b.band[2]+250 or
    a.band[3]~=b.band[3] or a.band[4]~=b.band[4] or
    a.band[4]<=.01 or a.band[4]>1 then return false end
  for k=0,2 do
    local x,y=a['cell'..k],b['cell'..k]
    if type(x)~='table' or type(y)~='table' or #x~=4 or #y~=4 then return false end
    for j=1,4 do if not finite(x[j]) or x[j]~=y[j] then return false end end
    if x[3]<280 or x[3]>990 or x[4]<=0 or x[4]>1 then return false end
  end
  return true
end
return M
