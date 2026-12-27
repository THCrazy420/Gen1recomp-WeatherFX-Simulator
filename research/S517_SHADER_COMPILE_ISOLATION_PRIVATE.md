# S517 — Source-exact shader compiler isolation, PRIVATE ART NO-GO

Replaces no cloud geometry, no original owners, no weather clocks, no public release.

* `CinematicAtmos._S517ShaderIsolationMode=0`: **default**. Original S516 shader source/compilation behavior is exactly preserved, including all historical OFF switches.
* Mode `1`: remove only the S516 sampler and atlas branch before compiling the resident shader. The resulting GLSL is **byte-for-byte identical to S515** (tested), including after the original `WX_S16_SOURCE_VOLUME` prefix and S493 family specialization. Blocks atlas-selected mode if the program lacks the atlas sampler.
* Mode `2`: compile untouched S516 shared shader, but capture elapsed native compile time and explicit success/failure markers. Mode selection must be set before shader initialization; switching dynamically requires a new disposable profile and host restart.

Both routes keep the original two-shader cache budget, original region/owner source, 3D density, light, storm exclusions, cloud persistence and other WMO families unchanged. Shader compilation failures are not reported as success. No atlas is auto-enabled. Use the disposable `research/native_s517_shader_compile_isolation.lua` driver via original Gen1Recomp QA hook, comparing one mode per clean process, Yellow/Crystal separately, matched Advanced/GBA redpp, original Battle Art and Fly saves. Log `[WX-S517-COMPILE-BEGIN]` and `END`, RSS/cgroup memory and original framebuffers. A script that never reaches a frame still FAILS native qualification.

The source compile isolation is a *diagnostic*, not a Mesa memory fix, not native renderer acceptance and not improved cloud art. Once the compiler cause is isolated, work on actual per-member 3D condensate occupancy and support bounds; do not add fake cards/flat alpha, stages or owner-rerolls.
