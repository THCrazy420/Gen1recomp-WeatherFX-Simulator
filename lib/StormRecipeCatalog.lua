-- S169 PRIVATE: DATA-ONLY storm organization recipes, not new weather authority.
-- Existing StormCells/Fronts own birth, movement, duration, weather and saving.
-- Existing Types channels own actual wind/precipitation/lightning effects.
-- This catalog builds bounded persistent *composition descriptors* for future
-- shared 3D cloud, wind and precipitation consumers. It spawns nothing.
-- No renderer, atlas, sky, cloud opacity, particle ownership or game settings.
local M={}
local registry={}
local order={}
local allowedFamily={
  stratus=true,stratocumulus=true,cumulus=true,cumulonimbus=true,
  nimbostratus=true,altocumulus=true,altostratus=true,
  cirrus=true,cirrostratus=true,cirrocumulus=true,
}
local organizations={isolated=true,cluster=true,line=true,stratiform=true,band=true,dry_front=true}
local function clamp(x,a,b) return math.max(a,math.min(b,tonumber(x) or a)) end
local function unit(n)
  n=tonumber(n) or 1
  n=n%2147483629
  return ((n*48271+12820163)%2147483629)/2147483629
end
local function hash(seed,index,salt)
  -- Deterministic across save, update order and machine; no random state.
  local x=((tonumber(seed) or 1)%2147483629)
  x=(x+index*131071+salt*32771)%2147483629
  return unit(x)
end
local function copy(t)
  local out={}
  for k,v in pairs(t) do
    if type(v)=='table' then out[k]=copy(v) else out[k]=v end
  end
  return out
end
function M.validate(spec)
  if type(spec)~='table' then return false,'recipe must be a table' end
  if type(spec.id)~='string' or not spec.id:match('^[a-z][a-z0-9_]*$') then
    return false,'invalid recipe id'
  end
  if not organizations[spec.organization] then return false,'invalid organization' end
  if type(spec.clouds)~='table' or #spec.clouds<1 or #spec.clouds>6 then
    return false,'clouds must have 1..6 roles'
  end
  local total=0
  for i,part in ipairs(spec.clouds) do
    if type(part)~='table' or not allowedFamily[part.family] then
      return false,'unknown cloud genus at role '..i
    end
    if type(part.weight)~='number' or part.weight<=0 or part.weight>10 then
      return false,'invalid cloud role weight'
    end
    total=total+part.weight
  end
  if total<=0 then return false,'empty distribution' end
  if type(spec.cells)~='number' or spec.cells~=math.floor(spec.cells)
     or spec.cells<1 or spec.cells>6 then return false,'cells outside 1..6' end
  if type(spec.phases)~='table' or #spec.phases~=5 then return false,'five lifecycle phases required' end
  local expected={'development','approach','mature','weakening','clearing'}
  for i=1,5 do if spec.phases[i]~=expected[i] then return false,'phase order invalid' end end
  return true
