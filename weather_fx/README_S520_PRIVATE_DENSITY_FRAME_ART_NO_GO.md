# Weather FX S520 private causal geometry experiment

Status: **PRIVATE, OFF BY DEFAULT, ART NO-GO**. Parent S519 remains protected.
Based on source and native QA of S519 S508 bound expansion in original Gen1Recomp Yellow and Crystal.

Problem: original mode-5 Sc `volumeExtent.y` sets BOTH the world ray-box interval
and normalized material density `q.y`. S508 expands the box but also stretches the
material; previous pixel differences cannot demonstrate that clipping original
condensate was the cause of the unnaturally level cloud underside.

S520 adds `ScDensityFrameS520.lua`, one guarded GLSL uniform, one renderer-local
record of pre-expansion density half-height, and one OFF-by-default toggle
`_S520ScFixedDensityFrameTrial = 0` (1=private A/B). This copies the *original*
mode-5 physical density half-height into the shared original body and source-height
warp while leaving the conservative S508 world ray-box expanded. Only ordinary
world-owned multi-member Sc with active S519 source-volume trial qualify; storms,
other nine WMO genera and ineligible owners receive a zero uniform.

S519 source remains the immediate rollback; the output installer is ROM-free.
Prove with original native both-game images, same Advanced/GBA redpp, and tests.
Do not promote a visual fix from source-side validation alone.

Research: WMO https://cloudatlas.wmo.int/explanatory-remarks-stratocumulus.html
The continuous stratocumulus base can be uneven with rolls/creases; no uniform
height perturbation or dramatic cavern effect is warranted.
