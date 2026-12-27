# Weather FX S443 / 8.5.7-dev.318 — private sky-source lease veto + matched native pixel QA

**Status: PRIVATE, SOURCE-ONLY; GEN1RECOMP YELLOW/CRYSTAL S443 NATIVE NOT RUN; ALL-TEN-GENUS AAA ART NO-GO.** Parent S442 / 8.5.7-dev.317 is protected. Public 8.5.6 is unchanged. The defect described here concerns diagnostic presentation ownership, not a proven fix to the rectangular cirrus image.

## Real source issue found

S442's OFF-by-default `SmoothSky._S442SkyIsolationTrial='host'` mode skips SmoothSky's actual renderer draw and *correctly* leaves its last draw serial unchanged. Its status intentionally advertises `path='host-s442-isolated'`, but S430's original physical-Ns sky lease check rejected only `proof.path=='host'`, so it could misinterpret this **host-only A/B** status plus a *stale prior draw serial* as evidence that SmoothSky had drawn. This risks a false diagnostic for source ownership and regional-storm sky presentation. S443 adds `proof.s442SkyIsolation~='host'` to the S430 lease-creation check. The identical predicate remains unchanged in every ordinary/default mode. This is a **source-level defensive fix**, with source-unit verification; a genuine native host-only render is still needed to prove end-to-end behavior.

## Second change: accurate frame-matching requirement for native A/B

Added `lib/NativeCloudMatch443.lua`, a **read-only** opt-in native-evidence helper. It refuses malformed source snapshots, duplicate or changed world-cloud ownership keys, different map/family/palette/weather/pinned hour, camera-world X/Z or yaw/pitch drift, residence-count changes, mismatched sky source owner, and >3 seconds of simulation drift. Every qualified comparison reports its real simulation drift; the helper explicitly **does NOT freeze the simulation**. Ownership snapshots and per-case source/submission counters are necessary but not sufficient to establish visible pixels.

Added focused native game scripts `research/native_s443_yellow_matched_world_cloud_qa.lua` and `research/native_s443_crystal_matched_world_cloud_qa.lua`. Unlike the older S442 scripts inherited from the severe-storm studies, these stage cirrus directly with fronts OFF and no injected severe-storm cell, verify four R16F sources actually reached resident GPU submission, use one camera/world-owner setup, and require eight original 1024x768 PNG screenbuffers per game:

1. Observe both sources; 2. remove generated R16F draws; 3. remove ordinary procedural draws; 4. remove both ordinary 3D draws; 5. sky regional-Ns negative control; 6. SmoothSky palette gradient-only; 7. host sky-only; 8. restored observation. Original primary cards and physical Ns/Cb remain outside the ambient isolation modes; negative controls should stay negative. Each screenshot requires a matched-before and matched-after anchor and native source ledger. A case aborts instead of claiming source agreement when camera/time/cloud IDs drift.

Added `research/analyze_s443_native_pixel_qa.py`: consumes **only actual captured native PNGs**, validates eight files, PNG signatures and 1024x768 dimensions, hashes originals, compares original-size Crystal ROI `[355,230,560,350]` (Yellow `[160,180,600,360]`), and writes mobile-readable derivative contact sheets. It refuses to pronounce a specific renderer responsible solely from differences; a real host log and observed disappearance/reappearance of the rectangle are necessary. It is not to be run on manufactured or re-labeled images and is NOT proof of S443 screenshots until originals exist.

## Verified this work session

- 33/33 selected Lua 5.3 **source-only** regressions PASS. The historic release-version string tests were adapted **only in disposable QA runner copies** (as in S442); shipped original tests untouched. One old test's relative file path was handled by running with the real source directory as working directory.
- 325/325 `.lua` files parse with LuaTeX Lua 5.3, **not** a LuaJIT build test. Native source-only test explicitly reproduces the old stale-host-lease acceptance and validates the corrected predicate.
- The stand-alone build's exact ZIP hash and CRC and S442→S443 byte-exact recovery are separately verified in checkpoint receipts.
- No Gen1Recomp executable, genuine Yellow/Crystal game runtime, ROM/save profile, or native capture host is present in this environment. **No native S443 screenshots, GPU memory/FPS data, measured 128-ray hardware performance or native rectangle verdict.** S441's genuine original 12 screenshots and S440 original nine screenshots are preserved historical baselines, not mislabelled as S443.

## Remaining goals

First capture S443's eight-case native A/B for BOTH games, compare same-world/source receipts, and identify which concrete layer caused Crystal's rectangle. Do not add edge feathering, masked cards or sky patches without source-pixel proof. Keep all ten WMO cloud genera at equal AAA morphology/art priority, cross-map persistent fronts, regional Ns shields with Cb daughter towers, visible lifecycle/advection, self-shadowing, sunset and dusk, storm lightning sourced from the actual storm mass, and proper performance. Display **real original-native-derived Yellow and Crystal contact sheets inline after every native session**; preserve 1024x768 originals and source logs separately. No public release or art approval until real native and user review, especially 128+ hardware rays, complete.

## Backups / safety

Use the complete S443 editable no-ROM ZIP as current source. S442 is the **immediate full protected rollback**, already preserved as byte-exact independent three-part full archive and as an exact S441-parent delta. S441 independently stored as full installer; S440 full grandparent; S426 with S428/S431 historical patches; public 8.5.6 all stay untouched. Keep latest full ZIP + exact reversible patch + QA + this handoff. Do not delete unrelated files, original audio/assets/licensed clouds, ROM/save data, or protected original native captures.
