# Weather FX S446 / 8.5.7-dev.321 — real material-aware generated cloud fallback

PRIVATE FIX CANDIDATE. Source-only QA passed; **not tested in actual Gen1Recomp Pokémon Yellow or Crystal**. Crystal's rectangular cloud artifact has **not been proven fixed**. All-ten-genus AAA cloud art remains NO-GO. Public 8.5.6 is unchanged.

## Reproducible source defect, not a claim about Crystal pixels

In the experimental S415/S439 3D source path, a complete uploaded/generated R16F pair and a successfully submitted volume proxy can suppress the original cloud presentation through S137 ownership, without evidence that the GPU volume contains meaningful cloud density. S441's original native Crystal/Yelow screens show very sparse generated content and an unresolved rectangle, with zero primary-card quads in the source-qualified cirrus test. S441 R16F density-zero ablation and exact S418 arbitration did **not** remove the rectangle; the responsible pixel layer remains unknown. Do not conflate the missing-cloud presentation defect with a proven explanation for the rectangle.

The genuine S414 density algorithm, sampled in a source-only Lua5.3 test at 32×24×12 per phase, yields approximately 0.001411 of voxels >0.035 for tested cirrus and 0.067600 for tested cumulus. Merely accepting a GPU draw should not erase the previous cloud presentation when source material support is that low.

## What the private code changes

- `lib/CloudVolumeGenerator414.lua`: ON ONLY when `CinematicAtmos._S446LowMaterialCardFallbackTrial=true`, accumulate density/occupied-cell/peak counts from each ORIGINAL voxel as the two real R16F age volumes are built. This does not change the original sampled voxel values, per-voxel R16F bytes, slice rate, upload count, camera, owner ID, or materials. Both phases must exceed a modest physical 3D occupancy of 0.004 at density >0.035 and a peak of 0.10. An incomplete/missing evidence receipt fails closed.
- `lib/voxel_atmos/CinematicAtmos.lua`: if and only if a world-owned ordinary generated cloud region has a complete ready R16F pair but its source support fails, suppress THAT low-material resident-volume DRAW and refrain from transferring its original-card ownership. The existing original CloudArchitecture presentation therefore remains eligible, rather than being erased by a nearly empty box. No fake cloud/quad is constructed, no source density is feathered, no weather or sky overlay is changed, and genuine regional nimbostratus/cumulonimbus front renderers are excluded. The trial is **OFF by default**.
- Two new genuine-host test drivers: `research/native_s446_yellow_real_material_fallback_ab.lua` and `...crystal...`, each designed to record three unaltered original native 1024×768 PNGs: unguarded generated source, material-qualified fallback, and reverted generated source at the same map/camera/weather ownership. Requires real game host, original imported game data, source evidence, and native render submission logs. No images produced in this source-only build session.

## Source QA and safety requirements

Test actual generator R16F bytes with the guard OFF versus ON: they are **identical**. Test cirrus rejected, cumulus accepted, original S414/418/439 source logic unchanged, two native driver mock-preludes and code contract. Historical tests retain their original source files; only disposable regression runner copies adapt stale version strings. Shader source itself, SmoothSky, original cloud field and all front Ns/Cb are unchanged.

### Required genuine-game visual gate before approval

Install S446 in a disposable Gen1Recomp 0.3.20 profile for **each** Yellow and Crystal with respective original Battle Art; Advanced/GBA palette; protected golden saves cloned only to disposable profiles. Run the three-case native source A/B in each game, require real owner continuity, four actual 3D R16F sources, low-material rejection, restored real primary quads, and genuine 1024×768 capture callbacks. Post original-native-derived contact sheets directly inline, preserve untouched PNGs, compare both local rectangle and full cloud anatomy. If the rectangle stays even after the material fallback, isolate procedural/SmoothSky/host layers using the separately prepared S445 eight-case diagnostic; do NOT claim S446 fixed the rectangle. After native pass, qualify all ten genera and hardware 128+ ray FPS/VRAM before considering a release.
