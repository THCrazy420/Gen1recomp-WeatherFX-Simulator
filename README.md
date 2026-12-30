# Weather FX S716 for Gen1Recomp

S716 is a private test build. The Dragonstorm shader keeps the S715 ice crown, wind shear and lighting. It reuses information about adjacent towers and skips work outside the ice, shelf and cloud boundaries. Launch still uses a clear sky and minimum settings.

For the new tornado visuals, enable **Tornadoes** during **Gale** and choose **Dynamic** in **3D Tornado Detail**. For more detail choose **Cinematic**. Look up at the base of the storm to see the irregular cloud fragments rotating around the funnel. Water produces spray and land produces dust. Classic uses the earlier renderer. Back up your save before testing close contact. Tornadoes can pick up the player and move them between maps.

The thunder mix follows the direction and distance of a strike, including when you turn before it arrives. Dragonstorm and Psychic Storm sound different at close range. With wind and thunder enabled, listen for the movement of the charged air as the storm passes. Headphones may make the effect easier to hear. The speakers, sound driver and spatial audio configuration affect positioning. Weather SFX controls overall volume and Thunder and Wind have separate settings.

The nine wx_ assets from S715 remain intact. Six are original Sound effects and three are spatial remasters of existing thunder recordings. The original recordings remain available for fallback. This version awaits Windows testing and visual approval.

## Install

Back up Weather FX and its settings with the game closed. Move the previous copy outside the active mods folder. In the launcher select **Import mod .zip**, select the downloaded ZIP without extracting it and enable one Weather FX copy.

For manual installation, extract into a clean folder so that `mods/weather_fx/manifest.json` and `mods/weather_fx/main.lua` are directly next to one another. Keep the assets and libraries with them. To roll back, close the game, remove this copy and restore your backup.

You supply the game and ROM. The voxel companion is separate. No game or voxel files need editing. See CHANGELOG.md for the current changes. Earlier checkpoint notes are historical.
