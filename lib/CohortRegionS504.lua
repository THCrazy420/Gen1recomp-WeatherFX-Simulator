-- Weather FX S504 PRIVATE / OFF DEFAULT: world-owned secondary ambient
-- cohorts form small, stable *physical* regions instead of merging with the
-- primary same-genus deck or across an entire sky. No camera or frame input.
-- S490 source lattice: the secondary descriptor ix/iz receive stable role salts
-- (+stableLi*701, -stableLi*503); undo ONLY those salts for region selection.
-- Do not change source owner IDs, positions, lifecycle or native VDB ownership.
local M={}
local floor=math.floor
local allowed={cirrus=true,cirrostratus=true,cirrocumulus=true,
  altocumulus=true,altostratus=true,cumulus=true,stratocumulus=true,stratus=true}
local roleSalt={low=2,mid=3,high=4}
local regionSide=6 -- source lattice cells, fixed in world space; not camera range
function M.key(c,family)
  if type(c)~='table' or c._frontCloud==true or
      c._s491IndependentWorldCell~=true or
      c._s490WeatherIntent~='ambient-world-deck-not-a-front' or
      not allowed[family] or
      tostring(c.cloudType or c.family or '')~=family then return nil end
  local role=tostring(c._s490CohortRole or '')
  local salt=roleSalt[role]
  local serial=tonumber(c._s490CohortRegime)
  local ix=tonumber(c.ix);local iz=tonumber(c.iz)
  if not salt or not serial or serial<1 or serial~=floor(serial) or
      not ix or not iz or ix~=ix or iz~=iz or
      ix==math.huge or ix==-math.huge or iz==math.huge or iz==-math.huge or
      ix~=floor(ix) or iz~=floor(iz) then return nil end
  local sourceX=ix-salt*701
  local sourceZ=iz+salt*503
  local gx,gz=floor(sourceX/regionSide),floor(sourceZ/regionSide)
  -- Distinct physical regimes may occupy the same world tile during handoff;
  -- keys must keep them separate until the authored lifecycle concludes.
  return family..':s504:'..role..':'..serial..':'..gx..':'..gz,gx,gz
end
return M
