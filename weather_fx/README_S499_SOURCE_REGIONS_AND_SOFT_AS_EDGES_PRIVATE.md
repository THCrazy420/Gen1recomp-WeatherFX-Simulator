# S499 private renderer source-preservation investigation -- NOT art approved

Parent full no-ROM S498 / 8.5.7-dev.368. OFF by default. No public release.

**Observation and cause:** S498's `_ambientStratiformRegions` has `key=family`
for the entire Cc and Ac sky (34-37 independent clouds observed per game in
native logs). Their unique 19-puff genomes mostly affected optional/secondary
presentations, while the primary volumetric GPU density had only one family
region. This hid source-level shape variation in the actual 3D material.

**S499 trial A**, `_S499RegionalVolumeTrial=false` by default, partitions
ONLY ordinary, non-StormCell Cc/Ac resident raymarched volumes by immutable
source lattice into roughly 8x8 or 10x8 cells, preserving original IDs,
source-owned positions, phases, profiles and weather authority. Existing GPU
3D shader and density march unchanged. Region proliferation and seams must be
measured on multiple real maps; no claim of arbitrary all-hardware performance.
S415 true original generated-volume path continues to take precedence.

**Altostratus diagnostic:** an initial properly rounded shader-support trial
was attempted, but cold shader compile memory exceeded the 4 GiB software GL
limit. It was deliberately discarded: the released S499 private source keeps
S498's GLSL byte-identical. The S498 As trial remains unchanged. Its square
visible edges require a measured high-occupancy, multiangle source-origin
visual diagnostic before another shader edit. S499 does not falsely claim the
altostratus edge is fixed. Original S498 paths remain exact with S499 OFF.

Reference: WMO ICA -- Cc fine white grains/ripples without shading, Ac larger
white/grey rounded masses and rolls with shading, As extensive gray-blue
sheet, parts translucent to diffuse sun; aircraft apparent outlines evolve
with viewpoint and range. Stage real Yellow/Crystal FPV, 35-degree,
low/upward, high/downward, separate near/mid/far owners with redpp palette.

Do not promote until real game screenshots show improved distinct morphology,
no rectangular As edges, source continuity, real weather Director behavior,
and performance on representative GPU/memory budgets. Protect S498 as full
immediate rollback, S497/S496/S495 and S476 preferred comparison.
