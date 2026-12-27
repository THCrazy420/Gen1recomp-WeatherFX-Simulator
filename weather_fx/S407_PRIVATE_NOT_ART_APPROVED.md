# Weather FX S407 / 8.5.7-dev.282 — source-registered lighting research

Parent: exact S405 8.5.7-dev.280 (1,333 matched member hashes), not either incompatible S406 fork.

New eight RGBA16F Field-8 solar optical-column volumes are derived from the
original immutable S405b R16F 3D density frames. The live shader already uses
wxS288RegisteredUVW for both density and light; S407 now gates binding on
same Field-8 physical StormCell owner, S402 physical footprint option exactly 1,
S404 source priority, ordered source material, matching profile and A/B animation
frames. The unchanged S404 per-draw matchLight guard checks them at the actual
submission. Missing/invalid light falls back to legacy two-live-probe shading.

**No geometry or rain-shield changes. NO AAA visual acceptance. PRIVATE OFF.**
The previous S406 valley-sculpt and shield material forks are preserved separately;
this isolated pass neither merges nor overwrites them. Hardware performance and
natural storm lifecycle still require qualification.
