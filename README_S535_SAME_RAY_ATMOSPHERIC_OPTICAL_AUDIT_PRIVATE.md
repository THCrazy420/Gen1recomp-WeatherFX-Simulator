# Weather FX S535 / 8.5.7-dev.405 — private 3D optical-path forensic

**OFF by default, ART NO-GO, not a public release.** S534 full source is the protected immediate rollback; S533/S532/S531/S529 source recovery and the immutable master remain protected. Do not remove the original WMO VDB assets, S506/S476 visual references, previous native QA, user ROMs/saves or any unrelated mod.

## New instrumentation

`CinematicAtmos._S535PhysicalRayAuditMode = 0` defaults OFF. The independent S535 mode `1` is valid only for an acknowledged, world-owned S415 R16F source with active S533 incident transport; it returns an **opaque QA-only** RGB screenbuffer of:

- **R:** `integral rho ds / world_ray_length`, the mean **actual sampled source density** along the ray.
- **G:** `1 - T_view`, the **actual ordered Beer–Lambert alpha** of that same view ray before family cap.
- **B:** the peak source density from the same ray.

Both real 3D eye samples and 3D Sun/Moon self-shadow taps remain shared with beauty. No new source, light, texture access, cloud draw, owner ID, density/opacity boost, palette or horizon-aware fake fog is introduced. The mode is guarded/reset for every resident draw and fails closed if an active specialized shader omits the diagnostic uniform. Probe `0` preserves the original S534 shader output.

## Research and test sequence

Do **not** label a capture twilight from a fixed hour. Compute actual desired hour from the CelestialSim sun-altitude function, wait for WeatherLightingState to settle to within 0.5 degrees, and freeze the camera, world source and weather during A/B. Capture actual authoritative Sun/Moon direction, spectral/direct/sky values, Beer alpha and same-ray density, then inspect original native Yellow/Crystal screenbuffers using Advanced/GBA `redpp` in both games.

The new diagnostic is evidence, **not** a physical fix to the S531 material distribution. If source density is genuinely present but ordered Beer opacity is thin, locate effective world-length vs extinction coefficient. If both density and opacity are strong but beauty faint, investigate incident radiance/exposure and final compositing. Do not blindly multiply opacity.

Match with 2020 Hillaire atmospheric LUT/per-sample transmittance work and Unreal Engine's volumetric-cloud guidance for physical cloud volume, sky irradiance, sunlight/moonlight, and density-aware shadowing. GPU quality/Android and unforced fronts remain unverified. The experimental shader does not replace real player/host sky simulation.
