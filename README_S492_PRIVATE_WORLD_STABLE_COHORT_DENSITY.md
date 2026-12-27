# Weather FX S492 / 8.5.7-dev.362 — private, OFF-default world-cohort density repair

**Experimental source-only. No visual approval or public release.** Protected parent S491 and S490 remain independent exact recovery points; S476 preferred morphology comparator unchanged.

## Research conducted before editing

- WMO International Cloud Atlas [cloud amount / total cover](https://cloudatlas.wmo.int/en/total-cloud-cover-and-cloud-amount.html): layer-specific amounts differ from total cover; visible overlap prevents simple summation.
- WMO [genera and vertical levels](https://cloudatlas.wmo.int/en/clouds-definitions.html): high/middle/low atmospheric types are not interchangeable; Ns/Cb cross-level storm formation is not a fair-weather extra deck.
- Environment and Climate Change Canada [MANOBS sky condition](https://www.canada.ca/en/environment-climate-change/services/weather-manuals-documentation/manobs-surface-observations.html): report amount and base per layer, not one cloud clone with altered opacity.
- Guerrilla [Nubis, Evolved](https://www.guerrilla-games.com/read/nubis-evolved) and Epic [volumetric cloud rendering](https://dev.epicgames.com/documentation/unreal-engine/volumetric-cloud-component-in-unreal-engine): preserve volumetric weather authoring with finite rendering budgets, rather than fabricating many extra cards.
- Audited original **S491** `CloudArchitecture`, `CloudCohortPlan490`, `CloudCohortPresence491`, and actual `CinematicAtmos.buildCloudDescriptors()` emitted-secondary selection.

## Precise source problem

S491 has an independent, world-owned eligibility function that becomes denser monotonically with partial cloud amount. The renderer does not preserve that monotonicity: its *top-priority K* selection stops at eight descriptors for most families, twelve for cirrus. Newly eligible higher-priority cells can displace an existing physical cloud despite the Director asking for *more* clouds. It also saturates the visible selected count too early.

## S492 approach

**New opt-in `CinematicAtmos._S492MonotoneWorldCohortSelectionTrial=false`**. It requires S490 + S491 flags also enabled and is independent of any renderer scheme, camera and weather authority. Within each stable **world-space 3×3 lattice macro-cell**, the role/seed-specific deterministic selector chooses *one* potential descriptor cell; the existing S491 `weight()` then controls whether that world cell is admitted as the Director changes partial cloud amount. Because the spatial slot is fixed independently of that amount, increasing it never removes previously selected world owners. Crucially, the selection happens *before* constructing latent donors: it avoids needless extra secondary cloud work. Primary clouds, storm-owned Ns/Cb, all family morphology, shaders, global camera, public code paths, and the S476 comparator remain unchanged.

The high-water selected descriptor bound is the maximum number of 3×3 macro-cells intersecting the local world lattice, not an amount-dependent top K. All S492 population measurements are **world-owned descriptor/source membership**, not visible sky fractions, 3D source pixel coverage or performance sign-off. Live 24/32/128-ray Yellow/Crystal native A/B/A, stable game-camera cloud pixels, S476 comparator, geometry/FPS and storm shield signoff **remain required**.
