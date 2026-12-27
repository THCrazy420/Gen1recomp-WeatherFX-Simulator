# S280 Weather FX — CPU sky-geometry reuse, pixel/optical invariance (PRE-CHANGE)

Verified parent is S279/8.5.7-dev.173 SHA256 `de5ba6acf37895062bfab2724177da775775c1e9a3e689dd8d154476bbf64fc8` with original native Yellow/Crystal 43-turn culling and 15-degree fail-open frustum. Protected parent, public 8.5.6 and preferred S267/S269 source artwork remain immutable.

## Research and diagnosis
`SmoothSky.draw` rebuilds up to 64*6=384 vertex TABLES, and samples the same world-row color twice on every adjacent strip, every draw, before calling `Mesh:setVertices`. When camera FOV, horizon, sky band inputs, alpha, and geometry are byte/numerically identical between draws, all 384 vertices and their GPU upload can be safely reused. When inputs change, mutable CPU scratch vertex tables can replace per-frame ephemeral vertex-table allocations, and reusing the previous boundary row-color is mathematically exact. This affects SmoothSky CPU submission / allocation, NOT expensive GPU shader fragment work or cloud ray-march performance.

LÖVE API docs explicitly advise reusing Mesh objects and using Mesh:setVertices for dynamic updates (https://love2d.org/wiki/love.graphics.newMesh and https://love2d.org/wiki/Mesh:setVertices). Khronos timer query documentation explains CPU command submission time is NOT completed GPU time (https://github.com/KhronosGroup/OpenGL-Registry/blob/main/extensions/ARB/ARB_timer_query.txt). No public GPU timer API exists in this supplied LÖVE host, no /dev/dri physical GPU; do NOT infer FPS/GPU savings from microbenchmarks.

## Hypothesis and success gate
1. Authored world/screen sky vertices, colors, shader source, uniforms, opacity, FOV, directional light, world-horizon placement and fallback must match S279 in controlled geometry-by-geometry reference tests and genuine native captures.
2. Identical inputs reuse resident GPU mesh (zero `setVertices`), changes in any band color, fovY, horizonY, dimensions, alpha, mode invalidate cache immediately. NaN/Inf fail conservative by requiring refresh.
3. Full-buffer preallocated vertex reuse: no per-frame vertex table allocation after warm-up; screen-mode (n varying), world-mode, fallback and invalidate work. No cloud VDB/material/shader/Director edits.
4. Native Yellow/Crystal cold-boots in disposable profiles, real SmoothSky ON + native camera rotation/pitch, 3D/35/FPV where possible. No shader errors, culling identical facing/away, smooth sky remains world-aligned.

## Veto
Any incorrect vertex, visual mismatched horizon/lighting, stale sky color on weather/time change or host shader failure => discard; do not promote on source tests only. Report CPU optimization as CPU; all 15-degree S279 culling, weather volume and storm identity byte-identical. No image-changing art or new sky shader.
