# Weather FX 8.5.7 S495 — research-led 3-mode / 2-genus bounded shader experiment

Private source experiment, OFF by default. Based on S494. No public release or visual approval implied.

## Scientific and graphics evidence

- WMO International Cloud Atlas `https://cloudatlas.wmo.int/en/principles-of-cloud-classification-genera.html`: one cloud genus per cloud. Near Cu GPU mode 4 and far aggregate Cu GPU mode 10 both belong to **cumulus**, not two genera. This distinction was discovered while testing S494.
- Khronos OpenGL Wiki `https://wikis.khronos.org/opengl/GLSL_Uniforms`: each shader program owns its own uniform locations and values, so the original weather camera/light uniforms must be re-bound after a program switch.
- Unreal Engine documentation `https://dev.epicgames.com/documentation/en-us/unreal-engine/volumetric-cloud-component-in-unreal-engine`: lower-resolution ray tracing is a separate quality/performance control, but S493 showed initial shader compile complexity can stall before ray tracing begins. Bounded compile variants are safer than forcing the giant dynamic shader.

## Narrow tested change

`CinematicAtmos._S495ThreeModeTwoFamilyTrial=false`. Requires S493 and S494 experimental flags ON. S495 accepts exactly 3 GPU modes consisting of Cu near mode 4, Cu distant mode 10, and exactly 1 other validated ordinary (non-Ns/Cb) WMO genus. It captures the existing region order but never reorders or duplicates original cloud descriptors. Before the volume draw, the 3 original source-specialized shader variants must be compiled. Cache capacity is 3 only while this route is active; all other weather retains max 2. On leaving the three-mode sky, even if the selected program remains the same, the renderer prunes the oldest inactive program and preserves the currently bound shader. This prevents three large shader programs persisting across ordinary scenes. On failure, no S495 volume draw is claimed. Every shader switch retains per-program camera/weather binding and all per-owner source bindings as in S494.

No new cloud manager, source content, generated shape, weather schedule, image card or artificial Director cloud is introduced. Storm field 8, detached fragments, 3 genera, 4 GPU modes, uncertain family labels and zero-opacity modes fail closed to original engine behavior.

## Proof limits

The pure selection contract may use synthetic descriptor records as test inputs; those are NOT graphics or original gameplay. Full native art approval requires actual game-owned cloud descriptor queues containing 4/10/one other genus, original screenshots from both games, real RGB/depth ray proof, and 24/32/128-ray GPU performance. Preserve S476 preferred visual comparator and the immediate full S494 rollback.
