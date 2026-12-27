# Weather FX S433 / 8.5.7-dev.308 — storm-edge causal audit (PRIVATE, unapproved)

**SOURCE-ONLY QA. NO NEW NATIVE SCREENBUFFERS. No art/128+-ray approval.** Exact complete S432/dev.307 base; original S432 preserved in the Library. S431 remains protected.

S432 Yellow+Crystal genuinely bind the S404 Field8 s405b source and S425/S429/S431 daughter storm, but their maturity-stage horizon captures view the inside of an almost continuous grey Ns deck. There is insufficient native evidence to decide whether towers are absent, Ns-occluded or merely undersampled. S302 reports total Cb/Ns alphas but does NOT isolate wins by S425 daughter Cb over original VDB material; it can double-count independent material alpha approximations. Changing lighting from this evidence alone would be speculative.

S433 introduces **no new artwork** and changes no default cloud shading. `CinematicAtmos._S433StormEdgeAuditMode=0` OFF; optional developer shader diagnostic returns only in the genuine S108 Field8 source and original qualified S424/425/426/429/430/431 chain. Three modes (image-space values, not lux):

- 1: R = counterfactual opacity contribution of **actual winning daughter** with Ns removed; G = original daughter contribution surviving existing ordered Ns+Cb transmittance; B = fraction hidden by Ns relative to same Cb-only optical path. The original 3D Cb VDB still provides its unchanged competing/attenuating Cb material; this is NOT a total Cb visibility metric.
- 2: R = Ns-before-first-winning-daughter optical alpha, G = actually visible Ns contribution, B = actual daughter/(daughter+Ns) visible share.
- 3: R = at least one daughter truly beats original Cb VDB (`s426DaughterOwned`); G = actual cumulative Ns alpha; B = potential winning-daughter contribution without Ns. 0/0 pixels are black, not arbitrarily red/blue.

The QA integration uses the original ray, actual final Ns/core tau, matching near-vs-core within-step compositing rules, and proper per-step front-to-back attenuation. It adds NO new density samples in the diagnostic code, mesh, alpha pass, lighting source, weather tick, camera-attached card or source asset. Mode 0 always rebinds 0 for wrong owner, VDB missing, detached or expired front; no live GPU performance has been measured. Diagnostic modes run full ray iterations to avoid premature 0.012 transmission truncation and are **not** FPS comparisons.

New `RegionalStormEdgeAudit433.plan` derives six exterior local-world XYZ camera waypoint suggestions (not automatic camera moves) from the actual S424 footprint and S429 daughter centers: upwind near/mid/far, two flanks, downwind far. The source-world Ns intersection path length predicts ONLY *geometric opportunity for masking*, not extinction or pixel-level lighting. Native captures must place the player at safe map-valid positions or instead stage a one-time fixed source position; never move storm with the camera during gameplay or across A/B frames. Avoid player teleport into non-existent map geometry.

## REQUIRED genuine native acceptance (NOT YET RUN)

1. In Yellow and Crystal with **Advanced/GBA**, same original safe QA saves and renderer, initial same weather clock/seed/camera scene; log original source/owner/VDB, solar phase and 3D viewpoint. Use 6 world-registered exterior positions, original cloud appearance, S433 modes 1/2/3, plus return to mode 0; collect original screenshot PNGs and console receipts for each. Do not pass a camera-world coordinate directly to an unrelated map without bounds verification.
2. Quantify percent sky pixels with actual daughter wins (mode3 red), potential Cb under Ns (mode1 red), Ns-hidden fraction (mode1 blue), post-Ns daughter visibility (mode1 green), compare horizon/pitch, near/mid/far, and isolations in matched conditions. Count only pixels actually on source-qualified S108 physical draw, not sky or detached fallback.
3. Run >128 ray GPU FPS/VRAM and world culling/map handoff tests separately. Previous S432 software 12 rays do not qualify this.

All original assets, storm motion, Ns density/extinction/coverage, original CloudVDBs, world owner, camera/player locations, and other cloud families unchanged. Do not enable diagnostic by default or ship as public 8.5.6; **S432 remains the last native-verified private candidate until S433 is tested in both games.**

**Reproducible QA runner:** `python research/run_s433_source_qa.py S433_QA_RESULTS.json` requires `texlua`, writes only outside the shipped files, and adjusts prior version assertions in temporary copies. The S430 historical comparison fixture is included as a source-exact copy extracted from protected S428 (SHA-256 `4ca031912db055aa644bd5a8b7cad75730dbff063f866a50b027542a68bde7a8`). No graphics claims from this runner.
