# S254 / 8.5.7-dev.152 — source-registered underface and valley research

Status: PRIVATE, OFF BY DEFAULT, VISUALLY UNAPPROVED. S244/dev.142 is the protected preferred cloud baseline. S253/dev.151 is the immediate protected rollback. Public 8.5.6 unchanged.

## Research / testable hypothesis

S251 original-native Sc/Ac causal driver demonstrated a loaded S250 channel atlas and genuine source intersection, but little corresponding removed-parent-density signal in the normal optical transfer. The older channels are sampled in resident AABB coordinates, whereas Sc and Ac use a source-world macro/cell carrier. Adding more opacity or unregistered noise would conceal, not solve, missing 3D open valleys.

This S254 trial changes the geometry ownership, not the lighting or screen processing. For Sc and Ac only, a continuous, deterministic dry-air valley height is computed from the very same existing macro, cell, XZ, XY and YZ density fields evaluated by `wxS243OriginalDensityAt`; a TRUE 3D irregular lower envelope is intersected with the original carrier using `min`. This strictly removes parent material, preserving existing mass/coverage, camera independence and all other families. Source field is shared by both sun/view samples. Mode 2 adds a bounded side-valley intersection for separate causal QA. No user-facing setting, OFF by default; manual QA flag `_S254CarrierReliefManualTrial` accepts 0/1/2. S250 atlas must remain OFF for independent source tests.

## Acceptance gate

Genuine original Gen1Recomp 0.3.20 + BA Yellow 1.11 / Gen2 Crystal 2.1.2, disposable saves, GBA Advanced palette. Hold camera/seed and CloudArchitecture owner as stable as possible. A/B/restore Sc/Ac in FPV (including underside, low/side), compare native unedited buffers, carrier material probes 1/2, source occupancy, edges and FPS. Reject if smooth slab, unrealistic cutouts, coverage loss, frame spikes or increased seam/camera motion artifacts. These experiments do not constitute AAA visual approval. Protect original VDBs/cirrus and do not package ROMs/host/Golden saves.

References consulted: Guerrilla Nubis³ (2023), Unity HDRP volumetric clouds shape/erosion, Epic UE volumetric cloud material + reconstruction. All external concepts adapted; no proprietary code used.
