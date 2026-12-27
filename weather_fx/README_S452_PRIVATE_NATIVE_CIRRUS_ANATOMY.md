# Weather FX S452 — private cirrus source anatomy A/B (not visually approved)

Exact S451 source child. Only existing `lib/voxel_atmos/CinematicAtmos.lua` and `manifest.json` modified. S451+S450 legacy flags remain default disabled. New `CinematicAtmos._S452CirrusAnatomyMode=0` DEFAULT OFF, `1` conservative and `2` stronger 3D continuous ice ribbon mode. Operates only original procedural Ci mode 8 with no active S415 generated source. Same world-space density used by eye and sunlight rays; original bounded cloud volume and owner remain; NO masks, source copies, billboards, storm changes or unrelated mods.

S452 is a PRIVATE test. Compare unmodified/native A vs mode1, restored A, mode2, restored A (same map/angle/weather/time, original 1024x768 LÖVE captures), then inspect other camera pitch and heading in Yellow/Crystal. Do not promote without visual evidence; 128+ physical hardware rays and cloud-genus coverage still pending.
