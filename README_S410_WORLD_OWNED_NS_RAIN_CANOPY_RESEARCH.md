# S410 private 3D storm source-owned nimbostratus rain canopy

Exact parent S409 dev.284; the two unrelated S406 forks are NOT silently merged.
`_S410RainCanopyTrial` 0=exact original S408/S409 renderer and default;
1=gentle, 2=strong, **both experimental OFF**. Two taps into the
ALREADY bound S405b R16F A/B source frames at two different core heights,
plus continuous storm-local 2D mesoscale variation, shape an irregular
height-dependent rain canopy inside the actual S108 ordered ray, on its
`nsTau` contribution. This conservatively subtracts only existing Ns optical
matter and cannot create new mass. The rain shield remains a separate medium;
actual high source condensate still belongs to the same VDB.
**Warning**: this is an early artwork hypothesis, NOT physically complete
weather simulation, no guarantee of proper hydrometeor support or AAA. Might
remove rain too strongly; compare native near/far/up/sunset and veto if needed.
No renderer or caches/UVW/lighting/profile changes on the normal path; S404
owner and light fail-closed safeguards kept. New helper only called when a
qualified Field8 S405b VDB is bound. Prior S409 diagnostic remains separate.
Software-GL capture tests do not qualify the GPU 128-ray performance budget.
