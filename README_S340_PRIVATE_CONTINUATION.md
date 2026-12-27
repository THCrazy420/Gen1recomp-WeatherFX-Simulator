# Weather FX S340 — Source-Vertical Cloud Lighting (PRIVATE)

**Current coded build:** `8.5.7-dev.230 / S340` · NOT a public or AAA visually approved build.
**Current rollback:** complete verified S336 `8.5.7-dev.226`. Protect public 8.5.6, preferred S282, native-tested S312 and VDB assets.

## Integrated development

- **S337 — Real vertical cloud-light volumes.** Precomputed 102 source-matched 3D R16F upward optical columns: original 71 source VDBs, 8 each from S316/S326/S329 and 7 from S318. All originals and S322 four-way RGBA16F light volumes preserved exactly. 30,375,936 bytes of original new R16F data. First/second volume frames use exact same owner/time/camera-independent source registration as visible cloud density.
- **S338 — Continuous overhead sunlight transport.** A physically higher sun fades the old four-way diagonal light depth to the new vertical depth on sun elevation from 0.54 to 0.90, with smooth derivatives at endpoints. Requires `_S322SourceLightTrial`, `_S333SunAzimuthRegistrationTrial`, `_S335MetricSolarDepthTrial`, `_S337VerticalSunVolumeTrial`, and `_S338AngularSolarTransportTrial`. At zenith, path depth matches the actual vertical source integrals exactly. At sunset, original S336 source sun/shadow paths are unchanged. Source material, alpha, front identity, weather timing and player UI untouched.
- **S339 — Vertical ambient sky aperture.** Optional `_S339ZenithSkyAccessTrial` with `_S330SourceSkyTransportTrial`; sky occlusion is source-derived **upward**, not simply the average of sunward diagonal optical paths. Reuses the same already-uploaded atlas samples (no extra shader texture reads relative to S338).
- **S340 — Native/GLSL/CPU quality check.** 102 independently SHA-verified source volumes and all 1,039 previous S336 files checked. PNG/art comparisons are not claimed as done.

## Default state and memory

All three new flags are `false`. Normal player graphics are bit-for-bit unaffected in source density and geometry. The paired zenith volume module owns a four-entry LRU and failed-read cache; switching off or losing an animated frame releases the atlas. An active S329 A/B zenith pair uses **1,572,864 bytes** of R16F payload; it adds up to two 3D texture reads at a cloud sample only when S338 or S339 is selected. Memory figures exclude GPU driver overhead. No extra rendering pass, density regeneration or camera-relative geometry.

## What actually passed

- Original Gen1Recomp 0.3.20 Yellow + Battle Art 1.11.0 and Crystal + Battle Art 2.1.2 both passed *native startup + real GPU source/solar/zenith volume allocation and cleanup*. Disposable golden saves and ROM files remain excluded from this package.
- LÖVE 11.5 software-OpenGL acceptance: both the legacy full GLSL shader and the source-volume full GLSL shader compiled; actual 256×192×32 R16F density, 128×96×32 RGBA16F sunlight, and 128×96×32 R16F zenith textures were uploaded, sampled, and released.
- 2,500 × 500 solar-angle transport checks (1.25 million deterministic numerical steps), source checksums, correct top zero and vertical monotonicity, Lua functional cache tests passed.
- A full-game original Yellow cloud-scene attempt was started with a copied golden save but stalled in software rendering before matched ON/OFF screenshots, and was stopped. **Not** an accepted visual test or GPU performance measurement. Crystal full storm scene not attempted.

## Remaining work / priority

1. Native full-scene Yellow and Crystal 35° FPV daylight/near-overhead/sunset: source-rooted storm ON/OFF and rollback comparisons, with lobe and Ns/Cb inspection; user previously asked not to spend time on Library screenbuffer organization.
2. Physically plausible cloud thickness and lobe geometry across Cu/Cb/Ns and other source families, with specific source-based 3D changes after actual visual assessment.
3. Physically test 128-step path, 15-degree heavy-system culling, VRAM/performance on hardware; software llvmpipe tests do not qualify FPS.
4. Complete storm morphology, lifecycle/precipitation visible far-to-near, and family-specific sunlight/ambient behavior.
5. Do not enable experiments for users, call AAA, or publish without accepted visual + hardware qualification.

## Independent restoration

Standalone S340 ZIP is a complete editable mod: unzip contents to `mods/weather_fx` (manifest at root). No ROM, emulator/runtime, saves or Battle Art dependency included. For a new chat, search Library for `S340` and retrieve its complete package, QA record and this handoff. S336 remains a full standalone protected immediate rollback.
