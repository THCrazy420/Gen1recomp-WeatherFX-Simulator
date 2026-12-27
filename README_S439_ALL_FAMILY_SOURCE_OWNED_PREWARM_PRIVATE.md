# Weather FX S439 — ten-genus generated 3D residency scheduling

**PRIVATE / `8.5.7-dev.314` / ALL NEW TRIALS OFF by default / NO AAA ART APPROVAL**

S438 native Yellow and Crystal each showed eight ordinary-family procedural 3D draws but zero confirmed generated S415 material in their short 23-frame staged views. A world-owned generated cloud requires **two complete 128×96×24 R16F volumes**, i.e. 48 slices per owner, under the global S414 limit of **four slices per frame**. With eight concurrently registered owners, the theoretical minimum is 96 GPU frames before all pairs complete. More lighting tweaks cannot solve missing residency.

## S439 source changes

- `lib/CloudResidencyScheduler439.lua`: derives candidate owners only from existing, qualified S415 world-space cloud regions; it runs **before optional frustum culling**, reserves one candidate per ordinary genus, then fills the remaining twelve-owner budget by world-distance and immutable key. Does not invent owners, spawn weather or change cameras; rejects front Ns+embedded Cb, detached fragments and aggregate impostors.
- `lib/CloudVolumeGenerator414.lua`: a shared `register()` method can begin persistent CPU slice generation without first drawing a cloud; `peek()` observes readiness without changing allocation. The original global four slices/frame remains. When S439 is explicitly enabled, at most one complete texture pair (two R16F volumes) uploads per frame. Unuploaded voxel arrays remain intact. OFF-state preserves the original getPair behavior.
- `lib/voxel_atmos/CinematicAtmos.lua`: `CinematicAtmos._S439CloudPrewarmTrial = false`; only in experimental 3D plus S415 mode, feed source regions to scheduler before the 15° frustum cut, use the existing original `FrontVolumeCatalog.unpackVolume` for a bounded upload before drawing, and retain the old shader/density and transparent fallback.
- `research/test_s439_all_family_prewarm.lua`: eight-family concurrent residency tests, negative front/aggregate owners, no owner mutation on camera movement, eventual 16 R16F GPU textures, 4-slice global budget, one-pair upload cap, proper release, and native source integration checks.

## Explicit limitations

- Source tests do not establish visually attractive AAA cloud anatomy or pixel contributions. Existing S415 generated morphology and all ten genera are still visually unapproved.
- The registered eight ordinary families may need ~96+ true rendered frames at the existing global budget. On slow software llvmpipe / 12-ray source-native tests, this can take considerable time. Performance should be measured on a genuine physical GPU at 128+ rays.
- No new sky cards, camera-attached material, increased ray count, fake opacity, shader replacement, weather clock changes or culling exceptions were introduced.
- Nimbostratus and its embedded cumulonimbus daughter cells remain the separate physical front path, protected from S439 ambient prefetch.
- Do not ship S439 enabled without source-matched native Yellow+Crystal A/B, all-family residency and 3D pixel attribution, temporal stability, 15° cull and map-seam testing, and visual approval.

## Acceptance criteria for next passes

First: generate a native source/owner receipt proving full R16F material ack for each ordinary genus after sufficient real frames, and compare native ON/OFF captures with matched seed/weather/camera. Then improve individual genus macro shapes and proper front/ice/liquid weather lifecycle, avoid the visual geometric repetition in S438, and benchmark hardware performance.
