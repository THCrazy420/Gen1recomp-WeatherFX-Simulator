# S260 — 8.5.7-dev.157 / private support-only fix

Base: byte-preserved S258 full source (S259 celled cloud-art experiment rejected; its archives/QA kept separately, NOT inherited). 8.5.6 public and S244 visual comparator untouched.

Root cause: optional non-S16 shader was missing the uniform declaration `s243FamilyFinishMode`, although the material stage referenced it. Prior S251 provenance reported this failure and fresh S259 native isolated compilation reproduces it. S260 moves only the declaration out of `WX_S16_SOURCE_VOLUME`; native and fallback shaders now share a valid uniform, and no family density/ray/lighting computation, textures, volume ownership, weather setting or image is changed. This is a GPU compatibility engineering fix, NOT new cloud artwork.

Native LÖVE 11.5 compile of BOTH paths plus inherited 29 graphics-state checks required before any WIP progress claim. Optional fallback path requires no new app permissions. Confirm native gameplay Yellow/Crystal before calling it game qualified. Guard all old rejected art flags OFF. Preserve full S259 negative evidence and prior S258 original.
