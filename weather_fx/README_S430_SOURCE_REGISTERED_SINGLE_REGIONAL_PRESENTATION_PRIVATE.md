# S430 — World-owned single optical presentation (PRIVATE, NO-GO pending QA)

The S429 **Cb-only physical isolation** still showed horizontal Ns tiers. A new
**genuine native S429 Crystal A/B** with no source changes showed that disabling
ONLY S422 rear-sky Ns eliminates the near-horizon tiers in that same camera.
This is source-level diagnosis; rain and wall time are not frozen.

S430 keeps the physical world-owned S108 ordered nimbostratus and 3 daughter Cb
components, but opt-in `SmoothSky._S430SingleRegionalPresentationTrial=false`
prevents integrating the same world-owned S422 Ns density into the sky gradient
**only** while a one-sky-draw physical owner proof matches the SAME
`sourceKey`, S422 radii, coverage, S404 Field8 VDB and S424/S425/S426/S427/S429
qualifiers. Sky directional lighting and host grading still draw. Wrong source,
expired sky serial, disable, owner/family swap or missing original VDB all
fail closed to the untouched S422 sky renderer. No alpha overlay, second cloud,
new weather clock or camera-following geometry. Original cloud assets intact.

**CAUTION:** the physical draw proof is issued as part of binding the S108
shader, not GPU pixel coverage. Sky precedes physics, so the first frame
cannot have a proof; later frames can. Hardware >128 ray performance, cloud
silhouettes, map transition/fallbacks and QA in BOTH games must pass before
any promotion. Trials remain off by default.
