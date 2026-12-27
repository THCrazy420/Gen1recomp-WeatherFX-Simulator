# Weather FX S697 · World entry and 3D Fronts

8.5.7-dev.566-s697-stability-private. Private engineering build. Visual approval pending (ART NO-GO). This guide applies to S697. Older notes in the ZIP describe earlier checkpoints.

## Install

1. Close the game. Back up your current Weather FX folder, settings, profile and saves. Move the old Weather FX folder outside the mods directory.
2. Extract the complete ZIP into a clean `mods/weather_fx` folder. Put `manifest.json` and `main.lua` directly inside it. Use one copy of Weather FX. Keep your existing game and compatible voxel companion.
3. Choose 3D Fronts. Each supported launch uses a clear opening, POTATO, low cloud density, 12 ray steps and SIMPLE water. Leave the launch values alone for your first outdoor test. Let the clouds arrive, turn in place, and try reopening the menu.
4. If the game slows after changing options, choose **Experimental Settings → Detail & Speed → RESTORE MINIMUM** and press A twice. This returns the current session to its launch limits and releases resources for disabled tests. It keeps the weather clock and saved preferences. Restarting also restores the launch limits. A blocked graphics driver must finish its current call before the menu can respond.

## Settings that matter

- Leave Background Work and Shader Memory enabled. ALL TRIALS OFF disables those protections and is intended for comparisons. Recommended keeps all seven Auto selections and restores 32 ray steps. It releases the launch limits and can expose previously saved graphics options.
- For your next test, raise Front Cloud Ray Detail to 24 alone. Keep water on SIMPLE. Change one option at a time. An individual shader's first draw can still pause the game.
- Fine Cumulus and Folded Edges increase source size and work even at 12 steps. Seeded Structure, High Ice Cells and Mid Cloud Growth affect CPU generation too. Enabling Crown and Layer detail or Seeded Edges requires Seeded Structure.
- Sun & Moon Rays and Low Bank Light increase graphics work. At 12 steps the resolved low bank now uses fewer lighting samples away from the horizon. It can soften fine shadows. Higher step settings retain their previous sampling. The separate Light Sampling trial still starts at 48 steps. Experimental Desktop Shaders require a supported driver.
- Cloud Contact and Cloud Breakup are research paths. Contact admission can move to the next eight-second check after a late restore. The parent cloud remains available during a split calculation. Early Cloud Culling blocks two mixed fragment queues. Avoid turning every setting on at once for normal play.

## Roll back

Use the original S696 installer or extract the S697 recovery kit. In the recovery script folder, place the full S697 ZIP alongside the script and run the following with Python 3.11 or newer and a new output filename.

```sh
python3 recover.py s697_to_s696 Weather_FX_S697_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S696.zip
```

Wait for EXACT_RECOVERY_PASS. Reinstall in a clean Weather FX folder and restore your matching settings and save backups separately. No ROM, host, companion, save or profile is included.
