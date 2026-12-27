# Weather FX S702 • 3D Fronts

Private test build, ART NO-GO. All runtime source is editable. This archive contains only Weather FX. No Houdini installation, new companion, extra setting or imported simulation cache is required.

## Install on Windows

1. Close the game. Back up your current Weather FX folder and settings outside the mods directory. Keep the original installer ZIP.
2. Extract the full S702 installer to a fresh `mods/weather_fx` folder with `main.lua` and `manifest.json` directly inside. Keep only one active copy. Leave Gen1Recomp and your voxel companion in place.
3. Select 3D Fronts. Start at the clear opening with POTATO, low cloud density, 12 steps and SIMPLE water. Let a bank approach and turn slowly beneath its edge. Check low layers, rain and storm flanks separately. Existing saved clouds may change shape as their volumes regenerate.
4. Keep Background Work and Shader Memory active. Recommended retains all seven Auto choices and raises the ray count to 32. To retreat from expensive options choose **Experimental Settings → Detail & Speed → RESTORE MINIMUM**, then press A twice. This keeps the weather clock. A blocked graphics call must finish before the menu responds.

## What to look for

Compare a full turn under heavy rain at the same resolution, position, weather age and time of day. Also check the first approach to a distant rain band, then try the three high-detail controls together. Watch for a long first frame, missing precipitation, edge seams and a change of illumination during rotation.

The new shader reuses the current cloud column for vertical skylight only when there is no storm core or flank. Angled sunlight and moonlight sample their own paths. The existing shader remains available for unsupported material combinations and driver rejection. Circulating storm clouds keep the S701 lighting path. Distant rain now builds only the shader it uses. A first encounter with nearby drops, a new sky material or a different graphics setting can still pause while the driver prepares it. Performance on Windows and final visual approval remain open.

## Roll back

Close the game. Restore your backed-up Weather FX directory and settings. To recover the original installer, extract the separate S702 recovery kit beside the full S702 ZIP and run this with Python 3.11 or newer in that folder.

```sh
python3 recover.py s702_to_s701 Weather_FX_S702_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S701.zip
```

Check for EXACT_RECOVERY_PASS. The original S701 SHA-256 is 7d7ac2990c0350540429a45c0e6a11b231948860bad47230691832f83cc854be.
