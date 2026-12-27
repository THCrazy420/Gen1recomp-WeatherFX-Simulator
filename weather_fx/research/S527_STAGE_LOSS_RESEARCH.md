# S527 planned controls and interpretation

The existing procedural Sc density and S524 individual source operate within the same world-owner shader. Because the source uses a `max`, a strong background can completely mask a smaller member signal even before any vertical envelope is applied. The atmosphere's original rendering paths are kept unchanged: stage differences are evaluated only in a QA false-colour output and no extra ray or densityAt call is introduced.

Compare stage-1 versus stage-2 ratios to isolate S519 envelope loss; stage-2 versus stage-3 to isolate S509 base loss; stage-3 versus stage-4 to identify final family sculpt/finish loss. Use same camera/yaw/pitch and world-owned region memberships. Do not interpret consecutive frames as mathematically identical; compare with baseline/restoration drift and source age records.

The WMO/scientific cloud literature describes Stratocumulus as organized connected cells/rolls, with much of marine mesoscale thickness variance associated with cloud-base fluctuations. Diagnose the physical source before trying any cosmetic opacity increase. Reference: Wood, *Stratocumulus Clouds*, Monthly Weather Review 140 (2012), doi:10.1175/MWR-D-11-00121.1. Do not infer specific world-unit amplitude from terrestrial measurements without calibrating Weather FX's coordinate scales.

If stage-1 is already small, target the source generator/member support in a new default-OFF art candidate, preserving the continuous deck. If stage-1 is large but stage-2/3 shrinks, examine physical envelopes and source registration. If final stage only collapses, audit S247/S249/S243 and S258 alpha. Do not modify public release, protected source ancestors, or QA originals.

## Confirmed routing exclusion (S527 source audit)

The S509 uniform sender calls `_S496SendActive(sh,'s509ScOccupiedBaseTrial',...)` with **0 whenever `_S514ScFineMemberMode(...)>0`**. S516 source-atlas mode is selected through the same `_S514ScFineMemberMode`, so the original S524/S516 experiment cannot also use S509. Therefore stage 2 and stage 3 are an intentional no-change control in this real source configuration, not an independent S509 attenuation hypothesis. Stage 4 is tested with `Cin._S243FamilyFinishManualTrial=2` enabled only in the disposable QA driver. Do not change the source default or override sender routing to create a misleading S509 effect.
