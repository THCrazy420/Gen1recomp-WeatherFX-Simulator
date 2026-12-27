# Weather FX S528 — same-fragment stage attribution / original native evidence

**PRIVATE / OFF BY DEFAULT / ART NO-GO.** Source version `8.5.7-dev.398-s528-sc-matched-stages-private`. No public 8.5.7 promotion. This is a diagnostic-only advancement of S527, not a cloud-shape approval.

## What S528 fixes in the research method

S527 used stage 1→4 in sequential frames; camera ray phase and source weather evolved, so differences between frames could not be assigned precisely to shader filters. S528 adds a third `vec3` output to the original densityAt function for the existing view samples. Each pixel computes, within **one GPU fragment / one weather instant**: R (S524 member-max over parent before S519), G (after S519 member surface envelope), B (after S243 family finish). The 2-output wrapper remains for the original sun/shadow/storm calls. S509's occupied-base filter is OFF/vetoed with the S516 member atlas and is intentionally omitted as a redundant comparison. Alpha is forced to 1 in diagnostic-only output. RGB uses `1-exp(-max(0,stage_sum)*volumeOpacity*.46)` so channels are comparable but **not physical integrated opacity fractions**. No new texture, cloud body or ray steps.

## New dual-game QA — 2026-11-08

- Original host Gen1Recomp 0.3.20, Yellow Battle Art Fork 1.11.0 / Crystal Battle Art Gen2 2.1.2. Both Advanced/GBA `redpp`, 12-ray software LLVMpipe, protected Fly saves copied into disposable profiles. Same original multi-member world-owned Sc system, approximately 76-77 members across four source regions.
- **Yellow: 7/7 original native 640x480 screenshots, 7/7 checkpoints, exit code 0; Crystal: 7/7 / 7/7 / exit code 0.** No reported final shader-send failures. The native shader S517 mode=2 selected the unchanged S516 atlas (correct); mode=1 initially refused it by design. An earlier failed run had saved Weather FX disabled in the disposable Yellow options; it was re-enabled there only. These failed setup attempts are not native passes.
- Source **422/422 LuaJIT files syntax-checked** on original bundled LuaJIT and **240,000** focused mathematical assertions passed. Source-only tests are not a substitute for native QA. S527 fully protected.
- The original weather source was advanced **225 simulated seconds**, not 225 naturally elapsed real seconds. Native 12-ray LLVMpipe cannot qualify 24/32/128-ray hardware, Android, Windows, long-duration storms or all ten WMO families. Known Mesa cold shader compile memory risk remains.

## Original-screenbuffer matched-channel observations

For explicit **sky-only rectangular regions** (recorded per camera in `S528_SKY_ONLY_MATCHED_ROI_MEASUREMENTS.json`), within each **single** matched diagnostic image, the ratio of green-channel sum (post-S519) to red-channel sum (pre-S519) was:

| Direction | Yellow G/R | Crystal G/R |
|---|---:|---:|
| North | 0.998075 | 0.998658 |
| East | 0.997861 | 0.998732 |
| South | 0.995973 | 0.996993 |
| West | 0.999799 | 1.000000 |
| Up | 0.997971 | 1.000000 |

The blue-channel sum (post-S243) divided by green (post-S519) spans ~1.002–1.051 in Yellow, and ~1.003–1.094 in Crystal, with some near-zero / low-signal cases. These are **display-coded 8-bit RGB ratios** with rounding, gamma and sky-region sampling effects; they are NOT physical density ratios or direct percentage attenuation. As R/G themselves are often only 1–5 code levels per sky pixel, small differences demand caution. Initial full-scene ROIs contaminated by Crystal buildings were rejected; use the corrected sky-only ROI JSON. No physical source fraction or release-art acceptance claimed.

The matched measurements suggest that S519's envelope is not where most member visibility is being lost in these tested views. S524's initial `max(parent,member)` is often nearly zero because the procedural background already dominates; the family finish modulates that small contribution. Next target should be a source-verified, physically connected lower wet-cell volume that has genuine optical influence without globally raising the flat deck, re-checking against protected S506 visuals. Probe and cloud-shape changes must remain separately gated.

## Art status / outstanding work

Yellow continues to show a sheet-like Sc underside; Crystal still has excessive blue holes in some views. No new attractive cloud artwork is claimed. S528 remains OFF default and ART NO-GO. Public 8.5.6, S527 rollback, S506/S476 art references, entire S509→S528 recovery chain and unique QA all must be preserved. No protected backup may be deleted to make room.
