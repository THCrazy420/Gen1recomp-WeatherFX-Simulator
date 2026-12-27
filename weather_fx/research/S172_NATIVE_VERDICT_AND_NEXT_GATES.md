# Weather FX S172/dev.84 — native visual/performance verdict and next development gates

**2026-10-17 • CODED PRIVATE / OFF BY DEFAULT • AAA artwork VETOED • no release promotion.**

## Source-level outcome

1. S171's final `max(wet,ice)` composite lost the two independent material identities. New generated `field8_ice_phase_56x56x60.r16f` (376,320 bytes) describes the underlying **ice fraction** in the same original Field8 world-root coordinate system. It does not produce density or change S171's R16F source shape.
2. `StormPhaseS172.lua` lazily uploads a real 3D volume through the existing native `FrontVolumeCatalog` APIs only when `_S172IcePhaseTrial==true`. Missing/invalid material data falls back to S171; every earlier owner/VDB/version gate still applies.
3. Material-aware core shading uses the same source-local XYZ and S169 inverse warp as the main S171 density, blending a bounded phase-specific response. The 28-step ordered Ns/Cb extinction path, cloud topology, alpha, sun direction, tone map and global exposure are not altered by the phase trial.
4. New independent `_S172CarrierLightTrial` (OFF) samples S171 **carrier geometry** in the sunlight direction instead of sampling the unrelated old S94 volume. It deliberately **omits expensive per-tap animated-VDB feature reconstruction**. This is source-registered *coarse shadow approximation*, NOT exact pixel-equivalent camera density. Original exact S164 probe remains available but separately opt-in. No second renderer, no independent weather owner.

## QA executed on real game host

- Gen1Recomp **0.3.20**, Yellow Battle Art **1.11.0**, Crystal Battle Art **2.1.2**; disposable profiles; 576×432 GBA/Advanced `redpp`; the actual original cartridge test fixtures were used locally and excluded from release/handoff.
- **Yellow 3/3**, **Crystal 3/3** smoke captures with actual shader and loaded S171 and S172 textures, recorded in `03_REAL_NATIVE_QA`. The three stages are: S171 control with prior light; S172 material with identical previous light; S172 material plus source-carrier sunlight. Log evidence `[WX-S172]` and `[WX-S172-MATERIAL]`, stable StormCell `145:8881123` through these three discrete tests, source-contract logs, successful process exit.
- Full original **S171 13-stage Yellow/Crystal** checks are *inherited provenance* and NOT claimed to have been repeated for S172. The initial attempted 13/15-stage S172 lighting run did not complete in the test window; it is not a pass.
- Original 71 3D animated VDB derivative files and all 88 inherited S171 R16F assets are byte-for-byte intact. Deterministic 3D phase regeneration and all project Lua syntax tests pass; S169 genome/save test unchanged.

## Visual conclusion — still vetoed

Native screenshots show that the isolated phase/material response is subtle, especially in Crystal. The coarse sunlight proxy produces visibly greater internal contrast/darker towers but can make the cloud too dark. These are engineering results, not scientific scattering calibration or AAA artwork approval. The towering convection, finite fibrous anvil, varied plume heads, sun-facing translucency, airborne wisps, rain/virga attachment, realistic ice and storm evolution still need substantial work.

The screenshot pixel-difference reports are diagnostics ONLY: real game weather evolves and the two stages occur seconds apart. A small mean RGB difference is not a proof of material correctness, and a large one is not visual acceptance.

**Performance gate remains OPEN.** S172 software-rendered three-stage scene wall-time and old 13-stage S171 scene wall-time are not directly comparable. The exact S164 self-shadow experiment caused long/unfinished native testing; the cheaper carrier shadow remains an experiment and needs matched p50/p95/p99 GPU/CPU/VRAM measures on supported physical desktop hardware before qualifying performance. The default OFF setting remains mandatory.

## Ordered next work, tied to S171-R1 AAA findings

1. P0 optical/performance: instrument per-cloud density evaluation counts, matched camera/core taps, carrier-vs-live-original VDB attenuation error, sun-probe costs and stable fixed-world-camera rotation. Benchmark approximation before increasing ray count. Preserve exact S171 geometry and world-light owner.
2. P1 visual anatomy: *re-author source-rooted updraft columns and distinct dry gaps before adjusting opacity*; quantify side, near, far and upward visibility. For ice, use a genuinely 3D sheared outflow and sampling-time material detail that survives the 112³ source resolution. No camera-space cards, no generic fixed template. Use meteorological (WMO/NOAA) source life stages.
3. P2 material/lighting: improve atmospheric sky diffuse and direct phase-function treatment after anatomy approval. Coupled source-correct self-shadow, cloud/terrain/water shadow and locally bounded lightning. Never regress to a different source for sun attenuation.
4. P3 all original **10** VDB families: per-source conditioned shape initialization and perceptual evaluation of ≥1,000 **rendered** instances with varied seeds/weather, not only metadata. Preserve persistent cloud IDs and genuine source animations.
5. P4 activate S169 seven recipes as actual moving multicell structures in the existing Director; integrate precipitation, rain/virga, water/snow/freeze and clearing. Complete full Yellow/Crystal FPV + Original/35° + third-person and continuous yaw/pitch/near/far/time/save/performance acceptance.

## State

PUBLIC 8.5.6 untouched. Direct rollback S171/dev.83 protected separately. S170/dev.82 protected in Library. Latest coded candidate S172/dev.84 private OFF/default and **not accepted artistically**. No hardware performance, Android, full continuous camera nor final cloud-generator acceptance claimed.
