# Weather FX — private S321 / 8.5.7-dev.211 continuation

**Build status:** Complete editable, ROM-free private experiment; NOT a visual approval, GPU acceptance, or public release. This ZIP is the next isolated source checkpoint, not a replacement for the protected S312/S314/S315 rollback ZIPs or public 8.5.6. The original VDBs are protected and unmodified. This work was performed with no synthetic screenshots and without spending development time on screenbuffer Library uploads, per user direction.

## Delivered engineering passes

1. **S316 3D root-connected lower cloud anatomy**: all eight Field8 256×192×32 R16F variants rebuilt from S315 via `research/build_s316_connected_root_repair.py` to constrain lower 3D condensate to authentic upper-cloud roots and remove unsupported wisps. Exact original top 24 layers and source seam preserved byte-for-byte. Tests at thresholds .018/.025 give at least 99.99% rooted lower voxels for each frame. Assets at `assets/front_cb_s316_private/field_8/`. Existing S315 source retained.
2. **S317 ordered raymarch splitting**: optional basal-portion prioritization within the *same* near/core/far sample budget; one shared physical path and Beer integral, no new pass. Single uniform `frontS317BasalRayPartition`, disabled by default; validated by 15,000 numerical CPU cases, not physically GPU-compiled or native visually accepted. Shader source `lib/voxel_atmos/CinematicAtmos.lua`.
3. **S318 Field6 localized VDB source repair**: seven true 128×96×24 R16F Field6 variants derived from original S294 conditioned parent volumes (not from Field8). Clip-edge taper, mild 3D lobe continuity, reduced unsupported high needle mass, preserving >99.7% rooted occupancy at .025. Exact authored VDB/S294 inputs untouched. Opt-in source module `lib/SourceConditioningS318.lua` and asset bank.
4. **S319 bounded new source GPU lifetime**: opt-in S316 and S318 texture banks cap at four resident volumes, release when changed away from trial source, reload on next demand. S316 max nominal pixel data 12 MiB vs 24 MiB for eight frames, excluding GL overhead. Lua cache tests show no retained objects after release. Performance on actual GPU unmeasured.
5. **S320 exact-frame far storm CPU projection cache**: new independently opt-in `lib/FarStormBounds320.lua` duplicates the same S274 storm-bound clip and same shader string; if the camera's actual 16-entry VP matrix or three eye coordinates change, projected rays are recomputed. Conservative bounding scissor uses an owner/viewport-matched cache. Existing StormCell identity, ray optics, visibility handoff and all shader precipitation math unchanged. Native-GPU-independent Lua parity tested; no real hardware timing.
6. **S321 all-ten-family source integrity and actionable geometry audit**: read-only verification of the complete 71-frame original VDB catalog; records bounds/coverage/source SHA-256, disconnected sources and clipped-edge warnings. Does not claim to improve all cloud types visually. Full source audit: 850/853 prior S315 files byte-identical, only intended manifest, changelog and `CinematicAtmos.lua` changed, plus new files. `research/test_s321_source_integrity_and_regressions.py` guards every original source and optional trial gates.

## New opt-in flags (all OFF by default)

- `_S316ConnectedRootTrial = false`: requires full pre-existing S290→S315 source chain, including `_S310ExpandedBasalVolumeTrial`, `_S311PreservePhysicalShearTrial`, `_S312VdbRootedPannusTrial` and `_S315RootedFingersTrial`; intended only for Field8 original source world-owner with both 3D frames loaded. It overrides the S315 32-depth experimental volume when eligible.
- `_S317BasalRayPartitionTrial = false`: requires *actually loaded* S316 material plus full S310/S311 source path. Won't activate if only flag set.
- `_S318Field6SculptTrial = false`: requires source eligible Field6 S290 path (`_S289SourceRecoveryMode=2`, `_S290SourceConditionedTrial=true`) while expanded Field8 atlas is not selected; maintains correct native 128×96×24 textures.
- `_S320FarStormFrameCacheTrial = false`: requires legitimate distant StormCell render owner, internal depth-tested precipitation draw path; uses exact S274 shader/owner output if same inputs.

**Do not persist experimental flags in normal player settings or silently set any to true.** The 15-degree view-admission culling and out-of-view simulation lifecycles must remain intact. Avoid changing ray samples when proving source morphology until S317 is independently approved.

## Executable QA

- `research/build_s316_connected_root_repair.py` — reconstructs Field8 data, requires NumPy+SciPy.
- `research/build_s318_field6_source_sculpt.py` — reconstructs Field6 data, requires NumPy+SciPy.
- `research/audit_s321_ten_vdb_sources.py` — checks all 71 original VDB volumes and reissues SHA & family health receipt.
- `research/test_s317_ray_partition.py` — 15,000 numerical cases for finite ray ordering and sample count.
- `research/run_lua5_test.py research/test_s320_and_bank_lua.lua` — requires system liblua5.4, verifies S274/S320 projected rays, 16-step storm shader exact parity, LRU releases/reloads.
- `research/test_s321_source_integrity_and_regressions.py` — independently compares this tree with the protected complete S315 ZIP, checks all original assets, source conditioning, trials, ROM exclusion and CPU tests. Use `S315_BASELINE_ZIP=/path/to/protected-S315.zip` when not using the local default path.
- `research/S321_COMPLETE_STATIC_QA_REPORT.json` — signed-off OFFLINE regression receipt, **not** runtime or visual approval.

## Still outstanding — no false release readiness

- **Cloud art visibility:** Even connected physically authored lower source volumes were visibly compressed into a lower fringe in S314/S315 native comparisons. S316+S317 must be rendered with actual native Yellow + Crystal at 35° FPV and many low/high/side/horizon angles *before* visual claims; optical integration may still hide their structure. Do not call the shapes AAA yet.
- **Field6 S318 native art veto:** confirm the new source no longer produces slab/needle artifacts and retains intended towering identity in both games.
- **Beyond Field6 and Field8:** the other eight original VDB field families need **distinct source-specific anatomy and lighting work**; the S321 read-only audit identifies candidate defects but does not silently remold their shapes. Sunrise/sunset/night, lobe/valley relief, actual multiple-scattering/ambient and Cb ice/anvil remain to be accepted.
- **Weather simulation and precipitation:** storm approach/clear lifecycle, consistent world-space identity, correct long-distance snow/rain/sleet virga, storm footprint linked to falling shaft, ground contact and weather modes require native confirmation. S320 is an exact-optics CPU cache, *not* a precipitation art upgrade.
- **GPU performance and visual regression:** actual GPU driver shader compilation, FPS/CPU/VRAM under long-gameplay loads, stable cloud motion, 15° culling while leaving weather simulation active, Yellow/Crystal compatibility with BA and other installed mods. Nothing in S321 qualifies physical performance.
- **Release policy:** No public version change. Protected previous private S312 native rollback, S314 full native rollback, S315 source, S282 preferred comparator, public 8.5.6 and Golden QA saves must remain archived without modification. Promote a trial only after real native acceptance.

## Build identity and recoverability

- Coded version `8.5.7-dev.211` / S321. OFF-by-default private source. Complete editable tree with every S315 original file preserved, original 71 VDB frames unchanged, new source banks and runnable regression scripts. Archive must be verified with ZIP CRC and SHA-256 before treating it as a backup.
