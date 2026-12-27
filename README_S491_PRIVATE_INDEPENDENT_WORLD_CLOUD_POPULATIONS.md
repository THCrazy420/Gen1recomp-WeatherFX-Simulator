# Weather FX S491 private cloud population research

**NOT VISUALLY APPROVED, NOT PUBLIC. S490 is protected rollback.**

## Finding
S490 derived all optional low/mid/high secondary cloud descriptors from *already occupied primary layer candidates*. This made secondary cloud amount/placement causally dependent on an unrelated lower cloud's presence. A genuine layered atmosphere may show cirrus through a lower-level cloud gap.

## Research before the change
- World Meteorological Organization: different cloud levels and deep-convective exceptions: https://cloudatlas.wmo.int/en/clouds-definitions.html
- WMO total and partial cloud amounts: sum of layers can exceed observed total because of overlap: https://cloudatlas.wmo.int/en/total-cloud-cover-and-cloud-amount.html
- Environment Canada MANOBS cloud reports distinguish partial cloud layers and total coverage: https://www.canada.ca/en/environment-climate-change/services/weather-manuals-documentation/manobs-surface-observations.html
- Guerrilla Nubis³: persistent voxel sources, bounded workloads: https://www.guerrilla-games.com/read/nubis-cubed
- Inspected original S490 CloudArchitecture, CloudCohortPlan490, CloudIntentAudit489 and the actual CinematicAtmos world-cell admission and descriptor morph code.

## Opt-in scope
Set BOTH `CloudArchitecture._S490MixedAmbientCohortsTrial=true` and `CinematicAtmos._S491IndependentCohortPopulationTrial=true` in a disposable private QA instance. Default both false.
- Reuse the exact world-centred lattice, wind displacement, persistent IDs, meteorological regime and original family-specific morph renderer. No new cloud world/clock/manager.
- An independently hashed, role- and regime-seed-specific cloud presence gate decides each altitude deck's world occupancy from director-approved partial amount. The same cell may be clear at low altitude but cloud-bearing at high altitude.
- World-admitted but primary-unoccupied cells become LATENT TEMPLATES only; they are not drawn as low/primary clouds. Optional secondary descriptors consume those templates and use original geometry, lifetime and world wind.
- Cloud amount controls selected cell count, not twice-multiplied faint opacity. The independent cloud source receives a conservative density-based alpha; this remains experimental artwork.
- New read-only `_S491CohortWorldReceiptPeek()` distinguishes director plan, world sampled cells, latent donors and actual secondary descriptors; none claims visible pixels.
- Storm-owned nimbostratus and cumulonimbus, ordinary default clouds, 2D/3D presets and S476 preferred baseline unchanged.

## Required QA before promotion
Source: the actual LuaJIT 347-source syntax suite, original S489/S490 scenario regressions, new S491 independent-cell/replay/clear/storm/role tests. Native: Gen1Recomp 0.3.20 Yellow and Crystal with redpp; first render isolated high clouds while primary empty, then native A/B/A same world owner/pose/time multi-angle, S476 comparator. Hardware 24/32/128 ray performance, full ten-family storm/ambient multi-formation sign-off OPEN.
