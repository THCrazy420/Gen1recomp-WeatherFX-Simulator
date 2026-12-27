# Weather FX S393 — AAA source anatomy, owner registration, and ray-bound parity (PRIVATE)

**Parent:** Exact S381 / `8.5.7-dev.264` complete editable archive. The S386 work is **visual-reference only** here: its exact latest editable source wasn't recovered, so this project never claims to be a byte-identical derivative of it.

**Public release:** 8.5.6 unchanged. **Private coded build:** S393 / `8.5.7-dev.269`; all new S387/388/389/390/392/393 trials default OFF. Artwork remains unapproved regardless of compile/native success.

## Evidence-driven changes

- S387, S390: eight original-frame-preserving 128 × 96 × 24 R16F Field-8 storm atlases. Eight frame paths for each candidate are derived from the original physical VDB, never a new billboard. Lowest 4 source layers unchanged, upper source mass 3D connected and non-touching at volume edges. No original atlas modified.
- S388: XYZ-domain-warped, non-lattice fine cirrocumulus ice support. Does NOT add 2D particles, and is an unapproved morphology trial. Native comparisons exhibit oblique streaks: **visual veto**.
- S389: connected, physically bounded 3D cirrostratus optical support. Native daylight result is too faint: **visual veto**.
- S391 diagnostic: existing S289 `source recovery mode 1` physically selects original Field-8 voxel optical material instead of the legacy procedural cloud union, revealing an undersized slim source. This is *test-driver state*, not default gameplay change.
- S392: source UV footprint is tied to the SAME StormCell's world precipitation dimensions under a private Cb-only source opt-in; storm cells, rain collision/physics, sunlight direction and Director are unaffected. No camera-dependent scaling.
- S393: correct the independently conservative Field-8 **ordered ray prism** to enclose the enlarged S392 3D source at identical world-to-voxel pitch, rotation, shear/eddy padding; otherwise source voxels outside legacy 1.81×core-radius bounds are never integrated. Same world-space light/media pipeline, no alpha gain or added ray pass.

## AAA reference methodology

References: Guerrilla Games Nubis³ (2023), and Epic Unreal Engine Volumetric Clouds. Their volumetric voxel and ray-marching approaches validate morphology in 3D density, correct view/light integration, volume-aware bounds, light transport, and source-space empty-space skipping. Weather FX is not claimed to implement full Nubis³ SDF acceleration or photoreal multi-scattering; those remain research options.

## Native QA constraints

Test the real Gen1Recomp 0.3.20 on actual user-owned cartridge-derived Yellow BA 1.11.0 and Crystal BA 2.1.2, disposable copies of the protected Fly-enabled golden saves, Advanced palette, 1024×768. Original `love.graphics.captureScreenshot` outputs only, separate screenshot QA ZIP. Software OpenGL is **not a physical GPU/Android performance certification**. Storm tests inject a fixed physical StormCell; they do not prove natural Director lifecycle. All relevant experimental flags OFF except the designated, matched A/B controls; parent always remains available for one-click rollback.

## Remaining AAA visual gates

Full-coverage native multi-angle source silhouettes, materially dense connected Cb/anvil instead of wisps, broad continuous nimbostratus, non-streaky Cc, visible continuous cirrostratus, lower/mid family distinct morphology, realistic front→precip footprint, 15° derender and physical GPU 128-step budgets. No art approval yet.
