# Weather FX S413 — shared cloud system experiment (NOT AAA-approved)

The player requested a cloud **system**, not one authored storm. This change builds on the pre-existing persistent CloudArchitecture, CloudShapeGenome, StormCells, and FrontVolumeCatalog. It **does not** spawn a second weather manager or rewrite S405b/S411 source VDBs.

`lib/CloudFormationSystem413.lua` deterministically compiles individual 3D macro-lobe recipes from a cloud owner and its WMO family. There are independent constraints for cirrus, cirrocumulus, cirrostratus, altocumulus, altostratus, cumulus, stratocumulus, stratus, nimbostratus and cumulonimbus. Humidity, convection and wind shear influence birth, not camera/draw order. It exposes a pure, world-clock-consumed lifecycle envelope. The active renderer can opt in via `CinematicAtmos._S413CloudSystemTrial=true`, but the saved default is **false**. The existing cloud-genome silhouettes and 19-slot budget remain the render path; this system remaps their meso geometry instead of replacing every cloud with an atlas silhouette. Front-owned roll/shelf/wall and other specialist geometry is explicitly excluded.

### Unresolved and future
- This is a generative **descriptor/morphology** pass, not full on-GPU procedural VDB generation. Existing storm VDB atlases remain fixed and cannot yet be called dynamically synthesized per front.
- Verify TRUE native Yellow/Crystal 3D screenshots, full day/night, multiple individual cloud owners and all ten genera before approval; source tests do not establish visual acceptance.
- Complete source-matched on-GPU 3D procedural volume authoring, actual detached-Cb native binding, depth-aware Ns shield and source-matched lighting without horizontal shelves; preserve performance and 15-degree offscreen culling.
- Respect rollback S412 (`8.5.7-dev.287`), and protect public 8.5.6, original source assets and golden saves.

Run source QA with a Lua runtime: `research/test_s413_cloud_formation_system.lua` (from mod root). The tests cover 360 persistent owners across all ten WMO families, multi-layout variation, deterministic identity and lifecycle.
