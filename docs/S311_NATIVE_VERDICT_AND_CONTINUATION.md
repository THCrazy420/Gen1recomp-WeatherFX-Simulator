# Weather FX S311 — completed physical-altitude correction (PRIVATE)

**Current private coded checkpoint:** 8.5.7-dev.201 (S311). Not public; all trials OFF by default; not AAA approved.

## Actual accomplishment

S310 correctly extended Field 8 from 24 to 32 physical vertical voxel layers and retained all 24 original source layers. However, its registered UV coordinate was incorrectly used for *wind shear and eddy vertical phase*. At old cloud height `h`, S310 motion used `0.75*h + 0.25` rather than the actual storm's `h`. That shifted original 3D density horizontally when the extended atlas was enabled.

S311 separates physical storm-relative height from texture sample height. The new shader samples S310's 32-layer volume normally, but uses the **pre-extension physical altitude for wind deformation**. The original core's shear/eddies now match its original 24-layer world-space mapping and the new lower 8 layers extend below the source base without moving the original towers.

CPU: 40,000 independent randomized mirror comparisons across original and extra basal layers; max S311 vs original XZ UV error 0, old S310 drift up to 0.1786875 UV. All 343 R16F files byte-identical to S310, including all original converted frames, prior derived assets, and the S310 expanded volume.

Native: Gen1Recomp 0.3.20 with original Yellow and Crystal cartridges, Battle Art 1.11.0/2.1.2, disposable copies of the protected Fly golden saves, GBA palette, source owner Field 8 frames 192/216. **Yellow 14/14, Crystal 14/14 original captures; both exited zero.** S310/S311 A/B front/side/up/diagnostic and OFF/rollback checkpoints; source owner ID preserved, deep-blue Crystal sky and cull guard checks passed. Original unmodified buffers and raw logs are archived. No actual hardware GPU benchmarks.

## Visual assessment

The change keeps the original cloud positioned correctly and removes a physical-registration error. The completed Yellow/Crystal screenshots still show a diffuse, relatively level cumulonimbus underside; Crystal camera angle clips the larger cloud near the right edge. This patch alone does not visibly reconstruct realistic pannus/virga or solve distant precipitation. **No cloud artwork approved.** S310 remains available as direct A/B; S308/S305/S282/public 8.5.6 remain protected.

## What's left

- Add genuinely irregular VDB-rooted underside features in the extra 8 layers, without vertical stripes / hanging columns / camera-locked sheets. Use physical-coordinate same-ray view+light integration and source-driven volume morphology, and reject if the native silhouette worsens.
- Fix separated feeder/horizon/tower anatomy, the narrow Field 8 and fragmented Field 6, without undoing the S296 lighting gains.
- Distinct cloud families, sun/multiple scattering and conservatively accelerated ray skipping after correctness proof.
- Distant rain/snow continuity to ground, dynamic storm evolution, night/sunset/FPV/third-person angles, hardware GPU p50/p95 performance and user visual approval.

## Recovery

Install the complete source ZIP's `weather_fx/` folder as a normal private mod. All S311 switches OFF by default, especially `CinematicAtmos._S311PreservePhysicalShearTrial=false`. To compare, enable the entire S310 source-anatomy prerequisite chain *only in disposable native testing* and toggle the S311 flag. `S311_SOURCE_INTEGRITY.json` records byte hashes; `S311_NATIVE_YELLOW_CRYSTAL_QA_RECEIPT.json` and original screenshots preserve exact QA. No cartridge, protected save, font, or game executable is redistributed.
