# S548 storm scale and illumination study

The grounded S547 Olivine control looks across a dry observer toward the mature regional thunderstorm with source key `front:OLIVINE:2401`. Its dark lower shelf sits below an opening near pixel (472, 201) in a 640 × 480 frame. The original regional field and S547 daylight and sunset captures are preserved in the S547 handoff.

## Why the underside was smooth

S547 expands its full voxel field to the owner's wind-aligned footprint. This also expands the distance between details on a large bank. At every supported camera sample its diffuse illumination then inspects only the column directly overhead. A point that is open above and enclosed on three sides receives the same sky estimate as a point exposed in all four directions. Direct Sun and Moon shadows are evaluated independently.

On the existing daylight capture, a replay of the 48 camera samples at ten selected pixels reproduced all displayed RGB channels to within two 8-bit levels. The same points at sunset agreed within one. The reference integrated the existing water field in 72 upper-hemisphere directions, using 96 midpoint density samples along each path. At (472, 193), just inside the cloud above the opening, the zenith-only estimate of camera-weighted sky transmittance was 0.446. The reference gave 0.218. At the lower-density lip at (472, 201), they were 0.649 and 0.488 respectively. These values are fractions of sky transmission before mixing ambient energy and direct lighting.

## S548 experiment

One zenith ray and three equally weighted oblique rays sample diffuse sky transmission at four directions fixed in the storm's coordinate system. Their vertical direction cosines have the same mean and second moment as an isotropic upper hemisphere. At the two locations above, this gives 0.214 and 0.459. It resolves the directional bias at nine of the ten selected rays when assessed by the camera-weighted absolute error per occupied sample. The thin fringe at (580, 230) is a known counterexample. Four directions and five secondary probes remain an approximation. This is a numerical check on fixed S547 water, independent of the native comparison of the new water geometry. The sky spectrum, celestial sources, art exposure, and overlying atmosphere come from the game's usual time-of-day state.

## References

The archived S290 Nubis³ study in this folder prioritizes persistent 3D form, local rather than volume-wide detail scale, self-shadowing, and multi-angle game comparisons. Guerrilla's published work describes high-resolution detail on voxel clouds and separate light-sampling optimizations. The approach here targets the existing Gen1Recomp/LÖVE renderer. [Guerrilla, Nubis³](https://www.guerrilla-games.com/read/nubis-cubed)

The US National Weather Service supercell guide describes smaller updrafts rising into a common parent storm. This distinction informs the visual comparison between an isolated repeated lobe and an organized group of towers. [National Weather Service, Spotter's Field Guide](https://www.weather.gov/spotterguide/supercell1)

## Optical sampling and storm structure

The first regional trial displaced the lower cloud strongly and used the parent renderer's 48 midpoint samples. It produced thin horizontal slices across the shelf when long horizontal chords skipped narrow intervals of water. Increasing the diagnostic view march to 192 on the same water greatly reduced those stripes. The selected shader allocates between 48 and 144 lighting intervals per storm using its horizontal extent. It subdivides each interval into at most 16 density samples, targeting a 22-world-unit step when the cap permits. It integrates their Beer–Lambert extinction and lights each occupied interval at its absorption-weighted depth. The revised material also filters short crests, retains broader variations and tapers its upper-ice extension near the field edges.

All storm detail follows the owner's material coordinates, seed, heading, and age. A low inflow opening and adjacent descending flank carve the common shelf. A tilted feeder draws from the actual updraft anchor, and high ice spreads downwind. Dragon Storm adds a tapered upper stream. The material's low-altitude query also supplies the precipitation emitter's cloud attachment. The settings affect organized weather within 3D Fronts. Experiment and size choices are opt-in. The separate source and QA archive records native A/B, activation, original-owner, rain/strike, source regeneration, multiple viewpoints and hardware limitations.
