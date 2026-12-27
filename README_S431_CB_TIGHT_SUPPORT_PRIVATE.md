# Weather FX S431 · PRIVATE / NOT VISUALLY APPROVED

S430 source/native QA removed the duplicated regional rear-sky Ns layer. Its
S429 daughter storm towers still sampled the entire 4.35-radius source-space
AABB with only 3 sites: a midpoint can entirely miss a 1.0-radius stem.

S431 OFF-by-default `_S431ConvectiveSupportIntegratorTrial` evaluates the
UNCHANGED `wxS429OneCell` density in two conservative WORLD-SPACE supports:
root y in [0,.58], narrow crosswind/downwind +/-1.8 source radii; anvil y in
[.58,1], crosswind +/-2.45 radii, downwind [-2.40,+4.45] radii. They are
disjoint in height and both clipped per existing S108 ray segment before a
positive 3-site Gauss quadrature. Extinctions add in the same ordered
Beer-Lambert transport (never a duplicate layer). The source-registered
S426 sunlight/zenith density probes and original Field8 asset are unchanged.

Source/VDB/owner gating: requires exact S429 rooted Field8 owner, live S404
VDB, original S425 cell identity and S430 single-presentation trial. Per-draw
uniform 0 when ineligible. All trials remain OFF by default.

This may cost up to SIX density taps per daughter segment versus three in
S426; sparse conservative ray support rejects most off-axis tests. Hardware
128+ ray FPS/VRAM still must be measured. No claims of visual approval or
cloud detail improvement without genuine Yellow+Crystal A/B screens.
