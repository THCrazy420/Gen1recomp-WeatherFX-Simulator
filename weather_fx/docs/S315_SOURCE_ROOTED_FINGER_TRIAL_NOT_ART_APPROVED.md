# Weather FX S315 / 8.5.7-dev.205 — PRIVATE OFF-BY-DEFAULT

Built only from complete S314 source. Original S314 and protected S312 remain unchanged.

Actual coded passes:
1. Original VDB-centroid/covariance-based lower-cloud morphology (8 Field 8 R16F atlas frames). Six source-rooted, irregularly sized, 3D descending condensation groups use continuous local trajectories instead of screen-aligned slabs. No billboards, camera attachment or new noise texture.
2. 3-D source-dependent tissue/advected support with smooth per-depth source mixing. Trailing groups may depart their parent's 2D XY outline; unchanged 24 original top slices.
3. Explicit native seam and boundary conservation, optical-depth inspection, 15-degree-culling/sky/StormCell regression.
4. New `CinematicAtmos._S315RootedFingersTrial` OFF by default; S314/S312 rollbacks remain selectable. This is neither production-enabled nor visual AAA approval.

**Known risk**: S315's lower slice sums and stronger local peaks can look overly bulbous, detached, or dark at some distances. User must see original Gen1Recomp Yellow/Crystal buffers before aesthetic acceptance. No claims of real-GPU performance.

Original data retains 32x192x256 R16F shape; slices [8:32] are byte-identical. Eight new atlas frames from existing private source data; no ROM or save data packaged.
