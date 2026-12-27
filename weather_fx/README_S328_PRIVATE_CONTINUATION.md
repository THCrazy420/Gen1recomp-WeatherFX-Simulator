# WEATHER FX S328 / 8.5.7-dev.218 — PRIVATE CONTINUATION

## Engineering status

Latest source-only developer experiment building on S321. User requests AAA
volume anatomy, physically coherent lighting, different cloud families, distant
precipitation, and high performance. S328 is NOT approved visual art and NOT a
public release. Every new flag defaults OFF. Protected original VDBs and public
8.5.6 remain unchanged.

## Important root-cause diagnosis

S316 Field8 original lower voxels z1..5 make apparent hanging structures, but
at z6,7,8 all eight 3D frames contain virtually zero density above 0.10,
followed by a strong original base at z9. This explains an apparent visual
seam despite previous ultra-low-density connectivity tests. S326 constructs a
new *derived* 256x192x32 3D source bank using geodesic nearest-parent loft
from existing lower VDB lobes to the actual original Field8 parent density.
This preserves original Field8 source artwork completely, as well as S316;
inside S326 bank z0..5 and z9..31 are also unchanged, while z6..8 are repaired.
Minimum anchored fraction at threshold 0.12 across eight frames >99.1%.
This is source geometry, not camera-attached polygons.

## New source banks and lighting

- `assets/front_cb_s326_private/field_8/frame_*.r16f` eight real 3D assets,
  256x192x32, opt-in `SourceConditioningS326.lua` 4-frame LRU.
- `assets/front_s322_light_private/{original,s316,s318,s326}` 94 source-matched
  RGBA16F four-azimuth sunlight-column atlases; 4-frame LRU; OFF by default.
- `lib/S324OccupiedHull.lua` 94 source-owned conservative animation-safe hulls.
- `CinematicAtmos.lua` S322..S326 profile-matched GPU integration, rays,
  second scatter, fallback, 15° culling left unchanged.
- `research/S326_VISIBLE_LOBE_BRIDGE_QA.json`, `S322_SOURCE_LIGHT_ATLAS_QA.json`
  and `S324_OCCUPIED_HULL_QA.json` hold exact source hashes/metrics.

## True native validation status

PASS: LÖVE/OpenGL compiled the live 269-kB GLSL shader and created, sampled and
released the S326 R16F 256x192x32 volume and matching RGBA16F 128x96x32
sunlight volume in the actual graphics runtime. Shader and source-loader Lua
parse/regression passed. First actual Yellow Gen1Recomp smoke with Weather FX
and Battle Art recognized + enabled passed. A heavyweight native Yellow scene
probe was attempted; under software OpenGL it reached the original scene but
hit the test timeout before the experimental profile A/B were captured.
No new true S328 gameplay screenshot comparison has been approved or claimed.
Crystal full integration and physical hardware VRAM/FPS remain pending.

## Future work (priority)

1. Run side/up/day/sunset original Yellow and Crystal S326 ON/OFF A/B. Use
   genuine native screenbuffers and original GBA/Advanced palette for acceptance;
   no invented/illustrative screenshots. The user does NOT want time spent
   repairing individually browseable Library screenshots.
2. Examine whether new source bridge is visually an attached cloud body
   without a uniform slab. Reject or iterate if not AAA. Preserve original art.
3. Ensure matched sun directional transport in daylight and sunsets; profile
   crossfade and rainy/dry phases with one StormCell owner. Compare legacy
   path and S322 cache fallback for no visible regression.
4. Improve all ten cloud families distinctly, with real 3D volume silhouette,
   realistic sunset lighting and overhead sun, not generic cloud reskins.
5. Integrate stable distant precipitation consistent with true moving storm
   width/identity, verify 15° off-screen culling and memory cleanup.
6. GPU hardware tests and smoke on original Yellow/Crystal desktop Gen1Recomp;
   optimize before any player default and visual approval/public release.

## Manual trial gates

S326 Field8 derived bank requires previous S283/S289/S290/S294..S312/S315/S316
source-authoring chain. Set `_S326VisibleRootLoftTrial=true` only after all
prerequisites are enabled in a disposable native QA session. Set
`_S322SourceLightTrial`, `_S323SourceSampleStratificationTrial`,
`_S324SourceHullClipTrial`, `_S325SourceScatterTrial` individually for A/B;
default false. The old and new profiles are separate on disk; switching OFF
preserves immutable previous source. Never force player enable/release before
AAA visual and hardware qualification.
