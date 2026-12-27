local V = ...
local TileShape = {}
function TileShape.forMap(map)
  return {}
end
function TileShape.at(map, shapes, tile, tx, ty)
  return shapes and shapes[tile] or nil
end
return TileShape
