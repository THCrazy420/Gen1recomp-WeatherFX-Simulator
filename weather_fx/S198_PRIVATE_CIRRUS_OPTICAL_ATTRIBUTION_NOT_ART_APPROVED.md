# Weather FX S198 / 8.5.7-dev.100 — READ-ONLY OPTICAL ATTRIBUTION

This experimental checkpoint adds a camera-independent, OFF-by-default shader-stage optical debugger for the existing volumetric S182/S197 cirrus path. The shipped default has `_S198CirrusTraceMode=0` and all S195/S196/S197 morphology trials OFF. No opacity, morphology, weather owner, VDB, sky, or lighting constants change in this checkpoint. CPU ray-model findings and native captures are evidence only. Public 8.5.6 and protected S178 through S197 remain intact.

Modes (temporary private QA only): 0 normal; 1 ray/proxy bounds; 2 sampled density hit; 3 sampled density magnitude; 4 Beer optical-depth; 5 post-material alpha; 6 premultiplied/pre-blend shaded RGB. Compile with a native 3D-volume capable host, use temporary copied QA game profiles and never enable these diagnostics in a public installer.
