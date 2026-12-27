# S240 — private 3D crown and sun+skylight art review (UNAPPROVED)

Protected S239 / 8.5.7-dev.137 remains intact; protected public 8.5.6 unchanged.

## Experimental content

- Separate `lib/voxel_atmos/S240CloudBank.lua`, derived from protected S234 generator, adds rooted asymmetrical 3D crowns and dry-air entrainment notches. Exact original S234 remains available and byte-identical. No screen-space fake billboards, geometry-source IDs persist in world space.
- Controlled new per-sample sunlight, diffuse skylight and bounded multiple-scattering approximation in main cloud renderer, retaining the source cloud opacity for an isolated light-transfer test. The severe over-darkening from rejected S237 coherent RGB/alpha experiment is intentionally not reproduced.
- S239's 12/24/32/48/64/96/128 sampling options and both 128 shader loops remain intact; storm sources/VDB frames are untouched.
- Independent, default-OFF user setting choices: `CUMULUS 3D SCULPT (PRIVATE)` and `CUMULUS 3D LIGHT (PRIVATE)` under 3D CLOUDS & FOG and 3D FRONTS CLOUD DECKS. Enable `ALL CLOUD VOLUMES (TEST)` before using; sky mode requires sculpt mode.
- Manual QA overrides `_S240SculptAnatomyManualTrial` and `_S240SkyTransportManualTrial` default `nil`, meaning use menu choice (OFF); explicit Boolean overrides are only for disposable native A/B drivers.

## Native result

Native Yellow/Crystal A/B confirms that S240 3D crowns genuinely upload and draw at 64/128 samples. Sculpt-only appearance improvements are small. The independent sun+skylight path makes dark cavities and bright crowns more distinct and visually less flat; still below AAA acceptance. Both games confirmed switching skylight OFF does not disable the sculpt, and default OFF preserves S239. No manual visual approval, hardware GPU benchmark, Field8 storm validation, or all-family approval.

## Historical vetoes still binding

Do not copy S237 dark RGB/alpha rebind, blindly double all dense volume textures as in S238, replace any of the ten original VDB storm masters, or modify protected S190/S191 cirrus artwork. Native multi-angle A/B before promotion; after substantive artwork progress ask user for their visual approval.
