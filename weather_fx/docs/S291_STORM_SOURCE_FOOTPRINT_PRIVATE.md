# S291 / 8.5.7-dev.181 — world-anchored source footprint and sample distribution

S290 source-conditioned original 3D VDB frames are unchanged. S291 introduces
`CinematicAtmos._S291StormFootprintTrial=false` and gates it behind real
`_S290SourceConditionedTrial` + `_S289SourceRecoveryMode=2`. In-game defaults
unchanged. Opt-in maps the authored source with one isotropic pitch 2.8*r
instead of 1.8*r, scaled against source world storm-core radius and the owned
wet front, not the camera or viewport. AABB/slab intersections use that SAME
scale plus existing yaw/shear margins. S291 budgets 24 source-core samples
and 4/4 shield intervals (32 total) instead of 16/8/8 where both side
intervals are present, no additional cloud passes or shader samplers. Sun
probes reuse the same transformed VDB original samples. Other fields, 2D,
ordinary 3D, Sky, water, precipitation, camera, and StormCell owner untouched.

This is not physical-world-unit calibrated or an AAA art approval. Must
inspect original native multi-angle Yellow/Crystal source vs final images;
revert if the source becomes a giant fog rectangle, slips out of its rain
footprint or causes source/shield flicker. CPU benchmark and real GPU QA pending.
