# Weather FX 8.5.7 S489 — world-cloud population intent (PRIVATE)

**S489 / 8.5.7-dev.359 — research-only; NOT ART-APPROVED; no public 8.5.6 changes.**

## User's non-negotiable cloud generator requirement

The renderer is not creating one prefab cloud. The real sky is a world-owned population whose density, number of clouds, family mixtures, sizes, shapes, altitude, fronts and life stages vary with long-running weather dynamics and stable world identity. Sparse skies are legitimate. Do not make a single 3D-cloud pixel mask into an enforced minimum sky opacity/coverage rule. Keep S476 as the preferred visual comparator, S488 as the protected immediate rollback and exact S487/S486 ancestry protected.

## New S489 code — low-risk research-first changes

1. `lib/CloudIntentAudit489.lua`: **read-only** snapshot of actual `CinematicAtmos` descriptor population and CloudArchitecture/WeatherDirector intention. Reports natural vs manually-previewed genus, ambient/front count, family/subtype histogram, owner identities, world dimensions and geometry diversity. It explicitly labels results **DESCRIPTOR_CANDIDATES_ONLY_NOT_VISIBLE_FRAMEBUFFER_PIXELS**. Captures no live cloud-table references and never generates clouds or calls a draw routine.
2. `CinematicAtmos._S489CloudIntentAuditTrial=false`: OFF default. When ON, records `CinematicAtmos._S489CloudIntentAuditPeek()` after the original ambient + StormCell descriptor handoff. OFF performs no new per-frame work. Does not modify R16F source generation, uploaded density, ray count, shaders, world positions or source owner criteria.
3. `CloudArchitecture._S489AmbientRegimeProbe(...)`: a read-only probe of the original private-world ambient regime selector. No weather-clock modification, no extra owners.
4. `CloudArchitecture._S489NaturalCirrostratusRegimeTrial=false`: OFF default, rare optional high-ice cirrostratus selection through the **existing** slow ambient regime and resident world clouds. Targets intermediate broad cover when humidity/wind and deterministic seed are suitable; no second cloud system, no rain, no forced global opacity or Cb/Ns reclassification.
5. Source QA exercises 2,048 real CloudArchitecture scheduler probes (original default and opt-in), 841 original CloudShapeGenome world owners, all ten CloudFormationSystem413 genus recipes and the cloud-intent reporter with constructed test descriptors. Synthetic fixtures are never called original native screenshots.

## Verified findings and known limitation

- Existing original ambient regimes select **seven** of the eight non-storm genera; cirrostratus was absent from the natural ambient table. The OFF-by-default S489 experimental branch selects rare cirrostratus and gives all eight natural choices. Severe Ns/Cb continue with persistent regional storm/frontal authority, including existing high-ice cirrostratus precursor selection.
- The original generator's world-lattice hash varies cloud occupancy, owner identity, dimensions, structural genomes and shape per cell. The primary ambient regime still selects **one prevailing family** at a time, with localized staggered changeovers. S489 does NOT claim multi-family ambient populations are visually solved; follow with meteorological multi-deck research and pixel QA before changing that architecture.
- The optional audit is *not* framebuffer proof. S488's Yellow/Crystal source-density-vs-proxy native screenshots remain separate historical artifacts, and neither S488 nor S489 is visually approved.

## Source tests and native limits

Run `research/test_s489_cloud_population_intent.lua` under actual Gen1Recomp 0.3.20 bundled LuaJIT 2.1 with the repository root as argument. Native LuaJIT script parses and exact archive CRC are checked separately. No S489 new full Yellow/Crystal game screenshot or physical-GPU performance pass is claimed until performed. Native visual QA must use both games with matching **live** Advanced/GBA redpp palette, disposable saves, original Battle Art 1.11.0/Gen2 2.1.2, original FPV/upward/35°/side/down views, several persistent cloud owners, diverse weather coverage and separate storm Field8 cases.

## Research references (accessed 2026-11-02)

- WMO International Cloud Atlas, genera and vertical level differences: https://cloudatlas.wmo.int/en/definitions-of-clouds.html ; https://cloudatlas.wmo.int/en/clouds-definitions.html
- WMO OSCAR cloud cover: https://space.oscar.wmo.int/variables/view/cloud_cover — projected cloud coverage across multiple levels must not be equated with one owner's 3D density-mask pixels.
- NOAA JetStream ten basic clouds: https://www.noaa.gov/jetstream/clouds/ten-basic-clouds
- NVIDIA GPU Gems 39 volume rendering: https://developer.nvidia.com/gpugems/gpugems/part-vi-beyond-triangles/chapter-39-volume-rendering-techniques
- Actual preserved S488 `CloudArchitecture.lua`, `WeatherDirector.lua`, `CinematicAtmos.lua`, `CloudShapeGenome.lua`, `CloudVolumeGenerator414.lua` and source QA result in this archive.

**Default state unchanged.** Every S489 switch OFF, S487/S488 GPU diagnostics OFF by default, public 8.5.6 untouched, no game ROM/saves/runtime packed in source ZIP.
