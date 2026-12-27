# S172 / dev.84 Field8 material/illumination consistency — PRIVATE RESEARCH GATE

## Root cause and evidence
The archived S171 trial's scalar volume is a MAX union of `wet` source-rooted heads and `ice` anvil geometry. `wxS168SourceRootRho` samples the final composite for camera extinction, but the existing S164 opt-in same-density light probe is otherwise OFF in the S171 native geometry driver: the fallback probes `wxS105SourceRho` from the *older S94 volume*. Therefore a dark or bright region may be shaded by absent or unrelated source material. S171's ice/wet contribution is also discarded at atlas generation time; a normalized Y coordinate alone cannot identify overlapping ice.

References: Weather FX S171-R1 AAA research (Guerrilla Nubis Evolved/Cubed for material-aware world density and light; Epic volumetric cloud self shadow); WMO Cb capillatus/incus. See saved Library research. This experiment reuses the original owner and original source frames, not AAA proprietary code.

## Falsifiable hypothesis
For the same S171 shape, a compact 56×56×60 half-float 3D ice-fraction field, sampled with the *exact same* native XYZ and S169 inverse warp as the composite density, enables source material-aware cloud scattering without changing any cloud extents, accumulated alpha, sun direction, scene exposure, Ns path, or storm identity. First compare S171 vs S172 with existing S164 OFF on both for phase-only response. Then separately enable `_S172CarrierLightTrial` to test a cheaper source-carrier sun probe, identical 3D StormCell XYZ and S169 warp but without per-tap costly original VDB frame interpolation. Existing S164 exact sunlight can be enabled as an expensive, independently isolated control; *do not* turn it on automatically. The ice signal is used in shading only when S172 is enabled.

## Scope and veto
- New R16F low-res ice-fraction asset from separately computed S171 `wet` and `ice`; no changes to combined S171 3D density, original 71 animated VDB derivatives, source field IDs, public 8.5.6, host or Battle Art.
- Lazy volume with automatic fallback. New phase shader uniform, GLSL core material branch, no extra view ray steps; default exactly OFF. Source-coordinate reuse for sun and camera density.
- Controlled Yellow/Crystal native matched 13-stage S171+S164 vs S171+S164+S172 phase and stagewise world ownership. Compare real side/up/near, fixed XYZ yaw. Check shader compile, no texture errors, archive and syntax regression, original hash and source/installable parity.
- VETO if broken shader, changed alpha/silhouette/brightness outside glaciated regions, FPS regression without justification, phase texture unexpectedly missing, camera-relative movement, excessive washed-out ice, or any smaller than measurable visual gain. If it does not visually improve, keep the trial private and do not call it AAA approved.

## Initial native performance veto/iteration
A first Yellow S172 candidate auto-enabled S164 EXACT camera-source sun shadows for every S172 phase trial; at least first three stages captured and new phase loader bound without shader error, but the original 13-stage script was not completed within a 150s run. By comparison S171 S164-OFF historical reported 42.94s scene time across 13 stages. This is a real slowdown warning, not a controlled FPS measurement. The implicit S164 enable was removed before the final S172 trial. We retain separate `S164` expensive controls, and a much cheaper S171-carrier shadow proxy that can be benchmarked independently. Do not claim exact full-density self-shadow or performance approval.
