# Weather FX S440 — source-owned generated 3D boundary fade (PRIVATE / ART UNAPPROVED)

S439 source parent (8.5.7-dev.314), exactly unchanged unless the opt-in `CinematicAtmos._S440GeneratedSourceBoundaryTrial=true` and actual atomic S415 generated R16F source binding occurs.

**Problem isolated:** finite 12-ray software samples encounter a hard 3D cuboid edge. The original generated texture `CloudVolumeGenerator414.sample()` fades to exactly zero only within the outer 0.5% of coordinate span and the S415 shader drops every sample immediately beyond the source-owned region AABB. In Crystal native S439 this creates a faint rectangular patch. This implementation tests a possible cause, NOT proof that all rectangular artifacts come from the edge and NOT an AAA visual approval.

**Change:** one S415 resident-only shader scalar `s440GeneratedBoundaryFeather`, reset to 0 on every volume draw. When the valid 3-texture-uniform S438 route succeeds and this private trial is enabled, the shader must also acknowledge the new scalar. It then multiplies actual R16F density by continuous 3-axis edge-falloff derived from source UV. No new mesh, virtual cloud owner, camera move, alpha card, VDB overwrite, remote weather change, source seed change, additional 3D sample, or second render pass. Existing S439 prewarming with four slices/frame and one GPU pair/frame retained; original Ns/Cb field unchanged.

**Fail closed:** any failed S440 send sends `s415AmbientGeneratedValid=0`, resets S440 and preserves the established procedural fallback. S440 OFF produces shader scalar 0 and the exact S439 source field.

**Acceptance:** all inherited source regressions pass; LuaJIT syntax passes; native original Yellow + Crystal baseline/generated/soft/off captured, source owner bound and actual diagnostic ack in logs. Do NOT infer visual improvement from successful GPU uniform upload alone. Also required later: every 10-family native camera suite, natural weather fronts, genuine 128+ hardware FPS/VRAM, visual approval. Public Weather FX 8.5.6 remains unchanged.

**Causal pixel ablation:** In private native test drivers ONLY, setting `_S440GeneratedSourceBoundaryTrial=2` sends a distinct uniform value that returns zero from the exact same R16F generated 3D source. It is **not a production setting**. Compare original, fade, generated-source-only zero, and OFF reversion while preserving all non-generated layers. Successful shader submission is not pixel attribution; pixels in the zero test are the evidence.
