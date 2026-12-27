# S521 — Stratocumulus source-density truth probe (private, OFF, ART NO-GO)

Goal: identify genuine old-AABB clipping, *not* lower source-atlas values alone.
S520 showed that expanding a ray volume also changed S137 density coordinates;
S521 does not change either physical field or ray box. It reuses the ORIGINAL
main ray sample in the original shared `densityAt()` used by eye and sun.

Requires `_S508ScSourceDepthTrial=2`, `_S519ScMemberVolumeTrial=2`,
`_S520ScFixedDensityFrameTrial=1`, and `_S521ScBelowBoxProbeTrial=1`.
The per-region GPU uniform is 0 for all other genera, storms, fronts,
non-original/invalid owners, and defaults; no new cloud objects or passes.

When enabled *for eligible source-owned Sc only*, the existing view loop records
rho at original jittered sample positions `wpA`, classifying by
`wpA.y < volumeCenter.y - s520ScPhysicalHalfY - 0.25`. It does not
assume that a lower red atlas value contains any material. It reports
one debug color per intersected pixel: red=nonzero real rho outside old
box, green=nonzero real rho inside old box, blue=at least one sampled
position below the original lower boundary. A blue-only pixel therefore
indicates a ray crossed the extra space but sampled no original rho there.
A magenta pixel (red+blue) demonstrates real material where the old
ray box would not have marched. Source density remains unchanged.

**Limitations**: a 12-step probe may miss thin real material; visible pixel
counts are *ray/sample evidence*, not volumetric mass fractions; rays and
camera/scene changes may affect totals. No assertion of changed art quality
or physically realistic shape follows from debug colors. Do not enable by
default or ship the research colorizer in a public release. The new
GLSL source is still compiled even with trial OFF and must pass host QA.

Research: WMO ICA Stratocumulus opacus indicates underside may be even but
usually has relief. WMO distinguishes gaps among members from solid sheets.
Volumetric density ρ(x) must be distinguished from an acceleration AABB;
conservative box bounds contain but do not themselves create density.
