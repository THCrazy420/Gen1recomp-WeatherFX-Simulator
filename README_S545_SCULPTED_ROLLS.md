# Weather FX S545 · Sculpted Stratocumulus rolls

This private build adds a playable comparison for connected low cloud banks in 3D Fronts. It starts at **OFF** on a fresh installation. S537 is the protected rollback, S538 supplies the original screenshots, and public Weather FX is 8.5.6.

## Install and see the change

Install the complete ZIP with Gen1Recomp's normal mod installer, or extract it as a single `mods/weather_fx` directory with `manifest.json`, `main.lua`, `lib` and `assets` directly inside. Use one active Weather FX installation. Enable Weather FX for your game and use your 3D world renderer.

Select **3D FRONTS** in Weather FX. Under **3D FRONTS: CLOUD DECKS → STRATOCUMULUS BANKS**, select **SUNLIT ROLLS**. Allow the bank’s 3D textures to finish building. Compare **SCULPTED ROLLS** at the same outdoor viewpoint to see the change in cloud lighting. These two choices share the same generated geometry. **CONNECTED BANK** shows the earlier bank shape and lighting. All three previews use 24 camera-ray samples. **OFF** restores the previous settings. If the sky has a different cloud family, **AMBIENT CLOUDS (8 FAMILIES) → STRATOCUMULUS** selects the family for inspection. Return that separate option to **AUTOMATIC / DIRECTOR** for normal weather.

## Cloud shape

A world-space roll field bends and staggers wind-aligned bands within the existing cloud bank. Broad rounded lobes lower the underside, shorter shoulders break up their outline, and the intervening saddles thin the deck. It uses the same regional wind and formation identity for adjacent volume tiles and both stored ages. Within the denser material, smaller tilted cells vary the liquid-water density at two heights. The thin outer material keeps its existing density. Eye and light rays sample the resulting packed 3D densities. CONNECTED BANK and SCULPTED ROLLS use the same lighting. SUNLIT ROLLS corrects the scattering angle in the direct-light calculation for these sculpted banks. Facing toward the Sun or Moon brings the cloud’s forward scattering into view. Existing openings viewed at a grazing angle can move as the lower surface changes.

The 3D source change applies to eligible regional ambient Stratocumulus. All three comparisons opt into the shared generated-cloud renderer. Switching between the sculpted and sunlit choices reuses the same cloud textures. The host remembers the selected menu choice across restarts. The optional S544 regional diffuse cache has its own independent private switch. The storm director controls actual storm cells and precipitation.

## Review and recovery

The release is a private visual candidate. The accompanying review contains native captures, optical measurements and the build verification. Android performance and final art approval are open.

The S544 parent ZIP's SHA-256 is `fecdc0975dda21ccbaf2e60444f3ebfc5ae6c12f6be6cba6fd54cddd3ff1555a`. The protected S537 rollback has SHA-256 `5a055a82ea6d9b6bb26e6f2d13a055943975ec13d4c2139b8879ac9cd2eea5c2`.

[Original Yellow and Crystal screenshots](https://chatgpt.com/library?file_id=libfile_4de25a3a6dbc819184fe1465582f0975&account_id=personal) · [S544 parent build](https://chatgpt.com/library?file_id=libfile_6a3c635450c481918bdf224dc8b7a633&account_id=personal) · [Protected S537 recovery](https://chatgpt.com/library?file_id=libfile_ebe89f40aaa4819191f88c0cc1f9169e&account_id=personal)
