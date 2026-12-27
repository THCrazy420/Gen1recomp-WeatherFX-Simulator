-- Weather FX S174 private source-conditioned Field8 3D macro-anatomy.
-- A PAIR of density/ice volumes must load atomically; otherwise the existing
-- S171 density and S172 phase shader path is preserved exactly.
-- Unchanged live original VDB animations, persistent StormCell and renderer.
local V=...
local M={density=nil,phase=nil,failed=false,loads=0}
function M.get()
  if M.density and M.phase then return M.density,M.phase end
  if M.failed then return nil,nil end
  local cat=V.require('FrontVolumeCatalog')
  if not (cat and cat.supports and cat.supports()) then M.failed=true;return nil,nil end
  local function volume(path,x,y,z)
    local ok,raw=pcall(function() return V.mod:read(path) end)
    if not (ok and type(raw)=='string' and #raw==x*y*z*2) then return nil,'missing/size '..path end
    return cat.unpackVolume(raw,x,y,z)
  end
  local density,e1=volume('assets/front_cb_s174_private/field8_separated_towers_ice_112x112x120.r16f',112,112,120)
  if not density then
    M.failed=true;print('[WX-S174] 3D storm density unavailable; S171/S172 unchanged '..tostring(e1));return nil,nil
  end
  local phase,e2=volume('assets/front_cb_s174_private/field8_phase_56x56x60.r16f',56,56,60)
  if not phase then
    M.failed=true;print('[WX-S174] paired 3D ice phase unavailable; S171/S172 unchanged '..tostring(e2));return nil,nil
  end
  M.density,M.phase=density,phase;M.loads=M.loads+1
  print('[WX-S174] Field8 true 3D separated convective towers + carved dry clefts + source-aligned ice phase loaded; OFF-default PRIVATE, artwork UNAPPROVED')
  return M.density,M.phase
end
return M
