# Weather FX S434 / 8.5.7-dev.309 — private source-only diagnostics

**Do not confuse this pass with an art improvement or native integration. No new native Yellow or Crystal images have been captured for S434.**

## Actual engineering correction

The S433 audit's exterior geometry assumes the original S427 finite elliptical Ns clipping and 3-site integrator. S433, however, could enable an optical diagnostic while S427 was OFF, or even while the extra S422 sky cloud was NOT suppressed. This could misattribute clouds and invalidate the main question: which region hides cumulonimbus?

S434 requires all of the following, on the **same live original S404 Field-8 source**: S425/426/429/431 daughter VDB and 3D support; actual S427 physical Ns active; actual current S428 sky parity + S430 single presentation (not just an enabled trial flag); exact source key match for physical and all three sky fields; valid live sky draw serial and directional shader; standard combined Ns/Cb with no S409 channel isolation, S151 material ablation, E1 mode or S149 debug trace. S433 modes 1–3 are automatically reset to zero on every disqualified shader draw. No mode can affect gameplay until a developer explicitly enables S433.

When this qualified developer audit is active, S434 additionally prints read-only angles, projected angular diameter and geometric Ns intersection toward each actual daughter from the **actual current camera**. It throttles these receipts by 100-world-unit camera bucket and mode; it never teleports. World azimuth must not be blindly applied as host fp.yaw, and Ns geometric path is not a measured opacity.

S434 also fixes the `nsBeforeDaughter` telemetry for the first eligible segment: if Ns is *physically ahead* of Cb in that same segment according to the actual compositing order, its optical depth counts toward the ahead-of-daughter veil. For coincident homogeneous material no unjustified half-bin order is invented. All shader material tau, 3D texture, colors, sunlight, render passes, and source geometry remain unchanged.

## Verification

- Original S432 and S433 parents remain unmodified.
- Requires source regressions (S412–S434), all Lua syntax parse, clean whole-archive CRC and exact rebuild from S433 parent.
- Native Gen1Recomp0.3.20 Yellow/Crystal 1024×768 original Advanced/GBA palette, actual same-time camera A/B and 128+ hardware ray benchmark remain REQUIRED before visual conclusions.
- S434 is **not** a release, not approved, and does not provide new native contact sheets. S432 originals remain the last truly native visuals.

The complete next native operator checklist is in `research/S434_NATIVE_CAPTURE_REQUIREMENTS.md`.
