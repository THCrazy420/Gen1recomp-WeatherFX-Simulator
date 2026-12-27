-- S432 PRIVATE: source-matched 3D daughter material lighting only.
-- Strictly requires the previously validated S431 source/VDB owner.
-- Never creates a cloud, changes density, moves an owner or draws a sky pass.
local M={}
local function finite(x)
  return type(x)=='number' and x==x and x>-math.huge and x<math.huge
end
function M.qualified(morph,root,front,owner,vdbReady,sourceQualified,s431Enabled)
  if not (s431Enabled==true and vdbReady==true and
      sourceQualified==true and type(morph)=='table' and
      type(root)=='table' and morph.worldOwned==true and
      root.worldOwned==true and type(front)=='table' and
      front.front==true and front.mode==2 and not front._detachedWispOnly and
      type(owner)=='table' and owner.field==8 and
      type(front.key)=='string' and front.key~='' and
      morph.ownerKey==front.key and root.ownerKey==front.key and
      type(morph.sourceKey)=='string' and morph.sourceKey~='' and
      morph.sourceKey==root.sourceKey and
      type(morph.band)=='table' and #morph.band==4 and
      type(root.band)=='table' and #root.band==4) then return false end
  for j=1,4 do
    if not finite(morph.band[j]) or not finite(root.band[j]) then return false end
  end
  if morph.band[1]~=root.band[1] or
      morph.band[2]<root.band[2]+250 or
      morph.band[3]~=root.band[3] or
      morph.band[4]~=root.band[4] then return false end
  for k=0,2 do
    local a,b=morph['cell'..k],root['cell'..k]
    if type(a)~='table' or type(b)~='table' or #a~=4 or #b~=4 then return false end
    for j=1,4 do if not finite(a[j]) or a[j]~=b[j] then return false end end
    if a[3]<280 or a[3]>990 or a[4]<=0 or a[4]>1 then return false end
  end
  return true
end
-- Scalar reference: density-gradient directional response for source QA.
-- rho(sunward) < rho(leeward) means the facet faces the real sun.
-- Colour-only multiplier; cloud extinction and depth remain unchanged.
function M.relief(rho,frontRho,backRho,skyOpen,localSun,height)
  for _,x in ipairs{rho,frontRho,backRho,skyOpen,localSun,height} do
    if not finite(x) then return nil end
  end
  local function clamp(x,a,b)return math.max(a,math.min(b,x))end
  local function smooth(a,b,x) x=clamp((x-a)/(b-a),0,1);return x*x*(3-2*x)end
  local face=clamp((backRho-frontRho)/math.max(.12,backRho+frontRho),-1,1)
  local shell=smooth(.035,.22,rho)*(1-.48*smooth(.60,.95,rho))
  local ice=smooth(.64,.84,height)*(1-smooth(.94,1,height))
  local relief=clamp(shell*(.38*math.max(0,face)*localSun-
    .20*math.max(0,-face)*(1-.45*skyOpen)+
    .13*ice*skyOpen*math.max(0,face)),-.19,.33)
  return 1+relief
end
return M
