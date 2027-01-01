# Weather FX Simulator for Gen1Recomp

## Choose a weather style

- **2D Weather** draws screen effects and hides them while paused.
- **Standard 3D** (formerly 3D Weather) uses world-space effects and one overhead cloud layer. Cloud coverage follows the active weather.
- **Dynamic Fronts** (formerly 3D Fronts) simulates moving weather systems with clouds and storms that develop across regions.

Your existing style stays selected when you update.

## Updating an existing installation

**Back up any hand-edited files first.** The launcher replaces the mod folder and can remove a custom `config.lua` or extra files. Keep a copy outside `mods/` with your previous version and a backup of your options and saves. Review local overrides before restoring them.

1. Use **Check for updates** on your existing Weather FX and accept the update. Keep the same profile, `options.lua` and `mod_storage`. Leave the mod installed.
2. The 8.5.8 release from MrKrisSatan keeps the ID `weather_fx` and points subsequent checks at [Weather FX Simulator](https://github.com/THCrazy420/Gen1recomp-WeatherFX-Simulator/releases).
3. After installing 8.5.8, reopen the launcher and check again for 8.5.9 or later. Users already on Weather FX Simulator can install the newer version directly. A pinned cart follows its own update source.

Existing saved choices take priority, including 2D, Standard 3D, Dynamic Fronts, weather, quality, audio and experiments. If a previous build temporarily lowered graphics, the saved higher settings can now become active. **Restore Minimum** lowers Dynamic Fronts graphics for one session. **Use Recommended** deliberately replaces the affected settings. Neither action runs on upgrade. Weather saved by name takes priority if an older version used a different numeric position. Missing options use current defaults.

## First install or manual update

Close the game. For a manual replacement, back up and move the old copy outside `mods/` before importing. Do not keep two copies or uninstall through the launcher. Choose **Import mod .zip**, select the full `weather_fx-<version>.zip` release asset and enable Weather FX. Alternatively extract it to a clean directory with `mods/weather_fx/manifest.json` alongside `main.lua`, `lib/` and `assets/`. Keep your original mod directory name on manual replacement.

On a completely new profile, Dynamic Fronts begins with a clear opening, Potato quality, 12 near-cloud steps and Simple reflections. Raise detail in the menu when ready. High settings can still increase startup time and memory use. The experimental weather renderer is still under visual testing.

Supply your own game and ROM. Voxel support requires a separate compatible companion. This archive contains only the editable Weather FX mod. To roll back, close the game and restore your backed-up folder and options. Earlier checkpoint notes are historical.
