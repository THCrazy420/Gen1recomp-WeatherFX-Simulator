# S267 / dev.162 — PRIVATE native-acceptance research, not artistic approval

## Observed original-native regression / user veto
S266 Yellow/Crystal true native game captures show large smooth washed out haze rather than a recognizable rain/snow curtain, and the rainy Front does not read as convective storm towers. The images prove *drawing*, not distant-precip visibility or AAA shape. The prior S231/S240/S247/S248/S254/S257 experiments document unsuccessful uniform attenuation, oversmoothed lower faces, and atlas registration failures; none should be repeated by changing global RGB/opacity or replacing source VDBs.

## Reference-derived physical grammar
- WMO International Cloud Atlas Cumulonimbus: huge irregular towers, anvil/striated upper portion, ragged low pannus, distinct showers and virga, vertical organization (https://cloudatlas.wmo.int/en/cumulonimbus-cb.html).
- WMO Cb capillatus incus: glaciated fibrous top and precip shafts (https://cloudatlas.wmo.int/en/species-cumulonimbus-capillatus-cb-cap.html).
- Epic Volumetric Cloud: 3D density evaluated in view and sun radiance paths, shadowed heterogeneous optical depth and bound multi-scattering (https://dev.epicgames.com/documentation/unreal-engine/volumetric-cloud-component-in-unreal-engine).
- Guerrilla 2015 SIGGRAPH Nubis: macro-scale structure supplemented with high-frequency border *erosion*, not image-space sharpening or camera cards. Existing S231 research documents first-party 2017/2023 Nubis references.

## Two falsifiable code changes, isolated switches
1. Preserve StormCell owner and far-ray coordinates, but replace uniform haze at distance with *shape-resolved* depth-tested optical precip: narrow world-frame shafts, dry gaps, falling rain micro-filaments; snow with separate broader glint/grain structure. No near-camera relocation, no invented weather. Increase descriptor horizon only for the manual trial. A matched GPU A/B should reveal spatial nonuniformity when looking toward a real cell and geometry should occlude it.
2. In the genuine resident Front volume densityAt (shared by view and sunlight), use source-registered Cb core/feeder and low Ns deck coordinates to carve bounded 3D connected valleys, billowed turret/crown edges and ragged underfaces. Material *can only be removed*, never inflated by a global opacity boost. All ten source VDBs, world anchor, family cloud sources and original S244 geometry untouched. 24+/32 samples may be necessary to resolve relief; screen-space sharpening and uniform gray paint are vetoes.

## Prespecified veto / QA
Retain S260 and S244 protected ZIPs; new mode OFF default. Prohibit camera-locked textures, depth spill on buildings, flat rectangles, repeating scallop stamps, charcoal/fog walls, sudden near/far jumps, storm-source ID discontinuities, loss of snow/blizzard distinctness or unacceptable GPU time. Test actual LÖVE shader compilation and full original host Yellow/Crystal with identical seeded camera and weather A/B/restore. Separate native *renderer execution* from artistic and performance acceptance. Need continuous 4,000→20→4,000 source-distance footage and 360°/35°/FPV comparisons before visual promotion.
