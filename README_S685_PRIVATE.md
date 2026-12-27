# Weather FX S685 · 3D Fronts startup hotfix

Private development build 8.5.7-dev.554-s685-thaw-private. ART NO-GO. Use this guide for S685. Older checkpoint guides in the ZIP describe earlier behavior.

## Install

1. Close the game. Back up your existing weather_fx folder, options, profile and saves together. Move the old mod folder outside the mods directory.
2. Extract the full ZIP into a clean mods/weather_fx folder. main.lua and manifest.json belong directly inside it. Keep your existing host and compatible voxel companion. Enable only one copy of Weather FX.
3. Open the Weather FX menu. If your saved style is 2D or ordinary 3D, select 3D Fronts to use the launch profile. Existing style selections are respected on installations that have already completed Recommended setup. The first-run S675 migration still applies on eligible older installs. Sealed cartridges and Gen 3 skip this launch profile.
4. The Weather FX menu shows the effective choices. Every fresh game process starts Fronts at POTATO, 12 cloud ray steps and low cloud density. Existing Max choices do not apply automatically on relaunch. This temporary profile does not overwrite your saved graphics settings. Explicit edits still use the normal settings writer. Loading another save in the same session keeps your changes.
5. After entering the world, raise Graphics Quality one tier at a time on the main Weather FX page or under Performance. Follow Quality raises texture, reflection, effect distance and simulation budgets with it. Raise Front Cloud Ray Detail to 24 under 3D Fronts → Cloud Decks, then adjust density if the game stays responsive. The 25% precipitation range, 2,000 maximum particle setting, Basic particle and sky detail and optional trials can be adjusted separately.
6. To return to the regular Auto profile in this session, use Experimental Settings → USE RECOMMENDED and confirm APPLY twice. This removes the launch overrides, restores the 104 Recommended choices including all seven Auto values and exposes your saved choices for other settings. A restart applies minimum settings again.

## Startup behavior

Regional weather, moving cloud seeds, storm tracking and rain contacts continue operating. Shader Memory and background cloud generation remain enabled. The optional desktop lighting experiment, fine cumulus, Advanced Cloud Shapes, Rare Sky Optics and expensive rendering trials start off. The mod does not change the game's resolution, clock or voxel draw distance. The host's loading screen may still take time. A sky can look sparse while individual cloud volumes finish, especially when background jobs are unavailable. A slow driver may still pause on first use.

## Rollback

Close the game and restore the previous mod with matching options, profile and saves. To reconstruct just the original S684 installer, extract the recovery kit next to the full S685 ZIP. From the folder containing recover.py run the command below. On Windows, use py -3 in place of python3.

```sh
python3 recover.py s685_to_s684 Weather_FX_S685_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S684.zip
```

Gen1Recomp, the voxel companion, ROMs and user data are separate. The Windows ROG Ally still needs a native hardware check.
