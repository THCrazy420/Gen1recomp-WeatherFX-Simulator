# S152B — remove detached rain ellipse ONLY from lower 3D condensate

S151 material-isolation runs 12/12 Yellow and Crystal proved the detached gray belly belongs to the lower Ns liquid, not original VDB Cb. S151 optical quadrature did not solve visual anatomy. S152A world-anchored lower Y contour narrowed the belly but did not connect it convincingly. In exact source, `rainyBody` is an independent very broad ellipse separate from core↔rain bridge (`rainCoord` radius 0.43/0.40 of storm footprint). This is the direct geometry hypothesis for the remaining disk.

S152B off-by-default replaces the **lower condensate carrier ONLY** with connected root/feeder/bridge material. Neither upper VDB, its source files, anvil, rain footprints, StormCells, weather modes, camera, light, ray marching or atmospheric transparency are modified. **Critical veto:** if removing lower rainyBody leaves actual rain falling outside its parent VDB/low cloud canopy, or creates a narrow tube, disjoint islands or dry hole, REJECT. No claim of genuine storm continuous evolution; native static captures are limited.

Opt in `_S149MaterialTrial=2; _S150AnatomyTrial=true; _S152BasalContour=true; _S152RootRainBridge=true`. All default disabled. S152A remains testable with bridge OFF.
