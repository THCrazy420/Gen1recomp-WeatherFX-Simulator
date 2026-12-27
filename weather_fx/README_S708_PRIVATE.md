# Weather FX S708 • Private test

This is the complete editable Weather FX mod. Close Gen1Recomp, back up your current Weather FX folder and settings and move the previous mod outside mods. Extract the ZIP to a clean mods/weather_fx directory. Check that main.lua and manifest.json are directly inside. Only one copy should be active. Your game and voxel companion stay as installed.

For lower-end devices, try 2D Weather with a flat camera and POTATO quality. Choosing 2D on a voxel map still loads the voxel environment. Existing settings are retained. Standard 3D Weather also uses the shoreline changes. No 3D Fronts tuning changes are included.

Try walking between town and the coast and entering an interior during rain. Turn through a full circle at the water and watch the edges of the view. Check spray, waves and rain after crossing a map seam. First use of a voxel room may still pause. See the engineering report for test scope. Windows handheld testing and visual acceptance remain open. Private build, ART NO-GO.

## Rollback

Close the game and restore your previous mod folder and settings. To recover the exact S707 installer, extract the separate recovery kit and use Python 3.11 or later from that folder with a new output path.

```sh
python3 recover.py s708_to_s707 Weather_FX_S708_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S707.zip
```

S707 SHA-256 `e6f4180e65e31c14038e4577336ab30c2960efcc0fd43811fcaf1d32e63e5bae`.
