# S457 — original generated cirrus world-horizontal source coverage guard (PRIVATE)

S457 is a child of S456, with no modifications to its actual 3D sample, R16F packing, or shader geometry. Earlier S456 generated Ci could pass S446 min occupied-voxel support while drawing effectively clear sky. S457 independently sums actual 3D optical-density values along the source Y axis for each world-horizontal X/Z source column; it requires 12% of source columns to carry >=0.12 integrated density **in BOTH R16F ages**. This conservative engineering gate does NOT measure actual projected display pixels and is NOT artwork approval. A failed or missing measurement prevents native replacement presentation and retains original cards through the existing S446 fail-closed path.

All trials remain OFF in normal gameplay (`_S457CirrusHorizontalCoverageTrial=false`). Only generated Ci; nimbostratus, cumulonimbus and nine other genera are unchanged. Source-cache revision isolation ensures late switching cannot re-use a ready but unmeasured volume. Generated owner identity is not changed; original cards preserved.

Native Yellow and Crystal visual testing and real GPU 128-ray performance are NOT yet completed for S457. Do not enable by default or claim rendered-art acceptance. Restore S456 if trial cannot pass proper evidence checks.
