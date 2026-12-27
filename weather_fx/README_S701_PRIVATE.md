# Weather FX S701 • 3D Fronts

Private test build, ART NO-GO. All runtime source is editable. This archive contains only Weather FX. No Houdini installation, new companion, extra setting or imported simulation cache is required.

## Install on Windows

1. Close the game. Back up your current Weather FX folder and settings outside the mods directory. Keep the original installer ZIP.
2. Extract the full S701 installer to a fresh `mods/weather_fx` folder with `main.lua` and `manifest.json` directly inside. Keep only one active copy. Leave Gen1Recomp and your voxel companion in place.
3. Select 3D Fronts. Start at the clear opening with POTATO, low cloud density, 12 steps and SIMPLE water. Let a bank approach and turn slowly beneath its edge. Check low layers, rain and storm flanks separately. Existing saved clouds may change shape as their volumes regenerate.
4. Keep Background Work and Shader Memory active. Recommended retains all seven Auto choices and raises the ray count to 32. To retreat from expensive options choose **Experimental Settings → Detail & Speed → RESTORE MINIMUM**, then press A twice. This keeps the weather clock. A blocked graphics call must finish before the menu responds.

## What to look for

This update targets the pause on first seeing a structured storm or flying beneath its interior. The lighting changes keep the same physical sample positions and intensity thresholds. Check the first approach, side views, the dark underside and the brighter crown in sun, moonlight and lightning. The selected graphics driver may favor a different program. A rejected program falls back to the prior S700 path. Some large rounded features may still be visible.

This build was tested with Linux software rendering. First use of a shader and turns in heavy rain can still hitch. Windows ROG Ally performance and final visual approval remain open. For comparison, keep the same resolution, time, weather and location on both versions.

## Roll back

Close the game and restore the backed-up Weather FX folder and settings. To rebuild the exact S700 installer from S701, extract the separate S701 recovery kit beside the full S701 ZIP and use Python 3.11 or newer with a new output filename.

```sh
python3 recover.py s701_to_s700 Weather_FX_S701_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S700.zip
```

Use the rebuilt archive only after EXACT_RECOVERY_PASS. Install in a fresh folder. The S700 full ZIP SHA-256 is `c4d56a288e872c5e6b2acd9ad8e53c4bea6852481dbcc7d7bed7e8532197b576`.
