# Weather FX S540 private Stratocumulus trial

Build `8.5.7-dev.410-s540-stratocumulus-fold-trial-private`. ART NO-GO.

This is a complete editable Weather FX mod. Install with the same content-mod procedure as S538. The archive root contains `manifest.json` and `main.lua`. Use one Weather FX copy per test profile. The mod requires a working game installation.

## What to compare

The experiment changes condensate in the generated Stratocumulus volume. It carves finite troughs into the underside, redistributes material into neighboring shoulders, and tapers the material before it reaches the physical sides of its texture. The trough direction uses the world wind when a trial owner is first registered. Its phase and width depend on the owner. It uses the existing volume resolution, uploader, lighting, extinction and rendering settings.

## Opt in for a private comparison

A normal launch uses the original defaults. In the existing generated-volume research setup, set these members on the live `CloudVolumeGenerator414` module before requesting the source:

```lua
Gen._S531AllGenusSourceAnatomyTrial = true
Gen._S538ShearedStratocumulusDeckTrial = true
Gen._S540StratocumulusFoldTrial = true
```

For the matched S538 source, set only the last flag to `false`. The game must have generated Stratocumulus enabled and be drawing it. Previous S538 research setup is in `research/native_s538_sheared_sc_ab.lua`. The companion S540 evidence contains the exact advanced/GBA native driver, opt-in numeric readback and matching camera settings. These flags are session-scoped. Restarting without the research driver restores the shipped settings. Sample count 24 was a controlled QA setting.

## Recovery

Use the exact S538 installable for the previous private visual checkpoint. S537 (8.5.7-dev.407) is the protected rollback. The earlier S531–S538 recovery bundle reconstructs S537 from the documented ancestry. The compact S540 evidence includes the reconstruction script and this build's changed files.
