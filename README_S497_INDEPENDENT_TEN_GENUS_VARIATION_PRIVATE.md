# Weather FX S497 — independent shape variation across all ten WMO cloud genera

**Private, experimental, OFF by default.** 8.5.7-dev.367-s497-independent-ten-genus-variation-private. This is an engineering checkpoint, NOT cloud-art, performance, storm-system or public-release approval.

## Core requirement
Every distinct, world-owned cloud should have a different, repeatable **family-appropriate** appearance. The ten genera continue to govern morphology; they are not ten single meshes and there is no limited prefab/cloud shape catalogue. Persistent identity and formation environment select independent continuous genome values, and cloud amount/front population remains solely Director-controlled. Clouds do not reseed when changing camera, map, LOD, cull status or frame order.

WMO physical references:
- https://cloudatlas.wmo.int/en/principles-of-cloud-classification-genera.html
- https://cloudatlas.wmo.int/en/principles-of-cloud-classification-varieties.html
- https://cloudatlas.wmo.int/en/identifying-clouds.html
- https://cloudatlas.wmo.int/en/clouds-appearance.html

## Diagnosed and fixed
The S413 `hunit(hash, salt)` produced each morphology parameter from the same affine stream shifted by the salt. This made several different trait axes closely correlated (up to |r|≈0.98 over 3,000 persistent-world owners), producing recognizable same-shape families despite distinct source IDs.

S497 adds the OFF-default flag `CloudFormationSystem413._S497IndependentGenusVariationTrial`. ON uses a two-round deterministic, exact-integer 31-bit cross-entropy mixer on the same immutable world owner key + genus + formation epoch and an axis-specific salt. No global RNG, frame-time randomness, textures or camera inputs. Separately samples continuous X/Z/Y aspect, silhouette relief, edge phase, branch twist, and weak opacity bias, bounded inside existing descriptor envelopes and genus logic. The same recipe factors modify the original S414 3D density generator's radii, **not just flat puff geometry**. GPU cache revisions distinguish ON/OFF source while world-cloud identity stays identical. No new clouds, fronts, weather authority or 2D replacement.

## S497 engineering QA
- Original Gen1Recomp 0.3.20 bundled LuaJIT parses 361/361 `.lua` files; existing S413/S416/S417/S489 source regressions passed.
- New source suite `research/test_s497_independent_ten_genus_variation.lua`: 411,345 assertions; 1,000 distinct quantitative phenotype signatures per genus, 10,000 total; max observed absolute axis correlation .0921 in sampled population; 100,000 remapped-puff samples; world/camera/cull determinism and exact OFF-mode S496 recipe compatibility; ten genus 3D sampled-density differences.
- Original-gen1-host Yellow and Crystal native sessions: redpp in both, 128 x 10 procedural variants per game executed in the actual runtime; 3 specialized true-volume programs active (6,4,10) on real Director-owned Cu + Ac clouds, 14 combined regions, fresh 480x360 native screenshots and guard stats; original ROM/BattleArt/RAM profiles excluded from evidence ZIP.

## Critical visual limitation and next work
In the actual S497 scene the live S495 three-program route may still **aggregate clouds by family** (S415 distinct-owner VDB path remains OFF by default). In the tested native modes, one family-root may cover multiple descriptors; S497's 10,000 source signatures and 3D sampler correctness DO NOT establish ten visually diverse individual GPU-opaque cloud identities in a full real sky. The captured scenes remain faint, and guard ON/OFF snapshots show only small time-dependent differences. Cloud shapes require more native multi-owner `S415` GPU volume residency tests, direct source-to-framepixel proof, 35-degree/FPV/high/low/azimuths, full ten genus sky captures and camera/seed-controlled S476 A/B comparisons before artwork may be approved. Connected Ns/Cb storms and 24/32/128 ray budget remain pending. DO NOT claim pixel approval or enable S497 by default.

## Protected chain
The full original **S496 ZIP** (SHA-256 `4e21610a5ab69dbc600a38e1f99b05dc48440b77f5f2883302581445192a9169`) remains the immediate source rollback; S495 and original S476 preferred reference protected in Library. Do not remove historical QA, any same-project archive unless byte-exact recovery is independently verified, or any other mod.
