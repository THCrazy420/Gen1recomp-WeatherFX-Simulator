# Weather FX S669 · Living 3D Fronts

Private test build 8.5.7-dev.538. ART NO-GO. The public 8.5.6 release remains unchanged. All seven new trials default OFF.

## Install and see the changes

1. Close the game. Back up the mod folder and its matching profile. Use a copy of your save for these tests.
2. Extract this entire archive into a clean Weather FX folder under the host's mods directory. Check that manifest.json and main.lua sit directly inside the folder. Only one copy of weather_fx should be active. Keep your compatible voxel companion in its own folder.
3. Choose **Weather Style → 3D Fronts**, keep clouds ON and open **Experimental Settings**. Highlight **SEEDED SKY**. Press **A** once to arm and again to apply. Move to cancel. This sets the 28 individual trials below. Existing unrelated settings stay as they were.
4. Watch one bank cross a landmark before moving. Return to the same place after travelling. The regional forecast follows elapsed simulation time. Older clouds keep their birth conditions. Distant storms may miss you. Watch the path of their towers and where the falling rain fades.
5. To test separation of low cloud banks, keep **Early Cloud Culling** OFF and confirm **CLOUD SPLITS** the same way. This optional second action enables the breakup, evaporation and save paths with their prerequisites. Existing splits can keep moving after further admissions are turned off. Breakup is uncommon and requires repeated observations of the same bank.

Both actions are shortcuts to normal saved settings. ON means the options have been selected. Some render paths require the specialized software renderer. To undo a subset use the individual options. Resetting Experimental Settings resets the whole group, including older trials. For exact rollback restore your prior folder and matching profile together.

## What to look for

| Option | Effect and requirements |
|---|---|
| S664 Mature Cloud Breakup | S655 required. Tracks separation of previously connected dense stratocumulus regions before late decay. Thin wisps follow the adjacent material. |
| S665 Regional Cloud Forecast | S657 required. Uses saved time and seed to move three cloud layers and evolve humidity. Local gusts no longer redirect the entire sky. |
| S666 Moving Cloud Shadows | S632 and S662 required. Upper clouds cast directional shadows across lower clouds. This does not add landscape shadows. |
| S667 Evolving Storm Rainbands | S660 required. Thunderstorm and thundersnow showers and strikes follow the moving feeder towers. S661 enables surface contact. |
| S668 Cloud Crowns and Layers | S658 required. Cumulus crowns grow at unequal heights, altocumulus clusters bend and stratocumulus edges thin. Stratocumulus also needs S640. |
| S669 Background Cloud Generation | One additional CPU thread prepares approaching cloud volumes where supported. Turn this off first if CPU or memory pressure rises. |
| S669B Smooth Cloud Sampling | S632 required. Reduces curved bands in nearby clouds without increasing the number of ray steps. |

SEEDED SKY enables S590, S591, S607, S608Ambient, S614, S621, S624, S625, S629, S631, S632, S640, S641, S642, S643, S644, S645, S657, S658, S660, S661, S662, S665, S666, S667, S668, S669 and S669B. Individual settings remain editable. S643 takes precedence over the earlier S641 roll model. The opt-in forecast and storm logic can continue while drawing is hidden. A forecast or storm setting change mid-passage can produce a visible transition.

## Limits and rollback

The shader tests used LÖVE 11.5 with Mesa software OpenGL. S607, S632 and dependent lighting and sampling paths rely on that specialized receiver. The normal render path remains available elsewhere. The host may disallow threads. In that case normal foreground generation continues. A cold start, fast travel, dense clouds or a split can still stall. Some large banks look soft and tall towers can approach their volume ceiling. Rainbands are procedural and regional moisture is approximated. Native Yellow and Crystal gameplay, hardware and Android performance, companion compatibility and visual acceptance remain open.

The save repair records an empty cell until the original parent's expiry when a saved fragment group evaporates first. The optional forecast also stores a partial climate transition. Older saves are readable in the engineering fixtures. Reverting the installer alone cannot restore a profile.

Close the host, move the test folder outside active mods and restore the S663 folder and profile backup. The separate recovery archive reconstructs the untouched S663 ZIP from this exact ZIP or vice versa. Keep both originals. This archive contains editable mod sources and assets only. No host, companion, ROM or private saves are provided.
