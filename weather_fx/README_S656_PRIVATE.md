# Weather FX S656

**Private engineering checkpoint · 8.5.7-dev.525 · ART NO-GO**

This full editable mod is for Gen1Recomp. Public Weather FX 8.5.6 is unchanged. Keep the existing Weather FX folder and a matching backup of the entire save profile before testing. Use a disposable profile. Put the contents in a clean Weather FX mod directory with `manifest.json` and `main.lua` directly at its root. Avoid loading two copies or extracting one development version over another. Retain your existing compatible voxel companion. The package contains no game, host or saves.

## What to try

Select **3D FRONTS**, enable clouds and open **Experimental Settings**. All 71 registry preferences default OFF. The three new experiments work on ordinary stratocumulus. They need an accepted compact receiver, real terrain depth and a current source. The S631 receiver is restricted to known software configurations. Other systems may keep rendering the parent. A pending split can take multiple frames to upload. There is no forced split command.

| Setting | Key | Direct requirements | Behavior |
| --- | --- | --- | --- |
| Cloud Breakup Lighting | expS654 | S652, S642, S607 | Carries the parent material and illumination through a split. |
| Persistent Cloud Breakup | expS655 | S654 | Confirms changing 3D connectivity across multiple observations before admitting fragments. |
| Remember Split Clouds | expS656 | S654 | Keeps committed material and local erosion in the current save slot. |

Enable each prerequisite explicitly. The tested stationary profile used S591, S607, S608 Ambient, S614, S629, S631, S632 and S640 through S656 inclusive. S591, S645 and S653 add advection, moisture and selective erosion to that profile. Leave Early Cloud Cull and legacy material or lighting probes OFF. A requested option can remain inactive when its prerequisites, scene or platform are unsuitable.

Selecting 3D Fronts now honors that explicit selection after a manual weather choice. Returning to 2D or plain 3D preserves that choice. A very old save with only a hidden Fronts OFF preference may still need an explicit style selection.

## What remains experimental

S654 initially samples the original two volumes, then transitions to one set of moving crops over eight simulation seconds. The same ray integrates both contributions. There are at most four simultaneous groups with four parts each. Admission still needs recent eligible renders. Once committed, motion and evaporation continue on simulation time. Overlapping groups, ordinary neighbors and storms do not yet share a single optical integration. Appearance can be too round or faint. The handoff can be expensive.

Turning off S654 or S655 stops its rule for new splits. Committed material can continue while the registry stays active. Turning off S656 stops newly committed groups becoming durable. Existing saved groups are retained and can pause on reload or when the registry is disabled. Re-enable the prerequisites to resume. Pending splits save the parent. Native host save limits, interruptions and actual gameplay remain unverified.

## Rolling back

Close the host. Restore the complete previous Weather FX folder **and its original save profile together**. An old build cannot read the S656 extension. Loading a test save with it can omit transferred material. The separate recovery kit recreates the exact S653 installer from this release ZIP. It cannot reconstruct a changed player save.
