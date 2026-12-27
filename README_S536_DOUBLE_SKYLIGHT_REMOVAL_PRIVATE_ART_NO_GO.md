# Weather FX S536 — shared atmospheric skylight energy (PRIVATE / OFF / ART NO-GO)

Parent: S535 (`8.5.7-dev.405`). S536 is **not** a public release, cloud-art approval, or proof of calibrated lunar luminance.

## Causal finding

`WeatherLightingState.deriveColors()` already multiplies the world sky `skyAmbientColor` by `clamp(.32+.92*ambientIntensity,0,1.25)`. The S533 `CloudIllumination533.resolve()` then applies **two more** unrelated factors: `receiverAmbientIntensity` and a handcrafted `celestialSky=.018+.88*daylight+.22*lunar` day/night ramp, despite the existing state's solar/lunar energy. The S534 original-native snapshots at Sun ~-31° showed S533 night sky packets only ~`(0.006,0.008,0.011)`, even with supplied nonzero receiver and sky fields. These are in-game internal packets, not calibrated radiance.

## S536 experimental candidate

`lib/CloudIllumination536.lua` reconstructs the sky spectrum under the existing world-state and applies receiver energy **once**, using the exact known WeatherLightingState colour-scale inverse and the original receiver's ambient energy. The Sun/Moon direct RGB is passed through unchanged; all colours come from existing atmosphere/celestial calculations. Formula per channel:

`diffuse_s536 = skyAmbientColor * receiverAmbientIntensity / clamp(.32+.92*ambientIntensity,0,1.25)`

This is an **analytical energy reconciliation candidate, not calibrated physically-based atmospheric integration**, since the original scene's sky RGB is a display-domain approximation rather than a spectral-radiance LUT. The physically correct final fix requires consistent atmosphere transmittance / radiometric units / exposure, possibly per-sample atmospheric transport, and multi-scattering from the same sky authority. The candidate is not allowed to add minimum brightness, recolour clouds, change 3D material, Moon phase, geometry, R16F source, ray count, opacity or shadow sampling.

Opt-in: `CinematicAtmos._S536NoDoubleSkyEnergyTrial=false` (strict OFF), requires S533 and acknowledged S415 R16F source; invalid sky state rejects the new packet rather than inventing brightness. Normal public 8.5.6, old S535, physical fronts and unrelated mods are unchanged.

## QA acceptance

Native game sunrise/day/moon/sunset must use verified astronomical solar/lunar altitude, *not* game clock. `research/native_s536_sky_energy_ab.lua` captures two frames per stage in same camera/owner with measured before/after altitude deltas, reports both spectral packets, and logs whether the pair was <= 1° rather than declaring unconditional matching. Compare cloud with background sky and real Sun/Moon position in both Yellow & Crystal, correct Advanced/GBA `redpp` palette. All source tests are not artistic approval.

Potential unresolved causes: night sky/tone-exposure inconsistency; insufficient multiple scattering; flat Stratocumulus source underside, eye-ray opacity mismatch; unforced fronts, 10 genus native beauty, real 24/32/128 rays, Android, cold Mesa shader program OOM. S506 and S476 remain preferred positive art references. Preserve S535 immediate rollback, S534/S533/S532/S531/S529 ancestry, immutable master TAR and unique original QA.

## Technical references

- Epic Games, [Volumetric Cloud Component](https://dev.epicgames.com/documentation/en-us/unreal-engine/volumetric-cloud-component-in-unreal-engine), Sun/Moon atmosphere directional sources, dynamic Sky Light and volumetric optical transport.
- Epic Games, [Volumetric Cloud component properties](https://dev.epicgames.com/documentation/unreal-engine/volumetric-cloud-component-properties-in-unreal-engine?lang=en-US), Sky Light ambient occlusion and atmosphere/cloud lighting.
- Sébastien Hillaire, EGSR 2020, *A Scalable and Production Ready Sky and Atmosphere Rendering Technique*, precomputed atmosphere transmittance, sky-view and multiple scattering.
