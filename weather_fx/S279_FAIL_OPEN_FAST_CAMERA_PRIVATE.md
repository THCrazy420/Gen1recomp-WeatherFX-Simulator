# Weather FX S279 / 8.5.7-dev.173 — PRIVATE source-only correctness improvement

Base: independently verified S278/dev.172 (473 files); immediate rollback S278 remains protected and unmodified.

## Why this exists
Prior S277/S278 15° both-axis spherical view culling reduces measured weather drawcalls 12->6 when looking away from a test storm, but high-speed uninterrupted motion was an outstanding QA gate. `WeatherFrustum277.lua` accepted a `tonumber` result of NaN or +/-Infinity; comparisons can therefore reject uncertain matrices or cloud/storm bounds, contrary to the fail-open promise. S279 introduces `finite` validation for camera ray/owner bounds, returning visible/unculled when unknown. It precomputes the identical frustum plane-padding math once per camera. Valid-camera 15° rule and all owner evolution remain unchanged.

## QA
LuaJIT S278-vs-S279 numerical parity: 432 camera contexts, 43,200 spheres, 43,200 cloud descriptors, 432 cloud volumes and 432 storms with ZERO decision changes; 27 explicitly unsafe nonfinite cases fail OPEN. Genuine original native Gen1Recomp 0.3.20 Yellow 1.11.0 and Crystal 2.1.2 each complete 43 consecutive camera poses with clean exits, one full 360° in 15° increments and additional rapid yaw/pitch. Each supplies 14 original full-size 1024x768 GBA-palette screenshots and 43 per-frame profiler reports. Storm ownership preserved; no pass failures. Both preserve 12 facing, 6 away, 12 away-culling-off weather drawcalls.

## Boundaries
No VDB, GLSL, precipitation appearance, geometry, weather settings, WorldPrecip, cloud simulation, or public 8.5.6 modification. Private code checkpoint only; no actual FPS improvement, hardware GPU time or visual art sign-off established; software GL remains slow. Before changing cloud appearance, obtain the user's visual acceptance. Preserve S278 immediate rollback, S267/S269 preferred cloud reference, S260 engineering rollback, public 8.5.6.

Full original camera native buffers, source parity script, and profile logs are in `WEATHER_FX_S279_NATIVE_YELLOW_CRYSTAL_FAST_TURN_QA_NO_ROM.zip` beside installer. Never ship ROMs, host binaries or protected saves.
