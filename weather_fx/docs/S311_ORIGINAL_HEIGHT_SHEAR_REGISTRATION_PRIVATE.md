# S311 private native trial — original cloud physical height preserved

**No visual approval; ALL flags OFF by default.** Built from S310 `8.5.7-dev.200` source without changing existing VDB/derived frames.

## Specific bug

S310 correctly maps the 24 original slices into extended 32-layer atlas sample positions, but the `wxS288RegisteredUVW` shader also used the extended sample-normalized `texY` as the vertical position for camera-independent wind shear and eddy deformation. Hence an original source sample at physical height `(k+.5)/24` was warped as `(k+8.5)/32`, despite its actual world height being unchanged.

## S311 A/B fix

With `CinematicAtmos._S310ExpandedBasalVolumeTrial = true` and `CinematicAtmos._S311PreservePhysicalShearTrial = true`, the ray still samples the same 32-layer `texY`. But the wind shear and eddy use `physicalY = (worldY - originalPhysicalBottom) / originalPhysicalHeight`. This keeps the original 24 layers' 3D wind dynamics identical to S309/S308, and smoothly extends the original height coordinate below zero into the eight additional basal layers. The `frontS311PhysicalShear` uniform is reset every frame and only raised after the genuine extended atlas loads. S310 with S311 flag OFF remains an independent exact original trial.

## Acceptance gates

- Verify 10k+ CPU-world-coordinate and GPU native parity, including mature Field8 frames 192/216, cameras front/side/up/near/far.
- Original Yellow and Crystal `Gen1Recomp 0.3.20` captures: S310 vs S311 matched geometry, weather, world source ID, camera angle and sun. Confirm no storm movement or clipping due to coordinate remapping.
- Reject if the new lower fragments remain straight streaks, become camera-relative, vanish at angle changes, or cause shader/frame-rate regressions.
- Original converted VDB archives, all earlier private fields, S305/S308/S310 rollbacks and public 8.5.6 untouched.
