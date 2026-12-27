# Weather FX S700 • 3D Fronts

Private test build, ART NO-GO. All runtime source is editable. This archive contains only Weather FX. No Houdini installation, new companion, extra setting or imported simulation cache is required.

## Install on Windows

1. Close the game. Back up your current Weather FX folder and settings outside the mods directory. Keep the original installer ZIP.
2. Extract the full S700 installer to a fresh `mods/weather_fx` folder with `main.lua` and `manifest.json` directly inside. Keep only one active copy. Leave Gen1Recomp and your voxel companion in place.
3. Select 3D Fronts. Start at the clear opening with POTATO, low cloud density, 12 steps and SIMPLE water. Let a bank approach and turn slowly beneath its edge. Check low layers, rain and storm flanks separately. Existing saved clouds may change shape as their volumes regenerate.
4. Keep Background Work and Shader Memory active. Recommended retains all seven Auto choices and raises the ray count to 32. To retreat from expensive options choose **Experimental Settings → Detail & Speed → RESTORE MINIMUM**, then press A twice. This keeps the weather clock. A blocked graphics call must finish before the menu responds.

## What to look for

This update keeps the seeded weather and boundaries from S698. Test the first approach, look straight up, and repeat turns under overcast and heavy rain. Storms compile the selected shader combination directly. The renderer reuses existing shader branches and can store large layers in smaller textures. A one-texel dry margin protects filtering. If the new sampling layout is unavailable, the mod can return to the original resolution. Small interpolation differences are possible. Rounded clouds and some hard-looking edges may still occur.

This build was tested with Linux software rendering. First use of a shader and turns in heavy rain can still hitch. Windows ROG Ally performance and final visual approval remain open. For comparison, keep the same resolution, time, weather and location on both versions.

## Roll back

Close the game and restore the backed-up Weather FX folder and settings. To rebuild the exact S698 installer from S700, extract the separate S700 recovery kit beside the full S700 ZIP and use Python 3.11 or newer with a new output filename.

```sh
python3 recover.py s700_to_s698 Weather_FX_S700_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S698.zip
```

Use the rebuilt archive only after EXACT_RECOVERY_PASS. Install in a fresh folder. The S698 full ZIP SHA-256 is `eab976c123bc3258b45314e218388df53046bcfee384c330000767a34c8e4647`.
