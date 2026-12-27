# Weather FX 8.5.7-dev.363 — PRIVATE S493 (NOT RELEASED)

## Research-led renderer experiment

Native Yellow/Crystal investigation of S492 found a large (~403 KB) GLSL program that overwhelms software rendering with all family/storm branches enabled. Experimental single-family (genuine Director-selected cirrus mode 8) compile-time specialization made original 3D cloud pixels visible in both original game hosts without forcing clouds or altering world identity. This is not ten-genus visual signoff.

S493 adds an OFF-by-default `CinematicAtmos._S493HomogeneousFamilyShaderTrial`. When explicitly enabled and the CURRENT naturally generated ray-volume descriptor queue is homogeneous, non-storm and has no detached wisps, it compiles the corresponding family program: the family choice is taken from real regions, never from player/camera or artificially injected clouds. All 0..10 original shader modes are supported by template substitution, but only mode 8 was fully rendered in original Yellow/Crystal QA. It retains source-registered 3D texture shader path, original time/lighting, resident VDB source, proxy bounds, original atmos/generator/Director.

A mixed-family, storm, detached, unknown or empty queue reuses the unchanged legacy shader. Shader variants are cached with a strict two-program maximum. The feature is OFF by default, and the original S492/S491/S490/S476 protected sources and public 8.5.6 are not altered.

## Technical limitations / next work

1. Full general multi-family and storm owner shaders still need an efficient batching solution that preserves separate material and correct uniform state. This checkpoint does not claim to solve them, or to make the costly full shader fast on all platforms.
2. Variant code can optimize away uniforms. The existing safe protected sends log harmless missing uniform warnings in the experimental path; remove those using a validated uniform-aware binding design before approval.
3. Shader first-use and per-frame GPU hardware budgets, photo-realistic anatomy, 128-ray performance, persistent fronts and 10-family cloud approval are NOT passed. Native QA used Mesa llvmpipe 480x360, 12 rays, temporary private full-volume research ON, Director-selected sparse cirrus. It is not a true GPU hardware benchmark.
4. All source/graphics changes require additional research followed by original Yellow and Crystal A/B/A with the same live Advanced/GBA redpp palette; protect user-preferred S476 and original Sky directors.
5. Do NOT distribute original game cartridges, private Fly golden saves, or host runtimes.

## Exact parent & safety

Parent S492 SHA256 e78250c3cbbfda2f51330ab5458b42712a81cdece05c6ab7dc54623ee7e796b3 (complete 1588 file ZIP).
S493 is private, new flag OFF by default; public 8.5.6 unchanged. Full installer SHA and exact forward reconstruction receipt live in private QA package, not in distributable ROM-free source.
