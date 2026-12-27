# Weather FX S673 · 3D Fronts

Private development build 8.5.7-dev.542. ART NO-GO. This is the current install guide. Earlier checkpoint guides in the archive describe their own builds. Public 8.5.6 remains unchanged.

## Install

1. Close the game. Back up the existing mod folder and its matching options, weather profile and save. Use a copy for testing.
2. Extract the full installer into a clean `weather_fx` folder under the host's mods directory. Check that `main.lua` and `manifest.json` sit directly inside that folder. Enable one copy of Weather FX. Use your compatible voxel companion in its own folder for world-space rendering. The Linux reference setup is Gen1Recomp 0.4.12 with DramaticShapeVoxelMod 1.11.2 for Yellow. The host can leave experimental mods disabled until you enable them. Weather FX requests the host’s background permission for preparing clouds. No ROM, host, companion or player data is bundled.
3. A fresh profile starts in **3D Fronts** with clouds visible, height High, 32 viewing samples and 46 of 81 Fronts trials selected. Early Cloud Culling stays off. GPU and scene requirements still apply.
4. On an existing profile, choose **Weather Style → 3D Fronts**, turn **Clouds** on and open **Experimental Settings → USE RECOMMENDED**. Press **A** twice if the row says APPLY. Moving cancels confirmation. ACTIVE means the choices already match. Explicit saved ON and OFF values win on upgrade. Missing settings inherit the new defaults. This shortcut resets trials, culling and ray detail while preserving your clock, visibility and other preferences.
5. For exact rollback, close the game and restore your previous folder **and** the matching backed-up profile. The separate recovery kit reconstructs the original S672 archive from this ZIP. It cannot reverse time, weather or save changes.

## What to expect

Three layers move with a regional wind forecast and local variation. Follow individual crowns and thinning edges past a fixed landmark. A storm can pass nearby without producing rain at the player's position. Rainbands, hail contacts and strike eligibility follow the storm. Hiding clouds keeps the regional simulation running.

**3D Fronts → Cloud Decks** controls height, puff detail and ray steps. Height changes affect new precipitation and strikes. Airborne particles retain their trajectories. Puff detail affects puff counts where used. Weather owns the area of cloud cover. Ray detail affects the view through supported volumes. Some rain and storm passes set separate limits. Try 24 steps if large banks slow down.

**Experimental Settings** has nine pages. SELECT shows the ID, dependencies and default. Counts show saved choices. NEEDS names a missing dependency. CULL BLOCKS means the mixed breakup queue is unavailable. FALLBACK means ordinary clouds use standard rendering on the reported device. The 23 marked extensions need a verified specialized shader for their ordinary-cloud effects. This path is enabled on supported llvmpipe configurations. On other devices see Desktop Shaders below. These include separate Sun and Moon volume rays, cloud-on-cloud projection, smooth sampling and advanced rain optics. Shader identity, scene depth and the type of cloud also affect availability. The world forecast, general sky light and terrain projection work independently of this specialization.

### New in S673

**Seeded Edges** refines small lobes and thinner fringes in the advancing cloud volume. Light and view rays use the same evolving density. On compatible clouds the directional light calculation now follows the viewing budget, from four intervals at 24 steps to five at 32 and seven at 48. Stratocumulus has its own finite path calculation. Its extra detail needs Stratocumulus Resolved Light and its specialized program. Enabling Independent Cloud Fragment Research pauses fine bank detail during breakup.

**Terrain shadows** now check for a surface both in front of and behind the estimated ground depth on supported opaque depth buffers. This keeps open sky and deep gaps clear. A second pass uses a temporary half-float mask. Unsupported setups keep the existing terrain path. Readable depth is unchanged.

**Generation and contact processing** take less CPU work on the reference setup. Fast travel and cold shader compilation can still stall. Contact research remains optional. No new switch or save migration is required.

### Existing controls

**Cloud Shapes → Sheared Layers** (expS672Layers) gives cirrus, cirrostratus, cirrocumulus, altostratus and stratus different vertical shapes and gaps. Each volume uses the cloud's existing seed, species and shear. Cumulus grows through narrower rising cores into wider crowns. The cloud shader samples sunlight, moonlight and diffuse skylight separately. Passing organized storms develop shelves, surface gusts and spreading ice aloft.

