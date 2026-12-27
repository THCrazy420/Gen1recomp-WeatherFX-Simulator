# Weather FX 8.5.7 — S490 PRIVATE multi-cohort world cloud trial

**NOT APPROVED for public release. All new switches OFF by default.**

## Scope

S490 implements a deliberately conservative, opt-in way for the existing world
ambient regime to authorize a *population* of two additional independent cloud
decks (low/mid/high roles), rather than forcing a single bank to represent the
whole atmosphere. It uses the existing persistent cloud descriptors, shapes,
family rules, owner IDs, weather clock, advection and renderer. It does not add
another director or sky renderer. **Front-owned nimbostratus/cumulonimbus remain
untouched.** No camera/player/map coordinates participate in family selection,
regime identity, or world-space deck offsets.

Enable for PRIVATE QA only: `CloudArchitecture._S490MixedAmbientCohortsTrial=true`.
The previous rare-cirrostratus S489 selection remains independent and disabled.

## Meteorological and renderer research reviewed BEFORE edits

- WMO Cloud Atlas: ten genera, typical low/middle/high height layers overlap
  and vertically developed clouds are exceptional.
  https://cloudatlas.wmo.int/en/clouds-definitions.html
- Met Office and WMO: partial cloud cover per layer may sum to more than the
  actual fraction of sky covered (overlapping layers). No assumption that extra
  layer demand must increase total sky occupancy.
  https://weather.metoffice.gov.uk/guides/observations/how-we-measure-cloud
  https://cloudatlas.wmo.int/en/total-cloud-cover-and-cloud-amount.html
- Guerrilla Games Nubis3: world-coherent volume modeling and computational
  constraints, not camera-billboard spawning.
  https://www.guerrilla-games.com/read/nubis-cubed
- Actual S489 `CloudArchitecture.lua`, `CinematicAtmos.lua` and `CloudIntentAudit489.lua`
  inspected before implementing this change.

## Guardrails

- Existing ambient clock and clear/sparse weather regimes stay authoritative.
  New cohorts are never requested below 16% world-regime target coverage.
- A planner can choose no extra genus, one, or two. Only ordinary ambient genera
  are eligible and each selected cohort's contribution is conservatively bounded.
- A world-regime serial and stable high/mid/low role determine selection and
  persistent descriptor residency. Layer index changes do not reset cloud ID.
- Changing cohort genus fades out the previous one first. Manual genus previews
  disable extra layers. Turning the experiment OFF returns to the original one
  deck immediately. Sky and storm structures do not get extra precipitation.
- S489's provenance report gains an optional `cohorts` plan-vs-descriptor
  summary. **Descriptor counts do not prove visible framebuffer cloud pixels.**

## QA / exclusions

Run `research/test_s490_multi_cohort_intent.lua` against the actual bundled
LuaJIT for 2,048 world-regime fixtures, sky-amount bounds, storm isolation,
manual preview and opt-in clear behavior. Native Yellow and Crystal should
also cold-load the new source with matching live redpp palette. A genuine
multiple cloud-family 1024x768 scene, persistent multi-owner movement, S476
A/B/A and hardware 24/32/128-ray performance remain release gates, not claims.

No ROM, emulator, save, GPU runtime, user file or external mod is part of this
installer. Public 8.5.6, preferred S476 and private S489 parent stay protected.
