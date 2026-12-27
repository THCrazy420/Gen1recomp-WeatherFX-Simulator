# Weather FX S281 — exact native world horizon recovery for Gen2 Crystal (PRE-CHANGE)

Parent S280/8.5.7-dev.174 complete editable, independently Library roundtrip SHA/ZIP-CRC validated (`c837eb444b1610fa36529bd93a360f532ec85a205d036eaeeda01ca93ce23567`). S279 and S280 original Gen1Recomp 0.3.20, BAV Gen2 2.1.2 independent Crystal native tests found SmoothSky `path=mesh,mode=camera-full,horizon=176.64` despite true FPV camera VP and real `fovY=1.134464`; `176.64 = 768*0.23`, the host `Sky.region` fallback, NOT the horizon. Yellow correctly used mode `world` on the same real test camera poses. This is inherited from S279, not caused by S280 caching.

## Root source observation BEFORE editing
`BATTLE_ART_VOXEL_GEN2-2.1.2/lib/Voxel3D.lua` defines **Voxel3D.horizonY(h)** (at its original lines ~667-691) using world-horizontal direction, the camera's live clip-from-world VP matrix, and the exact backend clip-space Y convention; `Sky.paint` receives nil horizonY for some Gen2 camera paths. Weather FX wrapper in `main.lua` reads the incoming `horizonY` blindly for SmoothSky and never calls the host's real projection even though it already resolves fov and view basis there. The host's projection is more authoritative than guessed FPV.pitch or a constant screen fraction.

## Hypothesis
When `Sky.paint` supplies no FINITE horizonY, and the original host `Voxel3D.horizonY(h)` returns a finite numeric horizon from the live VP, using this projected horizon **only** for the Weather FX SmoothSky world-ramp should restore world-locked sky under Crystal yaw and pitch, without changing sun/moon, shader, band RGB, alpha, cloud VDB, precipitation, culling or storm identity. When the host horizon is valid, keep it exactly (Yellow unchanged). When the host calculation is unavailable/invalid or the horizon is behind a near-vertical camera, retain S280 conservative camera-full fallback.

## Strict tests / veto
- Exact protected parent baseline S280 kept. Change only `main.lua`, `manifest.json`, add this research note; all other 474 files byte-identical, esp. S280 SmoothSky and VDB/shader assets, frustum guard 15 degrees.
- Source mock: preserves incoming finite horizon and does not query host; uses projected finite fallback when absent; nil/nonfinite host returns nil; no guessed yaw/altitude or per-frame temporal discontinuity; preserve errors via pcall.
- Genuine original Gen1Recomp Yellow+Crystal BA1.11/BA2.1.2, golden copy, Advanced palette, matched previous seven poses plus extreme pitch, host camera/matrix values captured and original native screenshots. Require Crystal SmoothSky mode `world` with live projected horizon changes from pitch; front/away 12/6 weather submissions, no render errors.
- Optical veto: host-offworld `Sky.paint` sky must remain an honest background and not repaint terrain over full frame. High/low pitch, 35-degree/FPV, map/seam in later full acceptance. Changes to sky gradient are a PRIVATE research/corrective trial pending visual approval, not automatic public art promotion.

References: Gen2 host original code `Voxel3D.horizonY()` projected world direction (locally verified from exact Library fixture); LÖVE Mesh API https://love2d.org/wiki/love.graphics.newMesh; S280 parent handoff and S279 native evidence.
