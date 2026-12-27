# Weather FX S459 — Native source-to-pixel forensic qualification (PRIVATE)

**Scope:** Diagnostic-only child of source-exact S458 / Weather FX 8.5.7.  Public Weather FX 8.5.6, original ROMs, Fly golden saves, Battle Art assets and unrelated mods are NOT part of this archive and remain untouched.

## Why S459 exists

S458's world-owned generated ordinary Cirrus achieved 30.6–30.9% of 128×96 **XZ source column** coverage in a two-owner controlled native scene but the sky barely changed. S459 distinguishes (1) projected GPU proxy, (2) actual camera-ray AABB intersections, (3) density sampled from the **original generated R16F 3D volume**, and (4) integrated real-source optical depth. The first two stages visibly succeed. Actual sampled 3D material occupies only a narrow part of the camera-AABB intersection, and extinction in the tested source is weak. This is a geometric-source-to-pixel and optical-depth problem, not an inability to load the original volume or raise ray count.

## Opt-in controls — ALL off / original at default

In `lib/voxel_atmos/CinematicAtmos.lua`, using the private QA script only:

- `_S459CiSourcePixelProbe = 0` (original image). Modes 1=opaque magenta **GPU proxy silhouette before ray-box clipping**, 2=opaque cyan **actual world AABB hit**, 3=R16F per-ray peak/mean/hit false RGB, 4=R16F world-length source optical-depth false RGB. The false colors are **only diagnostics** and MUST NOT be treated as clouds or approved art. The modes work exclusively for an acknowledged S415 generated *ordinary Cirrus* R16F pair. Never activate for public gameplay.
- `_S459CiSourceRaySteps = 0` (exact S458 ray budget). Positive override 12–128 touches only an acknowledged generated ordinary-Cirrus source, never a storm.
- `_S459CiSourceOpticalScale = 1` (exact S458 source). Private sensitivity scale 1–8 multiplies **only actual R16F material density**, shared by existing view and sun sampler; zero stays zero. It does not create material in empty world volumes, paint alpha, change geometry/owner, or ship enabled. It is a QA sensitivity experiment, not an art fix or a proposed opacity setting.

## Genuine native testing

The actual user-supplied Library **Gen1Recomp 0.3.20 x86_64**, Yellow and Crystal game cartridges, Battle Art Yellow 1.11.0 and Crystal 2.1.2, cloned Fly golden saves, Advanced/GBA `redpp` palette, software OpenGL (`Xvfb`/Mesa) were used. Captures are genuine untouched `1024×768` game framebuffer PNGs. Only disposable QA profiles and private S459 source were modified; no ROMs/saves distributed. Experimental consent enabled **only in disposable test profiles**.

- Source-aligned two-owner/clock/weather/fixed-FPV test: R16F source receipt fully `ready`, camera-generation key contains `:source-s458-world-veil`, source pair bound, 2 draw submits Crystal and at least one Yellow. Both experiments show the same failure.
- Crystal: ~254,286 magenta proxy pixels; ~72,026 cyan ray-AABB hit pixels; ~67.85% of these ray-hit pixels decode to near-zero RGB in the R16F density diagnostic (max channel ≤12/255).
- Yellow: ~383,891 magenta proxy pixels; ~96,108 cyan ray-AABB hit pixels; ~63.1% of those ray-hit pixels likewise decode near-zero.
- Existing unmodified S458 12/32/64 all-cloud-ray study: Crystal 32→64 central sky absolute mean ~0.17 RGB levels, Yellow ~0.015; more rays alone cannot make empty ray intersections cloudy.
- **Genuine optical-sensitivity A/B/audit, scale 1,2,4,8 and restored 1:** both games actually submitted the R16F shader, host reported uniform acknowledgement at each step, both processes exited 0. On matched Crystal FPV the 8x source scale changed the selected sky crop by only ~1.80 RGB/255 levels; source fragments became patchier, without a convincing connected formation. On Yellow the 8x sky crop changed ~0.021 RGB/255, indistinguishable in practical terms. **REJECT optical boosting as the art fix; default remains scale=1.** The 8x test is sensitivity research only, not an endorsed tuning value.
- These are *one controlled FPV camera per game, two generated owners, software GPU*; no native high-end 128+ physical-GPU certification, no storm/Ns/Cb art acceptance. Small numerical pixel drift between controls is possible due game animation/time.

## Safety / next engineering priorities

1. Do NOT promote S459 or S458 as approved cloud artwork. This checkpoint is a targeted native instrument, not a final visual correction. A legitimate solution must reconnect full 3D **world-space** cloud material along visible camera rays, with realistic vertical extent, erosion, sun response, no player following, no billboards, and no rectangular sheet artifacts.
2. Keep independent world-owned Ci ice-shape tests separate from storm Ns/Cb tests. Verify source occupancy AND projected actual pixels under matched multiple camera yaw/pitch/daylight/clock and world positions; do not just raise opacity/brightness or ray count globally.
3. Test Yellow and Crystal actual 12/24/32/64/128 ray budgets on physical GPU, cloud shadow/sun parity, coherent regional Ns shield, independent Cb towers, and pale Crystal block artifact before acceptance.
4. Canonical complete S458 full installer is protected. Source patches rebuild S459 only from exact S458 full bytes; don't edit protected input. S457 rollback, S456 ancestor, protected S442 three-part base and 8.5.6 public remain unchanged.

**No genuine native gameplay screenshot, ROM, original save, or licensed asset is included in the source-only patch.** Actual native QA screenshots/logs are in a separate evidence archive and may be stored independently if Library quota permits.
