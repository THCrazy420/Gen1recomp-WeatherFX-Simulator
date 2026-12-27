# Weather FX S502 / 8.5.7-dev.372 — PRIVATE / SOURCE QA ONLY

**Not a release. No visual/art approval. OFF by default.** Continue using S501 as the verified prior native candidate, and S499 as the full protected visual rollback.

## Source change

One renderer correction: `lib/voxel_atmos/CinematicAtmos.lua` now applies the already-existing opt-in S496 program-specific `Shader:hasUniform` negative-result cache to *all* active specialized fair-weather 3D shader configurations: S493 one, S494 two and S495 three. Before S502, only the three-program configuration was guarded. A pruned uniform returns `false, 'inactive-shader-uniform'` rather than faking a successful GPU upload. If `hasUniform` is absent or errors, it falls back to the original send, also preserving actual send errors. Weak-key caches prevent accumulation of destroyed shader objects. The original fast path is untouched when trial flag is OFF.

This repair changes **neither cloud count nor cloud anatomy, Weather Director regimes, world ownership, StormCell selection, 3D ray sampling nor rendering defaults**. Existing S501 Altostratus support remains OFF.

## Evidence / next steps

- Execute ROM-free tests `research/test_s496_uniform_guard_contract.lua` and `research/test_s502_uniform_guard_program_matrix.lua` with the bundled LuaJIT test runner.
- Run real Gen1Recomp 0.3.20 Yellow & Crystal with **both games redpp** and matched specialized opt-in settings; capture original 640×480 game framebuffer, shader warnings, actual weather census, source vs GPU family and duration.
- Repeat S499 12-ray baseline; test scene comparison OFF/ON/RESTORE; observe real multi-view distant storms and 24/32/128 hardware rays before any visual approval.
- Keep full S499, S495, S476, all ten original VDB masters, original 303 archived QA images and public 8.5.6 completely unmodified.
- Never package original ROMs, golden saves, host executable or Battle Art fixture binaries in this source archive.
