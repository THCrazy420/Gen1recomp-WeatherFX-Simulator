# Weather FX — Nubis³ Research and Engineering Replication Blueprint

Research date: 22 October 2026 (America/Vancouver). Status: **technical research and offline source-data feasibility only; NOT a newly validated Weather FX renderer, cloud-art approval, or a playable mod release.**

## Executive decision

Adopt a **Nubis³-inspired, published-method-fidelity voxel cloud architecture** for Weather FX's private experimental branch. Port the reported mathematical algorithms closely where documented, do NOT imply access to proprietary Decima implementation, and do NOT displace user-owned cloud artwork. Use all ten original OpenVDB source identities, not one generic cloud template. The foremost task is accurate large-scale 3D storm anatomy before fine detail or postprocessing. The next most important tasks are 3D boundary erosion, conservative signed-distance-based empty-space skipping, coherent directional light caching, and correct world-space optical integration. Maintain a reversible OFF-by-default setting. Promotion requires authentic Gen1Recomp Pokémon Yellow and Crystal art/scene acceptance from the user and measured performance.

### Terms: exact published reproduction vs unverified details

* **Published and reproducible:** the documented pipeline, packed three-field voxel representation, four-frequency detail synthesis, near-field folding, distance mip selection, density up-resolution, SDF skip, adaptive stepping, light cache, ambient/multiple scattering approximations, and near/far compositing.
* **Not fully public:** Guerrilla's proprietary Aero solver settings/scene inputs, Atlas authoring framework, production cloudscapes, complete Decima shader project/source, proprietary BC1 encoders, exact performance-dependent GPU pipeline/hardware, and art direction. We must construct compatible independent analogues, not claim byte-for-byte or image-for-image identity.
* **Not yet verified in this project:** native camera/geometry depth integration, 3D compressed texture format support, light-cache updating without compute, 128³ shader noise mips and sampling, reliable 30/60-fps budgets, true multi-angle detail, and storm silhouette fidelity.
* **Quantities** from an engine presentation describe their configuration (or a mathematical inference from their scene scale), not a universal target suitable for this host. Avoid "Field 8 = quality 8" or "128 steps = AAA" comparisons.

## A. Primary research and reproducible reference implementations

1. **Andrew Schneider / Nathan Vos, 2015**, *The Real-time Volumetric Cloudscapes of Horizon Zero Dawn*, original slides with detailed speaker notes: https://advances.realtimerendering.com/s2015/The%20Real-time%20Volumetric%20Cloudscapes%20of%20Horizon%20-%20Zero%20Dawn%20-%20ARTR.pdf . Reference only for earlier procedural model, density erosion, wind displacement, baseline scattering. Published packed noises: 128³ RGBA Perlin–Worley plus three octaves of Worley for macro; 32³ RGB Worley for detail; 128² RGB curl noise for distortion. Those are **three distinct textures**, not 128 horizontal cloud slices.
2. **Guerrilla, 2017**, *Nubis: Authoring Real-Time Volumetric Cloudscapes with the Decima Engine*: https://www.guerrilla-games.com/read/nubis-authoring-real-time-volumetric-cloudscapes-with-the-decima-engine . Weather map authoring and art controls for cloud cover and cloud type, useful for our Director.
3. **Guerrilla, 2022**, *Nubis, Evolved*: https://www.guerrilla-games.com/read/nubis-evolved . Superstorms, envelope clouds, interiors, selective ray placement, evolution, no distant shimmer, lightning. Do not conflate 2022 envelope clouds with 2023 Nubis³ voxel cloud system.
4. **Andrew Schneider / Guerrilla, SIGGRAPH 2023**, *Nubis³: Methods (and madness) to model and render immersive real-time voxel-based clouds*: official abstract + slide downloads https://www.guerrilla-games.com/read/nubis-cubed ; SIGGRAPH course https://advances.realtimerendering.com/s2023/ ; original PDF https://d3d3g8mu99pzk9.cloudfront.net/AndrewSchneider/Nubis%20Cubed.pdf . PDF file is oversized for our web reader; accessible slide/speaker transcriptions include https://techartnomad.tistory.com/52 and https://www.gcores.com/articles/192613 . Technical details below are grounded in that deck/transcription, not reverse-engineered Decima binaries.
5. **Sony / PlayStation developer interview**, direct primary source on authored voxel clouds and optimization: https://blog.playstation.com/2023/03/29/pushing-the-envelope-achieving-next-level-clouds-in-horizon-forbidden-west-burning-shores/ .
6. **SideFX Houdini**, reference for offline authoring methods: https://www.sidefx.com/docs/houdini/model/cloud.html ; https://www.sidefx.com/docs/houdini/nodes/sop/cloudbillowynoise.html ; https://www.sidefx.com/docs/houdini/nodes/sop/cloudwispynoise.html . Use licensed, authored assets and tools; private Decima tools are not redistributable.
7. **Independent reference implementation** (MIT): https://github.com/Twenmod/Volumarcher ; tutorial https://www.jacktollenaar.top/articles/clouds.html . Use as cross-check for VDB sampling, ray/lighting integration, and speed; adhere to its license, and do not mistake it for original Decima production source.
8. **LÖVE runtime documentation**: https://love2d.org/wiki/love.graphics.newVolumeImage . VolumeImage + Texel(sampler3D,xyz) supported in LÖVE >=11.0 contingent on actual GPU capabilities. Load textures at most once per persistent source, not every frame. Mipmaps can be requested at volume creation; whether they work/perf correctly in the user's actual native host remains to be measured.

