local V=...
local floor=math.floor
return function(map,scene,x,z)
  if not (map and scene and scene.groundAt) then return 0 end
  local function sample(m,ox,oz)
    if not m then return end
    local w=m.widthCells or (m.def and m.def.width and m.def.width*2) or 0
    local h=m.heightCells or (m.def and m.def.height and m.def.height*2) or 0
    local cx,cz=floor((x-ox)/16),floor((z-oz)/16)
    if cx<0 or cz<0 or cx>=w or cz>=h then return end
    return scene.groundAt(m,cx,cz)
  end
  local y=sample(map,0,0)
  if type(y)=="number" then return y end
  local atmos=V.require("DramalessAtmos")
  for _,nb in ipairs(atmos._lastNeighbors or {}) do
    y=sample(nb.map,nb.ox or 0,nb.oy or nb.oz or 0)
    if type(y)=="number" then return y end
  end
  return 0
end

