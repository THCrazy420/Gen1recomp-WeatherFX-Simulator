# Weather FX S706 • Revision B • Test build

This full ZIP contains the editable Weather FX mod. Close Gen1Recomp, back up your current Weather FX folder and settings and move the previous copy outside mods. Extract to a fresh mods/weather_fx directory with main.lua and manifest.json directly inside it. Keep one active copy. Leave the game and your voxel companion as installed.

For the lowest overhead, try 2D Weather with the flat overhead camera and POTATO quality. The 2D overlay on a first-person voxel map still loads the voxel world. Standard 3D Weather also benefits from the wind and ocean work. Your existing settings are retained. This build does not change 3D Fronts tuning.

Try entering and leaving town and the Pokémon Center several times during rain. Check the edges of the screen, weather behind dialogue, coastline seams, waves, ice and Surf. First-use map or shader preparation can still pause the game. The separate QA archive includes raw measurements and limitations. Windows handheld testing and visual acceptance are still open. Private engineering build, ART NO-GO.

## Rollback

With the game closed, restore your previous folder and settings. To reconstruct the exact S705 installer from S706, extract the separate recovery kit and run the following with Python 3.11 or later from that folder. Use a new output path.

```sh
python3 recover.py s706_to_s705 Weather_FX_S706_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S705.zip
```

S705 SHA-256 `0e1aed9c8084a4350753bc202495b66643fb9bcff3ac3cb2da40c08bc0cfcf26`.
