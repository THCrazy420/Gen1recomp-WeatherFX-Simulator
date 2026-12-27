# S401 physical StormCell source-scale experiment

Source parent S400 / 8.5.7-dev.275 protected. S401 / 8.5.7-dev.276.

S400 had a large but partially under-occupied ray AABB relative to its actual Cloud Source (verified genuine Yellow 0/1/2/3/4/6 G1 screenshots). Its source core is about 400 world units downwind of the StormCell descriptor center in the controlled test; old measured 1200m descriptor distance is not actual camera-to-cloud distance (~1600m). Do not substitute descriptor distance for image-distance QA.

New `_S401StormSourceFootprintTrial` has 0=OFF, 1=1.35x, 2=1.75x S392 world-space XZ source footprint. All animations, 3D density voxels, identity, altitude, velocity, precipitation simulation, public settings, asset art and normal mode unchanged. The CPU volume mesh and GLSL coarse prism expand alongside the same source footprint so the trial cannot silently clip the cloud. Trials are physics-informed but may expand beyond the rain ellipse; verify visually at near/mid/far and in both Yellow/Crystal before approval.

The existing source-matched light volume was originally baked at S400 pitch; do NOT enable that light A/B while this footprint is enlarged without rebuilding the physical sunlight paths. This is a geometry isolation pass with two-probe fallback lighting. All new flags remain OFF by default.
