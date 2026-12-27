# S236 / 8.5.7-dev.134 — PRIVATE, ART UNAPPROVED

Branch from exact S235; user public 8.5.6 and protected S203/S204/S216/S225/S234/S235 files unchanged. No successful visual, performance, or full-game QA claim is implied by this source patch.

1. View march hard cap extended 24 -> 32; 12/24 behavior retained with explicit early break, and extra actual shader iterations instrumented.
2. 3D Fronts setting supports 12/24/32; private all-volume test setting OFF/12/24/32 overrides family budgets only in real 3D volume path.
3. S208 sun probe placement spans full selected path instead of front-loading i0/3/6/9 when 24/32 is selected, leaving 12 unchanged.
3a. Above 24, segment quadrature scales aggregate optical sums against the 24-sample reference, so 32 subsegments do not artificially make a uniform cloud darker. Beer local paths still integrate actual world-space segment length.
4. Shader RGB QA for actual sample count R=executed/32, G=requested/32, B=1 only for 32 real executions. Diagnostic must be disabled for artwork comparison.
5. S235 small Cu optical branch can now be opted onto ACTUALLY BOUND standalone S233/S232 R16F mode-4 world Cu source, instead of accidentally targeting only distant aggregate mode 10. S235's old trial path remains accessible with S236 owner fix OFF. Requires S228 light shading+S235 small Cu integration trial ON.
6. Samples do NOT create cloud anatomy or erosion. No protected VDB frames or S190/191 cirrus source assets changed.
