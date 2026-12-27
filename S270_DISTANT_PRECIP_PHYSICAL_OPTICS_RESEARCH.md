# S270 / 8.5.7-dev.164 — PRIVATE, test opt-in only

## User visual feedback, Oct 22 2026
User sees improved S267 and S269 clouds, but cannot see rain or snow. Cloud artwork is LOCKED for this pass. The S267/269 shader, original 10 VDB assets, StormCells identity, and all physical precipitation / wetness producers stay unchanged.

## Research / references
- Weber et al. (2015) *A multiscale model for rain rendering in real-time*, Computers & Graphics 50, 61–70, https://doi.org/10.1016/j.cag.2015.04.007. Rain's visible streak structures must be correlated with atmospheric extinction and incident light; near streaks and far visibility belong to one flux model.
- Creus & Patow (2013) *R4: Realistic rain rendering in realtime*, Computers & Graphics 37, 33–40, https://doi.org/10.1016/j.cag.2012.12.002. Physical rain footprint and illumination must come from a storm distribution, not camera-local fake rain.
- U.S. National Weather Service spotters' field guide on virga/rain feet: https://www.weather.gov/spotterguide/downbursts . Valid storm curtains grow below the emitting cloud and may evaporate before ground; foot bends near surface only if outflow physics warrants it.
- S269 actual native screenshots: heavy rain@4400 visibly only narrow fence-obstructed horizon band, snow@4400 imperceptible, with valid shader draw and source ID. Shader also attenuated accumulated extinction a SECOND time by physical intensity. Source S269 must be kept unchanged for control.

## Source-level hypothesis (S270)
S269 optical renderer formed tau=integral(sigma * sampled physical density), but returned `alpha=(1-exp(-tau))*stormAlpha`. It capped even optically thick remote fronts by already distance-faded physical shaft intensity (e.g. <0.1 at 4400). Better physical model: the same life-stage/footprint flux modulates sigma INSIDE the Beer–Lambert tau integral, so longer coherent wet columns can become distinct while edge and empty sky remain transparent. Snow additionally requires diffuse daylight scattering (bright mobile snow groups) rather than dark rain curtains. Both use ray-sampled physical world positions, owner cloud top, ground slab, and depth-test.

## Falsifiers / acceptance
1. Native Yellow and Crystal fixed camera/StormCell, advanced palette, visible unobstructed ocean or elevated view, OFF/S267/S269/S270/RESTORED; prove rain is distinctly recognizable at 4400 and 2200, snow also at 4400/2200/850, without opaque fog outside the StormCell. Pixel metrics must be backed by actual screenshots; shader compiling is not acceptance.
2. 4000 to 20 to 4000 continuous transition: no full-screen fog, popping, duplicate near/far layers, flicker, precipitation footprint drift; storm ID persistent, real rain surface reactions; virga fades before ground where applicable.
3. 35-degree/original, FPV low/high/side, 360 yaw; Yellow and Crystal benchmark FPS/VRAM or honest software-GL approximation, shader fallback/restore.
4. Flags default false (no cloud change). Do not replace public 8.5.6 or protected S244/S260/S267/S269, do not bundle ROM or save masters. User visual approval still required.

## Flags
Set `CinematicAtmos._S266PrecipContinuityTrial=true` plus `CinematicAtmos._S270FarVisibilityTrial=true` in an isolated native driver. Normal load keeps `_S270FarVisibilityTrial=false`. Original S267/S269 comparison switches continue to exist independently.
