# S463 — private original source-derived world-column optical transport

All new code is OFF by default: `CinematicAtmos._S463CiWorldColumnOpticsTrial=false`.

Problem: S459/S460 native evidence found valid R16F volumes and a large ray/AABB
footprint, yet normal Ci alpha remained faint and source occupancy did not
translate to final pixels. The old Ci alpha integrates density per 12 samples
with a dimensionless multiplier regardless of the owner's world-scale height.

This trial keeps the **exact same generated R16F voxel data, owner, AABB,
view rays, sample count, shader RGB and family alpha cap**. When the generated
Ci pair is acknowledged and its S457 evidence is valid, it derives the
reference vertical world-column density from original occupied columns in
both age fields. It integrates rho*delta-world-length along each true camera
ray and uses Beer-Lambert `1-exp(-(integral/reference)*owner-optical*life)`.
There is no alpha unless the original 3D source contains density. The
reference is cache-stable per original owner; no camera, time or forced cloudy
sky involved. The 9 non-Ci genera and unacknowledged sources cannot invoke
this path. Source gate and old S461 fallback are retained.

This is **optical research only**, not claimed realistic or art approved. Test
at identical camera, `redpp` Advanced/GBA palette (assert actual in both
Yellow and Crystal), source-ready A/B/A, and independently inspect correct
source and owner. Watch for excessive bright flat silhouettes, horizon saturation,
unrealistic cirrus blocks and lifecycle popping. Never activate production
flags or alter public Weather FX 8.5.6 absent visual acceptance.
