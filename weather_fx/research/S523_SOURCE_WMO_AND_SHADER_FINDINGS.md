# S523 research — original-member XZ confidence and true 3D support

Official WMO 2017 Cloud Atlas: https://cloudatlas.wmo.int/explanatory-remarks-stratocumulus.html — Stratocumulus elements form lines/groups, undulations; usually continuous with occasional gaps; undersurface of a continuous layer is often uneven with relief.

WMO definition: https://cloudatlas.wmo.int/definition-stratocumulus-sc.html — patch, layer, masses, rolls; no general rule that all Sc have mammatus or that all should be deep sculpted.

LES observational cross-check: https://acp.copernicus.org/articles/22/1159/2022/index.html — cloud liquid-water occupancy and cloud-base heights have independent spatial variation; continuous cloudy layer can coexist with shallow cumulus beneath. Not a mandate to fake complete cloud coverage.

S522 source forensic finding: lib/ScSourceAtlasS516.lua calculates original-member lower/upper height via real descriptors but S137/243 original mode-5 density is a broad family-wide world procedural field. The old R/G member atlas does not encode XZ proximity to member centres, allowing a dense synthetic slab unrelated to individual member support. S523 encodes that member support in spare B channel. It is an experimental *sample-coordinate modulation* of already-existing density, NOT an extra cloud or opacity floor. The broad procedural region carrier remains the default, with conservative 10% local alignment even in sparse areas. The same XZ B is evaluated in the eye/sun scalar path. Without source/member-centre correlation and native multi-angle improvement, there is no art approval.

Safety tests: strict default OFF, other genera and fronts fail closed; B quantized and included in bounded GPU-upload cache comparisons, scene ownership same, xz no view/time coupling, vertical fade before box faces; no new GPU textures/samples and only previously vacant `rgba8` B channel.
