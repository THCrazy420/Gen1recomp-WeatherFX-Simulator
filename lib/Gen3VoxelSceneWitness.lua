-- FireRed voxel-world evidence, scoped to the host's *complete* render.
-- A bare Voxel3D.endScene() is not enough: the enclosing VoxelScene.render()
-- may still throw while compositing. This never modifies native game state.
local Witness = { tickSerial=0, lastCompleted=nil, lastMap=nil, lastMapId=nil, pending=nil }

-- The host may retain a map table across a warp and change its id in place.
-- An object reference is not immutable proof of the map that was rendered.
local function mapIdentity(map)
  return type(map)=="table" and (map.gen3Id or map.id) or nil
end

function Witness.tick()
  Witness.tickSerial = Witness.tickSerial + 1
  -- An abandoned frame must not become evidence when another endScene runs.
  Witness.pending = nil
end

function Witness.begin(state)
  -- A completed frame is evidence for ONE map only. As soon as the host starts
  -- another map (including a warp in the same update), stale geometry must not
  -- suppress that destination map's flat weather before it has drawn.
  local map = type(state)=="table" and state.map or nil
  local mapId = mapIdentity(map)
  if Witness.lastCompleted ~= nil
      and (map ~= Witness.lastMap or mapId ~= Witness.lastMapId) then
    Witness.lastCompleted = nil
    Witness.lastMap = nil
    Witness.lastMapId = nil
  end
  -- Only actual host-rendered maps qualify; unrelated endScene calls, previews
  -- and UI transitions cannot manufacture scene evidence.
  Witness.pending = mapId ~= nil
      and { tick=Witness.tickSerial, map=map, mapId=mapId, ended=false } or nil
end

function Witness.markEndScene()
  if Witness.pending and Witness.pending.tick == Witness.tickSerial then
    Witness.pending.ended = true
  end
end

function Witness.finish(ok, visibleWorld, currentMap)
  local pending = Witness.pending
  Witness.pending = nil
  if pending and pending.ended and pending.tick == Witness.tickSerial
      and pending.map == currentMap
      and pending.mapId == mapIdentity(currentMap) and ok and visibleWorld then
    Witness.lastCompleted = Witness.tickSerial
    Witness.lastMap = pending.map
    Witness.lastMapId = pending.mapId
    return true
  end
  -- A failed/missing world render releases stale 3D ownership immediately.
  Witness.lastCompleted = nil
  Witness.lastMap = nil
  Witness.lastMapId = nil
  return false
end

function Witness.live()
  return Witness.lastCompleted ~= nil
      and Witness.tickSerial - Witness.lastCompleted >= 0
      and Witness.tickSerial - Witness.lastCompleted <= 1
end

-- The Scene watcher can observe a warp before the destination VoxelScene
-- begins. Compare its authoritative map ID with the last COMPLETED frame,
-- not only the last attempted host-render object. An unknown ID fails closed:
-- it must not suppress the 2D compositor on an unconfirmed destination.
function Witness.liveForMap(mapId)
  if not Witness.live() or mapId == nil or Witness.lastMapId == nil then
    return false
  end
  -- A mutated host map table invalidates BOTH old and destination claims.
  -- Neither map may suppress 2D weather until a new voxel render completes.
  if mapIdentity(Witness.lastMap) ~= Witness.lastMapId then
    return false
  end
  -- Compare the identifier captured at render start, NEVER a mutable table's
  -- current id. Even if a warp changes the same table after render completion,
  -- the preceding frame cannot certify the destination.
  return Witness.lastMapId == mapId
end

function Witness.invalidate()
  Witness.lastCompleted = nil
  Witness.lastMap = nil
  Witness.lastMapId = nil
  Witness.pending = nil
end

return Witness
