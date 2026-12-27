# Weather FX S415 — real per-owner ambient 3D volume routing (PRIVATE, ART UNAPPROVED)

## The objective is a system, not one reference cloud

S415 extends S414's true 3D, ten-genus density generator to the **existing ordinary
family 3D ray-march renderer**. It does not add a fake overlay, a second weather
simulation, a camera-attached object, or new authored fixed atlas per family.

- `lib/CloudVolumeBinding415.lua` qualifies actual resident volume descriptors
  by genus, shader mode and persistent world owner. It rejects the old
  family-global floating aggregate, detached StormCell wisps, distant mega-bank
  and mismatched modes. When a physical storm tier is active, nimbostratus and
  cumulonimbus retain authoritative physical StormCell ownership.
- The existing cloud-family region aggregator may split resident descriptors
  into **world-lattice, formation-seed keyed buckets**. Only the private S415
  flag enables this, preventing one enormous centering family-wide cloud.
- Generated 3D volumes are delivered through the existing `frontNativeCbA/B`
  source textures, with a separate `s415AmbientGeneratedValid` shader gate.
  The real cloud density function samples UV XYZ on the resident volume's
  **world-owned** proxy and retains the existing ray-march/light transfer.
  The full storm source still uses its separately verified S414 strict gate.
- `CloudVolumeGenerator414` now has a **GLOBAL** four-R16F-slices-per-frame
  budget regardless of simultaneous cloud count; a deterministic fair worker
  queue; maximum twelve resident owners; and a no-thrash fallback when every
  slot is recently visible. The original source stays in place until both 3D
  GPU textures exist, then the generated pair binds transactionally.
- New cloud art/renderer option `CinematicAtmos._S415AmbientGeneratedVdbTrial`
  is **false by default**, as is S414, S411, S410 and earlier unapproved art.

## Real limits

The S415 generative density shapes are still an engineering candidate, not AAA
cloud artwork. Registered 3D clouds need true source-matched directional/sky
lighting, gradual initial handoff, stable birth-time weather persistence through
cache eviction and cold save, full native all-ten-family visible passes,
source-owned 3D rain shields and evaluated physical-GPU frame budgets. Ordinary
regions are currently grouped within original persistent descriptor lattice
rather than fully independent per-cloud 3D proxy meshes. These grouped regions
are **not yet** all ten fully qualified for native on-screen visuals.

Hardware 128-ray performance is NOT measured by Gen1Recomp software OpenGL.
Use genuine, original Yellow/Crystal screenshots and real draw receipts. Do not
substitute offline plots for acceptance. Keep the exact S414 parent, S413 source,
public 8.5.6, protected original assets and game saves independent.
