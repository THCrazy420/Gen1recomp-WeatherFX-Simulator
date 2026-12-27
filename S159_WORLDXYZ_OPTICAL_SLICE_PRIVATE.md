# S159 — private GPU world-XYZ material provenance (AAA Gate A)

This diagnostic is **not cloud art**. It is a mod-only, Field8-only, OFF-by-default inspection of the very same shader-density functions that feed the front-owned renderer. It does not modify the original animated VDB frames, host, Battle Art, StormCells, rain, sun/shadows, saves or normal 3D modes.

`CinematicAtmos._S159WorldSliceMode`: 0/default OFF; 1=RGB original conditioned VDB / S94 source / S155+ wet root; 2=RGB wet root / source-derived ice / StormCells rain; 3=RGB combined source / updraft / clear sector.

`CinematicAtmos._S159WorldSliceY`: numeric physical world Y of the selected constant-elevation plane; all channels sampled **at exactly `cameraPos + ray * t`**, with `t=(sliceY-cameraPos.y)/ray.y` after the existing world AABB+storm-oriented bounds. This makes the probe world anchored (not a picture-space mask), but the camera naturally determines what portion of the world-space plane is visible. The drawn colors are diagnostic and alpha-composited by the game; do NOT calculate numeric density from framebuffer RGB. For numeric density, supplement with shader float readback / calibration before production acceptance.

The shader has one early-return inspection branch and zero added texture evaluations during normal gameplay. Gate requires the protected S156 opt-in anatomy and source-specific S149 material owner.

**Cautions:** An isolated slice has no proof of volumetric continuity, correct cloud beauty, or even a passable storm silhouette. All actual source domains must be interpreted against S157 C01/C03/C06/C07 and S158 voxel-height remapping. Continue to Gate B source-conditioned, fully volumetric Cb tower with anvil, and full native FPV/yaw/pitch outside views; veto broad disk, tubes, flat cutoffs and disconnected base.
