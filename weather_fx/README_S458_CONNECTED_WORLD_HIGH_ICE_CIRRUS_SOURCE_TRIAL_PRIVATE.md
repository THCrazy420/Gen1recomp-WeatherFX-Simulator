# Weather FX S458 — connected world-owned 3D cirrus source trial (PRIVATE / UNAPPROVED)

Parent: exactly recovered **S457 / 8.5.7-dev.329**, protected unchanged. Target private **8.5.7-dev.330**. **No new native Yellow/Crystal QA in this workspace.** PUBLIC 8.5.6 and saved gameplay profiles untouched.

## Problem addressed

Four genuinely sampled S457 128×96×24 twin-age R16F generated cirrus volumes have only 3.23–4.60% source-column footprint, despite clearing older voxel-occupancy tests. S456 game screenshots sometimes showed nearly clear sky even with generated source present; a separate Crystal pale rectangle is not explained by source presence. Source coverage is not equivalent to projected cloud pixels.

## Trial source (OFF by default)

`CinematicAtmos._S458ConnectedCirrusVeilTrial=false` — enabling requires **all** `S415AmbientGeneratedVdbTrial`, `S456ConnectedCirrusFiberTrial` and `S457CirrusHorizontalCoverageTrial` simultaneously. The S458 flag alone is inert. The generator extends only `r.family=='cirrus' and r.mode=='fiber'` with three intersecting, locally curved, depth-bearing, tapered high-ice bands deriving from the existing cloud's immutable recipe hash and root. 3D noise/erosion, original shader ray marcher and both distinct source ages remain. No camera position, new persistent IDs, billboards, screenspace remap, weather-front changes, Ns/Cb changes, storm shader changes, user assets or renderer flags switched ON.

The GPU source key includes a new revision suffix only while S458 is enabled to prevent stale old clouds being requalified. The original S457 12% source-column plus S446 occupancy gate remains mandatory. Not yet proven artistically realistic, and cannot resolve a rectangle if it originates in another draw layer.

## Validation requirements

Run original 128×96×24 pair tests on at least the four fixed S457 owner identities, with both ages sampled. Confirm source coverage, mean mass, source-cache identity and all nine other genera parity; retain OFF-path source equality. Confirm modified Lua parse. Then run genuine disposable Gen1Recomp 0.3.20 native Yellow Route19/Crystal Route40 FPV and 35°/high/low at 12,24,32,64,128 rays and frozen clock/weather/wind. Capture OFF→S415/S456/S457→S458 ON→OFF native 1024×768 buffers and actual draw receipts; do NOT promote visibility or release without explicit visual approval. Cumulonimbus independent draw and nimbostratus shield remain unresolved.

Research context: Guerrilla's Nubis real-time cloud work recommends volumetric shape, regional coverage, multi-scale noise/erosion and lighting rather than density-only occupancy; Epic's volumetric-cloud reference describes physical layer depth and view tracing. This trial is not an implementation of Nubis.
