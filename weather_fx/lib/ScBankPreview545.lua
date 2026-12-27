-- Session-local renderer settings for the in-game bank comparisons.
-- The source generator owns the revision and its staged texture handoff.
local V = ...
local M = {}

local renderFlags = {
  _S137AllCloudVolumesManualTrial = true,
  _S415AmbientGeneratedVdbTrial = true,
  _S418GeneratedVolumePresentationTrial = true,
  _S439CloudPrewarmTrial = true,
  _S493HomogeneousFamilyShaderTrial = true,
  _S496ActiveUniformGuardTrial = true,
  _S505SpecializedMemberUniformTrial = true,
  _S533IncidentTransportTrial = true,
  _S545PhaseDirectionTrial = false,
  _S534NoDoubleWeatherToneTrial = true,
  _S536NoDoubleSkyEnergyTrial = true,
  _S236AllCloudRayStepsManual = 24,
  _S240SculptAnatomyManualTrial = true,
  _S240SkyTransportManualTrial = true,
  _S241WeatherColorManualTrial = true,
  _S242DefinitionModeManualTrial = 3,
}
-- Normal 3D Fronts keeps the selected ray count, lighting and sculpt presets.
-- These switches only deliver and bind complete world-owned material pairs.
local variationRenderFlags={
  _S137AllCloudVolumesManualTrial=true, _S415AmbientGeneratedVdbTrial=true,
  _S418GeneratedVolumePresentationTrial=true, _S439CloudPrewarmTrial=true,
  _S493HomogeneousFamilyShaderTrial=true, _S496ActiveUniformGuardTrial=true,
  _S505SpecializedMemberUniformTrial=true
}
local sourceFlags = {
  _S531AllGenusSourceAnatomyTrial = true,
  _S532AtomicRevisionHandoffTrial = true,
  _S538ShearedStratocumulusDeckTrial = true,
  _S540StratocumulusFoldTrial = true,
  _S541RegionalStratocumulusTrial = true,
  _S542RegionalScBankTrial = true,
  _S545ScRollReliefTrial = false,
  _S546ShearedFoldsTrial = false,
}

local function rememberAndSet(target, flags, saved)
  for key, value in pairs(flags) do
    -- Save nil as well as false. Other private experiments can be active before
    -- the menu opens, and some nil values delegate authority to another option.
    saved[#saved + 1] = {target = target, key = key, previous = target[key]}
    target[key] = value
  end
end

function M.select(renderer, choice, varied, rays)
  choice=choice or 'off'
  local sheared = choice == 'sheared'
  local sculpted = choice == 'rolls' or choice == 'sunlit' or sheared
  local bank=choice=='bank' or sculpted
  varied=varied==true
  if not bank and not varied then
    for _, entry in ipairs(M.saved or {}) do
      entry.target[entry.key] = entry.previous
    end
    M.saved, M.generator, M.choice, M.varied, M.renderer = nil, nil, nil, nil, nil
    return
  end
  -- The sheared preset used to force 24 steps after the Fronts menu had
  -- selected a different count. Apply edits even on a cached bank. The
  -- original isolated preview still uses its 24-step reference.
  if choice == M.choice and varied == M.varied and renderer==M.renderer then
    if bank and rays then renderer._S236AllCloudRayStepsManual=rays end
    return
  end
  if M.saved then M.select(renderer,'off',false) end
  do
    M.generator = V.require('CloudVolumeGenerator414')
    M.saved = {}
    rememberAndSet(renderer, bank and renderFlags or variationRenderFlags, M.saved)
    if bank then
      if rays then renderer._S236AllCloudRayStepsManual=rays end
      rememberAndSet(M.generator, sourceFlags, M.saved)
    else
      rememberAndSet(M.generator, {_S531AllGenusSourceAnatomyTrial=true,
        _S532AtomicRevisionHandoffTrial=true},M.saved)
    end
    if varied then
      rememberAndSet(renderer,{_S416AmbientLifecycleTrial=true,_S417AmbientMorphodynamicsTrial=true},M.saved)
      rememberAndSet(M.generator,{_S555OwnerMaterial=true},M.saved)
      rememberAndSet(V.require('CloudFormationSystem413'),
        {_S497IndependentGenusVariationTrial=true},M.saved)
    end
  end
  if bank then
    M.generator._S545ScRollReliefTrial = sculpted
    M.generator._S546ShearedFoldsTrial = sheared
  end
  if bank then renderer._S545PhaseDirectionTrial = choice == 'sunlit' or sheared end
  M.choice, M.varied, M.renderer = choice or 'off', varied, renderer
end
return M
