# Weather FX — S532 private R16F atomic revision handoff

**Build:** `8.5.7-dev.402-s532-atomic-r16f-handoff-private`  
**Scope:** engineering research only, manual trial OFF by default; **ART NO-GO**.  
**Ancestors:** protected original S531 / `8.5.7-dev.401` source and S529 full rollback/master. Public 8.5.6 unchanged.

## Code change

`lib/CloudVolumeGenerator414.lua` gains the new default-OFF opt-in `_S532AtomicRevisionHandoffTrial=false`. When enabled, for *the same persistent world owner and WMO genus only*, `getPair` can return an older paired READY GPU source until the replacement source has built both R16F ages and uploaded both textures. It records source intent per owner, allows at most two additional temporary GPU owner pairs, and retires superseded texture pairs only after the replacement has remained ready across at least two frame boundaries without old use. The original global four-slices-per-frame scheduler remains unchanged.

No old/new textures are mixed within a GPU pair, no new cloud IDs or 2D fallback cards are generated, and the source changes neither 3D geometry nor extinction, lighting, alpha, weather fronts, time or the baseline artistic appearance. This patch has **not** fixed clouds that are faint or smoothly flattened. It's not an automatic feature release.

## Verifications performed for this pass

- Original Gen1Recomp 0.3.20 LuaJIT compiled and ran the inherited S529 105,122, S530 1,237,192 and S531 175,989 focused source assertions.
- New S532 forward/reverse paired-GPU-handle/scheduler/retirement regression passes 96 assertions, zero resource leaks in fake GPU lifetime simulation, all trial flags OFF by default.
- New S532 source-only R16F byte decoder ran 461,760 checks covering all 10 WMO genera, legacy and new source, both age snapshots at 24×20×24 diagnostic sampling resolution. **These are actual quantized `makeSlice` bytes, not GPU readbacks, not production full-resolution cloud texture measurements and not native pixel or Beer optical-depth proof.**
- Original native Gen1Recomp 0.3.20 Yellow + Battle Art Fork 1.11.0, Crystal + Battle Art Gen2 2.1.2 with Advanced/GBA `redpp` in disposable game profiles. Three genuine 640×480 original screenshots each: legacy, new revision, legacy restore. Yellow 249 fallback source uses, 2 promotions, 2 retirements; Crystal 632 fallback uses, 4 promotions, 4 retirements. Global original 4 slices/frame preserved. Both original in-game drivers reached COMPLETE markers; shell exit statuses were **not independently captured** in the tool session. Crystal previous cold Mesa risk remains open. All native screenshot artifacts must remain out of the source/recovery ZIP and under QA archive.

## New forensic discovery

In the **reduced-resolution, source-only matched-owner R16F test**, Stratocumulus mean voxel density was about 0.19927 in S531's new generator versus 0.01017 in legacy, a ~19.6× ratio. The actual S531/S532 in-game screenshots remain faint. That is not evidence for multiplying density further. Next: capture matched in-game shader source `s416AmbientLifecycleEnvelope`, R16F sampler data, shader Beer attenuation and after-compositing cloud pixels. Do not change global opacity or overlay cards to hide failure.

## Further blockers / next priorities

1. Matched in-game A/B GPU optical attribution (generated R16F voxels -> 3D sourceRho -> extinction integral -> shader alpha -> final pixel). Do not infer the real world-space optical path from the CSV's deliberately unitless opacity proxy.
2. Source-owned Sc lower silhouette topology and connected deck, Crystal unnatural sky openings, S506 preferred and S476 reference comparison.
3. Transfer across unforced front ownership, 120+ seconds natural weather, persistent seam IDs, severest Ns/Cb and distant precipitation curtains, ten genus visual/art audit (not just offline source grammar tests).
4. Production shader specialization/uniform guards and cold Mesa RSS memory; 24/32/128-ray hardware and real Android/Windows qualifications.
5. Test repeated switches under 12 visible original owners and two concurrent staging pairs at all camera angles for performance, with a genuine real GPU hardware as well as Mesa software.

**Never** overwrite S531/S529, protect original WMO VDB masters and original S506/S476 references, keep cartridge/host/golden saves out of Weather FX files. Preserve new S532 experimental flag OFF until engineering and artistic gates clear.
