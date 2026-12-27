# Weather FX S537: source-owned rounded Stratocumulus undersides

**PRIVATE / ALL NEW TRIALS OFF BY DEFAULT / ART NO-GO.** 8.5.7-dev.407. Public 8.5.6 untouched. Immediate protected rollback S536 (`4746215aba249f5097af98163e1489e1f00608d64052a91910a1036a7494ee39`).

Source-only geometry research: S531 stratocumulus `bank()` has a weak Y-dependent lower bound. At the generated 24-voxel Y resolution its base remains broad and level. S537 changes only the acknowledged generated R16F Sc source: stable XZ moisture foundation, vertical relief and uneven source-lobe-rooted XYZ condensate rolls unioned into the connected bank. No 2D cards, shader opacity gains, fixed sky hues, extra clouds, camera-tracking, new world IDs or changes to existing physical Sun/Moon transport. Original 3D eye and solar rays still sample exactly the same R16F source. The global 4-slices/frame budget and S532 atomic ready-to-ready revision handoff remain in use.

`CloudVolumeGenerator414._S537RootedStratocumulusTrial = false` is OFF. Requires the separate S531 trial; when off, exact S536/S531 source behaviour returns. Recipe cache keys separate the experiments; family names and owner formation keys remain identical. All nine other genera and storm effects are excluded from this change.

This is not a general WMO genus completion, source-authoritative cloud light calibration, approved atmospheric model, front rework, Android performance pass or moonlight fix. Qualification requires both native games, matched solar angle, multiple distances/headings/FPV, and comparison against S506/S476 positive art references before any promotion.

Source-side test: `WFX_S537_SOURCE_ROOT=/path/to/unpacked/S537 python /path/to/run_luajit_original.py /path/to/research/test_s537_rooted_sc_source.lua`. Uses original Gen1Recomp 0.3.20 LuaJIT library. Numeric source samples are NOT a beauty/visual pass.
