# Weather FX S527 — source member stage-of-loss research (PRIVATE)

**Engineering-only S527 / 8.5.7-dev.397**, strictly OFF by default, ART NO-GO and not a public release. S526 is protected immediate rollback.

Diagnostic question: why does original-member 3D Stratocumulus material have little final opacity effect? The current S524 source is added by `max(background,sourceRho)` then processed through S519 physical envelope, S509 occupied-base filtering and S243/S247/S249 family finish. S527 adds one diagnostic uniform `s527ScStageLossProbe`, selected from 0..4, to observe density at exactly those stages on **the same existing view-ray samples**. It neither changes cloud populations, material/lighting/render bounds, weather, nor the normal beauty path. No added cloud, ray or texture sample.

Stage 1 = member-over-background rho immediately after source `max`. Stage 2 = differential after S519 envelope. Stage 3 = differential after S509 occupied base. Stage 4 = differential after final S243 family finish. Diagnostic outputs R = Beer-like upper-bound opacity calculated from selected member-difference scalar; G = original actual finished cloud alpha; B = selected scalar ratio to final eye-ray opticalSum. This is a *forensic trace*, **not** a physical cloud-water percentage, not actual incremental alpha, and not art approval. Compare carefully at matched camera/scene states across native Yellow/Crystal.

Guards: original mode-5 world-owned Stratocumulus only, no fronts, storms, other nine WMO families, unknown source, or simultaneous S525/S526 false-colour. Every inactive draw sends explicit zero; source default zero. Existing S526 counterfactual remains intact when S527 is OFF.

Source QA is not equal to shader or native QA. Run original Gen1Recomp 0.3.20 with Battle Art Yellow 1.11.0 and Crystal Gen2 2.1.2, identical Advanced/GBA `redpp` palettes and original native screenshots, plus sky ROI stage analysis. Previous full S526 source and its exact parent chain must remain untouched, protected, and independently recoverable. Never claim S527 produces attractive clouds without real native visual approval.

**Source-routing qualification:** S509's uniform is explicitly zeroed by the existing sender when S516 atlas/S514 fine mode is active. Stage 3 is therefore a controlled no-op relative to Stage 2 in authentic S524/S516 mode. The native driver selects the otherwise optional S243 family finish only for the diagnostic to make Stage 4 meaningful.
