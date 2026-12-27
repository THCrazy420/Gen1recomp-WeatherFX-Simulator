# S271 / 8.5.7-dev.165: PRIVATE OFF-BY-DEFAULT

## Direct follow-up to actual S270 native evidence
Yellow S270 shows rain stripes at 2200/4400 but they repeat like barcode; snow light remains weak. Crystal distant frontal views are heavily occluded by Olivine buildings. Preserve original S267/S269 cloud features (feedback: clouds better), VDB originals, S267/S269/S270 shader and full StormCells authority unchanged. Do not promote visually until confirmed.

## Hypothesis
S270 corrected optical coefficient location (Beer–Lambert) yet S269 rain band sinusoid frequency made uniform columns. S271 uses source-seeded irregular mesoscale wet-cell width, intensity, longitudinal breaks and animated physically tilted fine filaments. Snow receives its own diffuse broad wind-driven bands, irregular sparse snow flakes and source-limited stronger scattering/extinction, still constrained to 3D owner footprint and cloud dock rather than full-screen white fog. No camera-local precipitation.

## External rationale
Weber et al., A Multiscale Model for Rain Rendering in Real-Time (Computers & Graphics 2015) treats falling streaks and atmospheric attenuation consistently. Creus & Patow 2013 treat rain spatial distribution as a world weather footprint. NWS Spotter Guide documents detached and ground-reaching shafts; https://www.weather.gov/spotterguide/downbursts. Reference/purpose details in S270_DISTANT_PRECIP_PHYSICAL_OPTICS_RESEARCH.md.

## Acceptance gates
Unobstructed actual native Yellow/Crystal Advanced palette source matched OFF/S269/S270/S271/RESTORE at 4400/2200/850/150/20 rain and snow (blizzard additionally). Distinguishable falling hydrometeors not repeated bars or pale fog; weather cone matched to cloud and real wet footprint, virga behavior, continuous approach/retreat. Real native shader compile/draw + performance records; no overdraw or camera anchoring; original/35°/FPV. Leave all art OFF until user confirmation. Toggle `_S271FarMorphologyTrial=false` by default; requires `_S266PrecipContinuityTrial=true` for QA. Public 8.5.6 and all protected versions unchanged.
