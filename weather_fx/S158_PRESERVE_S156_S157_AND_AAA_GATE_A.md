# S158 — AAA Gate A private source-registration QA

This is a code-instrumented PRIVATE diagnostics branch based on the exact S156/dev71 source. S156 is the protected engineering checkpoint and S157 the protected, authoritative 36-item AAA research roadmap. Never modify either archive. Public 8.5.6 and engineering rollback S145A/dev58 unchanged.

`CinematicAtmos._S158VolumeContractProbe` OFF by default; only qualified existing Field8 StormCell with the full S156 experimental gate may trigger it. `StormVolumeContract` never generates weather or cloud geometry. It reports source dimensions and vertical remap factor from actual shader-bound height uniforms. Its source-natural-height value assumes isotropic voxel pitch and is an aspect-derived diagnostic, **NOT** a certified meteorological world height.

References: Guerrilla Nubis³ https://www.guerrilla-games.com/read/nubis-cubed (3D source authoring, SDF stepping, lighting acceleration); Guerrilla Nubis https://www.guerrilla-games.com/read/nubis-authoring-real-time-volumetric-cloudscapes-with-the-decima-engine (authoring/animated transitions); Epic https://dev.epicgames.com/documentation/unreal-engine/volumetric-clouds?application_version=4.27 (conservative density and tracing); EA Frostbite via https://blog.selfshadow.com/publications/s2016-shading-course/ (physical sky and lighting integration).

This step does not yet solve the poor Cb appearance. First fix must use the S158 atlas and true world-space same-XYZ source-informed anatomy; native matched Yellow/Crystal A/B visual veto still required.
