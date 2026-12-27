# S298 — stable source-native 3D tissue optical calibration (PRIVATE)

S297 real Yellow native source density displayed an anvil and flanks which
barely survive the finished lit scene. Original S294 native mature Cb tissue
P70 densities were ~3–6 times the *added* S297 tissue. S298 balances that
optical density per 3D VDB height band using reproducible source percentile
ratios and one fixed coefficient per field/band for ALL animation frames.
Every previously authored positive voxel is unchanged; no new samplers,
additional view steps, texture loading in the hot loop, post alpha, brightness
boost, cards, or camera registration. The same material is used in the view
and sunlight ray. Original 71 R16F frames and 23 S294 and 23 S297 private
frames are retained; a new bank has 23 frames. No meteorological LWC claim.

It is a separate OFF-default selector _S298NativeTissueCalibrationTrial,
requiring S297 atlas trial. Fail closed, reuse bounded native 3D GPU loader.
Native Yellow/Crystal art judgement is required; veto flat white anvil disks,
solid black interiors, cloud cloning, frame popping or GPU frame hitches.
