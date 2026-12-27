local V = ...
local O={}
local OWNERS={
 SKY="CinematicAtmos",CLOUDS="CinematicAtmos",PRECIP="WorldPrecip",FOG="CinematicAtmos",
 LIGHTNING="WorldLightning",WORLD_EVENTS="WorldEvent3D",CELESTIAL="CelestialRenderer2",
 WATER="ConnectedWater",LIVING_WORLD="LivingWorld",
}
local PASS={
 ["cloud-origin"]="CLOUDS",["cloud-descriptors"]="CLOUDS",["cloud-particles"]="CLOUDS",
 ["celestial-cloud-shadows"]="CELESTIAL",["puddles"]="WATER",["sprite-reflections"]="WATER",
 ["mist"]="FOG",["roll-fog"]="FOG",["distant-weather"]="CLOUDS",["gust-front"]="PRECIP",
 ["rays"]="CELESTIAL",["living-world"]="LIVING_WORLD",["world-events"]="WORLD_EVENTS",
 ["world-precip-load"]="PRECIP",["world-precip-preflight"]="PRECIP",["world-precip-update"]="PRECIP",["world-precip-draw"]="PRECIP",
 ["legacy-rain"]="PRECIP",["world-lightning"]="LIGHTNING",
}
local settings={SKY="diagSky",CLOUDS="diagClouds",PRECIP="diagPrecip",FOG="diagFog",LIGHTNING="diagLightning",WORLD_EVENTS="diagWorldEvents",CELESTIAL="diagCelestial",WATER="diagWater",LIVING_WORLD="diagLivingWorld"}
local frame=0;local rows={};local order={};local violations={}
local function diagnostics()
  local ok,S=pcall(V.require,"Settings");return ok and S and S.debugHudMode and S.debugHudMode()=="full"
end
local function provenanceEnabled()
  if not diagnostics() then return false end
  local ok,S=pcall(V.require,"Settings")
  if not ok or not S then return true end
  return not S.visualProvenanceOn or S.visualProvenanceOn()
end
function O.beginFrame() frame=frame+1;for k in pairs(rows) do rows[k]=nil end;for i=#order,1,-1 do order[i]=nil end;for i=#violations,1,-1 do violations[i]=nil end end
function O.layerForPass(tag) return PASS[tag] or "OTHER" end
function O.owner(layer) return OWNERS[layer] end
function O.enabled(layer)
  if not diagnostics() then return true end
  local key=settings[layer];if not key then return true end
  local ok,S=pcall(V.require,"Settings");if not ok or not S then return true end
  return S.get(key)~="off"
end
function O.beginPass(tag)
  local layer=O.layerForPass(tag);if not O.enabled(layer) then return false,layer end
  if provenanceEnabled() then
    local r=rows[tag];if not r then r={tag=tag,layer=layer,owner=OWNERS[layer] or "CinematicAtmos",calls=0};rows[tag]=r;order[#order+1]=r end
    r.calls=r.calls+1;r.active=true
  end
  return true,layer
end
function O.endPass(tag,ok,result) local r=rows[tag];if r then r.active=false;r.ok=ok;r.result=result;r.frame=frame end end
function O.provenance() return order end
function O.layers() return OWNERS end
function O.guardWorldGeometry(tag,x,z,focusX,focusZ,height,explicit)
  -- Tall event geometry following the focus is illegal unless its renderer has
  -- deliberately opted in. This catches the 8.4.9 thunder-stick failure class.
  if explicit then return true end
  height=math.abs(tonumber(height) or 0);if height<4 then return true end
  local dx=(tonumber(x) or 0)-(tonumber(focusX) or 0);local dz=(tonumber(z) or 0)-(tonumber(focusZ) or 0)
  if dx*dx+dz*dz<.04 then violations[#violations+1]={tag=tag,reason="tall player-centred geometry",height=height};return false end
  return true
end
function O.violations() return violations end
return O
