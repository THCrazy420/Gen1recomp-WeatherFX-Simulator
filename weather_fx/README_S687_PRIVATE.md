# Weather FX S687 · Distance detail for clouds and approaching weather

Private 8.5.7-dev.556-s687-range-private. ART NO-GO. Follow this guide for S687. Previous checkpoint notes in the archive describe their own builds.

1. Close Gen1Recomp. Back up your current Weather FX folder, settings, profile and saves. Move the old Weather FX folder outside the mods directory.
2. Extract the full ZIP into a clean mods/weather_fx folder. The files main.lua and manifest.json belong directly inside. Enable only one Weather FX copy. Keep your existing game and compatible voxel companion.
3. Use 3D Fronts. Every game process starts that style at POTATO with low cloud density and 12 cloud ray steps on supported writable Gen 1 and Gen 2 installations. Previously migrated 2D and ordinary 3D styles are respected. The minimum profile does not overwrite stored graphics settings. Explicit edits use the usual writer and last across saves in the same process.
4. After entering the world, try LOW under Graphics Quality, then 24 under 3D Fronts → Cloud Decks → Front Cloud Ray Detail. Change one setting at a time. Performance → Water Reflection Detail now stays SIMPLE when you raise Graphics Quality. Select FOLLOW QUALITY, SKY + SUN/MOON or FULL there if wanted. The first reflection draw can still pause.
5. Experimental Settings → USE RECOMMENDED and confirm twice to release the session limits and restore the regular Recommended profile including all seven Auto choices. This can expose stored high detail choices. A restart returns to minimum. The coverage fix for ordinary clouds works without the optional Desktop Cloud Shaders setting. Cloud Turn Coverage (S607) still adds precise terrain depth where available.

## What to look for

Front Cloud Ray Detail is the close-up setting for generated clouds. Adaptation is automatic in 3D Fronts. From a fixed position, turn beneath an overcast sky. Look for steady coverage overhead and keep an eye on the edge of a distant bank while walking toward it. Long sight lines through the cloud can keep more detail. Rain curtains and organized storm lighting use their own distance controls internally. Lightning restores full storm lighting accuracy.

The changes affect rendering only. The cloud sources, front paths, weather clock, onset of local rain, collision and owner lifetime are unchanged. Unsupported or rejected shader variants can use the previous rendering path. The initial sky can still be sparse while the original cloud materials become ready. Large map builds and first-use shader compilation may still pause. This private build requires Windows ROG Ally testing.

## Rollback

Close the game and restore your previous mod and matching options, profile and saves. To reconstruct just the protected S686 ZIP, extract the recovery kit alongside the full S687 ZIP and run the following from the directory containing recover.py. Use py -3 on Windows if appropriate.

```sh
python3 recover.py s687_to_s686 Weather_FX_S687_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S686.zip
```

Use a new filename. Wait for EXACT_RECOVERY_PASS. Game data, saves, ROMs and the companion are separate.
