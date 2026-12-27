# S412 private matched-light and zenith cache ownership fix

**Exact parent S411 8.5.7-dev.286, art NO-GO, experiment flags OFF.**

S408 already fixed S405b's global-state thrash, but the newly registered
S411 and S411b light profiles were not whitelisted as persistent light-source
owners. Unrelated cirrus or detached cumulonimbus draws caused full S322
S411 pair eviction and re-upload between physical StormCell draw passes,
repeating work and incurring render lag. This is real, seen in both native
Yellow and Crystal S411 source-matched light logs. S412 now retains the
correct S411 profile across those transient unrelated draws, with S322's
bounded four-volume LRU and existing source/light frame+owner audit unchanged.
Genuine opt-out, owner switch, changed physical S404 source or profile
transition still releases textures. S337 sky volume receives analogous
opt-out and physical source-switch cleanup (no per-other-draw eviction).
No 3D cloud shapes, optical equations, rays or sample motion changed.
No original VDB assets edited. The separate S406 forks remain unmerged.
All S411 flags and prior S410 canopy trials remain OFF by default.
Neither this nor S411 constitutes AAA artwork or physical 128-ray GPU QA.
