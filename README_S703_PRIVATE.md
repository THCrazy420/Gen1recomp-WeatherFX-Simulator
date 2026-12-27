# Weather FX S703 · 2D and standard 3D Weather

Private performance test, ART NO-GO. This archive contains the full Weather FX mod, editable Lua source and assets. It requires no host changes.

## Windows installation

1. Close Gen1Recomp. Back up your current Weather FX folder and settings outside the mods directory. Keep the installer ZIP.
2. Extract the archive into a fresh `mods/weather_fx` directory. Check that `main.lua` and `manifest.json` are directly inside it. Keep only one active Weather FX copy. Leave the game and voxel companion in place.
3. Choose **Weather Style → 2D Weather** for flat precipitation or **3D Weather** for the ordinary 3D effects on a compatible voxel host. Existing quality choices are kept. Choose POTATO if needed on a slower device.
4. Check a rainy outdoor route, enter a building and walk back out. Compare the first visit and repeat visits. First use of a new scene, particularly with a voxel companion, can still stall. Confirm the indoor weather clears and the outdoor sound and lighting return.

S703 targets these two ordinary modes. The 3D Fronts defaults, experimental choices and clear opening have not been retuned. No new mod dependency or toggle is required.

## Restore S702

Close the game and restore your saved settings and backed-up mod. To reproduce the original S702 ZIP, extract the separate S703 recovery kit beside the S703 installer and run this from that directory with Python 3.11 or newer.

```sh
python3 recover.py s703_to_s702 Weather_FX_S703_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S702.zip
```

Require EXACT_RECOVERY_PASS and SHA-256 `85d3d3d30e9636940738a813bcae9e42b81a34b8978550511584a6f7753bf807`.
