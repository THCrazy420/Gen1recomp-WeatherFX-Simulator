# Weather FX S695 · Two-resolution lighting and cloud preparation

Private 8.5.7-dev.564-s695-light-private. ART NO-GO. Follow this guide for S695. Previous checkpoint notes in the archive describe their own builds.

1. Close Gen1Recomp. Back up your current Weather FX folder, settings, profile and saves. Move the old Weather FX folder outside the mods directory.
2. Extract the full ZIP into a clean mods/weather_fx folder. The files main.lua and manifest.json belong directly inside. Enable only one Weather FX copy. Keep your existing game and compatible voxel companion.
3. Use 3D Fronts. Every game process starts that style at POTATO with low cloud density and 12 cloud ray steps on supported writable Gen 1 and Gen 2 installations. Previously migrated 2D and ordinary 3D styles are respected. The minimum profile does not overwrite stored graphics settings. Explicit edits use the usual writer and last across saves in the same process.
4. After entering the world, try LOW under Graphics Quality, then 24 under 3D Fronts → Cloud Decks → Front Cloud Ray Detail. Change one setting at a time. Performance → Water Reflection Detail now stays SIMPLE when you raise Graphics Quality. Select FOLLOW QUALITY, SKY + SUN/MOON or FULL there if wanted. The first reflection draw can still pause.
5. Experimental Settings → USE RECOMMENDED and confirm twice to release the session limits and restore the regular Recommended profile including all seven Auto choices. This can expose stored high detail choices. A restart returns to minimum. The coverage fix for ordinary clouds works without the optional Desktop Cloud Shaders setting. Cloud Turn Coverage (S607) still adds precise terrain depth where available.

## Testing the new lighting

For the lowest load, leave Stratocumulus Resolved Light off. Half-Resolution Cloud Light is a separate opt-in experiment. Both settings start off in the minimum launch profile. The simulation, cloud preparation and camera optimizations work without the lighting experiment.

To try the new renderer on a supported desktop GPU, use 3D Fronts at 12 steps with SIMPLE water. In Experimental Settings enable Desktop Cloud Shaders if required by your hardware, Cloud Turn Coverage (S607), Stratocumulus Natural Variation (S643), Independent Sun / Moon Cloud Light (S632) and Stratocumulus Resolved Light (S642). Follow any additional prerequisites shown in the menu. Leave Independent Cloud Fragment Research (S646) off. Compare the regular S642 turn first. Then turn on Experimental Settings → Light & Shadow → HALF-RES LIGHT (S695) and let the first shader use settle. Look underneath a broad low bank, turn a full circle, then repeat. Compare lighting near tree edges, rooftops, sunset and the Moon.

With both switches on, the renderer selects the new path automatically on compatible nearby generated stratocumulus. It calculates the light at half the width and height, keeping density, visibility and the final draw at full size. Transparent gaps fall back to tracing local light when the filtered value is too faint. The new calculation can soften fine shadow detail. It uses one shared temporary buffer of approximately 1.76 MiB at 720p or 3.96 MiB at 1080p, depending on the actual render target. No past frame is blended in.

Switch Half-Resolution Cloud Light off to keep full-size lighting without changing the ray budget. If a turn stutters more, leave it off. The extra target switch can cost more than it saves in lighter skies or when foreground geometry hides most clouds. At 32 or more ray steps the renderer uses full-size lighting either way. Small or far banks, precise readable-depth draws, multisampling, unsupported devices and incompatible receivers also keep the original path. Enabling desktop shaders and high detail together can still stall the first draw. This setting can also add a shader compilation pause on first use. The cheaper lighting does not remove the cost of turning on S642 compared with leaving it off.

The mod now avoids rebuilding known empty cloud slots, repeats fewer sky uniforms and reuses background job records. These changes do not skip simulation time. Test a cold world entry separately from in-game camera turns. Keep the S694 archive for rollback until you have compared both builds on your Windows hardware.

## What to look for

For a new world, reloaded save or switch into 3D Fronts, check the first outdoor view. The first three seconds of visible outdoor play should be clear. Generated cloud cover and lighting then return over about three seconds. Time on the loading card does not count. At low frame rates this can take longer. A naturally clear sky can stay clear. The opening does not restart on a camera turn, a map crossing or a normal menu exit.

The simulation continues during the opening. A saved storm can return. The effect does not delete weather, reroll a seed or change the time of day. First-use GPU compilation, full water reflections and game terrain builds can still pause. This private build requires Windows ROG Ally testing.

## Overcast and storms

Watch the edges of low and middle cloud layers, particularly when a rain shield enters the view. Look for irregular, wind-shaped margins instead of straight box corners and large detached ovals. Naturally lens-shaped clouds can still occur. A world can load into an already active weather system. After the clear opening its existing position and age are retained.

New tracked storm systems use more time to develop. Compact rain systems can last longer, and cloud can linger after the rain has passed. Actual wind, local precipitation, weather duration settings and existing saved lifetimes still matter. A faster clock or Cinematic Movie Mode speeds up the simulation.

## Testing the seeded settings

In Experimental Settings, enable Seeded Cloud Structure, Cloud Crowns and Layers and Seeded Cloud Edges together. Leave Background Cloud Generation enabled for the first test. Close the menu and watch the same bank while the volumes update. The new settings affect living clouds with compatible material. Their volume pairs can take time to finish. The renderer can keep using the previous volume from the same cloud until the new one is ready.

Verified cloud shaders now use a live edge switch. Both switch positions share a lighting calculation, so shading can differ slightly from S687. The physical seeded geometry still applies if the extra GPU detail is unavailable. Other options such as Desktop Cloud Shaders, lighting and FULL water can still require new GPU programs. On a handheld, leave water on SIMPLE when testing the three seed controls to isolate the change.

## Rollback

Close the game and restore your previous mod and matching options, profile and saves. To reconstruct just the protected S694 ZIP, extract the recovery kit alongside the full S695 ZIP and run the following from the directory containing recover.py. Use py -3 on Windows if appropriate.

```sh
python3 recover.py s695_to_s694 Weather_FX_S695_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S694.zip
```

Use a new filename. Wait for EXACT_RECOVERY_PASS. Game data, saves, ROMs and the companion are separate.
