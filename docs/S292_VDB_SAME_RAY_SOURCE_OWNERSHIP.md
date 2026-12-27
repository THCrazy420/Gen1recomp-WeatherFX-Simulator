# S292 / 8.5.7-dev.182 -- Material ownership + nonrectangular atlas boundary

The S290 original-source-conditioned 23 unique animated 3D atlas frames and
S291 source-world transform/ray interval stay intact. S292 adds an independent
OFF-by-default private toggle `_S292SourceOwnedMediumTrial`. Only the true
source-owned Cb/Fronts ray path can engage it. A smooth finite-UVW termination
corrects the physically artificial rectangular edge of an atlas that still
contains positive source material at its outer boundary; the originals remain
byte-identical. In the combined Ns + Cb view march, the registered SAME-XYZ Cb
sample owns local condensate when a prior procedural Ns sheet claims the same
material twice. The shield remains on the distant front, outside the actual 3D
Cb core, and ordinary Nimbostratus, 2D, 3D, sky and precipitation are unchanged.
Ns/Cb optical transport uses correct per-bin order when physical sample depths
differ; it retains the pre-existing homogeneous medium solution when both are
co-located. This is a mechanistic dual-material renderer experiment, not a
post-processing brightness filter. It spends one additional original VDB
sample in the finite overlapping Ns/Cb region. GPU perf not yet approved.

Visual veto: any missing rain shield, hard rectangles, source slipping when
rotating, time discontinuity, visibly worse skyline, or scene overdarkening.
Nothing is default/public until original host Yellow+Crystal user signoff.
