-- One immutable sampler request, running in the host's restricted job environment.
-- V.mod:read supplies only Weather FX's own local modules. The host job has no
-- filesystem, game, network or graphics access. Legacy workers share this code.
local j,stop,session=...
-- A legacy channel owns a private VM and one immutable installation.
-- Share only its sampler modules, never an owner, recipe or material.
-- Managed jobs instead receive a fresh sandbox and selected sources.
local G=session and session.generator
if not G then
  local code=j.code
  local V,loaded={},{}
  function V.require(name)
    if not loaded[name] then
      local src=assert(code[name],'unknown CPU sampler '..tostring(name))
      local f=assert((loadstring or load)(src,'@weather_fx/lib/'..name..'.lua'))
      loaded[name]=assert(f(V))
    end
    return loaded[name]
  end
  function V.samplerImport(name)
    if code[name] then return V.require(name) end
  end
  G=V.require('CloudVolumeGenerator414')
  if session then session.generator=G end
end
local function sample(j)
  local w,d,h=j.dims[1],j.dims[2],j.dims[3]
  -- The sampler owns a plain-data copy. Only one age is live at a time.
  -- Keep the first horizontal work grid until the last B slice has
  -- reused it. No renderer, other owner or later job can borrow the grid.
  if j.recipe._roll693 then j.recipe._s640Sc=j.recipe._s658.roll end
  local scratch=j.recipe._s658 or j.recipe._s672 or j.recipe._s640Sc
  if scratch then scratch._grid693={} end
  local result={ticket=j.ticket,key=j.key,material={}}
  for age=1,2 do
    local m={samples=0,occupied=0,mass=0,peak=0,columnMass={}}
    local layers={}
    for layer=1,d do
      if stop and stop:peek() then
        if scratch then scratch._grid693=nil end
        return {ticket=j.ticket,cancelled=true}
      end
      layers[layer]=G.makeSlice(j.recipe,layer,age-1,w,h,d,m)
    end
    G.finishColumns690(m,w,h,j.recipe.family,layers)
    result[age]=table.concat(layers)
    result.material[age]=m
  end
  if scratch then scratch._grid693=nil end
  return result
end
-- Only managed covered-load jobs can carry two independent recipes. Both
-- use the same immutable sampler modules and have separate result buffers.
local result=sample(j)
if j.second684 then result.second684=sample(j.second684) end
return result
