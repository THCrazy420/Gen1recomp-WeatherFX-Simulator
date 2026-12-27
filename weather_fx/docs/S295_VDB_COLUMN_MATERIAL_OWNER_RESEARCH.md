# S295 / 8.5.7-dev.185 — authored VDB columns actually own wet-root 3D material

**Research question:** Previous S293's source and wet-root same ray used genuine
3D positions, but the broad procedural wet root remained a sheet-like bank
not sufficiently related to irregular high-altitude VDB tower positions.
This is an original-asset-conditioned *material position* experiment, not
an opacity or lighting sweep. Mode1 renders the true VDB alone in the same
production Beer–Lambert path for causal baseline. Mode2 samples ORIGINAL 3D
source at three physically distinct heights in each parent's native StormCell
coordinates and allows same-owner rooted wet cloud only where actual source
column supports it. The same physical field and source owner supply the
sunlight probe. Mode0 OFF matches S294 exactly.

`CinematicAtmos._S295SourceAttachedWetRootMode=0` by default. The shader
uniform is forced to zero for any scene lacking the exact source-conditioned
Field2/6/8 StormCell owner and loaded S294 3D material. No user menu, no
save setting, no camera-local volume, no new source textures, no change to
precipitation particle ownership, weather transitions, or other cloud genera.

This conditional creates up to 3 extra source reads per wet-root view/light
sample and is NOT APPROVED for hardware performance. A narrower/empty cloud,
hard corners, loss of ground precipitation connection, floating/unlit top or
stutters are explicit rejection conditions. Original S282/8.5.6 rollback and
all ten source families remain protected. Show original native Yellow/Crystal
before/after screenshot buffers to establish an *art* judgment.
