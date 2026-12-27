# S152A: isolated basal contour — QA-only, unapproved

S150B uses `base=max(base,legalBase+lowSpan*0.27)` in wxS150CloudLiquid for the entire rain-bearing lower volume. That physically truncates all regions to one altitude and can create a screen-horizontal shelf even with 3D morphology upstream. S151 two-bin ray integration showed no visual solution in native Yellow (effect smaller than repeat drift), but Ns-only proved the low liquid/stratiform material produces the detached disk.

S152A changes ONLY that hard geometric lower bound, without touching upper contour, original VDB identity, water microstructure noise, lights, optical coefficients, ray step count, storm ID, fixed host, 2D/3D routing or precipitation ownership. The lower floor is world-space and varies smoothly between +0.27 and +0.94 local lowSpan above legalBase according to the original S88 core/feeder and the actual Field8 StormCells rain-support channel. Density still vanishes BEFORE legal clip. The average total cloud mass will change, but not through global opacity gain.

Opt in ONLY after S149MaterialTrial=2, S150AnatomyTrial=true and original Field8 owner: `_S152BasalContour=true`. `_S151NsQuadrature` remains OFF for a clean A/B against S150B; can be tested independently.

**Veto** if gray detached disk, hard horizontal shelf or cloud/rain footprint mismatch persists; if the wet lower root detaches from original VDB; if Yellow/Crystal native screenshots become underfilled, rectangular, or lose the actual rain parent; or if perf degrades. NOT RELEASED. No new self-shadowing yet.
