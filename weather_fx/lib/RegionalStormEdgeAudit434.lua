local V=...
-- S434 PRIVATE: strict source identity for S433 diagnostic interpretation.
-- OFF whenever audit mode 0. Cannot turn on a storm, move the camera or alter
-- Ns/Cb density; it verifies that exactly the expected presentation was drawn.
local M={}
local Angle=V and V.require and V.require("RegionalWorldAngle435") or assert(loadfile((os.getenv("WFX_S435_SOURCE") or ".").."/lib/RegionalWorldAngle435.lua"))({})
local function finite(v)
  return type(v)=='number' and v==v and v>-math.huge and v<math.huge
end
function M.qualified(morph,front,sky,flags)
  return type(morph)=='table' and morph.worldOwned==true and
    type(morph.sourceKey)=='string' and morph.sourceKey~='' and
    type(morph.ownerKey)=='string' and morph.ownerKey~='' and
    type(front)=='table' and front.front==true and front.mode==2 and
    front.key==morph.ownerKey and front._detachedWispOnly~=true and
    type(sky)=='table' and sky.enabled==true and
    sky.path~='host' and sky.path~='never' and
    sky.directional==true and sky.s428Active==true and
    sky.s430Single==true and
    sky.s422Source==morph.sourceKey and
    sky.s428Source==morph.sourceKey and
    sky.s430Source==morph.sourceKey and
    finite(sky.drawSerial) and sky.drawSerial>0 and
    type(flags)=='table' and flags.s427==true and
    flags.skyTrial==true and flags.combined==true and
    flags.ablation==true and flags.nativeTrace==true and flags.e1==true
end
-- Inspect the ACTUAL current native camera, never the hypothetical exterior
-- staging coordinate. This yields source-registered target angles for the
-- three real daughter cells, without moving any save/player/map/camera.
-- Angles are WORLD azimuths, not host-specific fp.yaw controls. Ns lengths
-- are finite geometric paths, NOT opacity or actual renderer pixel counts.
function M.observe(field,morph,eye,edge)
  if not(type(field)=='table' and type(morph)=='table' and
      type(morph.band)=='table' and type(eye)=='table' and
      type(edge)=='table' and type(edge.nsPath)=='function') then return nil end
  for _,v in ipairs({eye[1],eye[2],eye[3],morph.band[1],morph.band[2]}) do
    if not finite(v) then return nil end
  end
  local h=morph.band[2]-morph.band[1]
  if h<=0 then return nil end
  local out={}
  for k=0,2 do
    local c=morph['cell'..k]
    if type(c)~='table' or not(finite(c[1]) and finite(c[2]) and
        finite(c[3])) or c[3]<=0 then return nil end
    local dx,dz=c[1]-eye[1],c[2]-eye[3]
    local planar=math.sqrt(dx*dx+dz*dz)
    local target={c[1],morph.band[1]+0.84*h,c[2]}
    local body={c[1],morph.band[1]+0.43*h,c[2]}
    local nsTop=edge.nsPath(field,eye,target)
    local nsBody=edge.nsPath(field,eye,body)
    if not(finite(nsTop) and finite(nsBody)) then return nil end
    local d3=math.sqrt(planar*planar+(target[2]-eye[2])^2)
    out[#out+1]={id=k,eye={eye[1],eye[2],eye[3]},body=body,
      target=target,nsTopWorld=nsTop,nsBodyWorld=nsBody,
      azimuthWorldDeg=math.deg(Angle.atan2(dx,dz)),
      pitchWorldDeg=Angle.pitchDeg(target[2]-eye[2],math.max(0.00001,planar)),
      diameterWorldDeg=2*math.deg(Angle.atan2(c[3],math.max(1,d3))),
      rangeWorld=d3}
  end
  return out
end
return M
