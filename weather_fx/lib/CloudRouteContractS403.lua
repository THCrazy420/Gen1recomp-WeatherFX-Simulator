-- S403 PRIVATE: one genus-to-renderer contract; no weather ownership created.
-- This is intentionally independent of graphics, Settings and CloudArchitecture
-- so it can run unchanged in offline Lua tests and on the live Gen1Recomp host.
local R={}
R.version='S403-route-audit-2'
R.families={
  stratus={mode=0,system='ambient',deck='low',material='liquid-sheet'},
  altostratus={mode=1,system='ambient',deck='mid',material='liquid-sheet'},
  nimbostratus={mode=2,system='front-storm',deck='rain-shield',material='precipitation'},
  cirrostratus={mode=3,system='ambient',deck='high',material='ice-veil'},
  cumulus={mode=4,system='ambient',deck='low-convective',material='liquid-towers'},
  stratocumulus={mode=5,system='ambient',deck='low',material='liquid-cells'},
  altocumulus={mode=6,system='ambient',deck='mid',material='liquid-cells'},
  cirrocumulus={mode=7,system='ambient',deck='high',material='ice-cloudlets'},
  cirrus={mode=8,system='ambient',deck='high',material='ice-filaments'},
  cumulonimbus={mode=9,system='front-storm',deck='deep',material='storm-towers'},
}
-- In the actual CinematicAtmos producer, Cu does NOT belong in the
-- aggregated stratiform path. It is emitted by the separate source-owned
-- S136 3D Cumulus renderer (mode4), with mode10 reserved for distant banks.
-- Expecting all eight ambient families from one producer used to hide this
-- split system from native QA and could lead to a mistaken 'missing cloud' fix.
function R.producerForFamily(family)
  local record=R.families[family]
  if not record then return nil,'unknown-family' end
  if record.system=='front-storm' then return 'stormcell-front-volume' end
  if family=='cumulus' then return 'source-owned-cumulus-volume' end
  return 'family-aggregated-resident-volume'
end
R.validStormFields={[2]=true,[3]=true,[4]=true,[5]=true,[6]=true,
  [8]=true,[9]=true,[10]=true,[11]=true,[12]=true}
local function finiteNumber(n)
  return type(n)=='number' and n==n and n>-1e12 and n<1e12
end
function R.familyForMode(mode)
  for family,record in pairs(R.families) do
    if record.mode==mode then return family end
  end
end
-- A front-owned family MUST NOT be emitted as an ambient volume when the
-- StormCell/Fronts weather tier is live. Legacy/no-front weather retains its
-- original non-storm fallback; this contract does not erase that mode.
function R.ambientEligible(family,isFront,frontTierActive,volumetricFrontLayers)
  local record=R.families[tostring(family or '')]
  if not record then return false,'unknown-cloud-family' end
  if frontTierActive and record.system=='front-storm' then
    return false,'storm-genus-needs-physical-stormcell'
  end
  -- Ice, middle and low ambient genera can be carried on an existing front
  -- without becoming an independent StormCell or Cb density source. Their
  -- volumes keep front-owner keys and the native genus-specific shader mode.
  -- Do NOT hide front-associated cirrus/Cs/Cc: that created missing clouds.
  if isFront and not volumetricFrontLayers then
    return false,'front-tagged-family-needs-3d-layer-authority'
  end
  return true,isFront and 'front-associated-ambient-genus-volume' or 'ambient-family-path'
end
-- S402 trial has previously checked the shader mode ID instead of the
-- physical storm owner. This is the *only* authority for new Field8 source
-- footprint/bounds/lighting gates. Cumulus mode4 and ambient mode9 do NOT pass.
function R.field8CoreEligible(r,owner,options)
  options=options or {}
  if type(r)~='table' or type(owner)~='table' then return false,'missing-descriptor-or-owner' end
  if r.front~=true or r._detachedWispOnly==true or tonumber(r.mode)~=2 then
    return false,'wrong-storm-path'
  end
  if tostring(r.family or '')~='nimbostratus' then return false,'wrong-storm-shield-genus' end
  if not r.key or tonumber(owner.field)~=8 then return false,'not-original-field8-stormcell' end
  if options.requireVdb and not options.vdbReady then return false,'3d-source-not-bound' end
  if options.requireS88 and not options.s88Ready then return false,'convective-root-not-bound' end
  if options.requireOrdered and not options.orderedReady then return false,'source-ray-route-not-bound' end
  return true,'physical-field8-embedded-convection'
