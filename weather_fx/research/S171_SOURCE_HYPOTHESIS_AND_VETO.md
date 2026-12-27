# Weather FX — S171 / dev.83 Field8 towers + 3D fibrous-ice anatomy trial — PRIVATE, visual veto

## Research-first hypothesis

S170 connected a convincing low/middle storm body to its three ORIGINAL source-root centers, but the former upper uniform volume masked the irregular tower heads and finite anvil. A source-root 3D replacement of ONLY the upper region, with three different-height curved cumuliform towers, dry-air gaps, a distinct glaciation layer and wind-directional finite-thickness ice strands, should reduce round upper mass while retaining the connected lower cloud and 71 live VDB animation derivatives. No screen-space image cards, new front owner or lighting tricks.

## External references, not borrowed assets

- WMO International Cloud Atlas, cumulonimbus capillatus/incus and thundercloud development: https://cloudatlas.wmo.int/en/explanatory-remarks-and-special-clouds-cumulonimbus.html and https://cloudatlas.wmo.int/en/cumulonimbus-capillatus.html . Requires actual piled convective tower structure and often fibrous, flattened/glaciated tops; variable by wind/environment.
- NASA Earth Observatory / thunderstorms and overshooting cloud tops: https://earthobservatory.nasa.gov/ ; anvil spreading near tropopause motivates directional shear and overshooting peaks, not an arbitrary symmetric dome.
- Guerrilla Games / Nubis volumetric clouds: https://www.guerrilla-games.com/ ; emphasizes volumetric weather cloud artistic quality and light. Reference inspiration only, not implementation parity.
- Unreal Engine Volumetric Cloud technical documentation: https://dev.epicgames.com/documentation/en-us/unreal-engine/volumetric-cloud-component-in-unreal-engine ; separate shape anatomy from scattering/shadowing quality.

## Actual code and limits

Generator `research/build_s171_field8_anvil_and_towers.py` uses S170 R16F as fixed SOURCE-ROOTED lower region, original eight Field8 converted VDB metadata for registration, THREE differentiated upper wet heads, lofted dry-cavity subtraction and NINE directional volumetric ice rails. The original eight Field8 animations remain SHA identical, as do the other 63 animation derivatives. It writes a deterministic 112x112x120 R16F (3,010,560 bytes), not an art-finished universal storm shape. 7 S169 storm recipe descriptors remain DATA ONLY. OFF-by-default `_S171TowersIceTrial`, nested under S170. S170 lower body and inherited legacy fallback remain available. No host/ROM/BA changes, no lighting/shader changes, no public release changes.

## Success/veto criteria and result

- Structural checks: all 71 animated VDB derivative hashes preserved, byte equality below z=53, high-end round cap removed from source volume, 3D volume file exact shape, main cloud component still connected, generator deterministic. **Pass** for geometry-source invariants.
- Native Yellow/Crystal 13-step original-host runs: both successful with original Battle Art versions, zero error exit, real S171 atlas loader logged and persistent StormCell 145:8881123 throughout discrete yaw stages. **Pass** for bounded smoke QA, not continuous camera testing.
- Native visual: upper profile more tapered, with detached-looking diffuse haze in places, barely legible individual ice strands and insufficient bright/dark self-illumination. **Still FAIL / VETO** for AAA cloud artwork, realistic fibrous anvil, deep separated cumulonimbus towers, physically credible light and every-genus diversity.
- Not measured: physical hardware performance p95/p99, VRAM, Android, true full 360/pitch continuous sweeps, long-lived storms through save-reload / merging / splitting, 1000 unique *rendered* cloud exemplars, integration across all 10 original VDB source families, other nine cloud genera optical quality.

## Next work: targeted only

Constrain tower heights/ice extent by real ambient lapse rate/stability, use visually resolved LOD for wisps and ice fingers rather than requiring subpixel atlas fibrils, tune separately ray-marched density and illumination without changing sun/scene exposure. Re-test actual native side/up/near/far and ensure source-specific morphology generalizes to remaining 9 VDB sources. Hold current public 8.5.6 and all sealed rollbacks untouched. NEVER promote S171 as visually accepted based on these screenshots.
