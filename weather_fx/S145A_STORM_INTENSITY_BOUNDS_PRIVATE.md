# S145A private storm intensity normalization

This pass does **not** claim to fix the visual appearance of the connected cumulonimbus/nimbostratus storm.

## Verified defect

A real Yellow 3D Fronts / Field 8 native scene with one persistent StormCell reported `precip=1.1186` at rain-core while the shader/ground/weather interfaces express normalized precipitation on [0,1]. Unit-grid inspection of the exact source showed 258 violations over 43,659 deterministic storm-footprint samples (maximum exactly 1.12).

## Fix

Clamp `precip*precipMaturityFor(c)` to [0,1] in `lib/StormCells.lua` after all modulation. This preserves early condensation-before-rain behavior, storm IDs, trajectory, physical cloud descriptors, all ten original 3D VDB families, 2D/3D/Fronts ownership and existing lighting.

## Gate

- Bounded canonical precip for source-derived ground/weather/rain signals.
- Matched Yellow/Crystal real native testing.
- All other changes (storm anatomy, self-shadowing, fog and multiple scattering) deferred until tested independently.

Public 8.5.6, S30, V10R363 and S117 remain protected. The tested fallback S142A is unchanged. Do not modify host, Battle Art, renderer or golden saves.
