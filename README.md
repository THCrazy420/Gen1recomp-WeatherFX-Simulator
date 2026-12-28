# Gen1Recomp Weather FX Simulator

**[Download the full Weather FX mod (ZIP)](https://github.com/THCrazy420/Gen1recomp-WeatherFX-Simulator/archive/refs/heads/main.zip)**

This is the S710 performance preview. The ZIP contains the editable Weather FX scripts, manifest, shaders, textures and sounds. You can also use **Code → Download ZIP** on the main branch.

## Install with Gen1Recomp

1. If upgrading, close the game, back up your Weather FX folder and settings, and move the old copy outside the active mods directory.
2. Open the Gen1Recomp launcher, choose **Import mod .zip** and select the downloaded ZIP without extracting it.
3. Enable Weather FX and start the game. Keep only one copy enabled.

For a manual installation, extract the ZIP, rename the folder containing `manifest.json` and `main.lua` to `weather_fx`, and move it into your active mods directory. Check that the files are at `mods/weather_fx/manifest.json` and `mods/weather_fx/main.lua` with no extra folder between them.

To roll back, close the game, move the new copy out of the mods directory and restore your backup.

## About this build

S710 improves repeat map changes in 2D Weather and standard 3D Weather. Initial 3D world loads and first visits to voxel rooms can still take several seconds. This preview retains the S710 “private” label in the launcher. The main branch includes a compatibility fix for the storm texture that Gen1Recomp compresses during ZIP import.

The game, ROM, saves and voxel companion are separate. No changes to Gen1Recomp or the voxel mod are required.
