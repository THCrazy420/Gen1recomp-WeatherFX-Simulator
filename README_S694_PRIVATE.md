# Weather FX S694 · Cloud coverage and diffuse lighting

Private 8.5.7-dev.563-s694-bounds-private. ART NO-GO. Follow this guide for S694. Previous checkpoint notes in the archive describe their own builds.

1. Close Gen1Recomp. Back up your current Weather FX folder, settings, profile and saves. Move the old Weather FX folder outside the mods directory.
2. Extract the full ZIP into a clean mods/weather_fx folder. The files main.lua and manifest.json belong directly inside. Enable only one Weather FX copy. Keep your existing game and compatible voxel companion.
3. Use 3D Fronts. Every game process starts that style at POTATO with low cloud density and 12 cloud ray steps on supported writable Gen 1 and Gen 2 installations. Previously migrated 2D and ordinary 3D styles are respected. The minimum profile does not overwrite stored graphics settings. Explicit edits use the usual writer and last across saves in the same process.
4. After entering the world, try LOW under Graphics Quality, then 24 under 3D Fronts → Cloud Decks → Front Cloud Ray Detail. Change one setting at a time. Performance → Water Reflection Detail now stays SIMPLE when you raise Graphics Quality. Select FOLLOW QUALITY, SKY + SUN/MOON or FULL there if wanted. The first reflection draw can still pause.
5. Experimental Settings → USE RECOMMENDED and confirm twice to release the session limits and restore the regular Recommended profile including all seven Auto choices. This can expose stored high detail choices. A restart returns to minimum. The coverage fix for ordinary clouds works without the optional Desktop Cloud Shaders setting. Cloud Turn Coverage (S607) still adds precise terrain depth where available.

## Cloud changes

When you look beneath a cloud or turn past one, Weather FX can narrow the screen area it draws. The cloud stays alive. The camera, volume shape and ray budget stay the same. Cloud Turn Coverage (S607) remains on. The standard compact desktop path can use this optimization without opting into Desktop Cloud Shaders. It requires a compatible OpenGL canvas. Uncertain projections and incompatible targets keep the original coverage.

Stratocumulus Resolved Light (S642) now takes fewer samples along the diffuse skylight path below 32 steps. This can slightly change brightness in thick banks. Direct sunlight, moonlight and material density are unchanged. Select at least 32 steps to retain the previous skylight integration if you use this optional setting. It costs more graphics time. The regular launch profile leaves this option off.

On a handheld, start at 12 steps, set water reflections to SIMPLE and keep Background Cloud Generation on. For the lowest cost leave Stratocumulus Resolved Light off. Look up at a thick bank, turn a full circle, then repeat the turn. First-use shader compilation is still possible. Compare the first and second turns separately. Check cloud continuity and frame time when loading another save, changing weather styles and reopening the graphics menu.

Keep your previous installer and a backup of your settings and saves. This is a private test build. Windows handheld performance and visual approval remain open.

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

Close the game and restore your previous mod and matching options, profile and saves. To reconstruct just the protected S693 ZIP, extract the recovery kit alongside the full S694 ZIP and run the following from the directory containing recover.py. Use py -3 on Windows if appropriate.

```sh
python3 recover.py s694_to_s693 Weather_FX_S694_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S693.zip
```

Use a new filename. Wait for EXACT_RECOVERY_PASS. Game data, saves, ROMs and the companion are separate.
