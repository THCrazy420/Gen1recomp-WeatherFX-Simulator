# Weather FX S698 • 3D Fronts

Private test build, ART NO-GO. All runtime source is editable. This archive contains only Weather FX. No Houdini installation, new companion, extra setting or imported simulation cache is required.

## Install on Windows

1. Close the game. Back up your current Weather FX folder and settings outside the mods directory. Keep the original installer ZIP.
2. Extract the full S698 installer to a fresh `mods/weather_fx` folder with `main.lua` and `manifest.json` directly inside. Keep only one active copy. Leave Gen1Recomp and your voxel companion in place.
3. Select 3D Fronts. Start at the clear opening with POTATO, low cloud density, 12 steps and SIMPLE water. Let a bank approach and turn slowly beneath its edge. Check low layers, rain and storm flanks separately. Existing saved clouds may change shape as their volumes regenerate.
4. Keep Background Work and Shader Memory active. Recommended retains all seven Auto choices and raises the ray count to 32. To retreat from expensive options choose **Experimental Settings → Detail & Speed → RESTORE MINIMUM**, then press A twice. This keeps the weather clock. A blocked graphics call must finish before the menu responds.

## What to look for

The same seeded weather now cuts deeper irregular channels into cloud banks and rounds the far corners of storm volumes. The effect is most visible near the edges. Broad rounded sheets can still occur, especially in plain stratus and altostratus. Existing tiles and the protected center of a storm change less. A driver that rejects the shaped shader can use the previous fallback. Unsupported terrain batches use the existing fallback for ground shadows.

This build was tested with Linux software rendering. First use of a shader and turns in heavy rain can still hitch. Windows ROG Ally performance and final visual approval remain open. For comparison, keep the same resolution, time, weather and location on both versions.

## Roll back

Close the game and restore the backed-up Weather FX folder and settings. To rebuild the exact S697 installer from S698, extract the separate S698 recovery kit beside the full S698 ZIP and use Python 3.11 or newer with a new output filename.

```sh
python3 recover.py s698_to_s697 Weather_FX_S698_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S697.zip
```

Use the rebuilt archive only after EXACT_RECOVERY_PASS. Install in a fresh folder. The S697 full ZIP SHA-256 is `78a445a7e614f586e9c2f76034a24654089e817843eec16a8b77b1f63c69633d`.
