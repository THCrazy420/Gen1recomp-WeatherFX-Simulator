# Weather FX S686 · First-person visibility and loading

Private 8.5.7-dev.555-s686-swift-private. ART NO-GO. Follow this guide for S686. Previous checkpoint notes in the archive describe their own builds.

1. Close Gen1Recomp. Back up your current Weather FX folder, settings, profile and saves. Move the old Weather FX folder outside the mods directory.
2. Extract the full ZIP into a clean mods/weather_fx folder. The files main.lua and manifest.json belong directly inside. Enable only one Weather FX copy. Keep your existing game and compatible voxel companion.
3. Use 3D Fronts. Every game process starts that style at POTATO with low cloud density and 12 cloud ray steps on supported writable Gen 1 and Gen 2 installations. Previously migrated 2D and ordinary 3D styles are respected. The minimum profile does not overwrite stored graphics settings. Explicit edits use the usual writer and last across saves in the same process.
4. After entering the world, try LOW under Graphics Quality, then 24 under 3D Fronts → Cloud Decks → Front Cloud Ray Detail. Change one setting at a time. Performance → Water Reflection Detail now stays SIMPLE when you raise Graphics Quality. Select FOLLOW QUALITY, SKY + SUN/MOON or FULL there if wanted. The first reflection draw can still pause.
5. Experimental Settings → USE RECOMMENDED and confirm twice to release the session limits and restore the regular Recommended profile including all seven Auto choices. This can expose stored high detail choices. A restart returns to minimum. The coverage fix for ordinary clouds works without the optional Desktop Cloud Shaders setting. Cloud Turn Coverage (S607) still adds precise terrain depth where available.

To check the first-person fix, stand still under a cloud bank, look up and turn a full circle slowly in both directions. Allow time for new cloud materials to load. The first frames can still look sparse. Moving clouds should drift continuously as you turn. Existing host map builds and first-use shaders may still take time. This private build needs a Windows ROG Ally hardware test.

## Rollback

Close the game and restore your previous mod and matching options, profile and saves. To reconstruct just the protected S685 ZIP, extract the recovery kit alongside the full S686 ZIP and run the following from the directory containing recover.py. Use py -3 on Windows if appropriate.

```sh
python3 recover.py s686_to_s685 Weather_FX_S686_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S685.zip
```

Use a new filename. Wait for EXACT_RECOVERY_PASS. Game data, saves, ROMs and the companion are separate.
