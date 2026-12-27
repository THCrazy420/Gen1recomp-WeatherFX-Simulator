# Weather FX S704 · 2D and standard 3D Weather

Private performance test, ART NO-GO. This archive contains the full Weather FX mod, editable Lua source and assets. It requires no host changes.

## Windows installation

1. Close Gen1Recomp. Back up your current Weather FX folder and settings outside the mods directory. Keep the installer ZIP.
2. Extract the archive into a fresh `mods/weather_fx` directory. Check that `main.lua` and `manifest.json` are directly inside it. Keep only one active Weather FX copy. Leave the game and voxel companion in place.
3. Choose **Weather Style → 2D Weather** for flat precipitation or **3D Weather** for the ordinary 3D effects on a compatible voxel host. Existing quality choices are kept. Choose POTATO if needed on a slower device.
4. Check a rainy outdoor route, enter a building and walk back out. Compare the first visit and repeat visits. First use of a new scene, particularly with a voxel companion, can still stall. Confirm the indoor weather clears and the outdoor sound and lighting return.

For the lowest observed crossing times, use the flat view with 2D Weather. The faster floor draw applies to eligible indoor scenes on the Gen1 1.11.2 Battle Art voxel renderer with desktop OpenGL. The first use of the companion’s room shader may still pause for several seconds. Other voxel backends retain their regular fill. No game or companion files need replacement.

S704 targets these two ordinary modes. The 3D Fronts defaults, experimental choices and clear opening have not been retuned. No new mod dependency or toggle is required.

## Restore S703

Close the game and restore your saved settings and backed-up mod. To reproduce the original S703 ZIP, extract the separate S704 recovery kit beside the S704 installer and run this from that directory with Python 3.11 or newer.

```sh
python3 recover.py s704_to_s703 Weather_FX_S704_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S703.zip
```

Require EXACT_RECOVERY_PASS and SHA-256 `8162c84df9ec84a25c755a5d4025dad8a38ded25e80d593e6d4b0e912608984c`.
