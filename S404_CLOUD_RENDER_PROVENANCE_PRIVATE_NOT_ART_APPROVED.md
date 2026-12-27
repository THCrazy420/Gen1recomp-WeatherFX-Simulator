# S404 — source-to-draw provenance

The draw-receipt output is based on successful LÖVE GPU draw submissions, **not** proof of final nonzero pixels. Native screenbuffers are still mandatory.

The opt-in `_S404CollectDrawReceipts` emits bounded per-draw owner/producer/source/lighting states. The default-ON guard `_S404RenderIntegrityOn` invalidates incompatible light-frame/profile pairs or uncalibrated S402 enlarged-storm matched light and falls back to the pre-existing two-probe sunlight path. No new art trials enabled. The S402 world footprint itself stays OFF unless separately opted in.

**Limits:** The shader's numerous legacy procedural contributions remain; proof of an authored VDB does not prove that it dominates the pixel. This is step 1 toward true per-family visual certification, not a claim of final rendering quality or AAA performance.

## Native A/B control and visual veto
On the original Gen1Recomp host (Yellow and Crystal), the S404 driver opt-in enables old S290 conditioning and S400 simultaneously. With the S404 precedence guard OFF, the final submitted density is `s290-conditioned`; with it ON, the final submitted density is `s400` and separate towers visibly return. Exactly matched sample budget/camera, original unmodified framebuffers attached. This is evidence of rendering source precedence, not final artwork approval.

## Guard and evidence limits
The OFF-by-default `_S404CollectDrawReceipts` tracks actual successful `love.graphics.draw` submissions from the resident volume renderer. It is CPU-submission evidence, not pixel positivity or a physical GPU profile. The integrity gate is ON; if the selected density and light profile/frame cannot match, or S402's enlarged storm has no registered light transform, the shader's matched 3D light is disabled and pre-existing two-probe lighting remains. The `_S404SourcePriorityOn` switch is ON by default; only disposable QA sets it OFF to capture an exact pre-fix control.

Unapproved experimental cloud sources, 128-ray all-family rendering and experimental spatial reconstruction remain OFF by default.
