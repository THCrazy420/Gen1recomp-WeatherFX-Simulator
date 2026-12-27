# S515 — original-member Stratocumulus underface study (PRIVATE, ART NO-GO)

## Research-grounded motivation
The World Meteorological Organization International Cloud Atlas describes Stratocumulus as patches, sheets or layers made of merged rounded cloud elements, often forming rolls. A relatively even condensation base is meteorologically possible; convincing cloud mass and changing underside shading must arise from the source geometry, not a fake camera overlay. https://cloudatlas.wmo.int/en/stratocumulus-sc.html

S512 regional partitioning retained 76 real members but produced unacceptable artificial blue openings. S513 bilinear and S514 5x5 member-centre interpolation produced only ~6–7 world units of field relief during actual native QA, without improving the broadly level Sc base. Source-based retessellation instead of more rays is the next causal hypothesis.

## S515 experimental implementation
`ScMemberShapeS515.lua` reads genuine source-owned Sc cloudlets and their cx/cy/cz, physical spanX/Y/Z, lattice ix/iz, opacity fade. It computes world-space projected ellipsoidal member-section heights from actual source footprints at the existing shared 5x5 knots, then reuses S514's uniform delivery for each region. Adjacent regions query the same world-keyed samples; all other WMO families, storms and fronts are excluded. The 3D shader warps actual density query world-Y near the lower condensate and fades the deformation before the original ray-box bottom and higher cloud deck. The exact SAME densityAt is used by camera rays and sunlight. No sprites, clouds, extra GPU textures, weather or camera relocation; OFF default.

## Falsification criteria
Native original-game Yellow + Crystal redpp: same scene baseline, gentle, strong, restore, east, zenith, south and west. Confirm real source region count and member IDs, sample amplitude, zero shader-send failures, restore-to-baseline drift, and performance. Recalculate sky ROI effects. Do not infer success from source assertions or a stronger field amplitude alone. If cloud underside still appears a level deck, reject as ART NO-GO. All 24/32/128-ray hardware or Android performance and genuine 120 seconds natural front evolution remain unqualified.

Reference originals and protected source chain MUST remain untouched; do not bundle user cartridge ROMs, golden saves, Gen1Recomp runtimes, or Battle Art fixtures.
