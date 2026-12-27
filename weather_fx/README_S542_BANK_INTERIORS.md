# Weather FX S542 · private Stratocumulus bank interiors

S542 is an opt-in, private engineering study. The public version is 8.5.6. The experimental switches default to OFF. The art status is ART NO-GO. Use S541 for a direct source comparison, S538 as the earlier visual checkpoint, and S537 as the protected rollback.

## Install and compare

Use this complete editable ROM-free ZIP as a Weather FX content mod in a separate, compatible Gen1Recomp profile. Its manifest.json and main.lua sit at the ZIP root. Use the external QA driver from the companion native study to recreate the tested camera and light. The tested host is Gen1Recomp 0.3.20 with the Advanced/GBA redpp palette in both Yellow and Crystal. Cartridge and save files are supplied separately by the owner.

To select the experimental source in a session already using generated ambient Stratocumulus, enable the existing S531, S538, S540 and S541 source trials plus the new S542 session switch. The actual driver also selects the comparison's optics and frame controls.

```lua
local Gen = G.mods.exports.weather_fx.lib.require('CloudVolumeGenerator414')
Gen._S531AllGenusSourceAnatomyTrial = true
Gen._S538ShearedStratocumulusDeckTrial = true
Gen._S540StratocumulusFoldTrial = true
Gen._S541RegionalStratocumulusTrial = true
Gen._S542RegionalScBankTrial = true
```

Turn off the last switch for the S541 comparison. Allow the resident volume scheduler to switch to the new age-pair. Restart without the diagnostic driver to use the normal shipped settings.

The core of the experiment is lib/RegionalScBank542.lua. It uses the original S541 density and column helpers exposed by lib/RegionalStratocumulus541.lua. The incoming bank source is selected by lib/CloudVolumeGenerator414.lua. Weak original columns keep their original material. Established banks can grow a deeper, irregular underside and a higher crown. Neighboring owners retain S541’s shared world registration. The Sun/Moon, sky illumination, exposure, and framebuffer path come from the existing renderer. The companion study distinguishes source density and optical depth, visible shading, and open sky. The findings and exact recovery kit accompany the installer.
