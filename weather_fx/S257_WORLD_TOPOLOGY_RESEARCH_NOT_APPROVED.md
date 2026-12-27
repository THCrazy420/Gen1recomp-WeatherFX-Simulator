# Weather FX S257 / 8.5.7-dev.154 — PREVIEW ONLY

Hypothesis after S256 full gallery: current 3D Sc/Ac saturates into gray sheets while Cc is rendered as repeated 2x2 spherical cloudlets. Replace exact 3D material for Sc, Ac and Cc ONLY while manually selected; do not modify other genres, weather, StormCells, VDB assets or sun/sky. WMO: Sc larger shaded rolls/gaps; Ac smaller clusters/laminae; Cc thin nearly unshaded fine grains/ripples. AAA: voxel/density macro before small-scale erosion, no primitive bubbles.

New *nonpersistent* `_S257FamilyTopologyManualTrial`: 0 OFF (all public/private baseline images identical), 1 Sc only, 2 Ac only, 3 Cc only, 4 all. The 3D material samples deterministic advected world fields, independent XYZ projected noise; it is camera-independent and physically finite. Same densityAt used for source ray and light rays. Avoid turning the user's AAA art requirements into generic fBm labels. This is a geometrical experiment only; judge using matched genuine Yellow/Crystal 3D captures (front, underside, horizon, long distance), restoring OFF.

No evidence of visual quality or performance until native images and metrics checked. Protect S244 comparator, S255 source, S256 192 original native buffers, ten original VDB masters, cirrus S190-192.
