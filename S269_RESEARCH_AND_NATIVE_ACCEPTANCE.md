# S269 / 8.5.7-dev.163 — PRIVATE OFF-BY-DEFAULT storm anatomy and far optical handoff

## Exact rollback / preservation
S267 / 8.5.7-dev.162 complete editable source is the parent; S268 code is MISSING and is not being reconstructed as if saved. S244 preferred cloud art and S260 clean fallback protected; public 8.5.6 unchanged. S269 source is a NEW independent development experiment, NOT an approved replacement.

## Research rationale (read before editing)
- WMO International Cloud Atlas: cumulonimbus has praecipitatio, virga, attached pannus, incus; nimbostratus has pannus and virga, all distinct physical features. https://cloudatlas.wmo.int/en/supplementary-features-and-accessory-clouds-cumulonimbus.html
- WMO nimbostratus: https://cloudatlas.wmo.int/supplementary-features-and-accessory-clouds-nimbostratus.html
- Epic volumetric clouds: real 3D density and coupled light ray marching; features must self-occlude rather than overlay camera cards. https://dev.epicgames.com/documentation/unreal-engine/volumetric-cloud-component-in-unreal-engine
- Existing S267 source and user Native Yellow still show smooth broad gray Ns/Cb and distant rain indistinguishable from haze, a veto on whole-layer alpha/noise nudges.

## Source trace and hypotheses
1. Actual r.mode=2 Ns includes source-owned Cb; S267 mode=4 branch is not exercised on the aggregated front. The S267 Ns y frame 2.6*(wp.y-lowBase)/lowSpan used opening even above its shield. Fix under separate S269 switch to bound pannus to low-deck height and add real connected deep-Cb flank notches based on existing rho, source material and StormCell core, shared by sunlight and camera; keep all 10 original VDB fields untouched.
2. The DistantWeather shaft is already multiplied by distanceFade to control near sprites; old far optical alpha reused the attenuated value and the S267 shader had many potentially undersampled subpixel filaments. S269 trial undoes ONLY that duplicate distanceFade for far receiver, physically docks its top to the Ns descriptor and uses broader storm-local rain/snow bands. Source amp, onset, stage, real footprint, near handoff, obstruction and clearing remain authoritative.

## Gates / falsifiers
Exact same original Yellow/Crystal Gen1Recomp0.3.20 GBA Palette, fixed source ID and pose, OFF / S267 / S269 / RESTORED cameras @ 1550, 2200, 4400, 850,150,20 units. Validate resolved cloud silhouette NOT rectangular overfill, true tall connected turrets with dark valleys, varied underfaces; rain and snow each recognizable at 4400 and identifiable in material and near-ground contact; no rectangular occlusion/pop, no new cloud owner, no cloud teleport on 360 yaw/35-degree/FPV. Test continuous approach/retreat, 3D sunlight shading, near-far seams, physically evaporating virga, real footprint/wetness, runtime and GPU cost. Compare raw original screenshots and frame stats. Shader compile and native runs are necessary but do NOT imply art acceptance; obtain visual sign-off before art promotion.

## Toggles — ALL FALSE on normal load
`CinematicAtmos._S269ShieldFrameTrial=false`, `CinematicAtmos._S269FarDockTrial=false`; far test also requires `_S266PrecipContinuityTrial=true`. Enabling either does not write config or touch golden saves. S267 flags remain separately available, OFF by default.
