# WEATHER FX S162 — private coded Field8 subtractive anatomy, fresh-chat handoff

**DATE:** 2026-10-17. **CODED:** 8.5.7-dev.75 S162 PRIVATE, not art approved. **PUBLIC:** 8.5.6 protected. **ROLLBACK:** S145A; **HEIGHT:** S156/dev.71 protected; **ROADMAP:** S157 preserved; **SOURCE PARENT:** S160/dev.74 via S161R.

## Result
Real 3D Field8 volume sculpt, based on actual original S113 source roots. A special test flag makes it possible to replace (not max-union) S94 + S122 source in the *camera ray core* with a subtractively sculpted R16F atlas, using the existing S160 3D sampler. The registration is added in existing Weather FX `DramalessAtmos.lua`; no Gen1Recomp/Battle Art host source or API is touched. Zero runtime volume processing by default. S160 and S162 trials are opt-in and mutually exclusive; OFF is existing S160 behavior. The original 71 VDB converted frames and S113 source are checksum-identical to exact S160 parent.

Both Yellow and Crystal actual Gen1Recomp 0.3.20 desktop software-rendered FPV runs completed 12 staged cloud captures per game, confirmed atlas upload and bound owner `145:8881123`, correct source dimensions and ~5.377 shader remap. Images are real 576x432 framebuffer captures under scripted deterministic scene/camera, not offline projections or human natural gameplay. Matched controls are included. **These images DO NOT ART-PASS.** Cloud still appears too compact/dull and lacks realistic mature Cb structures in all directions; it is not ready for public use. The 1st native retry revealed a missing private-module namespace entry (now FIXED), later retry had persisted QA option disabled (now FIXED); final logs are the corrected verified 12/12 passes. Protect all previous checkpoints.

## Use
Extract `S162_PRIVATE_INSTALLABLE.zip` (nested in handoff or separate Library artifact) into Gen1Recomp mods folder. Folder root is `weather_fx/manifest.json`. The S162 experiment is **OFF by default**; ordinary players will see the previous rendering. The private scene QA turns `CinematicAtmos._S162SubtractiveAnatomyTrial=true` on only after enabling the existing S150/S154/S155/S156 Field8 stack and switches it back OFF for matched control frames. No UI toggle or ordinary gameplay auto-enable. The driver `qa_s162_native.lua` requires your existing unmodified local testing inputs and must not be bundled into a public release. No ROMs, saves, AppImage, engine, or Battle Art libraries are inside the installer or handoff.

## Next critical gates
1. Human art-veto of actual Yellow+Crystal screenshots: topology seems different, but AAA Cb not achieved; compare WMO storm reference outside-footprint all 360 yaw and pitch, near/far. Stop rounded pipe-like tower and flat/stretched anvil.
2. Test *unified SAME-density sunlight path* after geometry verdict: S162 view density currently mismatched with S94 sunlight extinction and other separate Ns wet-root phase. No lighting change in this coded pass.
3. Extend independently to other nine ORIGINAL user VDB fields, with unique source-registered 3D source anatomy and real shallow finite volumetric genera in 3D Weather/3D Fronts. No one-template VDB replacement.
4. Physically unified cloud-liquid/ice/rain support, true volumetric rain tracing, natural approach/departure, wind shear, same-world XYZ and persistent identity across maps/camera turns.
5. Native real-game, full cloud-family/system and safe OFF-mode cross-version regressions, GPU/VRAM (hardware), eventual Android where practical; verify asset redistribution rights prior to publishing anything beyond 8.5.6.

Keep the S161R original research, S157 36-gap authoritative plan and baseline backups protected. See `VERIFICATION_S162.json` and `02_NATIVE_QA/` for proofs; do not interpret OFFLINE 3D projections as in-game pixels.
