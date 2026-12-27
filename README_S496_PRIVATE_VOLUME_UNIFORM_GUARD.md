# Weather FX S496: private volume-uniform capability guard (archival reconstruction)

Current user requirement: **KEEP genuine volumetric clouds ON**. Do not replace
3D volume raymarching with flat cloud art or force more clouds into clear skies.

This S496 source was reconstructed from the complete, exact-verified S495
Library installer and the S496 behavior reported in this chat, because no
complete S496 source/QA files were discoverable in the active Library/session.
Do not misrepresent these newly run checks as the originally reported tests.

## Research before source change
- LÖVE 11 `Shader:hasUniform`: https://www.love2d.org/wiki/Shader:hasUniform
  A shader may optimize away a declared uniform if it does not affect output.
- Khronos `Uniform (GLSL)`: https://wikis.khronos.org/opengl/GLSL_Uniforms
  Active locations are per linked program; do not reuse another program's state.

## Behavior
`CinematicAtmos._S496ActiveUniformGuardTrial=false` by default. Only when
S493, S494, S495 and S496 are explicitly enabled *and* a native triple-mode
fair-weather queue is present does the guard probe and memoize uniform activity
per live Shader (weak-key Lua table, so evicted shaders may be collected).
Inactive uniform sends are skipped, but DO NOT return an affirmative source
upload acknowledgement (false, 'inactive-shader-uniform'); active sends retain
the original arguments and `V.safeCall` result; unknown capability falls back
to original send. Stats in `CinematicAtmos._s496UniformStats`.

No new cloud manager, population, position, density, morphology, ray budget,
shader source, 3D VDB, Storm Field8 or GPU technique. No public release.

## QA limitations
This newly reconstructed archive can be syntax-checked against the bundled
Gen1Recomp 0.3.20 LuaJIT and mock-tested against the exact extracted S496
function. Previous S496 Yellow/Crystal gameplay figures are only present in
chat messages, not previously archived raw logs. Treat the missing original
screenshots and performance evidence as an explicit native verification gap.
The verified S495 Yellow/Crystal native QA is retained as prior baseline, not
falsely relabeled S496 gameplay QA.
