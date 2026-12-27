# S242 — PRIVATE 3D cloud-definition research

Derived from S241/dev.139, preserving original S240 geometry and S241 weather color. Off is retained behavior. Only affects actual S240 sculpted R16F resident Cumulus. No storm VDB modification. No public promotion or AAA approval.

Modes: OFF (original), CONTOUR (same 3D morphology with reversible local density transfer), DETAIL (contour plus opt-in world-owned pseudo-3D meso relief applied to both view and sun density sample, no image sharpening). Physical optical coefficients, camera rays, sky-weather irradiance, 128-step ray ceiling unchanged.

Important: A/B requires fixed weather, cloud ID, camera, source state and native Yellow/Crystal Advanced palette captures with GPU/perf. Revert if crispy fake outlining or unsupported performance. This research is not finished until native captured and reviewed.

Third option LOCAL SUN RELIEF: source-confirmed S240 optical integration issue: existing cavity relief calculated per sample was overwritten by later S240 sky/sun radiance. This option reapplies bounded local illumination/occlusion in the later sky/sun path with no extra ray or texture samples. Sky fill >=80%, no loss of S241 weather tint, alpha or VDB. Must pass separate Yellow/Crystal A/B before promotion.
