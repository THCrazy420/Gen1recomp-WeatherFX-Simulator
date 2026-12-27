-- S202 PRIVATE: physical/regional weather adjacency, NOT the Pokegear UI grid.
-- The UI's `region.at` is deliberately never used here. This adjacency is a
-- conservative overworld/route corridor abstraction, not a claim that Kanto
-- and Johto share one coordinate frame or that every route is a weather gate.
-- Each edge is bidirectional; no implicit threshold or circular draw-order RNG.
local M = {}
local ROUTE_CORRIDORS = {
  -- Johto; surface corridors and contiguous coastal exposure.
  {'NEW_BARK','CHERRYGROVE'},        -- Route 29
  {'CHERRYGROVE','VIOLET'},          -- Routes 30/31
  {'VIOLET','AZALEA'},               -- Route 32 / Union Cave / Route 33
  {'AZALEA','GOLDENROD'},            -- Ilex Forest / Route 34
  {'GOLDENROD','VIOLET'},            -- National Park / Route 36
  {'GOLDENROD','ECRUTEAK'},          -- Route 37
  {'ECRUTEAK','OLIVINE'},            -- Routes 38/39
  {'OLIVINE','CIANWOOD'},            -- Routes 40/41 water corridor
  {'ECRUTEAK','MAHOGANY'},           -- Route 42
  {'MAHOGANY','BLACKTHORN'},         -- Route 44 / Ice Path
  {'BLACKTHORN','NEW_BARK'},         -- Routes 45/46 toward Route 29
  -- Kanto; overworld-adjacent corridors, not transport shortcuts.
  {'PALLET','VIRIDIAN'},             -- Route 1
  {'PALLET','CINNABAR'},             -- Route 21 sea corridor
  {'VIRIDIAN','PEWTER'},             -- Route 2
  {'VIRIDIAN','INDIGO'},             -- Routes 22/23
  {'VIRIDIAN','MT_SILVER'},          -- Route 28 from Route 22
  {'PEWTER','CERULEAN'},             -- Route 3 / Mt. Moon / Route 4
  {'CERULEAN','SAFFRON'},            -- Route 5
  {'CERULEAN','LAVENDER'},           -- Route 9 / Rock Tunnel / Route 10
  {'SAFFRON','VERMILION'},           -- Route 6
  {'SAFFRON','CELADON'},             -- Route 7
  {'SAFFRON','LAVENDER'},            -- Route 8
  {'VERMILION','LAVENDER'},          -- Routes 11/12
  {'LAVENDER','FUCHSIA'},            -- Routes 12–15
  {'FUCHSIA','CELADON'},             -- Cycling Road / Routes 16–18
  {'FUCHSIA','CINNABAR'},            -- Routes 19/20 / Seafoam coastal corridor
  -- Explicit border crossings follow actual Routes 27/26 and Route 28.
  -- The Magnet Train and S.S. Aqua are NOT short-range atmospheric corridors.
  {'NEW_BARK','INDIGO'},
}

function M.apply(regions)
  assert(type(regions)=='table','missing Weather FX regions')
  local byId={}
  for _,r in ipairs(regions) do
    assert(type(r.id)=='string' and not byId[r.id],'duplicate weather region')
    byId[r.id]=r; r.neighbours={}
  end
  local seen={}; local cross=0
  for _,edge in ipairs(ROUTE_CORRIDORS) do
    local a,b=byId[edge[1]],byId[edge[2]]
    assert(a and b and a~=b,'unknown topology region')
    local first,second=edge[1],edge[2]
    if first>second then first,second=second,first end
    local key=first..'|'..second
    assert(not seen[key],'duplicate physical weather corridor '..key)
    seen[key]=true
    if a.land~=b.land then
      assert(key=='INDIGO|NEW_BARK' or key=='MT_SILVER|VIRIDIAN',
        'unapproved cross-page weather corridor '..key)
      cross=cross+1
    end
    a.neighbours[#a.neighbours+1]=b.id
    b.neighbours[#b.neighbours+1]=a.id
  end
  assert(cross==2,'expected exactly two real border corridors')
  -- Fail closed when a region was added without designing its physical links.
  for _,r in ipairs(regions) do
    assert(#r.neighbours>0,'unlinked weather region '..r.id)
    table.sort(r.neighbours)
  end
  return #ROUTE_CORRIDORS
end
function M.edges() return ROUTE_CORRIDORS end -- read-only by convention
return M
