-- S281 PRIVATE: restore an exact world-space sky horizon when a host Sky.paint
-- supplies none, using the ORIGINAL voxel host's perspective projection.
-- Never infer one from focus/player position; host VP remains authoritative.
-- No geometry/shader/cloud/VDB asset changes. All failures fall back safely.
local V=...
local M={}
local function finite(v)
 return type(v)=='number' and v==v and v>-math.huge and v<math.huge
end
function M.resolve(incoming,h,host)
 local source=tonumber(incoming)
 if finite(source) then return source,'host-supplied' end
 if not(finite(h) and h>0 and type(host)=='table'
   and type(host.horizonY)=='function' and host.vp and host.eye and host.focus) then
   return nil,'camera-full-fallback'
 end
 local ok,result=pcall(host.horizonY,h)
 if ok and finite(result) then return result,'host-vp-projected' end
 return nil,'camera-full-fallback'
end
return M
