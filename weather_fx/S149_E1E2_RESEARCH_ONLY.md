# S149 E1/E2 canonical Field8 storm-material experiment — NEVER default

The full S148 checkpoint is unchanged outside a separate candidate copy. This
S149 modification is **PRIVATE/EXPERIMENTAL/NOT VISUALLY APPROVED**. No public,
rollback, host/Battle Art, save format, texture source, or settings file changed.

Hypothesis: the native Field8 source has low visible ownership in S148 because
it and S94 core use mismatched horizontal *and* vertical anchors while broad Ns
cloud water and StormCells precipitation use unrelated material support.

`StormCells.materialFrameInto` now publishes one persistent owner/basis/radius,
root vertical interval and maturity, with a CPU-only `materialSupportInto` oracle.
The S149 shader trial uses Field 8's real source without inventing voxels, maps
source XY to the existing S94 owner core and preserves the VDB X/Z aspect ratio
with one world pitch, then samples Ns liquid, original VDB and ice proxy in one
shared world-space ordered marcher. Trial 2 additionally conditions the already
existing genuinely volumetric Ns density with the SAME StormCell sectors that
publish local precipitation and assigns different cloud liquid/ice extinction
terms. Lighting/radiance equations and host renderer are not changed.

Off by default. Only a verified live StormCell whose id+cloudSeed matches a
Field8 3D Fronts descriptor can run either toggle. `CinematicAtmos._S149MaterialTrial`
values: nil/0 unchanged S148; 1 co-register native VDB XYZ and opt-in union;
2 plus shared wet/ice material conditioning. `_S149TraceMode=true` records material
liquid/precip/ice optical contributions, NOT aesthetic scores. The previous
S148 provenance and Y registration controls remain available when S149 is OFF.

Acceptance required before adoption: stable same-instant world and camera,
source ownership in genuine gameplay frames (not debug colors), no dry sky holes,
continuous connected cloud/rain root, improved native visual anatomy for Field8
in both Yellow and Crystal, unchanged mode isolation and cloud ID, verified rain
footprint/clear-slot, multi-front test and measured graphics timings. Unsupported
claim: this pass does NOT yet implement per-sample shared sun/ambient lighting,
long-running evolution or all ten cloud-family material migration.
