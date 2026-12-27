# Weather FX S696 · Cloud light sampling and precipitation

Private 8.5.7-dev.565-s696-performance-private. ART NO-GO. Follow this guide for S696. Previous checkpoint notes in the archive describe their own builds.

1. Close Gen1Recomp. Back up your current Weather FX folder, settings, profile and saves. Move the old Weather FX folder outside the mods directory.
2. Extract the full ZIP into a clean mods/weather_fx folder. The files main.lua and manifest.json belong directly inside. Enable only one Weather FX copy. Keep your existing game and compatible voxel companion.
3. Use 3D Fronts. Every game process starts that style at POTATO with low cloud density and 12 cloud ray steps on supported writable Gen 1 and Gen 2 installations. Previously migrated 2D and ordinary 3D styles are respected. The minimum profile does not overwrite stored graphics settings. Explicit edits use the usual writer and last across saves in the same process.
4. After entering the world, try LOW under Graphics Quality, then 24 under 3D Fronts → Cloud Decks → Front Cloud Ray Detail. Change one setting at a time. Performance → Water Reflection Detail now stays SIMPLE when you raise Graphics Quality. Select FOLLOW QUALITY, SKY + SUN/MOON or FULL there if wanted. The first reflection draw can still pause.
5. Experimental Settings → USE RECOMMENDED and confirm twice to release the session limits and restore the regular Recommended profile including all seven Auto choices. This can expose stored high detail choices. A restart returns to minimum. The coverage fix for ordinary clouds works without the optional Desktop Cloud Shaders setting. Cloud Turn Coverage (S607) still adds precise terrain depth where available.

## High ray-step lighting

For the lowest workload, keep the minimum profile and leave the new experiment off. Faster cloud generation and precipitation changes apply independently.

1. Start with SIMPLE water and Background Cloud Generation on. Let the first outdoor view settle. On a supported Windows GPU enable Experimental Settings → Detail & Speed → DESKTOP SHADERS. The renderer can fall back on incompatible devices.
2. Enable SUN & MOON RAYS in Light & Shadow and follow its prerequisites. For the strongest effect on broad low clouds, also enable LOW BANK LIGHT and the prerequisites shown in the menu. Leave Independent Cloud Fragment Research and HALF-RES LIGHT off during the comparison.
3. Raise Front Cloud Ray Detail to 48 first. Compare the same view with Experimental Settings → Light & Shadow → LIGHT SAMPLING off and on. Allow the first shader use to settle. Test a full first-person turn, then 64, 96 or 128 steps if performance permits. Avoid enabling many expensive controls at once.
4. This switch is Adaptive Cloud Light Sampling (expS696). Both minimum and Recommended leave it off. The feature shares expensive lighting calculations within one ray on compatible generated clouds. It keeps the full view-density samples. Thin shadows can soften. The standard renderer retains separate storm limits. Lowering the count below 48 selects ordinary lighting. The separate S695 half-resolution experiment still requires its own switch and 12 or 24 steps.

## Prewarming and precipitation

Background cloud work still begins after outdoor presentation starts. On supported devices the worker can prepare both cloud ages. Preparation speed depends on family and settings. The optimization does not skip the clear opening or advance weather time. Cold shader compilation, terrain and water can still pause the game.

Near rain, snow, hail and debris still simulate beyond the screen edge. Weather FX now checks the projected size of their cards before submitting hidden geometry. Procedural precipitation uses larger batches with the same seed order. Check near splashes and the distant rain or snow field while pitching up, passing beneath cover and turning back. In mixed rain and snow a duplicate lens effect was removed, so specks can appear lighter.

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

Close the game and restore your previous mod and matching options, profile and saves. To reconstruct just the protected S695 ZIP, extract the recovery kit alongside the full S696 ZIP and run the following from the directory containing recover.py. Use py -3 on Windows if appropriate.

```sh
python3 recover.py s696_to_s695 Weather_FX_S696_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S695.zip
```

Use a new filename. Wait for EXACT_RECOVERY_PASS. Game data, saves, ROMs and the companion are separate.
