# Weather FX S538: connected cloud banks instead of spherical blobs

**PRIVATE / ART NO-GO / ALL NEW TRIALS OFF BY DEFAULT.** `8.5.7-dev.408`.
The exact S537 source is the protected rollback. Public 8.5.6, unrelated mods,
user original VDB masters and original Yellow/Crystal QA remain untouched.

## Source findings
S537's Stratocumulus underside uses `max(continuousBank, 8 ellipsoidal lobes)`;
this makes deeper but visibly ball-like formations. The new S538 generator does
not create any ellipsoidal additions. It uses the same immutable source owner's
shear, lobe metadata and moisture to form unequal wind-aligned 3-D folds inside
one connected cloud bank. 3-D coherent erosion is limited to exposed edges and
lower thin material. The old per-owner superellipse footprint is replaced with
a wind-stretched, noise-carved sheet footprint and feathered boundary. This
addresses isolated oval cloud islands without changing persistent owner IDs,
although full cross-owner front coverage still needs validation. No 2-D cards, world-ID replacement, opacity/lighting gain,
fixed cloud templates or camera-relative geometry.

`CloudVolumeGenerator414._S538ShearedStratocumulusDeckTrial=false` controls the
experiment; it requires `_S531AllGenusSourceAnatomyTrial=true` and only applies
to generated Stratocumulus. S537 remains available when S538 is OFF. The S532
old-ready/new-ready GPU-pair handoff retains source continuity. Sun, Moon,
atmospheric sky illumination, cloud Beer transmittance and shadow code remain
unchanged. This pass is source geometry, not a claim of accurate radiation.

## Qualification warnings
The 24 altitude-slice R16F source and low 12-ray software renderer can suppress
fine detail. The original source-to-pixel optical transfer may still be
underweighting the authored material. Source tests confirm conservation and
no blob union but do not establish final artistic quality. Do not enable by
default or promote without genuine native Yellow/Crystal multi-view art review,
severe weather/front lifecycle, and hardware high-ray performance tests.
