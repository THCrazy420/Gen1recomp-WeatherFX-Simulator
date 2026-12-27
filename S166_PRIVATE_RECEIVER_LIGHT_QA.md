# S166 private ground receiver optical experiment

**Status** engineering test; unapproved visual, OFF by default. Validated source code measures sunlight reaching terrain/water/ice, NOT cloud geometry.

Hypothesis: CelestialEngine.sunLight already contains regional cloud extinction and WeatherLightingState previously multiplies that by AtmosphereModel's cloud-inclusive sunTransmission; WorldCelestialLighting.shadowTarget further clips against already-attenuated CelestialEngine.sunLight. This over-darkens world receivers and can artificially darken clouds via inconsistent ambient.

Only when `WeatherLightingState._S166ReceiverOpticalTrial = true` AND celestial `sim`/`optics` data exist:
- Split `cel.optics.direct` into celestial cloud and aerosol fractions.
- Split `atmos.sunTransmission` into atmospheric cloud and non-cloud fractions.
- Choose a conservative common regional cloud fraction from the celestial, AtmosphereModel/CloudField, and deck readings; do not multiply alternative models of the same cloud material.
- Multiply that fraction ONCE by noncloud atmosphere and the raw celestial Sun/Moon intensities. Moon atmospheric transmission uses lunar/celestial haze independent of the solar-slant correction; Moon intensity already includes phase/elevation.
- Preserve Fronts penumbra as a separate local receiver modulation.
- Tell WorldCelestialLighting to cap the final projected shadow by raw astronomical sunlight rather than the already-covered sun.

This is an analytical approximation, not a per-world-voxel volumetric shadow map. It intentionally does not claim correct shadow footprints or energy conservation, and should remain OFF until genuine matched Yellow+Crystal A/B testing and an approved 3D density source. Public release 8.5.6 and S165 parent protected.
