# Weather FX S707 • Revision B • Test build

This full ZIP contains the editable Weather FX mod. Close Gen1Recomp, back up your current Weather FX folder and settings and move the previous copy outside mods. Extract to a fresh mods/weather_fx directory with main.lua and manifest.json directly inside it. Keep one active copy. Leave the game and your voxel companion as installed.

For the lowest overhead, try 2D Weather with the flat overhead camera and POTATO quality. The 2D overlay on a first-person voxel map still loads the voxel world. S707 reduces repeated settings checks and water preparation in ordinary weather. Compare automatic weather and manual heavy rain after changing maps. Your existing settings are retained. This build does not change 3D Fronts tuning.

Try entering and leaving town and the Pokémon Center several times during rain. Check manual weather after reloading, coastline seams, waves, ice and Surf. First-use map or shader preparation can still pause the game. The separate QA archive includes raw measurements and limitations. Windows handheld testing and visual acceptance are still open. Private engineering build, ART NO-GO.

## Rollback

With the game closed, restore your previous folder and settings. To reconstruct the exact S706 installer from S707, extract the separate recovery kit and run the following with Python 3.11 or later from that folder. Use a new output path.

```sh
python3 recover.py s707_to_s706 Weather_FX_S707_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S706.zip
```

S706 SHA-256 `058a240c4ec4b224dcbf7fbc80bace9a6844535ce1e2be9effa3886380ba170e`.
