# S293 / 8.5.7-dev.183 — actual 3D cloud materials (PRIVATE)

Problem: S290/291/292 preserve more unique original VDB material but co-march still
integrates an unrelated screen-wide procedural Ns sky sheet, hiding distinct
Cumulonimbus voxel masses. No alpha/brightness/numeric opacity tweak can fix
an incorrect material owner in front of the storm.

This is a separate OFF-by-default `CinematicAtmos._S293CloudOpticsV2Trial`.
It is gated behind a live StormCell's valid source field, actual derived S290
VDB 3D material, and the already scoped S283-289 true same-ray path. No cloud
other than that particular owner, no 2D mode, precipitation, weather priority,
or save is altered. It replaces diffuse Ns *within that very same storm ray*
with true 3D wet condensate rooted to StormCell's real feeder, main updraft
and downwind precipitation branch. Derived source Cb remains independently
animated 3D R16F with the original Field ID. Co-located Cb droplets suppress
only duplicated wet-root opacity, still receiving a physically ordered
front-to-back Beer-Lambert combined extinction. Sun-light density samples
come from exactly the same source + root media at the same world XYZ.
The old Ns sheet remains precisely unchanged for non-participating scenes.

Code tests: stock flag false at boot, shader uniform reset each draw, source
frames SHA identical, source loading fallback safe. Visual veto: if wet root
becomes absent below source, narrow columns, hard outside boundaries,
black/shining interior, material seam or loss of cloud silhouette, do NOT
promote this private trial. Full native Yellow+Crystal multi-angle and real
hardware GPU performance must be completed before opt-in in player settings.
