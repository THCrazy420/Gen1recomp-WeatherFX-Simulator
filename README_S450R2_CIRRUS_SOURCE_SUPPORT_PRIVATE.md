# Weather FX S450R2 — OFF-default procedural cirrus support experiment

**Private experimental recovery from independently protected S446**, not an extension of undocumented S447–S449 code. The S447–S449 contact sheets were available as visual reference, but source was not in persistent Library. Do not claim those source changes are inherited.

This candidate changes ONLY the original procedural WMO Cirrus (mode 8) world's finite XYZ cloud support before lighting/scattering. It alters the **same source density** for sight-ray and sun-ray integration. No AABB changes, camera overlays, alpha cards, SmoothSky changes, new cloud owners, generated R16F edits, Ns/Cb storm edits, or performance ray count changes. The default flag `_S450CirrusSourceFilamentTrial` is OFF.

## Proven negative trial and safeguard

The first source filament test removed too much medium in genuine original host Yellow and Crystal. Both three-case A/B/A tests showed the cloud bank restored when OFF. The S450R2 revision protects the full central original source core, and conditions only the cloud's soft outer AABB-derived rim with world-XZ superellipse/noise (preserves existing native-cell material). No geometry fix is promoted solely on draw-call ledgers. Genuine original native screenshots must support an improvement in **both** games or remain visually vetoed.

## QA

`python research/test_s450r2_source_isolation.py /path/to/WEATHER_FX_S446_ORIGINAL_FULL.zip /path/to/extracted-S450R2` validates untouched source members, OFF defaults, no original genital/storm alterations and bounded intervention.

Use `research/native_s450r2_original_cirrus_support_ab.lua` as a native Gen1Recomp original-game QA driver in an isolated test profile. It captures BASELINE_PROCEDURAL, FILAMENT_SUPPORT (the updated rim-only support), then RESTORED_PROCEDURAL. Golden saves stay read-only. Captures are genuine original host 1024x768 PNGs. Hardware 128+ real GPU QA and visual approval remain open.

Public Weather FX 8.5.6 remains unchanged. Never delete any protected original native PNG, public assets or S446 recovery chain.
