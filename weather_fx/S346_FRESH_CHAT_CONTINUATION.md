# Weather FX S346 / 8.5.7-dev.236 — private cloud-family geometry, native QA

## Identity and safe recovery

- **Latest coded private checkpoint:** S346 / `8.5.7-dev.236`, full editable source with original VDB assets (ROM-free).
- **Immediate protected rollback:** S343 / `8.5.7-dev.233` complete editable source, exact source-recovery delta over S340.
- **Independent protected earlier base:** S340 / `8.5.7-dev.230` complete full source, visual/native QA.
- **Public release:** 8.5.6, untouched.
- Preserve S282 preferred visual rollback, S312 verified baseline, S314 complete handoff, S340 and S343.

## New S344–S346 private code

All changes reside in `lib/voxel_atmos/CinematicAtmos.lua`, are OFF by default, and are not AAA visual approved.

1. S344 `_S344NimbostratusDepthTrial`: world-space, source-rooted **same-StormCell** shield thickness and layered lower-boundary variation. Requires S341 `_S341StormFamilySourceSeparationTrial` so Ns does not receive Cb tower VDB. No extra cards, new StormCells, unrelated weather modification, or camera-dependent material.
2. S345 `_S345CirrostratusVeilTrial`: lower-frequency, source-correlated high-ice volumetric extinction in existing Cirrostratus, avoiding additional per-sample procedural noise.
3. S346 `_S346IrregularIceClusterTrial`: irregular aspect / local density on existing 3D Cirrocumulus grains, derived from existing noise and seed samples. It does not spawn cards or new clouds.

The new shader flags are routed through normal resident shader binding, not new renderer passes. Original upper VDB and all assets are preserved.

## Genuine original game native QA (October 25, 2026)

- Gen1Recomp 0.3.20, original Yellow and Crystal, GBA/Advanced palette, disposable golden save copies.
- Ambient: 2 families × 2 games × 5 screenshots = 20 original 1024×768 native PNGs. Forced **76% ambient cover ONLY IN QA** for morphology visibility. S343 control / S346 experiment then up / side / sunset angles. 4/4 native runs successful.
- Physical StormCell Nimbostratus (Field 8): 2 games × 4 screenshots = 8 original native PNGs. S343 unseparated / S341 separated control / S344 deep-shield trial / upward view. 2/2 native runs successful using reduced 8-view-step QA; exact StormCell owner, no sky simulation. The separate high-source-count storm experiment was previously too slow on software GL; this is an explicit reduced-load A/B test, not physical GPU qualification.
- All features remain visually UNAPPROVED: Cirrocumulus repetition remains obvious, Cirrostratus retains polygonal patches, and Nimbostratus still appears too shallow/undersized to be a convincing broad rain shield. Image changes include ordinary scene evolution; don't attribute every changed pixel to new shader code.
- Physical hardware GPU and full 128-step performance qualification have NOT passed.

## Files to retain in Library

- S346 exact full editable installer (if space allows), or **S346 exact recovery delta over S343** together with S343/S340 protected parent sources.
- New original 28-native-buffer QA archive with drivers/logs/checksums and three side-by-side comparison sheets.
- SHA-256 / ZIP / source integrity test receipt.

## Next highest priority

Stop pursuing small ad hoc optical/noise tweaks as final fixes. Reconstruct the physical nimbostratus versus cumulonimbus geometry so rain-shield breadth and convective tower/anvil are dramatically different and persist across distance. Then solve the repeated high-ice field at source topology level (not just smoothing), use properly sunlit 35° FPV acceptance in both original games at daylight and sunset, check actual precipitation continuity and 128-ray physical-GPU frame time/VRAM. Visualize every checkpoint using native original Yellow/Crystal screenshots, never synthesized clouds.
