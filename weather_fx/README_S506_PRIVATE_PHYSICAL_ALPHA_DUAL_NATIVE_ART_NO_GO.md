# Weather FX — S506 PRIVATE PHYSICAL ALPHA TRANSPORT (ART NO-GO)

Version: 8.5.7-dev.376-s506-sc-physical-alpha-private. OFF by default. No public release.

## Genuine root cause and exact intervention

Earlier S505 source generated Stratocumulus coverage 0.656 and Cirrostratus
coverage 0.121 in a **staged** 225-second CloudArchitecture source-evolution
regime. Genuine S505 Yellow/Crystal frames were almost clear blue.

S506 private genuine Yellow S244 debug samples demonstrated that world-owned
3D regions and their member sample density reach the resident shader. The
legacy material opacity `1-exp(-opticalDepth * volumeOpacity * 0.46)` uses a
normalized density accumulation that insufficiently accounts for the volume
ray length. Existing S216 sunward `s216Trans` instead already integrates
physical segment distance by `tau = d * sigma * segDt`.

S506 changes **NO GLSL CODE**, geometry, world-authority, cloud count,
Weather Director, primary/secondary source IDs, weather fronts, camera,
palette, ray budget, or public default. It opts one authenticated real
ambient **Stratocumulus** (mode 5, positive finite optical, owner-bound
members) into the preexisting S258 alpha-only path, and activates the
corresponding preexisting S228 sunward transport for that draw.

`CinematicAtmos._S506StratocumulusPhysicalPathTrial=false` is always the
shipped default. ON **only** for private QA; the selector is in
`lib/ScPhysicalPathS506.lua`, and guarded by `front==false`, `mode==5`,
`region.family=='stratocumulus'`, real finite member count/coverage,
optical depth, and visibility. Other nine WMO families and storm fronts
continue unchanged. Existing explicit S258 manual QA values 1/2/3 are
respected over auto-select. The sunward shader path uses the same original
shader with no additional compile permutation.

## Source and native scope

- Genuine Gen1Recomp 0.3.20, real Yellow Battle Art Fork 1.11.0 and Crystal
  Gen2 Battle Art 2.1.2, both Advanced/GBA `redpp`, protected saves COPIED
  into disposable profiles, Mesa LLVMpipe software GL.
- Both games completed 3 original 640×480 native gameplay PNGs in the
  staged **OFF / ON / RESTORED OFF** physical alpha test, plus original logs.
  Yellow source owners around 82, Crystal around 77; both saw two genuine
  resident 3D families (Stratocumulus, Cirrostratus) with 0.656 / 0.121
  source cover, and **zero uniform send failures**. No game crashes in
  final runs (exit 0). Contact sheets derived; original PNGs unchanged.
- Before ON→OFF comparisons show broad 3D billows but an unnaturally
  straight lower base. **ART NO-GO** and no FPS/128-ray/Android proof.
- Source QA must include LuaJIT parse of all ZIP Lua files; S506 source
  selector test (905 assertions), other S490-S505 suites where feasible.

## Test provenance

The Director regime serial 2 was deliberately selected in a QA driver,
with humidity .68 and wind .50. It was not naturally elapsed 225 seconds.
This is **NOT** evidence that a natural 120-second Director progression
creates those clouds, or that storms have been improved.

The software test GPU has a 4 GiB cgroup cap; a first Crystal diagnostic
attempt OOM-killed. Reducing LLVMpipe `LP_NUM_THREADS` to 1 and reusing Mesa
shader cache allowed a **subsequent completed Crystal native A/B/A test**.
Keep original failed log separate, never call it a pass.

## Next physical-art problems

Correct the straight lower/far boundary in true world-volume geometry and
physically fade at source edges (not a 2D sky mask). Validate 4 azimuths,
zenith/up, above/down, near/mid/very-far, natural evolution, multiple
separate Sc regions, nighttime/sunset, season, Ns+Cb real distant storms,
precipitation curtains and 24/32/128 hardware-ray budgets.
Preserve the fuller Sc and improving Ac direction from user feedback.
Preserve protected S503 (full source), S502/S501/S499 full, S476 art
reference, 10 WMO VDB masters and the original test files. Never include
ROMs, saves, Battle Art or host in this source/QA package.
