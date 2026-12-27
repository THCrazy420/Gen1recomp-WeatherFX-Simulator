# Weather FX S252 / 8.5.7-dev.150 — cloud-only spatial reconstruction (PRIVATE)

**2026-10-21 / research checkpoint, OFF by default. No cloud-art approval.**

## Why this experiment exists

AAA cloud systems can shade volumetric radiance at reduced screen resolution and reconstruct the resulting image using full-resolution depth plus temporal information. See Unreal Engine 5.8 Volumetric Clouds; Guerrilla GDC 2022 Real-Time Volumetric Superstorms; Unity HDRP Volumetric Clouds. Weather FX already shades multiple true 3D cloud fields in Gen1Recomp LÖVE 11.5, but previously drew directly into the full-size 3D scene canvas. Ordinary TAA/FSR/DLSS integration is **not** offered by the LÖVE host. The prototype performs *spatial* 3D-cloud-only reconstruction, not temporal upscaling or magically higher-definition density material.

## Private implementation

- `lib/voxel_atmos/S252CloudReconstruction.lua` is a bounded render-target owner, not a separate cloud/weather system.
- In the real resident-volume pass, QA may set `CinematicAtmos._S252HalfResReconstructionManualTrial=true`, with `._S252ReconstructionScaleManual=.5` or `.75`. Both default OFF/0.5 and no public menu is changed.
- The real cloud shader, physical owner IDs, true 3D textures, sunlight probes, view-ray count, alpha material, 3D sky coordinates, and sun-angle are **identical** to S251. Only raster render target changes.
- A world cloud pass now runs into its own 160x90 target for a 320x180 main canvas at half scale (quarter as many shaded screen pixels). Clouds are then spatially reconstructed once over the full-resolution scene color. The already-rendered full-resolution depth canvas is sampled to preserve terrain occlusion. The depth buffer is temporarily DETACHED while it is sampled so an OpenGL texture feedback loop cannot occur, and restored after compositing. No clouds are composited onto depth-occupied foreground pixels.
- Half-scale or .75 scale is *not* always faster: there is an extra composite draw and render-target switch. The real game needs native frame-time and angle tests. Conservative minimum viewport and exact-current-depth guards refuse unsupported hosts; no allocation happens while the feature is OFF.
- Explicitly **no temporal history**: fast yaw, FPV and world-wind changes must not trail or ghost. Reprojection requires trustworthy motion vectors/world density first. This stage does not substitute for cloud geometry sculpting; S250's poor lobe/valley read still requires the S251 causal density probe.

## What was physically tested

- Original Gen1Recomp 0.3.20 extracted LÖVE 11.5, llvmpipe graphics: successful actual native GLSL compile and two offscreen render/composite tests at half and three-quarter. 16/16 synthetic scene assertions pass, including sky color, scene-depth/terrain rejection, readable depth capability gate, canvas restoration, and explicit aborted-pass restoration. Images are GPU-produced **synthetic test geometry**, not genuine Pokémon Yellow/Crystal gameplay.
- `CinematicAtmos.lua` and `S252CloudReconstruction.lua` parsed successfully with native host LuaJIT.
- Full original-game Yellow/Crystal A/B, performance p95/p99, 35-degree, FPV, spinning camera, outdoors and storm coverage **not qualified** until real captures exist. Host startup can be slow under software OpenGL; a queued driver startup without an output image is not a gameplay visual pass.

## Honest limitations and vetoes

- **Sky-only depth policy:** the prototype conservatively keeps clouds behind *all* depth-writing foregrounds. It can incorrectly hide clouds that are physically in front of level geometry or overlay color-only panoramic backdrops lacking depth. Do not promote this spatial-only sky policy without native coverage and a physically correct depth-aware cloud front-depth contract.
- The filter is not a deep-learning model, DLSS/FSR/TSR or temporal anti-alias. It may look softer than full-resolution; compare exact seeded A(full), B(half), C(.75), D(camera-rotate), E(full restored) in both games.
- Cloud light and shape source layers are unchanged. The S251 issue (little actual optical contribution from atlas channels) is not solved by reconstructing that image.
- The user visually preferred S244 (`8.5.7-dev.142`). S250 artwork remains unapproved. No default art or release 8.5.6 is altered.

## Game acceptance before further integration

1. Ensure full authentic Gen1Recomp 0.3.20 + original Yellow BA1.11 / Crystal BA2.1.2, Advanced/GBA palette using **disposable** copies of protected golden QA saves.
2. For exactly matched family/weather/seed/clock/owner IDs, show 32/64/128 view-ray full vs half vs .75 vs restoration at Original/35-degree, low/up, FPV, rear, side and 360-degree rotation.
3. Reject any terrain leak, missing clouds, scalloped blocky edges, opaque gray sheet, far sky band, temporal ghost, foreground overwrite, change to lighting, width/footprint, or CPU/GPU regression.
4. Only after this spatial route is proved useful, consider true motion-correct temporal accumulation. Obtain dependable camera matrices/cloud motion and invalidation on map transitions/teleport/lightning; never use static screen history during camera turns.
5. Resume S251 atlas/source overlap investigation to make lobe/valley geometry physically visible before declaring AAA.

## Research sources

- https://dev.epicgames.com/documentation/unreal-engine/volumetric-cloud-component-in-unreal-engine
- https://dev.epicgames.com/documentation/en-us/unreal-engine/unreal-engine-console-variables-reference
- https://www.gdcvault.com/play/1027688/The-Real-Time-Volumetric-Superstorms
- https://docs.unity.cn/Packages/com.unity.render-pipelines.high-definition%4016.0/manual/Override-Volumetric-Clouds.html
- https://docs.unity.cn/Packages/com.unity.render-pipelines.high-definition%4016.0/manual/understand-clouds.html
