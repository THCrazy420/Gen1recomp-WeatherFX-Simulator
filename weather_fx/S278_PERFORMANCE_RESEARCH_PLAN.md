# Weather FX S278 — native pass profiling and 15° guard safety

## Hypothesis
The 15° conservative visibility guard should reduce real weather draw submissions, especially when turning away from a storm. Previous S277 tests counted visibility candidates, not draw calls or GPU time. A separate QA-only, per-pass profiler shall measure genuine LÖVE graphics drawcalls and CPU-side pass duration inside `CinematicAtmos._safePass` on the original native host. Fail-open culling and unchanged cloud owner identity remain mandatory.

## Controls and vetoes
- Trial `_S278ProfileWeatherPassesTrial=false` default, only enabled in disposable native QA.
- No edits to shaders, VDB source, StormCells, cloud identity, cloud shape or motion. Exactly 15° expanded frustum from S277.
- The profiler uses `love.graphics.getStats` counters before and after each render pass. Counters reset at `love.graphics.present`, so comparisons must be **within a draw frame**.
- Wall-clock duration inside `_safePass` measures CPU/render-driver **submission wall time**, not GPU execution. Paired OFF/ON and multiple headings required. No GPU/FPS claims without calibrated frame timing on actual hardware.
- Success: native Yellow/Crystal completes, no shader error, no offscreen visible pop-in; profiler counters consistent; draw submissions reduced in controlled offscreen views; restore flags prove no stale state.
- Veto: cloud storm identity change, unmatched owner, clipped storm at 15° threshold, broken weather footprint, incorrect graphics ownership, invalid native profile, palette or 2D mode regression.

## External reference
LÖVE love.graphics.getStats (11.0+) returns per-frame drawcalls/canvasswitches/shaderswitches. Its per-frame counters reset on present and should be read during the draw. `love.graphics.setScissor` uses fixed screen pixels. These do not independently measure GPU shader duration.
