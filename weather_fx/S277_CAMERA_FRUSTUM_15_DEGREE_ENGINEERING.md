# S277 / 8.5.7-dev.171 PRIVATE — 15° camera guard-band rendering

## Behavior
- Camera VP unprojected from the actual native 3D view. Horizontal and vertical FOV independently extended by exactly **15° on EACH EDGE**. Sphere-vs-expanded-plane admission includes whole bounding cloud/storm, not only its centre. Unreadable/inverted VP fails OPEN to maintain visual continuity.
- Descriptor generation, persistent StormCell simulation, VDB assets, cached cloud identities, cloud lighting/shadows, ground reaction, front lifecycle and map persistence are intentionally **not visibility-gated**. Out-of-band owners stay resident but skip costly 3D volume/primary card/far precip draw submissions.
- Conservative bounds for rotated fronts, high anvils, broad shower and detached wisps. Camera turn changes only draw queue, not generation, time or weather ownership.
- S274 scissoring still bounds physical per-pixel rain when a storm is *within* the guard. The new culling skips it outright when wholly outside.

## QA gates
Matched original Yellow/Crystal 0.3.20 native evidence at yaw/pitch ON/OFF/restored, screens/exact source owner counts, no pop-in inside the viewport. Assert zero draw submissions for a small owner behind camera; all visible-front draws preserved; +15° margin checked in unit vector tests; deterministic owner clocks unchanged. Performance is scene dependent and must be compared by frame time, not assumption.

## Safety
PRIVATE development experiment. This branch leaves S276 and earlier user-liked clouds untouched. Never substitute zero weather simulation for a culled render pass. Software GL may remain expensive even with culling.
