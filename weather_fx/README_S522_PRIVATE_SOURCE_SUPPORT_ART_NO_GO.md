# S522: original-member Stratocumulus 3D source support (PRIVATE / ART NO-GO)

This experimental build adds `_S522ScSourceSupportTrial=0` (default OFF; 1 guarded gentle, 2 research strong). S521 is the byte-exact parent and rollback.

The S521 diagnostic found no >=0.012 original `densityAt` hits below the historical S137 cloud box in two views in Yellow and Crystal, even when the S508 box was expanded. The original kernel itself must therefore be registered with actual member physical height rather than simply expanding bounds or applying subtractive atlas cutouts.

S522 uses the *existing* world-owned 33x33 Sc RG source-height atlas to calculate a bounded, monotone vertical sample-coordinate mapping to original mode-5 volumetric density. It only affects eligible real Sc source regions with S508 expanded bounds, S520 physical-frame isolation and S519 two-channel atlas on; original S516/519 warp remains identical when disabled. The same `densityAt()` path is used for eye rays and sunlight. There is no new cloud, opacity gain, scene card, generated light, weather front, palette or camera dependence. Trials deliberately remain OFF and **must not be approved from source tests alone**.

Source-level checks only establish invariants and syntax. A real native Yellow/Crystal A/B/A with original unmodified input and Advanced/GBA `redpp` palette is required to judge silhouette. S506 remains the preferred Stratocumulus art comparator; do not promote without visual approval. Protect the complete S509->S522 recovery chain and all historical art, native QA and other mods.
