# Weather FX S408 / dev.283: matched source noon + sky investigation

**NOT art approved.** Exact parent: S407 / dev.282. S405b density still byte-identical to S405.

S407 verified real two-game source-registered directional sunlight but Yellow revealed
an over-darkened, dirty black tower cap. The S322 diagonally upward columns
were overestimating optical path length for the high noon sun. S408 adds eight
independent upward/vertical source optical-column textures from exact same S405b
frames, using the pre-existing S337, S338 and S339 physically coherent shader
paths, under an extra OFF-by-default S408 source-match gate.

The S337/R16F zenith texture has 24 vertical slices, two times reduced horizontal
sampling and the exact S405b source frame pair. The top layer measures zero
cloud density above; deep lobes have higher optical depth. For QA, enable S407
matched light plus S408 source zenith, S337 + S338 + S335 metric path and
optionally S339 skylight; evaluate morning/noon/evening separately. The live
S404 S405b binding and producer eligibility remain prerequisites.

This trial does NOT fix the broad nimbostratus shield, stacked source anatomy,
other nine cloud families, natural weather transport, or 128-ray GPU cost.
Neither this new trial nor S407/S405b trials are turned on by default.
