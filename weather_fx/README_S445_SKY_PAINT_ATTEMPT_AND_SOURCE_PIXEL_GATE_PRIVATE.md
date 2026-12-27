# Weather FX S445 / 8.5.7-dev.320 — sky-paint source receipt

**PRIVATE SOURCE-ONLY DIAGNOSTIC. NOT A VISUAL FIX. NO S445 NATIVE POKÉMON YELLOW OR CRYSTAL CAPTURES EXIST IN THIS SESSION.** Public 8.5.6 is protected. The small rectangular artifact in Crystal is still not attributed to a producing renderer, and all ten WMO genera remain unapproved for an AAA art release.

## Concrete source-evidence problem addressed

S442–S444 recorded `SmoothSky.status().path` and cumulative `drawSerial`, but neither alone proved that *this* sky ablation actually ran. A previous mesh draw can leave a valid-looking last path/serial when a later frame's sky draw is missing or fails. S443 closed the separate stale **host-only S430 physical-source lease** case, but the native source-to-pixel A/B could still mistake a cached `status()` report for a current paint submission.

S445 adds a **single reused read-only paint receipt** inside `SmoothSky.draw`. Every attempted sky presentation stamps an increasing attempt number, requested mode, result (`mesh`, `fallback`, `host-skip`, `disabled`, `invalid-bands`, `invalid-size`, `missing-graphics`, `draw-failed`), whether the mesh/fallback command was submitted, whether a directional shader bind call was acknowledged, and draw serial before/after. `SmoothSky.status().s445Paint` exposes a snapshot. Host-only does not falsely increment successful draw serial. The status explicitly declares `nativePixelProof=false`. A graphics driver accepting a draw command is not visibility/pixel proof.

Default sky geometry, shaders, storm volumes, population, fronts, render order and player-facing controls were not changed. The record uses one reused Lua table per paint and does not allocate a diagnostic texture, mask, billboard or geometry. The original 8.5.6 release and user assets are untouched.

`lib/NativeSkyPaintGate445.lua` is a pure QA helper. It accepts only a **fresh** attempt stamp with a matching requested ablation and a mode-appropriate, internally consistent outcome. Gradient-only must omit a directional shader bind **after** a baseline that actually bound a directional shader; host-only must record a real host skip and unchanged successful draw serial. Normal and regional-negative cases must submit a sky draw with the directional shader bound. Missing, old, fabricated or incomplete receipts fail closed.

## Genuine native qualification remains pending

New script pair: `research/native_s445_yellow_sky_paint_receipt_gate.lua` and `research/native_s445_crystal_sky_paint_receipt_gate.lua`. Both retain S444's authentic generated R16F source owners and pixel-capture checks. Each performs exactly eight staged cases under real Gen1Recomp/Battle Art when the host is present: observe; hide generated; hide procedural; hide ordinary; regional-Ns negative; SmoothSky gradient-only; host sky only; restored. A sky-paint receipt is required before each case image, in addition to the current cloud-layer submission/ablation ledger and 16 matched scene tickets. Do not treat a missing procedural route as evidence it was removed: `UNTESTABLE_PROCEDURAL_ABSENT` remains explicit. The scripts do not freeze weather time; excessive drift aborts native qualification.

`research/analyze_s445_native_pixel_qa.py` refuses an incomplete or reordered sky-paint log. It does not fabricate screenshots. Given genuine native PNGs, it checks image dimensions/hashes, returns reproducible ROI differences, and creates *derivative* contact sheets while keeping original 1024×768 screenbuffers untouched. A passing source log/ROI metric is **not** sufficient to claim the rectangular artifact's causal pixel owner. Require both real Yellow and Crystal A/B screenshots, human inspection, plus new code if a renderer is actually identified.

## QA gates and acceptance

Source-only QA: original S412–S444 selected regressions plus S445 paint receipt, both driver contracts, actual driver preludes in mock hosts, S444/S445 default GPU command trace parity, Lua syntax, and Python mock log-parser negative tests. Historical version assertions are adapted only in disposable QA runner copies, not in the shipped tests. S445 is **PRIVATE** and native pixel/AAA visual acceptance **NO-GO**. Do not promote or optimize visual cloud anatomy until the actual presenting layer is identified on native screens.

Protect the complete editable S444 parent, exact S443→S444 and S442→S443 recovery patches, protected S442 three-part standalone Library backup, complete S441/S440 rollback, historical S432/S426 ancestry, original licensed cloud data, golden saves, native PNGs and public 8.5.6. Never delete unrelated mods or unverified historical backups.
