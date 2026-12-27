# Weather FX S356 / 8.5.7-dev.246 — Explicit Gen2 contract and native QA

This pass carries the S353–S355 Shader/Lua code **unchanged**. The explicit `gen2compat:true` records an existing intent already implied by `games:["all"]`; on Gen1Recomp 0.3.20 it was **not the root cause** of a failed Crystal cold boot. The actual blocker was an incorrectly reused **disposable** QA profile whose `options.modsByVersion.crystal.weather_fx` had been set to `false`. Re-enabling the mod in that isolated QA profile allowed Crystal to load Weather FX natively. The public user options and protected golden saves were never changed.

This manifest field is compatible with the Gen1Recomp manifest schema and adds no gameplay asset, weather owner, camera overlay or simulation. All new opt-in rendering flags remain OFF by default and the S352 source and S346/S340 rollback are protected. Native GPU software tests must be distinguished from physical graphics-hardware validation.