**Detail & Speed → Efficient 24** selects 24 viewing steps and standard source resolution. It preserves your current seeded edges and lighting choices. If Occupied Grid uses fine cumulus, switch off that contact experiment first. **Cinematic 48** selects 48 steps, fine cumulus and the detailed shape options. It uses more memory and takes longer to build clouds. Neither shortcut changes your weather or time. Use Recommended returns to 32 steps and restores all trial defaults.

**Background Work** uses the host's restricted job API on 0.4.12. The foreground path still handles visible demand, retries and texture uploads. Rapid turns and travel can cause stalls. A failed or unavailable worker leaves cloud generation on the main thread.

**Light & Shadow → Light Paths** uses the available scene depth. Voxel 1.11.2's normal TEST266 mode keeps an opaque depth buffer. Weather FX shades a bounded mesh following local terrain in this mode. Under readable depth, it can reconstruct visible surfaces such as buildings. No companion setting change is needed. Rain, hail and snow also test local support surfaces. Thin props and overhangs remain approximate.

### Seeded edges and desktop shaders

**Cloud Shapes → Seeded Edges** (expS671) starts on. It requires Crowns & Layers and Seeded Structure. It shapes both ages of the actual volume, including low banks with Low Cloud Banks on. Cumulus and altocumulus use the same fine detail for the silhouette and incoming light. Find Contacts pauses that extra shader detail so the material used for contacts stays consistent. The packed folds remain active. Changing this setting rebuilds affected volumes. Switch it off first if you notice new stalls or excess softness or grain. Other bug fixes remain active.

**Detail & Speed → Desktop Shaders** (expS671GPU) starts off. It requires Shader Memory. This test lets qualifying desktop OpenGL 4.1+ drivers try the specialized cloud lighting, moving shadows and rain optics. Expect possible first-use stalls. ON / GPU TEST means the device passed initial checks. Individual programs still require recognized source, driver and texture support. FALLBACK retains standard rendering. On llvmpipe the software path runs independently. For testing, apply Use Recommended first and enable Desktop Shaders last. Disable it and restart if unstable. No physical GPU has been verified here.

Repeated long trips can free capacity by rebuilding distant untouched clouds from their saved forecast. Clouds with changed material keep their state. Short, steep terrain transitions receive projected shadow strips. Rain checks the type and footprint of the cloud above each contact site. Thundersnow can use the storm canopy lighting.

### Fresh profile

| Page | Selected trials |
|---|---|
| World & Weather | S657, S665, S614, S660, S667, S661 |
| Cloud Shapes | S658, S668, S671, S621, S584, S672Layers, S590, S640, S643, S645, S608Ambient, S644 |
| Light & Shadow | S629, S662, S632, S666, S642, S669B |
| Detail & Speed | S669, S607, S631 |
| Rain Cloud Shape | S592, S593, S595 through S602 |
| Rain Cloud Light | S603, S604, S605, S630, S634 through S638 |
| Storm Decay, Cloud Contact, Cloud Breakup | All off |

S584 replaces S582 and S583. S590 replaces S585 through S587. S643 supplies the roll structure from S641. Those six older selectors no longer control a separate material. Their original saved keys may remain for rollback. Alternative Sun taps S588 and backup advection S591 remain available when their successors S629 and S665 are disabled.

### Comparisons

**ALL TRIALS OFF** keeps ray detail and turns off the 81 trials and early culling. Reapply USE RECOMMENDED to return. To compare presets from identical conditions, start each from the same copied profile. Existing weather has a history. Switching a setting cannot restore expired material.

* **Detail & Speed → Fine Cloud Detail** adds S624 and S625. Expect more memory and more than twice the cold source cost in the software fixture. Disable Background Work first if the worker puts pressure on memory.
* **Cloud Contact → Test Contact** enables shared material for eligible isolated pairs. Processing both sources can cause stalls.
* **Cloud Breakup → Cloud Splits** enables persistent low-bank separation. Leave Early Culling off. A split can take time and is never guaranteed. Keep a copy of the original save.
* **Storm Decay** remains a separate test of held vapor and local dissipation. Terminal storm appearance still needs live review.

## Review status

This is a private development build. The latest native checks used Yellow, the Linux host and Mesa software rendering. The QA archive separates native captures from controlled cloud and lighting studies. Crystal gameplay, hardware GPU speed, mobile stability, long play sessions and artistic approval remain open. The optional contact solver supports isolated pairs. Its high-resolution paths can stall. Keep a matching options and save backup for every build.
