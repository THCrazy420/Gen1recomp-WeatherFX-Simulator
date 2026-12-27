-- S416 PRIVATE / OFF by default: one pure lifecycle/formation controller for
-- WORLD-OWNED cloud identities in the existing ambient 3D volume renderer.
-- No independent weather clock, new births, camera state or random reseeding.
local V=...
local Grammar=V.require('CloudFormationSystem413')
local M={}
local min,max=math.min,math.max
local function clamp(v,a,b)
  if type(v)~='number' or v~=v or v==math.huge or v==-math.huge then return a end
  return max(a,min(b,v))
end
local function smooth(v) v=clamp(v,0,1);return v*v*(3-2*v) end
-- Members carry lifecycleU authored by CloudArchitecture; a dedicated Cu
-- descriptor has an independent physical ID. This is order invariant and never
-- advanced by draw calls, FPS, culling, seeking or camera position.
function M.ownerAge(region)
  if type(region)~='table' then return nil,'invalid-region' end
  local total,weight=0,0
  local function accumulate(c)
    if type(c)~='table' then return end
    local u=tonumber(c.lifecycleU)
    if u and u==u and u>=0 and u<=1 then
      local w=clamp(tonumber(c.fadeAlpha) or .75,.05,1)
      total=total+u*w;weight=weight+w
    end
  end
  if region._S136CuOwner then accumulate(region._S136CuOwner)
  elseif type(region.members)=='table' then
    for i=1,#region.members do accumulate(region.members[i]) end
  end
  if weight<=0 then return nil,'missing-authoritative-life' end
  return total/weight,'authoritative-cloud-lifecycle'
end
-- A and B are two compatible 3D volumes of the same immutable owner. A→B
-- interpolation is driven by its actual world lifecycle, not fixed 18% or an
-- arbitrary render frame. Late clearing gently erodes low density instead of
-- darkening the whole cloud. Defaults fail closed when metadata is absent.
function M.controls(region,recipe)
  if not recipe or not Grammar.GRAMMAR[recipe.family] then return nil,'unknown-recipe' end
  local age,why=M.ownerAge(region)
  if not age then return nil,why end
  local life=Grammar.lifecycle(recipe,age,{humidity=recipe.humidity})
  if not life or life.owner~=recipe.key then return nil,'mismatched-lifecycle-owner' end
  -- S562: the world population's independent growth/dissolution clocks are
  -- authoritative. A preexisting mature cloud must not shrink to a fraction
  -- of its volume simply because its chronological lifetime is young.
  local c=region._S136CuOwner or (region.members and region.members[1])
  local o=c and c._s559Owner
  if o and not region.front and o.family==recipe.family and (recipe.family~='stratocumulus' or recipe._s640Sc) then
    local growth=smooth(o.age/math.max(1,o.grow))
    local decay608=V.require('CloudDecay608')
    local erosion=decay608._S608AmbientErosionTrial and decay608.ambientErosion(o,o.age) or smooth((o.age-(o.life-o.dissolve))/math.max(1,o.dissolve))
    local mix=clamp(.05+.90*smooth((age-.04)/.90),0,1)
    return {age=age,mix=mix,opacity=clamp(c._s562PhysicalFade or c.fadeAlpha,0,1),
      growth=growth,dissolution=erosion,erosion=erosion*(.016+.050*life.entrainment),
      sourceOwner=life.owner},'persistent-world-clock'
  end
  local rise=smooth(age/.26)
  local clear=smooth((age-.78)/.22)
  local alpha=clamp(rise*(1-.39*clear)*(.96+.04*life.condensation),0,1)
  local erosion=clamp(clear*(.016+.050*life.entrainment),0,.065)
  local mix=clamp(.05+.90*smooth((age-.04)/.90),0,1)
  return {age=age,mix=mix,opacity=alpha,erosion=erosion,sourceOwner=life.owner},'source-authoritative'
end
return M
