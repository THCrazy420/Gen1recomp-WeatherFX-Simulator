# S273 / 8.5.7-dev.167 — private rain/snow hydrometeor contrast (OFF on normal load)

## Reference and direct prior failures (reviewed before source edits)
- Protected S267/S269 clouds visually improved per user. Preserve all cloud shaders, forms, persistent owner IDs and original OpenVDB assets. Source-driven storm footprint and maturity remain authoritative.
- S270 optical-depth normalization made distant weather barely visible. S271 broke uniform barcode columns, but native Crystal Route40 captured pale 20-40px horizon strips at 2200 and even thinner weather at 4400; the user still cannot see recognizable rain/snow.
- S272 scene depth experiment had no compelling benefit and incomplete clean native exit, so branch directly from S271. Depth integration is excluded from this experiment.
- Rain rendering research: Weber et al., *A Multiscale Model for Rain Rendering in Real-Time*, Computers & Graphics (2015), doi 10.1016/j.cag.2015.04.007: distinguish perceptible near-camera streaks from physically attenuated far rain regions; tie their density and attenuation to the same rainfall intensity. fxguide *Game Environments: Rain* discusses separate scale layers and depth interactions. Snow must have distinct cross-scattering and slower wind-driven movement, not white rain.

## Hypothesis
The S271 distant storm has physically bounded cloud-to-ground height (~100 world units) and projected area; at 4400 units it subtends very few pixels. Broad smooth opacity produces visually indistinct haze. Within the very same world-space XZ footprint and source vertical dock, the physically falling particle medium must include distinct coherent mesoscale wet/dry lobes, subcell vertical fall trails, and sparse snow-flurry clusters. Spatial bandwidth is limited to avoid repetitive uniform bars and camera tracking.

## Proposed isolated change
Copy S271 FarStormMorphology271 to FarStormHydrometeors273; replace only the rainShafts and snowCurtains evaluation with owner/height/time seeded multi-scale structure. Rain contains a storm-framed staggered core, wind-sheared fine trajectories and downward advecting discontinuities. Snow has broad frontal swirls, slower lateral advection, translucent clustered particles and irregular diffuse scattering. No detached screen-space sprites, false camera fog, rainfall size increase, material or cloud-lighting changes. Preserve sigma and source alpha so no opacity arms race.

## Success/veto
Native original host BOTH Yellow and Crystal in Advanced/GBA palette with OFF / S271 / S273 / RESTORE at 4400,2200,850 and near transition; include unobstructed Crystal ocean viewport, world IDs, masks, actual FPS/memory. Improvement requires visually legible different rain vs snow without vertical-bar aliasing, static striping, excessive horizon darkening, pop/identity changes or rain/snow detached from source height. Restored state and all flags must be OFF. VETO if source or shader fails, quality worsens, frame time materially regresses, or visual effect still too slight; keep it unapproved research without replacing protected S271. User must review meaningful visual art gains before any further cloud changes.
