# Weather FX — S253/dev.151 — CONTINUE FROM HERE

**2026-10-21 private engineering checkpoint. NO CLOUD ART PROMOTION.**

## Truth and version identity
- Coded editable private installer: **S253 / `8.5.7-dev.151`**, `447` source files before this readme and `448` after adding it.
- Parent and immediate rollback: **S252/dev.150** (complete installer saved separately).
- **Preferred visual baseline:** S244/dev.142, protected; **public:** 8.5.6, protected.
- S249/S250 underside/valley art rejected for being visually ineffective. S251 source-ray attribution work remains unfinished. S253 does NOT add new cloud 3D shapes.

## Implemented this round
1. Registered `S252CloudReconstruction` with `lib/DramalessAtmos.lua` private `OWN` module loader. Without this S252 would fail on original game startup with `module missing`.
2. Corrected cloud reconstruction handoff so post-`Voxel3D.endEffect()` depth mode, actual write bit, shader, tint, blend, attachments, and depth buffer are restored. Previous S252 forced `lequal, true` despite host state.
3. Added safe original Gen2 Battle Art 2.1.2 depth attachment adaptation: Gen2 exposes `Voxel3D.depthReadable()` but **does not expose `depthTexture()`**. When the original active canvas supplies a **verified readable depth attachment**, its exact texture is used. If no attachment exists, fallback leaves full-resolution rendering unchanged. No original Battle Art files modified.
4. Cloud-only OFF-default half (512×384 at 1024×768) and three-quarter (768×576) scene-depth-gated spatial reconstruction; **no temporal accumulation, no DLSS/FSR/TSR**, no screen-wide blur.

## Verified native source/game QA (genuine original host)
- **29/29** genuine extracted LÖVE 11.5 GPU checks pass, covering scene-depth mask, both scales, Gen2 bound-depth adapter, host endEffect depth writes, arbitrary blend/tint and shader preservation, abort and fallback.
- **Yellow:** genuine original Gen1Recomp 0.3.20 + BA Yellow 1.11.0, protected golden save used in disposable profile only, Advanced/GBA palette, completed four authentic native screenshots with **18 successful reconstructed cloud frames / 0 reported errors**, fully restored original mode.
- **Crystal:** same original host + BA Gen2 2.1.2, disposable golden save, four authentic original native captures, **18 successful reconstructed cloud frames / 0 reported errors**, fully restored.
- Fixed camera orientation in both: FPV settled `blend=1`, yaw `-0.55`, pitch `-0.46`; family stratocumulus, 24 ray-step QA, clear daytime. Cloud regions **evolved** between A/B/C/D (~75→102 Yellow; ~74→101 Crystal): valid integration snapshots but NOT frozen-time pixel-perfect quality comparisons. Daytime/Olivine/Route19 only. No meaningful AAA visual gain established. Mesa software llvmpipe 2–5 fps reflects the test environment, not hardware performance.
- Previous unqualified Crystal run with Gen2 missing depthTexture safely fell back unchanged; final corrected Gen2 test passed. Older Yellow captures taken before the FPV camera settled are not used for visual comparison.

## Essential restrictions
Do not overwrite protected S244/art, original ten source VDB masters or restored S190/S191/S192 cirrus art. Keep original game's executable, ROMs, BA fixtures and protected golden saves OUT of all shareable packages. Cloud shapes still look broad/soft; this is infrastructure and **NOT USER-VISUALLY-ACCEPTED**. Do not claim this implementation speeds rendering or improves detail until native matched fixed-time screenshots and GPU/frame metrics demonstrate it. Leave private options OFF by default.

## Next priorities / what's left
1. Finish S251 volume-atlas/world-coordinate/source density attribution in actual native cloud rays; locate why wide negative air channels produce little optical change; do not tune noise blindly.
2. Create substantive natural attached cloud lobes and true open valleys (underside/front/side) *without fog slabs*; preserve S244 macro and S242 lighting; verify real Yellow and Crystal native A/B and get user approval before replacing artwork.
3. Qualify cloud-specific spatial reconstruction across family, 35°/FPV/orbit/up/down, storms/night, movement/rotation and near-horizon depth intersections; benchmark on appropriate GPU, not llvmpipe alone.
4. Investigate jitter-aware motion-correct temporal integration ONLY when optical flow/cloud advection, history invalidation, camera jump and disocclusion handling are validated. Avoid cloud ghosting, teleporting, smearing.
5. Broader 3D fronts, storm sources, all ten cloud families, multi-deck movement, true directional lighting, rain/ground weather and final polished game acceptance still open.

## Recovery paths
- Full private source: this ZIP's `weather_fx/` root; install only in disposable profile after verifying its signature.
- Original host, cartridges and protected saves: `/Mod Testing Files/Shared Runtimes/Gen1Recomp 0.3.20/`, `/Mod Testing Files/Test Cartridges/`, `/Mod Testing Files/Compatibility Fixtures/`, `/Mod Testing Files/Golden Saves/Gen1Recomp-0.3.20-Yellow-Crystal-2026-10-10/`.
- S252 parent: `/Weather FX Builds/Handoff/2026-10-21-S252-DEV150-CLOUD-RECONSTRUCTION-PRIVATE-NO-ART-PROMOTION/`.
- S244: `/Weather FX Builds/Handoff/2026-10-20-S244-DEV142-3D-SOURCE-DETAIL-PRIVATE-NO-REGRESSION-RESEARCH/`.
- Original ten raw VDB masters: `/Weather FX Builds/Handoff/2026-10-12-S57-COMPLETE-PRIVATE-NEW-CHAT/WEATHER_FX_S57_TEN_ORIGINAL_CUMULONIMBUS_VDB_PRIVATE_2026-10-12.zip`.

The separate QA ZIP holds eight **unaltered real game screenshots**, extracted native LÖVE GPU tests, failure history, QA drivers, source/asset hashes and derived **explicitly labelled** contact sheets.
