# Weather FX — S405 controlled S290-versus-S400 source study (2026-10-27)

## Engineering scope and status

- Parent: verified S404 / `8.5.7-dev.279` (1311 original editable source entries). Public 8.5.6 unchanged.
- New private: S405 / `8.5.7-dev.280`; two source-registered Field-8 cumulonimbus research atlas variants, **both disabled by default**.
- S405: retain S290-derived source-connected lower condensate, vertically smooth and attenuate S400 towers. Fails near/mid contrast and mass; **not art-approved**.
- S405b: preserve more S400 updraft density while smoothing repetitive horizontal density shelves and using S290 underbase. More visible mass, softer outer shape but still too planar at close views; **not art-approved**.
- **Do not switch on either experiment in default gameplay**. Do not delete or overwrite S290/S400 original sources.

## What the genuine native game showed

- 28 **unmodified original** 1024x768 Yellow/Crystal game screenshots; Advanced/GBA palette; captured through Gen1Recomp 0.3.20 with Yellow BA 1.11.0 and Crystal BA 2.1.2.
- Matched 1.2 km and 2.1 km front views: S290, S400, S405, S405b in each game (16 originals).
- 750 m close, 1.2 km upward, and 1.2 km evening views: S400 and S405b for Yellow/Crystal (12 more originals).
- Source receipts checked for live `nimbostratus` mode-2 Field-8 StormCell owner, bound exact source profile and safe two-probe lighting: 0 wrong source matches, with successful captures in both games.
- Original screenshot SHA-256s are listed in `S405_NATIVE_ORIGINAL_MANIFEST.json`; side-by-side contact sheets are **derived**, not original independent screenbuffers.
- A disposable profile disabled Weather FX between two runs; that attempt was excluded, profile options corrected, and the successful games' loaded module/source receipts checked again.
- S290's softer transitions are worth recovering, but blending it indiscriminately with late authored towers washes out the form. S405b is a useful experiment, not a qualifying artwork improvement; retaining dimensional lobes/negative space and matching internal light remains mandatory.

## Technical invariants

1. Only the physically owned Field-8 VDB goes through `S387CbConnectedAtlas` with the new variant names `s405` or `s405b`. These are never camera-attached volumes.
2. S404 owner and per-draw source precedence are retained; S290 legacy source conditioning cannot overwrite a validated explicit new atlas. `S404RenderIntegrityOn` remains available.
3. No inherited S400 light volume is attached to S405 variants. Existing live two-probe sun lighting is the safe baseline until source-matched S405 light assets and world-transform parity are proven.
4. No public source, licensed original VDB, ROM, emulator executable, private save, or protected rollback content is modified or bundled in Weather FX source installer.
5. Both new trial flags are explicitly false in the saved source file and should remain OFF pending user-native visual acceptance.

## Next high-value work toward AAA

- Author source-lobe shape *and* deep cavities before global smoothing; preserve irregular 3D turbulence and vertical hierarchy of true updrafts.
- Build one independently verified shared transform for Field-8 density/source-matched sunshine, horizon volumes and precipitation shield; fail-closed when asset-frame identity differs.
- Fix the flat lower storm shield in Ns/Cb co-located material using common 3D world-space extinction and ordered transport; S292 report documents the same problem in historical source-to-pixel tests.
- Full real-time front lifecycle and multi-angle native acceptance (daylight, dusk, night, near/far, original/35°, FPV); all ten families individually. No physical GPU 128-step performance evidence in this pass.
- Preserve S404 as protected rollback and all exact recovery parent deltas; never retire unique original assets or native QA.
