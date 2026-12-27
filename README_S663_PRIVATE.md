# Weather FX S663 • 3D Fronts

Private build 8.5.7-dev.532. ART NO-GO. This version improves how cloud volumes are generated and kept ready as you move through the world. It keeps S662 cloud shapes, seeds, experiment defaults, saves and mod identity. The S663 repairs apply when the corresponding paths run. There is no extra S663 switch.

## Install

Back up the existing mod folder and matching save profile. Use a disposable profile for testing. Close the host and unpack this ZIP into a clean Weather FX folder. Check that manifest.json and main.lua sit directly inside that folder. Keep your compatible voxel companion in its own folder. Load only one copy of weather_fx. This ZIP contains editable mod files and assets. Supply the existing host and companion separately.

## See the seeded clouds

1. Choose **Weather Style → 3D Fronts**. Leave clouds on and open **Experimental Settings**.
2. Enable **World-seeded cloud births (S657)** and **Seeded cloud structure (S658)**. For rolling low decks enable **Persistent stratocumulus material (S640)** as well. Existing clouds retain their birth identities. Watch new clouds form and move past a fixed landmark before travelling.
3. For moving regional systems, enable **Regional storm tracks (S660)** and then **Front precipitation contact (S661)**. A storm on the horizon may pass without rain at your position.
4. For upper decks shading lower layers, enable **Cloud dawn / night light (S629)** and **Cloud layer light paths (S662)** together. For accelerated time try **Accurate cloud advection (S591)**. Keep Early cloud culling off.
5. Turn slowly through a full circle and return to the landmark. Check for disappearing banks, changed shapes, abrupt lighting or stalls. Repeat after a reload. See README_S662_PRIVATE.md for the separate S659 mixed-material test and its prerequisites.

Experiments default off. The menu shows unmet requirements. S658 changes compact cumulus, altocumulus and eligible stratocumulus. The organized-storm generator is separate. Locking onto an area of clear sky does not force a cloud or a storm to spawn.

## Changes and limits

High-detail seeded layers can now finish in the background alongside full-size clouds. Prewarming follows each cell’s placement, patch offset and local drift. S662 light paths through mid-level altocumulus now follow the same patches, which can change the lighting below them. Texture uploads can recover from a transient failure while preserving a ready predecessor when revision handoff is active. Under memory pressure the cache favors retaining the packed material used by resident clouds. Computational shortcuts preserve both sampled ages and grid sizes.

A cold start, rapid travel or teleport can still force synchronous generation. Software-renderer checks do not establish native gameplay quality, desktop frame rate or Android performance. Approval and native testing remain open.

## Return to S662

Close the host, remove the test folder from the active mods directory and restore the previous folder and matching profile together. Never overlay one installation on another. The separate exact recovery kit can reconstruct the S662 installer from the untouched S663 ZIP or the reverse. It does not contain profile data. Public 8.5.6 remains unchanged.
