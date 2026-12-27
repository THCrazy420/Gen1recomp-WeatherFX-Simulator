# S461 — PRIVATE OFF-BY-DEFAULT 3D Ci render-route isolation

- Exact source child of S460. Only `lib/voxel_atmos/CinematicAtmos.lua`, `manifest.json`, this research note.
- `CinematicAtmos._S461CiLegacyVolumeRoute=0` DEFAULT keeps original S460 byte-exact execution.
- `=1` allows only **acknowledged generated Ci** to be drawn using the same original world-space resident volume proxy and previously existing procedural 3D density instead of source R16F, for same-frame A/B/A isolation. Do not treat this comparator as approved art.
- `=2` uses that original 3D ray only if generated Ci has been **explicitly rejected by S457**; without the original fix a strict S137 world-volume mode could entirely skip cloud presentation while claiming the old cards remain. No extra 2D presentation is created or allowed; real shader uniform changes must succeed or the original S460 fail-closed skip remains.
- Other nine genera untouched. No world IDs, camera attachment, source/texture bytes, weather clock, storm geometry or public defaults change.
- Require real original native Yellow & Crystal screenshots and per-draw receipt before calling this an improvement. No public release. Protected S460 full source is immediate rollback.
