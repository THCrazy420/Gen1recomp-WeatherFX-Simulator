# S150 E1 — new 3D liquid cloud layout, off by default

This is an isolated research-only Field 8 anatomy experiment. `CinematicAtmos._S149MaterialTrial=2` and `_S150AnatomyTrial=true` are BOTH necessary; the real live StormCell, source VDB, S94 core and 3D Fronts validity gates must also pass. Disabled, the underlying S149 shader code is unchanged. No host/Battle Art changes.

`wxS150CloudLiquid(wp)` creates finite-thickness connected updraft-root / precipitation-sector liquid material using physical StormCell root, feeder geometry and rainfall position. It does NOT multiply inherited Ns density. Three world-coordinate planes shape the contours; original Field 8 VDB remains the independent upper convective source. An overlapping core-source test prevents double-counting on the Ns view sample. Lighting remains unchanged. This is an exploratory geometry *hypothesis*, not visually accepted. No blanket opacity/contrast gain, screen space cloud, independent storm ID or rain simulation.

Reject if cloud appears as tubes/holes/sheet, detached root or rain footprint, VDB invisible, invalid QAs, mode leakage or material speed regression. See S150 handoff for tests.

## S150B correction
S150A native Yellow outside-FPV showed a razor-flat detached lower disk. S150B mathematically gates the condensate to vanish BEFORE the inherited ray-tracer lower/upper Y clipping planes; includes existing S88 feeder so wet cloud connects feeder→core→actual rain coordinate. No direct-light changes, no density/opacity gain. The corrected candidate still requires genuine Yellow/Crystal visual and performance acceptance. S150A exact modified source is sealed as rejected in the handoff.
