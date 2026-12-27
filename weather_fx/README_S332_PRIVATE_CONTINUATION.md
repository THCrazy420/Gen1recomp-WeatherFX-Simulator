# Weather FX S332 / 8.5.7-dev.222 — PRIVATE engineering checkpoint

## Critical status

Latest editable experimental build, not public or AAA visually approved. Built directly from *full* protected S328 / dev.218. Original user VDBs, S326 and all rollbacks remain untouched. The S329/S330/S332 trials are OFF by default. Never claim actual cloud visual success without original Yellow + Crystal native 35°/side/up/horizon/day/sunset evidence, and never claim real hardware GPU qualification from software OpenGL.

## New source assets, maps and intent

- S329: `assets/front_cb_s329_private/field_8/frame_*.r16f`: eight 256×192×32 genuinely 3D source-rooted lobe-definition volumes (slices 3–8 updated). Lower 3 tip slices and upper 23 original-parent slices remain bit-identical to S326. The lower occupancy expansion averages ~55% at density threshold .12; minimum lower-parent connection remains ~99.82%. This is measured source geometry only, NOT visual AAA approval.
- S329: `assets/front_s322_light_private/s329/field_8/frame_*.rgba16f`: eight source-matched 128×96×32 four-azimuth 3D light-column volumes, plus `lib/S329SourceHull.lua` conservative A/B animated frame hull.
- S330: `frontS330SourceSkyTransport`: estimates skylight access from the source volume's four upward columns and uses a bounded forward/backward phase. It does not change cloud density/alpha, weather identity or frame sampling.
- S331: exact atlas-profile matching and release on toggle/switch; cached failures are not repeatedly loaded each frame. GPU volumes remain 4-frame LRU per active bank.
- S332: optional 4-point physically world-space solar-source probe when the actual sun is near the horizon. No extra render pass, but extra 3D texture reads on this branch. Needs physical GPU FPS tests.

## Trial flags and dependencies

In disposable test only (never default ON): `CinematicAtmos._S329RootedLobeDefinitionTrial=true` requires the established pre-S326 source chain, including _S283GeneralVdbMaterialManualTrial, _S290SourceConditionedTrial, _S294NativeRidgeMaterialTrial, _S297SourceAtlasTrial, _S298NativeTissueCalibrationTrial, _S299BoundedFrankenstormTrial, _S300NativeAtlasCompositionTrial, _S301SourceCentroidTurretsTrial, _S303LiftedNativeTowersTrial, _S304ExpandedNativeAtlasTrial, _S305AtlasYoungerMorphologyTrial, _S306FlankingInflowUnionTrial, _S307CoalescedUnderbaseTrial, _S308RestoreNativeUnderbaseTrial, _S309RootedPannusTrial, _S310ExpandedBasalVolumeTrial, _S311PreservePhysicalShearTrial, _S312VdbRootedPannusTrial, _S315RootedFingersTrial, _S316ConnectedRootTrial, _S326VisibleRootLoftTrial. S329 builds only on an actual Field 8 parent with S311 active. S314/S318 are independent trial banks.

`_S322SourceLightTrial=true` chooses matched `s329` only when active source is S329; `_S324SourceHullClipTrial`, `_S325SourceScatterTrial` and `_S323CoreSampleStratificationTrial` are separate opt-in controls. `_S330SourceSkyTransportTrial=true` requires S322 active. `_S332ExactSunsetRayTrial=true` requires S322 active and actual sun y between .025 and .38 (not for full midday). The source-light frame and camera frame use the same world StormCell identity and frame A/B interpolation. Only 3D atlas sources can reach these uniforms.

## QA facts

- S329 original-source density/morphology verification, all eight frames: PASS.
- S329 source sunlight and swept hull generation: PASS.
- All 71 original VDBs and earlier 8 S326 volumes SHA unchanged: PASS.
- Lua parser (CinematicAtmos and all new/edited modules): PASS.
- S317 original 15,000 shared-ray/partition regression: PASS.
- Lua cache failure/recovery test: PASS (no 55 consecutive repeated reads of failed frame).
- Real LÖVE/OpenGL software GL shader compile / volume upload / shader sample / release: PASS.
- Original Yellow 0.3.20 + Battle Art 1.11.0: PASS source/light actual GPU upload and cleanup.
- Original Crystal 0.3.20 + Battle Art Gen2 2.1.2: PASS source/light actual GPU upload and cleanup.
- Native *rendered S329 ON vs S328 OFF* gameplay visual A/B: NOT PERFORMED.
- Physical GPU speed, VRAM and daylight/sunset hardware profiles: NOT PERFORMED.
- S332 is NOT player default, public release or AAA-art-approved.

See `research/S332_COMPLETE_INTEGRITY_QA.json` and `research/S332_*_NATIVE_VOLUME_UPLOAD.log`, `research/S332_GPU_SHADER_SOURCE_QA.log`, original geometry and light manifests. All source programs to rebuild the new assets are supplied in research.

## Next priorities

1. Obtain original Yellow+Crystal S329 ON/OFF native 35° FPV/low/high/horizon/sunset images and reject bad shape. The user does not want time wasted on Library screenshot-browsing issues.
2. If still a flat band, inspect Ns/core ordering and shield source ownership with existing S302/S313 A/B instrumentation BEFORE changing the artwork again.
3. Compare coherent overhang/valley lighting at noon, overhead, and sunset; tune real solar column normalization, ambient scattering and long-distance haze.
4. Give other families their own source-matched anatomy, cloud class weather logic, and storm life cycles. Continue true far precipitation continuity.
5. Hardware GPU 15° culling, VRAM/cache capacity, driver compatibility and gameplay fps. No visual downgrade or jitter introduced.
6. Protect public 8.5.6, S312 QA rollback, S282 preferred art and preceding S328 complete editable checkpoint.

## Build identity

S329=dev.219, S330=dev.220, S331=dev.221, S332=dev.222. S332 is a single cumulative, standalone ROM-free source/installer. External dependencies Gen1Recomp 0.3.20, Yellow/Crystal cartridges and Battle Art mods are test-only and not included.