end
function M.register(spec)
  local ok,err=M.validate(spec)
  if not ok then return false,err end
  if registry[spec.id] then return false,'recipe id already registered' end
  local clone=copy(spec)
  registry[spec.id]=clone
  order[#order+1]=spec.id
  return true
end
function M.get(id)
  local spec=registry[id]
  return spec and copy(spec) or nil
end
function M.ids()
  local out={};for i,id in ipairs(order) do out[i]=id end;return out
end
local phases={'development','approach','mature','weakening','clearing'}
local function define(id,organization,cells,clouds)
  local ok,err=M.register({id=id,organization=organization,cells=cells,clouds=clouds,
    phases=phases})
  assert(ok,err)
end
-- Reuse these as compositions. They are not yet claims of physically solved
-- supercell rotation, squall-line gust fronts, or numerical advection.
define('isolated_convection','isolated',1,{{family='cumulonimbus',weight=4},{family='cumulus',weight=2},{family='cirrus',weight=1}})
define('multicell_convection','cluster',4,{{family='cumulonimbus',weight=4},{family='cumulus',weight=2},{family='nimbostratus',weight=1},{family='cirrus',weight=1}})
define('squall_line','line',6,{{family='cumulonimbus',weight=5},{family='nimbostratus',weight=2},{family='cirrus',weight=1}})
define('stratiform_rain','stratiform',2,{{family='nimbostratus',weight=5},{family='altostratus',weight=2},{family='stratus',weight=1}})
define('winter_front','band',3,{{family='nimbostratus',weight=5},{family='altostratus',weight=2},{family='stratocumulus',weight=1}})
define('dry_gust_front','dry_front',1,{{family='stratocumulus',weight=3},{family='altocumulus',weight=1}})
define('showers','cluster',3,{{family='cumulus',weight=3},{family='cumulonimbus',weight=1},{family='stratocumulus',weight=1}})

-- Match existing WEATHER CHANNELS, not guessed weather names. Optional real
-- climate inputs can refine this, but absence is NOT evidence of instability,
-- humidity or shear. This is an organizational fallback, not a forecast model.
function M.choose(weather,seed,opts)
  opts=opts or {}
  if opts.explicitRecipe and registry[opts.explicitRecipe] then return opts.explicitRecipe,'explicit' end
  local rain=clamp(opts.rain,0,1)
  local snow=clamp(opts.snow,0,1)
  local hail=clamp(opts.hail,0,1)
  local strike=tonumber(opts.strike) or 0
  local sand=clamp(opts.sand,0,1)
  local ash=clamp(opts.ash,0,1)
  local cold=opts.temperature~=nil and tonumber(opts.temperature)<=2
  local size=opts.sizeClass or 'regional'
  -- Regional Dragon Storms carry rain, ice, sand and thunder together.
  -- Keep the wet, electrical center in the storm's composition at birth.
  if opts.regionalSize and weather=='DRAGONSTORM' and strike>0 and rain>.15 and snow>.15 then
    if (size=='synoptic' or size=='broad') and (opts.shear or 0)>.42 then return 'squall_line','mixed_storm_shear' end
    return 'multicell_convection','mixed_storm'
  end
  if sand>.15 or ash>.15 then return 'dry_gust_front','channel' end
  if (snow>.18 or (hail>.20 and cold)) then return 'winter_front','channel' end
  if strike>0 then
    if (size=='synoptic' or size=='broad') and (opts.shear or 0)>.42 then
      return 'squall_line','channel_and_shear'
    end
    if size=='cell' and (opts.shear or 0)<.20 then return 'isolated_convection','channel_and_size' end
    return (hash(seed,3,11)>.68 and 'isolated_convection' or 'multicell_convection'),'channel'
  end
  if rain>.42 then return 'stratiform_rain','channel' end
  return 'showers','fallback_unqualified'
end
local function chooseRole(recipe,seed,i)
  local total=0
  for _,r in ipairs(recipe.clouds) do total=total+r.weight end
  local t=hash(seed,i,151)*total
  for _,r in ipairs(recipe.clouds) do
    t=t-r.weight
    if t<=0 then return r.family end
  end
  return recipe.clouds[#recipe.clouds].family
end
-- Pure immutable-by-value descriptions. Storm cells continue being owned by
-- StormCells; these are potential morphology/support *slots*, not real extra
-- spawned cloud objects or independent storm cells. No camera information.
function M.composeInto(recipeId,seed,lifeU,env,out)
  local recipe=registry[recipeId]
  if not recipe then return nil,'unknown recipe' end
  out=out or {};out.id=recipeId;out.organization=recipe.organization
  out.seed=tonumber(seed) or 1
  out.phase=lifeU<.17 and 'development' or lifeU<.34 and 'approach' or
    lifeU<.72 and 'mature' or lifeU<.90 and 'weakening' or 'clearing'
  out.physicalSimulation='proxy_only'
  local slots=out.slots or {};out.slots=slots
  local n=recipe.cells
  for i=1,n do
    local slot=slots[i] or {};slots[i]=slot
    local a=hash(seed,i,7);local b=hash(seed,i,19);local jitter=hash(seed,i,41)
    if recipe.organization=='line' or recipe.organization=='band' then
      slot.along=-.10+.18*(a-.5)
      slot.cross=(i-(n+1)/2)/math.max(1,(n-1)/2)*.76+.08*(b-.5)
    elseif recipe.organization=='stratiform' then
      slot.along=(i-(n+1)/2)*.36+.10*(a-.5)
      slot.cross=(b-.5)*.42
    else
      local angle=(i-1)/n*6.2831853+(a-.5)*.85
      local radius=.15+.44*b
      slot.along,slot.cross=math.cos(angle)*radius,math.sin(angle)*radius
    end
    slot.seed=math.floor(1+hash(seed,i,89)*2147483000)
    slot.family=chooseRole(recipe,seed,i)
    slot.birthFraction=(i-1)/n*.24+.08*jitter
    slot.growth=clamp((lifeU-slot.birthFraction)/.25,0,1)
    slot.dissipation=clamp((lifeU-.75)/(1-.75),0,1)
    slot.strength=slot.growth*(1-slot.dissipation)
  end
  for i=n+1,#slots do slots[i]=nil end
  return out
end
function M.intoCell(c,out)
  if type(c)~='table' then return nil,'missing persistent StormCell' end
  return M.composeInto(c.recipeId or 'showers',tonumber(c.cloudSeed) or tonumber(c.id) or 1,
    clamp((tonumber(c.age) or 0)/math.max(1,tonumber(c.life) or 1),0,1),nil,out)
end
return M
