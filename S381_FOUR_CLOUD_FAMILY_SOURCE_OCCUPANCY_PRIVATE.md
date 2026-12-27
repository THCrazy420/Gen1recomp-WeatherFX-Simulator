# Weather FX 8.5.7-dev.264 — S378–S381 experimental passes (2026-10-26)

PRIVATE / NOT ART APPROVED. All four flags default **false**. Exact S377 rollback and all original 1,161 assets preserved. Shader and original 3D assets unchanged unless the individual flags are enabled.

- **S378 Ns:** source-density rain slab limiting upper-arc occupancy; physical low-top/storm-top constraints also apply to the view ray's actual shield interval. Replaces idea of increasing overall transmittance over the whole front. Requires S341 family separation.
- **S379 Cb:** the existing S373 attached 3D tower can only contribute material where the actual animated source VDB has occupied 3D matter, following yaw/shear/evolution; rejects the S377 broad diffuse phantom halo. Requires S373 & S377, valid native VDB, S341.
- **S380 Cc:** equal-frequency 3D tri-planar cloudlet grain (XY/YZ/ZX) at all 8/24/128-ray budgets to remove diagonal directional fine-line reconstruction at high ray counts. Requires S348/S354; no screen-space diffusion.
- **S381 Cs:** a three-dimensional, world-space coherent synoptic veil with continuous optical material bounded to the existing ice bank; no polygon-mask holes or inserted geometry. Requires S347/S355/S363/S370/S375.

Validations: native Yellow+Crystal source shader compilation, 8/24/128 with genuine independent framebuffer A/B, angles/distance/lighting and physical GPU still required. Software llvmpipe is not physical GPU FPS evidence. Regression should compare each flag isolated with identical parent switches, StormCell seed, time and camera; do not stack failed S372/S376 flags when evaluating S378.