end
-- The return label separates meteorological family from shader mode. A live
-- Field8 nimbostratus descriptor legitimately owns an embedded cumulonimbus
-- VDB; this is NOT equivalent to assigning Field8 to plain mode9.
function R.inspect(r,owner,flags)
  flags=flags or {}
  if type(r)~='table' then return {status='FAIL',reason='missing-region'} end
  local family=tostring(r.family or '')
  local mode=tonumber(r.mode)
  if not finiteNumber(mode) or mode%1~=0 then return {family=family,status='FAIL',reason='invalid-mode'} end
  if r._detachedWispOnly then
    if r.front==true and mode==4 then
      return {family='cumulonimbus',status='PASS',system='storm-detached-fragment',mode=mode,material='detached-3d-wisp'}
    end
    return {family=family,status='FAIL',mode=mode,reason='detached-wisp-on-other-path'}
  end
  if r.front==true then
    if family=='nimbostratus' and mode==2 then
      local field=owner and tonumber(owner.field) or nil
      if field==8 then
        return {family=family,status='PASS',system='physical-stormcell',mode=mode,material='shield-plus-field8-vdb',embedded='cumulonimbus'}
      end
      if field and not R.validStormFields[field] then
        return {family=family,status='FAIL',mode=mode,reason='invalid-storm-field-'..field}
      end
      return {family=family,status=field and 'PASS' or 'WARN',system='physical-stormcell',mode=mode,
        material=field and ('rain-shield-with-field-'..field) or 'rain-shield',
        reason=not field and 'owner-data-not-available' or nil}
    elseif family=='cumulonimbus' and mode==4 then
      return {family=family,status=owner and 'PASS' or 'WARN',system='physical-stormcell',mode=mode,material='orphan-core-3d',reason=not owner and 'owner-data-not-available' or nil}
    else
      return {family=family,status='FAIL',mode=mode,reason='unexpected-front-family-mode'}
    end
  end
  if mode==10 and family=='cumulus' then
    return {family=family,status='PASS',mode=mode,system='ambient',material='far-cumulus-bank'}
  end
  local record=R.families[family]
  if not record then return {family=family,status='FAIL',mode=mode,reason='unknown-family'} end
  if record.mode~=mode then
    return {family=family,status='FAIL',mode=mode,reason='family-mode-mismatch-expected-'..record.mode}
  end
  if flags.frontTierActive and record.system=='front-storm' then
    return {family=family,status='FAIL',mode=mode,reason='storm-family-in-ambient-system'}
  end
  return {family=family,status='PASS',system='ambient',mode=mode,material=record.material}
end
-- Cross-check against the weather Director's published taxonomy; a drift in
-- a new genus must fail in CI instead of silently mapping to cumulus.
function R.checkTaxonomy(taxonomy)
  if type(taxonomy)~='table' then return false,'missing-cloud-taxonomy' end
  local count=0
  for family,record in pairs(R.families) do
    count=count+1
    if type(taxonomy.FAMILY_SYSTEMS)~='table' or
       type(taxonomy.FAMILY_SYSTEMS[family])~='table' or
       taxonomy.FAMILY_SYSTEMS[family].owner~=record.system then
      return false,'taxonomy-divergence:'..family
    end
  end
  for family in pairs(taxonomy.FAMILY_SYSTEMS or {}) do
    if not R.families[family] then return false,'unknown-system-family:'..tostring(family) end
  end
  if count~=10 then return false,'expected-ten-families' end
  return true,'ten-family-director-agreement'
end
return R
