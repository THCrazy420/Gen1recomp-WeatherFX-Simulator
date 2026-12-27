# Weather FX S343 / 8.5.7-dev.233 — PRIVATE experimental cloud-family silhouette trials

The authoritative previous baseline is S340 / 8.5.7-dev.230, with an intact full source ZIP and native 80-buffer ten-family QA. S343 is based exactly on S340. Three opt-in changes live in `lib/voxel_atmos/CinematicAtmos.lua`:

1. `_S341StormFamilySourceSeparationTrial`: nimbostratus physical shield no longer samples Cb convective 3D VDB when ON; Cumulonimbus retains VDB. Does not alter precipitation or cloud owner.
2. `_S342LayerEdgeTopologyTrial`: world-anchored superellipse ambient sheet/veil perimeter; targets hard rectangular high-cloud edge.
3. `_S343HighIceClusterTrial`: cirrocumulus 3D ice grains get irregular anisotropy and mesoscale modulation; does not spawn clouds.

**ALL OFF BY DEFAULT.** Current test: Yellow/Crystal original native cirrocumulus and cirrostratus A/B in disposable QA only, using 76% forced ambient coverage to expose anatomy. S343 cirrocumulus shows a modest but insufficient morphology change. S342 cirrostratus still exhibits polygonal/cellular textures. S341 physical storm A/B was attempted but the software GL scene stalled before source ON capture, so don't claim it visually passed. Original Yellow/Crystal existing physical storm evidence in S340 is available and remains the negative comparator.

Known blockers: Ns/Cb silhouette and depth differentiation, massive low-deck blankets, cirrostratus polygon texture, cirrocumulus repetitive beads, cloudy sunset optics, normal Director visibility, 128-ray physical GPU performance.

Never overwrite 8.5.6 public, S282 preferred visual rollback, S312 native rollback, S340 coded source, or other protected checkpoints. No ROMs or golden saves are included. All experiments are unapproved.
