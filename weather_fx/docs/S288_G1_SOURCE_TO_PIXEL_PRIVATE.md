# S288 / 8.5.7-dev.178 — G1 Source to pixel forensic trial (PRIVATE)

**OFF by default. No public release/art promotion.**

`CinematicAtmos._S288SourceDebugMode = 0..6` is QA-only, not persisted or exposed in settings. Modes: 1 original source-core world-ray hit/bounds, 2 original 3D source UVW, 3 conditioned original VDB density peak/mean/hit fraction, 4 Beer integrated core optical alpha, 5 Ns shield optical alpha, 6 source/shield/combined alpha (RGB).

Mature Field 2 / Field 6 / Field 8 source selection is via existing persistent StormCell source hashes, not a new cloud owner. The shader samples original Texel arrays and the exact same world XYZ for source and sun. Normal rendering bypasses all diagnostic work. Dynamic CPU contract stores exact animation source frames/blend and world axes while debug is active.

Diagnostic heatmap image RGB is normalized for examination. Screenshot RGB is not calibrated floating optical density (GBA palette/render pipeline may apply transformations). The default visual source artwork is still not AAA-approved. Native Yellow and Crystal multi-angle evidence needed.
