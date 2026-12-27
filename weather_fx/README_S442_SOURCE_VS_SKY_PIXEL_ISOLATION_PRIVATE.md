# S442 / 8.5.7-dev.317 — Cloud source-to-final-pixel isolation (PRIVATE / UNAPPROVED)

This is a continuation of S441, **not a cloud-art promotion**. No gameplay appearance changes when trials are OFF. The original public 8.5.6 is untouched.

## Exact controls (only run in disposable native Yellow/Crystal profiles)

`local Cin=wx.require('DramalessAtmos')._cin` and `local Smooth=wx.require('SmoothSky')`.

1. `Cin._S442CloudLayerIsolationMode='off'`: exact inherited behavior (default).
2. `'observe'`: census all actual attempted resident 3D cloud submissions, no ablation.
3. `'hide-generated'`: suppress only successful-acknowledgement **s415:<genus>** resident submissions, retaining unqualified legacy/procedural volumes.
4. `'hide-procedural'`: suppress only unqualified ordinary-family resident 3D volumes. Generated R16F volumes keep drawing.
5. `'hide-ordinary'`: suppress both ordinary cloud categories. World-owned **front/storm** volumes and detached wisps remain untouched. The original 2.5D primary cloud path is untouched.

Use `Cin._S442CloudLayerReport()` **after** a render for frame counters grouped by all eight ordinary genera and by `generated/procedural/storm/other`, including `attempted`, `submitted`, `ablation`, `failed`, `empty`. The counters report **GPU submission only, never pixel ownership**. Disabled mode returns nil. If unknown mode is supplied, helper normalizes it to off rather than suppressing a layer.

Sky controls, fully independent of cloud-volume controls:

- `Smooth._S442SkyIsolationTrial=false` normal behavior (default).
- `'regional-ns-off'` preserves the gradient and directional shader but zeros only its S422/S428 regional Ns contribution, after owner qualification, without changing the world storm.
- `'gradient-only'` preserves the source palette and smoothly projected sky gradient, but skips the directional atmospheric grading shader.
- `'host'` suppresses SmoothSky's own full-screen replacement, revealing the already painted host sky. No GPU state is touched by this trial. `Smooth.status().s442SkyIsolation` records the current case.

Do not conflate these sky controls with the physical Ns/Cb storm renderers. S430 single-source lease remains intact when trials are OFF. The sky-only Ns ablation cannot explain a rectangle if the S422 trial is itself OFF.

## Native A/B gate pending

S441 actual Crystal displayed a small rectangle even with R16F generated density zero and S418 original cards suppressed; those tests DID NOT isolate unqualified resident volumes or SmoothSky. In a frozen camera and weather state, capture `observe`, `hide-generated`, `hide-procedural`, `hide-ordinary`, then the three SmoothSky controls independently (return each prior toggle to OFF), plus final OFF reversion, in **both Pokémon Yellow and Crystal**, from original Gen1Recomp 0.3.20 with the Advanced/GBA palette. Only attribute the rectangle to a pass if it disappears in the single-pass ablation and returns in the final reversion while the same owner, camera, and time are confirmed.

These controls are available for native driver use but have **not been executed natively in S442**. Prior S441 original native PNGs are untouched and remain a baseline, **not S442 after-shots**. GPU hardware 128+ ray performance, all ten family art, regional moving-storm visual gate and user art approval remain **NO-GO**.

## Protection

Current S442 full no-ROM installer is a child of independently verified S441 full no-ROM installer; S441 is immediate protected rollback, S440 protected grandparent. S428/S431 exact restore kit and public 8.5.6 remain protected. Do not delete historical source ancestry or original native captures.
