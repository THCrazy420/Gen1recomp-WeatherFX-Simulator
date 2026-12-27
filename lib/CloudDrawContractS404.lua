-- Weather FX S404: diagnostic source->shader->owner receipts from real GPU draw submissions.
-- Immutable, pure-Lua checks. No new cloud ownership or production art modes.
local Routes
local D={version='S404-draw-provenance-1'}
function D.setRoutes(contract)
  assert(type(contract)=='table' and type(contract.inspect)=='function'
    and type(contract.producerForFamily)=='function','missing-canonical-route-contract')
  Routes=contract
end
local function finite(n)
  return type(n)=='number' and n==n and n~=math.huge and n~=-math.huge
end
local function state(ok,why)
  return ok,why or (ok and 'matched' or 'unknown')
end
-- Matched lighting is unsafe if the density producer/profile, animation
-- pair or world-to-atlas transform differs. A missing explicit transform
-- attestation always vetoes S402's independent footprint expansion.
function D.matchLight(p)
  if type(p)~='table' then return state(false,'missing-light-contract') end
  if p.nativeVdbReady~=true then return state(false,'density-frames-unbound') end
  if not p.lightReady then return state(false,'light-frame-pair-unbound') end
  if not p.densityA or not p.densityB or not p.lightA or not p.lightB then
    return state(false,'missing-bound-texture-pair')
  end
  if type(p.densityProfile)~='string' or p.densityProfile=='' or
     type(p.lightProfile)~='string' or p.lightProfile=='' or
     p.densityProfile~=p.lightProfile then
    return state(false,'density-light-profile-divergence')
  end
  if not finite(p.densityFrameA) or not finite(p.densityFrameB) or
     not finite(p.lightFrameA) or not finite(p.lightFrameB) or
     p.densityFrameA~=p.lightFrameA or p.densityFrameB~=p.lightFrameB then
    return state(false,'density-light-animation-frame-divergence')
  end
  if p.worldFootprintExpanded and p.registeredWorldTransform~=true then
    return state(false,'enlarged-storm-light-transform-not-calibrated')
  end
  return state(true,'matched-density-light-owner-frames')
end
-- Only count an actual draw as proof of a GPU *submission*; pixel contribution
-- requires independent unmodified native framebuffers/attribution tests.
function D.inspectDraw(p)
  if type(p)~='table' then return {status='FAIL',reason='missing-draw-record'} end
  local r=p.region
  if type(r)~='table' then return {status='FAIL',reason='missing-source-region'} end
  if not Routes then return {status='FAIL',reason='route-contract-not-registered'} end
  local owner=p.owner
  local route=Routes.inspect(r,owner,{frontTierActive=p.frontTierActive==true})
  local producer=p.producer or 'not-reported'
  local out={family=route.family,mode=route.mode,owner=r.key or '',field=owner and owner.field or nil,
    producer=producer,system=route.system,material=route.material,
    shader=p.shader or 'not-reported',densityProfile=p.densityProfile or 'procedural-fallback',
    densityBound=p.nativeVdbReady==true,lightProfile=p.lightProfile or 'two-live-probe-fallback',
    lightBound=p.lightBound==true,worldFootprintExpanded=p.worldFootprintExpanded==true,
    status=route.status,reason=route.reason or 'valid-owner-route'}
  if route.status=='FAIL' then return out end
  local expected=Routes.producerForFamily(route.family)
  if r._detachedWispOnly then expected='storm-detached-fragment' end
  if r.front and (route.system=='physical-stormcell') then expected='stormcell-front-volume' end
  if expected~=producer then
    out.status='FAIL';out.reason='actual-producer-mismatch:'..tostring(expected);return out
  end
  if p.field8TrialActive and (p.nativeVdbReady~=true or not Routes.field8CoreEligible(r,owner)) then
    out.status='FAIL';out.reason='field8-source-not-qualified';return out
  end
  if out.lightBound and p.lightContractValid~=true then
    out.status='FAIL';out.reason='unverified-light-source-coupling';return out
  end
  if out.status=='PASS' and p.nativeVdbReady~=true and r.front then
    out.status='WARN';out.reason='native-vdb-unbound-procedural-fallback'
  elseif out.status=='PASS' and p.premiumPath~=true and not r.front then
    out.status='WARN';out.reason='default-material-not-certified-premium-3d'
  end
  return out
end
return D
