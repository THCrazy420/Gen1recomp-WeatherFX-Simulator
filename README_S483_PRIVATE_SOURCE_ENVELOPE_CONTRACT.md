# Weather FX 8.5.7 / S483 — generated cloud source envelope + renderer-ownership evidence (PRIVATE)

S482 is the protected immediate rollback. S481 remains the full prior baseline, S476 the preferred appearance reference, S471/S464 protected earlier, and public 8.5.6 unchanged. This is SOURCE-VERIFIED / VISUALLY UNAPPROVED. All new features OFF by default.

## Research before the change

- NVIDIA GPU Gems, Ch. 39, Volume Rendering Techniques: sampled 3D voxel volumes lose high-frequency detail, and low-res arrays must not be mistaken for true continuous cloud geometry: https://developer.nvidia.com/gpugems/gpugems/part-vi-beyond-triangles/chapter-39-volume-rendering-techniques
- Guerrilla Nubis cubed (2023): dense voxel cloud systems require bounded source/geometry and ray/light acceleration instead of simply increasing brightness: https://www.guerrilla-games.com/read/nubis-cubed
- Epic Unreal Volumetric Cloud component: rendering integrates actual volume density with expensive eye/light paths and approximate multiple scattering; source-only evidence is not a visual pass: https://dev.epicgames.com/documentation/unreal-engine/volumetric-cloud-component-in-unreal-engine
- WMO cloud genera: physical anatomy differs fundamentally for high cirrus, decks, convective towers and rain-bearing shields: https://cloudatlas.wmo.int/en/clouds-genera.html

## S483 actual code

- New opt-in, read-only `lib/CloudVolumeEnvelope483.lua` observes the source density samples that `CloudVolumeGenerator414.makeSlice()` was ALREADY packing, for both A/B ages, across ALL TEN genera. Records actual occupied x/y/z sample extrema, optical mass, vertical layers, horizontal columns, two-cell boundary margin, and six true 1-cell physical face contacts. No density, source ownership, source clock, weather state or VDB bytes change.
- Adds `CloudVolumeGenerator414._S483SourceEnvelopeAuditTrial=false` (OFF). When opted in with existing S415, a distinct diagnostic *cache revision* rebuilds the same original material with the observer; the original owner key and recipe hash do not change. `inspectSourceEnvelope(entry,center,extent)` returns source-world bounds padded by one grid-centre spacing for linear filtering and strict completeness/identity checks.
- Adds `CinematicAtmos._S483SourceEnvelopeAuditTrial=false` (OFF) and `_S483SourceEnvelopeReport()`. Only the existing ACKed S415 original ambient 3D volume can submit source provenance. Explicitly distinguishes CPU-generated material, GPU texture pair residency, successful texture uniform acknowledgement, successfully submitted mesh draw, and actual native pixels (always **false**). The per-frame report is reset and never leaks old owners. It neither enables S415 nor changes Ns/Cb regional Field8 rendering.
- Existing S482 optional exact world-ray slab correction remains separately OFF. No new shader density, mesh, 2D billboard, color, optical multiplier, front simulator or cloud family is added.

## Verified original source measurements

Production 128 x 96 x 24 R16F source per age, ten WMO genera, two ages: 5,898,240 original LuaJIT source samples. Cirrus only 630 / 294,912 occupied voxels above the inherited 0.035 qualification threshold and three of 24 vertical layers; 432/12,288 occupied horizontal columns. Cumulus and cumulonimbus have material within 2 voxel cells of source bounds, but **ZERO true one-voxel FACE CONTACTS** in this particular test: no justifiable claim of confirmed hard texture face clipping. Ambient Ns/Cb source previews are NOT actual Field8 storm-cell tests.

## QA limits and next work

- 631 deterministic pure-source regression checks across ten genera: S483 source output equals ORIGINAL verified S482 R16F slice bytes exactly at default source settings, both ages. CPU material completeness, world box, missing GPU texture, bad identity and invalid extents tested.
- Full 128 x 96 x 24 by 10 genera x 2 ages source audit passes, original code and original bundled LuaJIT. No high-frequency source prefilter promoted: three trial filters reduced horizontal coverage / peak density.
- S483 native visual A/B/A remains PENDING. Earlier S482 source reached Yellow game FPV with live `redpp`, but rendered no completed sky due ~4GiB software renderer OOM. These new S483 code files have NOT been visually approved in Yellow or Crystal, and source audit cannot substitute for actual GPU/cloud pixel QA.
- Next: use source envelopes to compare real S415 texture/source AABBs and S417 lifecycle remaps against the world-owner-specific actual drawn pixel evidence (Yellow and Crystal `redpp`). Independently test storm Field8 Ns/Cb, cirrus spatial connected fibers preserving S476 volume, and conservative memory pressure reduction. Never enable flags by default or promote public 8.5.6.
