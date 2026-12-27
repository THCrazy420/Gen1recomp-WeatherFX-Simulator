local V = ...
-- S425 PRIVATE / OFF by default. Daughter cumulonimbus cells are real 3-D
-- density within the SINGLE source-owner S108 ordered storm ray, not extra
-- front/weather owners, weather timers, sprite cards, or travelling storms.
local M={}
local function finite(v) return type(v)=='number' and v==v and v>-math.huge and v<math.huge end
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
local function unit(s,salt)
  local h=(92311+salt*1667)%2147483629
  s=tostring(s)
  for i=1,#s do h=(h*131+s:byte(i)+19)%2147483629 end
  return ((h*48271+127)%2147483629)/2147483629
end
local loci={
  {-.50,-.17},
  { .08, .47},
  { .55,-.28},
}
function M.build(field,front)
  if not (type(field)=='table' and field.worldOwned==true and
    type(field.sourceKey)=='string' and #field.sourceKey>0 and
    type(field.ownerKey)=='string' and
    front and front.front and front.mode==2 and front.key==field.ownerKey and
    not front._detachedWispOnly and
    finite(field.x) and finite(field.z) and finite(field.rx) and finite(field.rz) and
    finite(field.low) and finite(field.high) and finite(field.coverage) and
    field.rx>=1400 and field.rz>=1700 and field.high>field.low+50 and
    field.coverage>=.50) then return nil end
  local intensity=front.convective==true and 1 or (tonumber(front.convective) or 0)
  if intensity<.06 then return nil end
  local key=field.sourceKey..'|'..field.ownerKey
  local strength=clamp(field.coverage*intensity,0,1)
  -- Continuous root in the existing Ns band; independent upper crowns.
  local low=field.low+18
  local high=field.high+clamp(0.115*math.min(field.rx,field.rz),280,620)
  local cells={}
  for i=1,3 do
    local a,b=unit(key,100+i*17),unit(key,250+i*23)
    local x=field.x+(loci[i][1]+(a-.5)*.09)*field.rx
    local z=field.z+(loci[i][2]+(b-.5)*.11)*field.rz
    local radius=clamp(math.min(field.rx,field.rz)*(.12+.030*a),280,990)
    local cellStrength=strength*(.69+.23*b)
    cells[i]={x,z,radius,cellStrength}
    if not(finite(x) and finite(z) and finite(radius) and finite(cellStrength)) then return nil end
  end
  return {ownerKey=field.ownerKey,sourceKey=field.sourceKey,worldOwned=true,
    cell0=cells[1],cell1=cells[2],cell2=cells[3],
    band={low,high,unit(key,71),strength}}
end
function M.shaderUniforms(f)
  if not (f and f.worldOwned and f.band and f.band[4]>.01) then
    return {0,0,1,0},{0,0,1,0},{0,0,1,0},{0,1,0,0}
  end
  return f.cell0,f.cell1,f.cell2,f.band
end
function M.hasValidOriginalSource(f,front,owner,vdbReady,qualified)
  return f~=nil and f.worldOwned==true and front and front.front and
    front.mode==2 and front.key==f.ownerKey and
    owner and owner.field==8 and vdbReady==true and qualified==true
end
return M
