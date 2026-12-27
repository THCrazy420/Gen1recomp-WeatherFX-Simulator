# S239 / 8.5.7-dev.137 — PRIVATE 128 VIEW-RAY SAMPLES

User requested a high ray-sampling ceiling while increasing cloud definition. This trial changes the actual GPU shader loop from max 32 to max 128 in both (1) ordinary real cloud-volume integration and (2) Ns+Cb ordered storm co-march. Settings expose 48/64/96/128; S236 12/24/32 and legacy remain accessible. Source volumes, cloud identities, artwork, original 10 storm VDBs and 71 converted assets are unmodified.

`3D CLOUD RAY DETAIL (TEST)` 128 applies only when `ALL CLOUD VOLUMES (TEST)` is enabled; `FRONT CLOUD RAY DETAIL` independently controls 3D Fronts. Both default to legacy for safety; 2D Weather unaffected. Low/high 32/64/128 are explicit genuine integration counts, not source texture upgrades or extra sunlight taps.

S236 executed-step shader debug uses red=actual/128, green=request/128, blue=1 only at >=128 actual executions (for >32 modes); low <=32 red/green scaled /32. A separate Ns+Cb debug path counts actual body iterations and may early-exit naturally when opaque.

S237 coherent radiance/alpha negative-control and S238 per-owner higher-resolution volume remain OFF, preserving last reference. Test with original Gen1Recomp 0.3.20 Yellow BA1.11, Crystal BA2.1.2, disposable saves, Advanced/GBA palette and 32/64/128 front/side matching views.

128 rays may cost four times or more than 32 on cloud-heavy scenes, particularly with 2 density/jitter samples and per-step light lookups. No automatic promotion until original desktop GPU p95/p99 and visual A/B.
