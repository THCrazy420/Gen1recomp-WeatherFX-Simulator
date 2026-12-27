# Weather FX S488 -- original-source native pixel provenance (PRIVATE)

Research first: NVIDIA GPU Gems ch39 distinguishes volume support, sampled opacity and image compositing; LOVE Shader API confirms per-fragment effect output. Exact S487 full-game Yellow/Crystal software-renderer A/B/A at 384x256 showed a **reversible visible framebuffer contribution** by the original ambient generated S415 R16F texture pair, but not art-quality cloud shapes.

## Experimental probe (all default OFF)
- `CinematicAtmos._S487GeneratedAmbientFastPathTrial=false` unchanged; only when this is true can the compact path execute.
- `_S488GeneratedSourcePixelProbeMode=0` (DEFAULT): exact S487 original render arithmetic/color/opacity, with no diagnostic coloration.
- `=1`: draw green only where the **original real source pair** integrates nonzero view optical thickness to the same original `a >= 0.001` material threshold. No invented density.
- `=2`: draw magenta only where the source-owning world-space AABB intersects the actual original camera ray and the existing 3D proxy rasterizes the pixel. This is projected **potential** coverage, not material or cloud proof.
Both modes still require original same-owner uploaded R16F A+B textures, and apply only to non-storm, generated S415 ambient clouds. No sky, weather, Field8, lightning, rain, cloud family morphology or world-owner mutation.

## Acceptance gate
Native Yellow/Crystal redpp, same FPV camera and owner: A hidden generated, B original S487, C material mask, D AABB mask, A restored. Read actual untouched PNGs. Compare real optical B with C material and D geometry to classify missing material, clipping, screen-space projection, depth/sky composition or giant blank proxy; no 3D cloud art may be approved from a diagnostic-colored image.

Use S487 exact full archive as immediate protected rollback, S476 preferred fuller comparison, public 8.5.6 untouched.

Research: https://developer.nvidia.com/gpugems/gpugems/part-vi-beyond-triangles/chapter-39-volume-rendering-techniques ; https://love2d.org/wiki/love.graphics.setShader
