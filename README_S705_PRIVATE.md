# Weather FX S705 · 2D Weather and standard 3D Weather

Private performance build, ART NO-GO. This full installer includes the editable Weather FX code and assets. No host, companion, saves or game data are bundled.

## Windows installation

Close the game. Keep the previous installer and back up the Weather FX settings. Move the previous mod outside the mods folder and extract the new ZIP directly into a fresh mods/weather_fx folder. Confirm that main.lua and manifest.json are at that level. Keep a single active Weather FX copy. No Gen1Recomp or voxel companion replacement is needed.

Existing settings are retained, including Auto. For a low-powered device, start with 2D Weather in flat view on POTATO. For a voxel view, choose ordinary 3D Weather. The 3D Fronts profile and experimental options are unchanged.

## What to check

Try walking between an outdoor route, town and building, and back. Check shoreline movement, fog over the map, actors and rain. The ordinary 3D cloud renderer now tries direct instancing with the expanded path available on unsupported hardware. The bounded water layout cache contains numerical geometry, leaving live weather, surface motion and ice to update independently. First-time shader compilation and map streaming can still cause delays. Benchmarks and limits are included in the separate engineering QA package.

## Restore S704

Restore the previous folder and settings with the game closed. For exact installer recovery, unpack the separate recovery kit and run the following in its folder with the full S705 ZIP and Python 3.11 or newer.

```sh
python3 recover.py s705_to_s704 Weather_FX_S705_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S704.zip
```

Use a new output path. Check for EXACT_RECOVERY_PASS and SHA-256 `3bac27326ac5635d5e78460cf63b86b91b06b5bca62704f4106cda20c7eb4f41`.
