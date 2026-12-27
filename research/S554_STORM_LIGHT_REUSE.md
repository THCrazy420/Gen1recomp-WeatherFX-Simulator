# Weather FX S554 · diffuse lighting in organized storms

S554 provides an optional way of integrating the six incoming sky directions from S553 inside ordinary thunderstorms and Dragon Storms. The nearer edge of a translucent rain band and the dense part of a Dragon canopy have different lighting needs. The implementation looks at the water along the camera ray before it shares a lighting evaluation. It uses the original density material and the existing sun, moon and sky positions.

## A pair of camera samples

The original size of the 144 × 144 × 80 density material sets the distance scale. The taller tower uses the parent material’s vertical extent. Two consecutively occupied camera intervals are eligible if their sample centers are at most 2.5 material voxels apart, both water densities exceed 0.018, and the density difference is smaller than 0.025 + 0.45 times the lower density. Each bin's diffuse weight is the product of the light transmitted from the observer, opacity of that interval, and the local haze adjustment. The shader locates the center of the pair using these weights and reads the actual water there. When that value reaches at least half the lower endpoint density, the shader evaluates all six incoming directions at the weighted center and applies their combined weight. This integrates a linearly varying diffuse field exactly along the pair. Real cloud fields can vary nonlinearly, so both the thin edges and thick interior require comparison against the original shader.

An empty intervening bin, a strong density change or a failed center check keeps the original evaluation sites. The last pending bin is integrated when the ray exits, including early termination in an opaque core. Direct sunlight, moonlight, lightning, extinction and opacity still use the individual camera intervals. Each frame computes its own result from the current source and camera. The approximation adds no persistent frame buffer, volume atlas or new shader uniform.

## Switch and observations

In 3D Fronts → Cloud Decks, turn on Clouds, Organized Storm Clouds, Storm Appearance, Storm Sky and Rain, then Storm Light Reuse. The new switch defaults to off. An optional shader compile or layout failure falls back to the S553 program. For comparison use the same camera, game time, source seed and age, local rain, and display exposure. The native suite also exercises consecutive camera movement, independent reference shader binding, direct sunlight, sunset and moonlight. Desktop software-renderer timings apply only to the reported viewpoints and workloads.

The S545 archival paired 24-sample ray trace above the Yellow roof is in the QA bundle. The S553 full installer contains the research on six-direction light and the water that falls toward the coast. For reference, the S550 storm field guide describes the ordinary and fantasy families, and the original S552 native route walk records a map crossing. S537 is the protected rollback. The S554 recovery kit reconstructs the original S537 or S553 full installer from the verified S554 full ZIP.

## References

- Guerrilla, Nubis³, volumetric-cloud rendering and lighting in Horizon Forbidden West. https://www.guerrilla-games.com/read/nubis-cubed
- Previous numerical reference, S553 High Yellow native camera and six-direction diffuse transport evaluated against 48 incoming directions with 80 extinction probes. The matched records and original bound shader are included in the S554 QA package.
