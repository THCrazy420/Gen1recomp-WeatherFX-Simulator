# Weather FX S498 — WMO three-family structural trial (PRIVATE, visually unapproved)

Version: `8.5.7-dev.368-s498-three-family-physical-morphology-private`
Parent: original S497 / dev.367 full editable installer. Public 8.5.6 untouched.

## Design / why this is not a blanket cloud shape preset

S498 modifies **three** families, leaving seven others numerically identical. Source structures remain seeded from persistent world cloud identities, with no camera, screen, clock, per-frame RNG or player-following inputs. Each family has a continuous phenotype, not a finite menu of recognizable template shapes. It reuses all original genuine 3D voxel/ray-marched shaders and cloud owners; no flat cards.

- **Cirrocumulus:** remaps the 19 inherited world-owned submasses into small, irregular, shear-connected grains with varied aspect, thickness, offsets and gaps. The existing native `s346IrregularIceClusterTrial` GLSL path is enabled only for Cc mode 7 when this pilot is ON, to break the round popcorn lattice; ordinary OFF is unchanged.
- **Altocumulus:** uneven mid-level rounded/partly connected puffs, a mix of broad shoulders and air-gorge openings. The already compiled source-owned `s365ScAcBillowReliefTrial` + `s371ScAcDepthGorgesTrial` paths are enabled only for Ac mode 6 during S498 ON. Tested fallback of `s257FamilyTopologyTrial` mode 2 was overly diffuse; it is not selected for final S498 pilot.
- **Altostratus:** irregular sheet-edge and underface remapping without turning the continuous veil into cumulus. Enables the already-compiled `s342LayerEdgeTopologyTrial` support only for As mode 1 while S498 ON. The source keeps its original translucent 3D sheet; no global alpha gain. Current sampled in-game views remain too weak to approve the outline aesthetically.

The extra driver feature is opt-in only: `CinematicAtmos._S498ThreeFamilyMorphologyTrial=false` on boot. The modified Lua selects already-existing GLSL paths, leaving the parent S497 shader source **byte-identical**. A first larger shader experiment was rejected after the original software GL process hit the 4 GB cgroup limit at shader compilation. This final trial avoids that increased GPU compile cost, but dedicated GPU/Android performance is still unmeasured.

## Existing suite and native evidence

- Original Gen1Recomp 0.3.20's bundled LuaJIT: all inherited Lua + S498 amendments parsed (361 original Lua; this package also includes an independent portable QA file).
- Old-vs-new S498 OFF: 17,100 exact numeric sample matches against S497 for 10 families × 90 persistent owner genomes × 19 slots.
- S498 ON: 90 distinctive sampled full structural signatures each of Cc/Ac/As; 5,130 selected puff samples changed; 11,970 non-targeted puff samples remained exactly equal; per-owner deterministic repeats passed. Original QA receipt records 46,170 source assertions.
- Genuine native Gen1Recomp 0.3.20, supplied Yellow/Crystal cartridges, Battle Art 1.11.0/2.1.2, private cloned Fly-enabled saves and **Advanced/GBA `redpp` palette in BOTH games**, 640x480 native screenshot callbacks. QA staged three genera intentionally; it does **not** demonstrate spontaneous Director selection, weather evolution, hardware 128-ray performance, or all ten genera visually approved.
- Original genuine B/A/restored screenshot capture grid for each genus / each game: one nearer original persistent cloud ID from ground, another farther ID from elevated eye; each mode repeats the same camera direction and owner ID. **No camera-attached clouds or invented pictures.** Corresponding logs and independent QA bundles are separate, never ship cartridge assets/saves.

### Honest visual findings

Cc closer view breaks uniform round-bead pattern; still too regular in distant texture. Ac remains too soft/diffuse in some scenes despite richer underlying depth. As generally appears as very low-contrast blue veiling in the current scenes, so the square-edge fix is **not visually proven**; must stage a well-occupied visible As edge before art approval.

## Research and qualification standards

- WMO International Cloud Atlas Cirrocumulus: https://cloudatlas.wmo.int/en/clouds-genera-cirrocumulus.html
- WMO Altocumulus: https://cloudatlas.wmo.int/en/clouds-genera-altocumulus.html
- WMO Altostratus: https://cloudatlas.wmo.int/en/clouds-genera-altostratus.html
- WMO genera overview: https://cloudatlas.wmo.int/en/principles-of-cloud-classification-genera.html

Follow-up: inspect multi-instance variation, elevations and distances for Cc, Ac, As using the genuine source-owner IDs and native camera, correct root cause of visible square As boundaries (possibly independent sheet opacity compositing), test natural cohort mixtures, shadowing, time evolution, and regional rain/snow physics. Do not mark AAA art as complete merely because diagnostic screenshots differ.

## Recovery safety

The exact **S497 full no-ROM installer** is the immediate rollback and must remain accessible and intact. S496/S495 and user's S476 preferred visual references remain protected. Do not touch public 8.5.6, game cartridges, cloned golden originals, unrelated mods, or existing stored native evidence. To disable all S498 trial changes in a source-only diagnosis, set the S498 flag false; all S497 default behavior is preserved.