## B. Guerrilla's detailed build pipeline — chronological reconstruction

1. **Generate plausible parent cloud anatomy offline.** Artist forms/masks or simple primitives seed a true fluid-like system, with buoyant updraft, entrainment, sub-towers, deformation and decaying wisps. Guerrilla developed its custom Houdini micro-solver `Aero` for cloud growth. Results were then art-directed and selectively composited. We cannot reproduce the unpublished exact physics settings, but can use user-owned VDB source data and independently implement Houdini smoke/pyro/cloud workflows or a reproducible density evolution tool.
2. **Build the cloudscape (Atlas / 'Frankencloudscapes').** Arrange and blend voxel forms in one grid, avoiding excessive per-volume texture switches within the innermost ray-loop. Original game used a huge sky-scale scene; in Weather FX use WORLD-OWNED persistent StormCell cloud regions, localized/streamed atlas as appropriate, never camera-attached clouds and never a single cloned storm.
3. **Store a coarse, spatially meaningful 3D parent.** Guerrilla's example scene is approximately 4 km × 4 km × 0.5 km, with 2-m storage rejected as impractical. They selected ~8-m voxel base spacing to solve the texture bandwidth problem. A hypothetical aligned ~512×512×64 volume follows from those dimensions; that particular power-of-two size is an **inference**, not a claim that every shipped cloud used exactly those dimensions.
4. **Precompute three voxel authoring fields (NVDF):** (i) dimensional profile from a cloud signed distance field, representing fractional interior support with an exterior boundary gradient; (ii) `detail type` (0 wispy ↔ 1 billowy) controlling different material types; and (iii) `density scale`, an artist's local opacity/erosion control. These are an independently packed compressed texture in production (BC6H technique reported), distinct from the full signed distance field used to accelerate ray stepping.
5. **Pre-generate a 128×128×128 four-channel tilable detail texture:** channels R/G = low/high *Curly-Alligator* (alligator-like fine structures distorted by curl field to become wispy); B/A = low/high *Alligator* noise for round billows. This is not the **2015** Perlin-Worley RGBA texture; the frequency/content changed with Nubis³. Derive noise offline from Houdini/SideFX or independent reproducible equivalents after checking legal rights and matching statistical morphology.
6. **At each cloud ray sample:** advect the noise coordinate with wind (not cloud volume coordinate); use sample position in world/volume space consistently; choose a mip level increasing with ray distance (`log2(1 + abs(distance * mipDistanceScale))` in the talk). Scale noise sampling position by 0.01 in Guerrilla's meter-based convention; in Weather FX normalize to the mod's actual world-to-meter calibration before using any numerical values.
7. **Blend material-conditioned detail:** `wisp = mix(noise.r,noise.g,dimensionalProfile)`; `billow = mix(0.3*noise.b,0.3*noise.a,pow(dimensionalProfile,0.25))`; `detail = mix(wisp,billow,detailType)`. IMPORTANT: preserve original parent volume, and erode primarily its boundary gradient; *do not* globally dilute/flatten dark regions. Protected dense cores remain interconnected. When conditions justify the extra instruction cost and near camera (<150m in talk), reuse `.g` and `.a` noise with repeated `abs(abs(2*n-1)*2-1)` folding. Avoid another texture lookup. Near interpolation/treatment is especially important over ~50-150m.
8. **Apply value erosion and shaped density:** use local `ValueErosion(profile,detail)` (the utility's precise definition is not in every excerpt; write it as a verified separately tested function, not an invented "exact" formula). Then multiply by `pow(clamp(densityScale,0,1),4)`; apply the published density-shaping power interpolation (approximately `pow(result, mix(0.3,0.6,poweredDensityScale))`), and the separate near-camera softening formula. Use a CPU mirror to compare arbitrary sample points against the ported GLSL; visually check close/far coherent macro silhouettes and preserved source IDs. Reported effective apparent 0.5m detail atop an 8m parent is *procedural visual frequency*, not 0.5m real simulated geometry.
9. **Create the signed distance field (SDF) for skipping:** positive outside, negative inside, distances in consistent world units, with a conservative margin for interpolation, erosion, cloud motion, and sparse source support. Guerrilla reported a custom conservative BC1 scalar-in-RGB packing approach, and an optimized HLSL ray step. Verify an accurate R16F/uncompressed SDF first, then consider packed compression IF the native renderer supports the formats. Test against a brute-force reference ray marcher for all angles before enabling the skip in-game.
10. **Integrate radiation:** front-to-back Beer–Lambert `segmentTransmittance = exp(-extinctionCoefficient * localDensity * segmentLength)` and accumulate scattering in radiance multiplied by current ray transmittance; terminate when nearly opaque, clip camera ray against cloud bounding box and geometry. Sun phase function should include forward scatter (e.g. Henyey–Greenstein) and suitable secondary lobe; avoid brightness painted as a flat cloud silhouette.
11. **Cache distant sun illumination:** the published voxel grid for coarse light lookup is **256×256×32**. Production preserves two local high-resolution light/density probes, looks up subsequent attenuation from precalculated integrated density along the sun direction, updating/amortizing the cache across ~8 frames. This is not simply a fixed sun-color ramp; produces cloud-to-cloud shadowing, dark undersides, directional intercloud shade. Compute shaders and 3D render-target slice updates in the Gen1Recomp/LÖVE host require capability tests; precomputed discrete time-of-day light tables and periodic CPU slice updates are contingency fallbacks only, with explicit quality comparison.
12. **Approximate secondary scattering:** maintain the dimensional profile as an input for glow near forward illumination and shaded interior, while attenuating it using the precalculated sun optical depth and proximity to the parent SDF boundary. Ambient sky exposure is roughly `pow(1-dimProfile,0.5)*exp(-skywardIntegratedDensity)` from the talk, not one constant glow. Lightning contributes an independent local, bounded temporal light field without spawning billboard flashes or resetting cloud identities.
13. **March quickly using the SDF:** published step `max(signedDistance, max(1,sqrt(distanceFromCamera)*0.08))` (the 1 and .08 are authored for Guerrilla world meters and need proper unit conversion). Only request expensive cloud density/lighting inside eligible support, reduce samples in empty space, use near temporal jitter and far stable static jitter, and keep step movement safe when SDF precision is reduced. The existing Weather FX GLSL uses a 128-fixed-iteration maximum and may need fixed bounded loops instead of an unbounded while loop in older profiles.
14. **Composite by range:** use near reduced-resolution volumetric rendering and higher-resolution far-cloud integration for skyline silhouettes and to avoid temporal flicker; preserve world-space cloud depth, geometry occlusion, weather/sky haze and transmission ordering, avoiding the familiar cards/overlap artefact when rotating camera. The documented near/far split nearly halved a particular 4ms example on target PS5-like hardware; **not a promised performance gain here**.

## C. What the source audit established (unmodified S267)

Source recovery: `/Weather FX Builds/Handoff/2026-10-22-S268-UNARCHIVED-SOURCE-S267-VERIFIED-FRESH-CHAT-RECOVERY/`; quick ZIP was materialized read-only and extracted to research working directory. Fully recoverable latest S267 = `8.5.7-dev.162`; S268 only has Yellow image evidence and lacks its edited shader/source/installable. The public release 8.5.6 and private S244 preferred comparator, S260 clean backup, and S261 user-rejected artwork remain protected.

| Current source entry | Observed | Nubis³ gap / specific patch target |
| --- | --- | --- |
| `lib/voxel_atmos/FrontVolumeCatalog.lua` | Ten original VDB IDs **2,3,4,5,6,8,9,10,11,12**, 71 native source animation frames reported; persistent StormCell ownership; actual `r16f` GPU 3D uploads. Data in assets has **128×96×24** baseline; field 8 optionally **128×96×48**. Volume loading `newVolumeImage(images, {mipmaps=false,linear=true})`. | Add source-specific NVDF trio, SDF (separate texture or atlas), lightweight 128³ tile noise, tested mipmap options; no change to persistent IDs or protected originals. |
| `lib/voxel_atmos/CinematicAtmos.lua`, `wxS243OriginalDensityAt` around line 7321 | Samples the actual source material with existing trial gates; includes two-dimensional plane noise reprojected into x/y/z and subtractive relief. | Add new truly volumetric Nubis³ conditioning of authored parent, validated wind advection, and world-coordinate floor/roof; avoid replacing original source with synthetic smoothed banks. |
| `CinematicAtmos.lua`, `densityAt` around line 8590 | S267 trial subtracts meso valleys in the existing parent density but visual changes barely measurable / still smooth. | New NVDF model as separately selected immutable trial; do not keep iterating one more arbitrary projected-noise carve. |
| `CinematicAtmos.lua`, view march around lines 9752–10120 | 12/24/32/48/64/96/128 sample settings; fixed spatial traversal and nested 3-sample sun density tests. True max 128 shader loop exists. | Add support-conservative SDF steps and light accumulation cache rather than just turn to 128 samples; measure actual shader instruction count. |
| `CinematicAtmos.lua`, `rainShield` / `frontLowBase` / `frontLowTop` around line 8633 | S268 handoff identified likely Nimbostratus y-coordinate transform inconsistency (not validated as fixed). | Separate rain-shield coordinate/visibility bug from the cloud material upgrade, never conceal it by extra opacity. |
| `assets/front_cb_vdb/field_8/frame_120.r16f` | 589,824 bytes (128×96×24 R16F), max density 0.850; original field 8 optional 48 source 1,179,648 bytes, max 0.961. | Supports numerical NVDF/SDF prototyping with user-authorized originals intact; no need to invent a 'Storm 24 configuration'. |

### Offline distance-field feasibility test already executed

Script path: research scratch `/mnt/data/weatherfx_nubis_research/verify_s267_vdb_sdf_feasibility.py` (read-only, no source edits). JSON result: `/mnt/data/weatherfx_nubis_research/s267_field8_offline_sdf_feasibility.json`.

* Example: Original field 8, source animation frame 120, threshold density >0.01.
* Grid support: **3.37558%** of voxels occupied, **96.62442%** empty.
* Exact CPU EDT of the thresholded occupancy, with a crude 2-voxel skip guard.
* Tested **753** X-axis voxel-center rays which each intersect an occupied voxel; **0 misses** in this narrow audit.
* Baseline first-hit traversal 41,352 voxel-center sample positions vs conservative skip 14,960 = **63.823% fewer** evaluated positions for this constrained case. Not a real GPU speedup, not proof for arbitrary orientations/continuous samples, not full-density opacity/lighting.
* Before shader adaptation, validate 360° arbitrary oriented rays, near/far, subvoxel samples, trilinear SDF filtering, blown-up support under detail deformation, half-float quantization, and dynamic storm frames against a high-fidelity CPU oracle. Enforce **0 skipped positive-density intervals**; track relative integrated optical-depth error and false silhouettes.

## D. Exact host adaptation contract

1. Preserve original VDB files and StormCell owner mapping; every new source file lives in separate `assets/nubis3_trial/` or `lib/voxel_atmos/Nubis3*` namespace. Original user Field IDs remain reachable.
2. Add `Nubis3Trial=false` at boot. A/B selects only the rendering algorithm, not the user weather seed, camera, save, StormCells IDs, wind, sun, or precipitation owner.
3. Use the LÖVE 3D texture path already present. Evaluate `love.graphics.getTextureTypes()`, `love.graphics.getImageFormats()`, host GLSL `newShader` compile results, GPU memory, and capabilities of mipmaps/canvases/depth before choosing texture packing. **LÖVE 11.x is not Decima HLSL and may lack general GPU compute shader or BC formats.** Do not silently replace shader with an artist preview or pre-rendered view-dependent card.
4. Load `noise128` once and reuse; cache each field+frame and derived NVDF/SDF with bounded LRU. Do not allocate enormous entire sky-grid per source; profile memory on intended GPU. Cold loading must be bounded and not freeze native frame.
5. Implement and bench matching CPU/GLSL `SampleVolumeParent`, `SampleNVDF`, `SampleDetail`, `ErodeDensity`, `SignedDistanceSample`, `CloudOpticalSample`, `CachedSunlight`, `MarchRay`, `CompositeWithWorldDepth`. Corresponding source constants have direct documentation and tests.
6. Source morphology **first**: original VDBs might lack the large complicated towers, valleys, anvils; no noise will repair this. Construct additional authored forms from the original VDB physical density, Houdini simulations and composition, *not flat shapes.* If simulation tool/presets unavailable, state the gap honestly and use a separate independently documented model, then obtain user visual approval.
7. Before compression add a byte-for-byte determinism/integrity receipt for original source VDB archives and a reconstructed-source checksum. NEVER replace rollback sources or earned saves.
8. Keep storms cloud-owned world 3D and precipitation owned by same StormCell, but **do not conflate unrelated distant rain/snow issue with cloud shader upgrade**. Preserve user priority that curtains are actually visible at 4,400 units and continuous to near-player, correctly projected and illuminated.

## E. Engineering work order and gates — no endless trial-and-error loops

### Gate 0: frozen baseline, native capability and matched test atlas

- Independently verify the full S267 installer and original assets, S244 preferred art comparator, S260 rollback and public release.
- Run native Yellow BA 1.11.0 / Crystal BA 2.1.2 on Gen1Recomp 0.3.20 using copies of read-only golden QA saves. Never overwrite master saves.
- Capture GBA/Advanced-palette day/night storm at FPV, Original/35°, third-person low/side/high, horizon silhouette, 360° camera rotation, and behind/inside volume. Include OFF/ON/OFF cloud trial captures and GPU+frame-time logs.
- Capability matrix: actual GL profile, 3D texture formats, 3D float filtering, compressed texture support, volume mipmaps, offscreen render targets, depth texture availability, shader loop compile and sampler maximum.
- STOP if no native baseline/GLSL proof: no claims of validated playable renderer.

### Gate 1: unaltered parent source and anatomical topology

- Ship a completely separate, OFF-by-default read-only 3D sampled source view. Verify source volumes show repeatable silhouette and parallax under all camera angles, and stay anchored to StormCell, not camera.
- Anatomical atlas: connected rooted Cb core, multiple variable unequal turrets, valleys, flanking towers, downshear anvils, ragged undersides, virga distinct from ground-reaching rain. Inspect volume through depth slices/3D marching cube thumbnails BEFORE shading.
- PASS only when large structure survives side, bottom, rear and horizon views; stop substituting simple fogbank silhouettes.

### Gate 2: CPU and GPU equivalence of Nubis³ density up-resolution

- Produce distinct 3D fields (dimensional profile, detail type, density scale); 128³ tiling noise RGBA and per-field/owner coefficient maps. Validate a deterministic CPU sample oracle at 10,000 random world-space coordinates and frame moments against shader, with error report.
- View ordinary density profile, 4-channel noise, wispy/billowy blend, erosion, close-up folds, and fully lit final. Only the appropriate rim should change; never repaint cloud interior grayscale.
- PASS if deterministic under camera rotations, coherent scrolling/wind, no uniform stretch, and the parent core remains connected.

### Gate 3: conservative SDF ray acceleration

- Build original-source-derived SDF offline; maintain physical units and safety margin for terrain, filter support and animation. Compare ray-integrated reference optical depth with/without skip in both cameras along 1,000+ random rays each, across every VDB field/frame, all camera angles including glancing edges, and high-frequency noise.
- Enable direct SDF only once **zero missed source support / no disappearing edge** and measured GPU benefits are demonstrated; verify no new camera-turn holes, missing distant silhouette or temporal instability.
- Compress only after proof with R16F SDF; benchmark optional BC1 conservative packing/3D compatibility separately.

### Gate 4: scattering and sunlight cache

- First match physically coherent single scattering with Beer–Lambert + sun phase and sky ambient, independent of camera orientation. Verify true darker cloud interiors, lit side, bright rim near sun, gradient base, shadow cast between distinct cloud structures.
- Introduce sun-ray integrated density cache at coarse voxel resolution when current host can update it safely. Verify 360° camera stationary sunlight, time-of-day, shadow quality, fade rates, storm lightning and multiple-scattering proxies in native screenshots with sun front/side/back and moon/storm nights.
- No sudden global brightness jumps or flicker when cache rows update; no black-lighting artifacts. Retain old lighting if cache worsens visual quality or frame time.

### Gate 5: depth, two-pass composition and game-specific integration

- Clip ray to cloud bounds and opaque world scene; correct alpha/transmittance of near/far cloud decks and buildings/terrain; prevent overlapping clouds swapping order as camera turns. Verify high/low/rim against environment, sky haze and storm precipitation/ground shadow footprint.
- Experiment with reduced-res near pass / full-res far pass only after correct depth/alpha and native screenshots. Pixel-art world clarity and GBA palette are non-negotiable: TAA/hazy upsample that smears image is rejected even if frame rate high.
- Resident 3D clouds/3D fronts/2D weather modes remain independent and correct.

### Gate 6: production-safe performance and visual signoff

- Maintain user/playable native frame pacing on actual hardware. Use measured budget from Gate 0 instead of invented FPS. Evaluate P50/P95 frame times, maximum >33.3ms hitch, memory resident MB, shader steps per pixel, transmittance integral drift, loading stalls, cloud and storms visible at 20, 850, 1,550, 2,200, 4,400+ world-unit distances, clearing and storms persisting off-camera.
- Matched native Yellow and Crystal A/B frames, multiple angles 360°, paired video/traces and stats, with approved source baseline physically next to candidate. Show to user and explicitly request visual confirmation BEFORE touching approved art or promoting cloud shader branch.
- Pack installable PRIVATE experiment, source, QA captures, digest manifest, and tested safe rollback; independently round-trip verify Library backup if upload requested/authorized. Public build unchanged.

### Veto / rollback criteria

- Any image looks like a flat scrolling rectangle, camera-facing smoke sprite, or constant-thickness bank; cloud moves with camera; silhouette teleports when rotating; overlapping cloud order swaps; user VDB source shapes collapse into one template; massive loss of distant precip; sun or light visibly flickers, black undersides from shader error; GPU stutter beyond agreed baseline; inability to reproduce evidence; unintended change to public release or protected golden save.
- On failure, record the rejected hypothesis, source, settings, and screenshot; compare to specific cited known-good algorithm, then revise root cause. No arbitrary repeated opacity/noise knobs that make the test pass numerically while worsening appearance.

## F. Quantitative budget and source data boundaries

* Current R16F source one original frame: 128 × 96 × 24 × 2 = **589,824 bytes**, 576 KiB. Field8 high48 one frame: **1,179,648 bytes**, 1,152 KiB. Eight years of iterations do not justify overwriting these originals.
* At ~8-m spacing, reference-scale 512×512×64 is **16,777,216** voxels. Uncompressed single-channel R16F ≈32 MiB; RGB 8-bit ≈48 MiB; full 4-channel 8-bit ≈64 MiB. Some production BC-compressed formats drastically reduce this, but format+hardware availability is not guaranteed in our renderer. This is ~56.9× the voxel count of original 128×96×24 (do not allocate per cloud upfront).
* RGBA 128³ 8-bit tile noise ≈8 MiB without mipmaps, ≈9.14 MiB with 3D mip chain. Some tex formats/pixel formats change this.
* Sun cache 256×256×32 at R16F ≈4 MiB if entire volume allocated. Production can use other representations.
* Entire source data can be optimized without changing its source anatomical identity. The numerical speed comparison (64% fewer first-hit samples) is an OFFLINE test on one field/time/axis and is **not** a real world benchmark or a claim that the renderer will run 64% faster.

## G. First engineering session: executable worklist, in order

1. Read latest handoff and full source; verify SHA receipts + protected saves/builds. Restore exact S267 editable tree; do not invent an S268 installer.
2. Collect baseline authentic native Yellow/Crystal QA and GPU capability matrix; measure current default 12/24/32 vs 128 sample cost plus S244 reference before adding new systems.
3. Generate deterministic true signed distance and associated `profile/type/scale` from the original field8 volume **without altering field8 original bytes**, and create parent-density CPU oracle. Confirm 3D support and world coordinate agreement.
4. Generate legal 128³ four-channel Alligator/Curly-Alligator noise offline and record repeat/mip/filtering semantics; add GPU upload and shader-only noise sampler behind OFF flag.
5. Implement CPU/GLSL sampling parity for the explicit formulas; root the cloud to original source; create diagnostic renders for profile/noise/erosion/source and begin native Yellow+Crystal A/B.
6. Implement conservative ray skip and compare against direct baseline at fixed lighting for all angles; only proceed to sunlight cache after ray geometry passes. Keep original renderer branch selectible.
7. Build light cache fallback approach only after capability proof; add coherent sky/solar scattering and near/far resolution strategy as independently gated steps.
8. Package protected private branch plus hashes/QA evidence and user visual review. No release promotion without approval.

## H. Remaining hard unknowns (honest readiness status)

- Whether the physical anatomy of ten original VDBs is sufficiently high-quality and diverse at their current 24/48 depth: requires 3D ground/native inspection, maybe offline authored morphologic augmentation, not simply noise.
- Whether native Gen1Recomp/LÖVE exposes suitable 3D compressed formats and compute-like light passes: no current-turn native GPU proof.
- Whether new SDF support covers all detail deformation/eroded original density: only one constrained CPU test complete.
- Best GPU memory/precision/sun cache cadence native: benchmark required; no 2ms PS5 claim is transferrable.
- Native visual quality in both Pokémon cartridges: not tested during this research session.
- User may approve/show alternatives only after matched true screenshots; source/color/visual preference cannot be assumed.

**Overall verdict:** The build/render design and published technical mathematical ingredients are known in detail, source compatibility has been investigated, and SDF preprocessing is feasible on one original cloud sample. A high-fidelity independent implementation is feasible in principle but exact Decima reproduction and AAA output are NOT yet proven. This blueprint intentionally makes the next session start with source-specific engineering gates, not repeat weeks of arbitrary turbulence/opacity tweaking.
