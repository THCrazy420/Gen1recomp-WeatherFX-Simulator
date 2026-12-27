# WEATHER FX BEST-OF CLOUD SHOWCASE (S133)

**Private test build:** `8.5.7-dev.43-s133-best-cloud-showcase-private`  
**Not public / not visually approved.** This is a playable comparison build, NOT a cloud-art release candidate.

## Install (exactly one Weather FX mod)

1. Back up your own existing Weather FX mod folder, configuration and saves. Do **not** remove your protected public 8.5.6, S30 playable, or V10R363 rollback archives.
2. Disable/replace the *installed* `weather_fx` mod. **Never leave two enabled mods with `id=weather_fx`.**
3. Install this ZIP using the same import procedure as previous Weather FX test builds. For a manual folder install, place these ZIP contents under your game's `mods/weather_fx/` folder with `manifest.json` and `main.lua` directly in that directory—not in a nested extra folder.
4. Start **Pokémon Yellow or Crystal** with your existing fixed **Gen1Recomp 0.3.20** and the matching existing Battle Art voxel mod (Yellow **1.11.0**, Crystal **2.1.2**). This package includes no ROMs, host executable or voxel renderer.
5. Open Weather FX in your mod/settings interface and choose `WEATHER STYLE → 3D FRONTS`. Then open **3D FRONTS: CLOUD DECKS**.

## What to select

### STORM CLOUD SHOWCASE (single persistent Field 8 source)

| In-game choice | What you will see | Status |
|---|---|---|
| BEST RETAINED / S117 | S113 3D cumulonimbus + S108 shared optical integration + S117 matched cloud/rain height | **Recommended default / retained engineering** |
| S113 CORE ONLY | Upper cloud core isolated (not a normal weather look) | Visual comparison |
| S117 RAIN SHIELD ONLY | Lower storm shield isolated | Visual comparison |
| S117 + ORIGINAL VDB 24 | Adds real original 24-layer VDB detail to retained source | Experimental |
| MAX SOURCE DETAIL / VDB 48 | Adds real higher-fidelity 48-layer Field 8 VDB source detail | Experimental; additional texture memory |
| S132 CONNECTED ROOT (EXPERIMENT) | Replaces old lower parent/arcus with experimental connected volume | **Rejected art experiment**, useful for A/B |
| S132 ROOT + VDB 48 (EXPERIMENT) | Combines optional 48-layer source detail and S132 lower material | **Unapproved combined A/B**, not a release setting |

**IMPORTANT:** This Storm Cloud Showcase switch changes *only* an actual, Director-owned **Field 8** storm, which is just one of the ten original VDB storm fields. It does NOT create a storm, change geography, or turn other cloud IDs into the same repeated template. If a Field 8 storm is not visible, the switch may appear to do nothing. It never changes 2D/plain 3D weather.

### AMBIENT CLOUD FAMILY PREVIEW (10 existing genera)

The adjacent preview selection lets you request **cumulus, stratus, stratocumulus, nimbostratus, altostratus, altocumulus, cirrus, cirrostratus, cirrocumulus or cumulonimbus** as the ordinary *ambient sky bank* in **3D FRONTS**. The bank keeps its existing cloud IDs, world motion and coverage; morphology transitions gradually rather than teleporting. It does **not** override real storms or rain, and it does not instantly create cloud cover in a clear sky. Pick **AUTOMATIC / DIRECTOR** to return to normal behavior. These genera exist in the mod but their AAA visual quality remains unqualified.

### Highest detail for a visual comparison

Select **GRAPHICS QUALITY: MAX** and **FRONT CLOUD RAY DETAIL: HIGH / 24 STEPS (TEST)** in Weather FX. If performance suffers, return to HIGH or AUTO quality and STANDARD / 12 steps. The existing 24-sample branch does *not* change the authored cloud shapes and is not guaranteed to look better.

## Suggested tests and screenshots

1. Inspect the exact same Field 8 storm from stationary **FPV** below, side-on, high/upward and edge-on. Swap BEST RETAINED versus CORE ONLY, SHIELD ONLY and experimental S132. Leave camera and time nearly unchanged.
2. Compare BEST RETAINED to 24- and 48-layer VDB options; look for preserved small-scale structure without a new gray smear. Expect subtle changes.
3. With real rain enabled, watch distant rain arrive under the *same* moving storm, then compare upper/lower cloud contact and rainfall footprint.
4. Inspect the other ten **ambient cloud family** choices on a partly cloudy day; record the family and angle and report any rectangles, missing cloud masses, abrupt replacements or color/lightning defects.
5. Save screenshots in Yellow and Crystal using the Game Boy Advance/Advanced palette, and note quality setting, family, storm ID if visible, game location, weather state, and camera view. Avoid changing or overwriting protected golden QA saves.

## Hard limitations

- This showcase presents the **best existing pieces together in one mod and makes alternatives selectable**. It does **not** make rejected S132 artwork a successful fix or represent a newly visually approved Cb+Ns superstorm.
- The default S117 artwork still shows a broad, layered lower nimbostratus/arcus band. That is a known release blocker.
- Only Field 8 has high-fidelity 48-layer extra data. The original **71 VDB frames from all ten fields** are preserved unchanged.
- The other ambient cloud families are preserved from the existing Weather FX code; they have not passed a full Yellow/Crystal multi-angle, growth/clearing acceptance run.
- Mobile/Android performance and redistribution rights of original user VDB derivatives remain unqualified. The current ZIP is strictly private testing.

**Versions protected:** Public 8.5.6, private playable S30, rollback V10R363, retained S117. **Do not upgrade Gen1Recomp or the voxel/Battle Art renderer.**
