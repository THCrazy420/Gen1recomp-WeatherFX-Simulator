# Weather FX S543 · directional sky visibility

S543/dev.413 is a private lighting experiment for the connected regional Stratocumulus in S542. Its switch defaults to OFF. Public Weather FX remains 8.5.6. Art review remains ART NO-GO. The full editable ZIP is a ROM-free Gen1Recomp content mod. It contains the mod manifest and main.lua at the root. Preserve the S542 parent, S538 visual reference and protected S537 rollback.

## Compare the lighting

The trial computes the fraction of diffuse skylight transmitted through the currently drawn cloud volume from six world-space directions in the upper hemisphere. It uses two zenith rings and three azimuths per ring. Each direction measures the packed cloud density at four midpoint distances to the volume boundary. The mean of the six Beer transmissions modulates the existing scene sky color at that eye sample. The volume still receives the original direct Sun/Moon and multiple-scattering terms. Real regional neighbors are evaluated in the independent reference study. Neither the density source nor the absorption coefficient is tuned for this comparison.

For a private comparison use the accompanying native study's driver and the original Advanced/GBA redpp game profiles. It enables S542’s anchored source and the previously established 24-step optics and material controls. On the eligible opt-in path, set the `CinematicAtmos` module’s `_S543DirectionalSkyVisibilityTrial` flag to true for the S543 treatment. Set it to false for the S542 lighting comparison. Normal sessions start with trials off. No ROM, save or game executable is included.
