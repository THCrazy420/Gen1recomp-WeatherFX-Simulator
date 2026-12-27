-- Weather FX S175 PRIVATE, ART VETO.
-- Two synchronized 3D physical textures, BOTH required. On any failure the
-- exact S174 density/phase pair stays selected; public runtime unaffected.
-- Original source-derived VDB animations and StormCell owner are unchanged.
local V=...
local M={density=nil,phase=nil,failed=false,loads=0}
function M.get()
  if M.density and M.phase then return M.density,M.phase end
  if M.failed then return nil,nil end
  local catalog=V.require('FrontVolumeCatalog')
  if not (catalog and catalog.supports and catalog.supports()) then
    M.failed=true;return nil,nil
  end
  local function readVolume(path,x,y,z)
    local ok,raw=pcall(function() return V.mod:read(path) end)
    if not (ok and type(raw)=='string' and #raw==x*y*z*2) then
      return nil,'missing or invalid volume '..path
    end
    local got,texture=pcall(function() return catalog.unpackVolume(raw,x,y,z) end)
    if not got then return nil,'decode '..tostring(texture) end
    return texture
  end
  local density,e1=readVolume('assets/front_cb_s175_private/field8_advected_updrafts_112x112x120.r16f',112,112,120)
  if not density then M.failed=true;print('[WX-S175] density unavailable; exact S174 rollback '..tostring(e1));return nil,nil end
  local phase,e2=readVolume('assets/front_cb_s175_private/field8_flow_ice_phase_56x56x60.r16f',56,56,60)
  if not phase then M.failed=true;print('[WX-S175] phase unavailable; exact S174 rollback '..tostring(e2));return nil,nil end
  M.density,M.phase=density,phase;M.loads=M.loads+1
  print('[WX-S175] paired 3D irregular flow billows + directional ice-phase loaded; source-rooted; OFF DEFAULT; ART VETO')
  return M.density,M.phase
end
return M
