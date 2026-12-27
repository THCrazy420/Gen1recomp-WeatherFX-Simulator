# Weather FX S336 / 8.5.7-dev.226 — Private editable engineering checkpoint

**NOT a public release or visually approved AAA cloud build.** Source based on complete S332 / dev.222. All old VDB, S326, S329 frame data and previous rollbacks remain byte-identical. All new trials OFF by default.

## Four integrated passes

* **S333** fixes solar azimuth sign in the S322 optical-column atlas. `wxS288RegisteredUVW` uses `texZ = 0.5 - localForward / (2*length)`, so previously choosing a `+atlasZ` sunlight column for a positive world-forward sun reversed shadows. Flag `_S333SunAzimuthRegistrationTrial` changes only lighting lookup direction; all geometry, alpha and front ownership are unchanged. Measured actual S329 cloud frame optical shadow differences: 41% of density-bearing voxels, averaged across eight frames, differ by >0.5 column units comparing old R vs properly selected B direction. No evidence yet of full-game perceptual benefit.
* **S334** estimates the sun-facing sign of density gradient with *two* actual, same-source VDB samples around each active material point along the real 3-D sunlight vector. Bounded ±24% color term scaled by real direct sunlight, optical transmittance and thin-shell occupancy; no density/alpha changes. Flag `_S334SourceBoundaryReliefTrial` requires S333, S322 and compatible source material. Two extra texture reads only while active and sun is above horizon.
* **S335** computes source-solar optical depth in physical units: `height / nativePhysicalSlices / meanFreePath`, including the original 24 physical layers within 32-layer lower-cloud VDBs. Optional `_S335MetricSolarDepthTrial` requires S333 and S322. Cap 0.025–1.25; numerical transmittance bounds tested. Not tuned / visually approved.
* **S336** source-light `getPair` loads both animated frames transactionally so callers receive both or neither, and preserves the existing four-volume LRU and negative-cache fail-closed behavior. `_S336TransactionalLightPairTrial` OFF by default; no additional GPU texture resident count, required shader reads or file writes.

## Testing

* Native Gen1Recomp 0.3.20 Yellow Battle Art 1.11.0 and Crystal Gen2 2.1.2 both booted, discovered S336, loaded source and two matching 3-D RGBA16F sunlight frames, reused them, then released all textures. Genuine native engine startup and resource test only, *not gameplay cloud screenshot acceptance*.
* Actual LÖVE 11.5 GLSL compiler accepted full S336 275K GLSL shader with active source-volume preprocessor; full 256×192×32 R16F and 128×96×32 RGBA16F texture uploads and shader reads succeeded. Software OpenGL correctness; not physical-GPU speed/FPS or cloud-appearance approval.
* S317 15,000 split-ray numerical cases PASS. Lua5.4 parse/functional tests PASS, negative cache and atomic pair handling PASS, 10 original VDB families / 71 original frames, all eight S326 and S329 Field 8 frames unchanged.
* No approved new native Yellow/Crystal visual A/B, no physical hardware measurements, no approval of midday/sunset cloud relief.

## Trial dependencies and test-only enabling

Start with the same *disposable* test-driver cascade recorded in `README_S332_PRIVATE_CONTINUATION.md`. Enable S329 and S322 only after the original source profile is active. Independently trial `_S333SunAzimuthRegistrationTrial=true`, then optionally S334 and S335. Optional S336 transactional pair is separate. Do not persist any of these as public/player defaults.

## Remaining work

1. Validate corrected shadows and new shell/metric lighting in actual 35° FPV Yellow and Crystal, daytime and sunset, including overhead, low, high and side views. If cloud still looks flat, investigate Ns/Cb transfer and source thickness using S313 audit before thickening material again.
2. Test physical GPU 15° culling, time/frame cache, VRAM, FPS, and absence of flicker; target same smoothness at 128 cloud-ray quality tier with no visual regression.
3. Improve anatomical authenticity of each of ten VDB cloud families, storm evolution and distant precip continuity after **visible** evidence, not only source connectivity.
4. Protect public 8.5.6, visual preferred S282, native QA rollback S312, S332 fully editable direct prior, and S336 private.

This is a cumulative standalone editable **ROM-free** mod, not a source overlay. See `research/S336_*` for tests/receipts. Provenance: existing user-provided VDB assets + own authored code; references Guerrilla's Nubis³ architecture and Unreal Engine volumetric-cloud docs as engineering guidance, not code copies.
