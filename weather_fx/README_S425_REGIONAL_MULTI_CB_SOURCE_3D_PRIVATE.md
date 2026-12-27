# Weather FX S425 / 8.5.7-dev.300 — PRIVATE / UNAPPROVED

Inherited exact S424/dev.299. Does not alter original licensed VDB or games.

Experimental OFF-by-default `_S425RegionalConvectiveCellsTrial` (requires prior S420/S421/S422/S424 trials) generates exactly THREE seeded 3D daughter cumulonimbus cells under the **same world-owned regional StormCell**, sampled in the existing physically ordered S108 nimbostratus+cumulonimbus ray (no second draw or weather ownership). Cell bases connect to the regional nimbostratus; crowns extend into the cloud depth with independent asymmetric radial modulation and smooth wind shear. The original Field8 3D cumulonimbus VDB remains intact and has optical priority where materials overlap.

The source checks assert deterministic camera/order invariance, persistent world coordinates, valid original Field8 owner + VDB, wrong-owner/remote/fallback behavior, per-draw zero uniforms for nonqualified sources and no touching other families. Individual sources do not yet have independently calibrated 3D light volumes: original safe source/light fallback remains. Experiment is NOT AAA art-approved, and performance on physical 128-ray hardware is NOT qualified.

**Visual acceptance requires genuine Yellow+Crystal native screenbuffers, multi-angle horizon+overhead, source-isolated and composite Cb, visible distinct cells; do not confuse source tests with AAA cloud art.** Public Weather FX 8.5.6 protected and S424/dev.299 immediate rollback protected.
