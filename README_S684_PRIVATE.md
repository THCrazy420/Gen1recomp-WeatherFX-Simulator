# Weather FX S684 · 3D Fronts

Private development build 8.5.7-dev.553. ART NO-GO. This is the current install guide. Earlier checkpoint guides in the archive describe their own builds. Public 8.5.6 remains unchanged.

## Install

1. Close the game. Back up the existing mod folder and its matching options, weather profile and save. Use a copy for testing.
2. Extract the full installer into a clean `weather_fx` folder under the host's mods directory. Check that `main.lua` and `manifest.json` sit directly inside that folder. Enable one copy of Weather FX. Use your compatible voxel companion in its own folder for world-space rendering. The Linux reference setup is Gen1Recomp 0.4.12 with DramaticShapeVoxelMod 1.11.2 for Yellow. The host can leave experimental mods disabled until you enable them. Weather FX requests the host’s background permission for preparing clouds. No ROM, host, companion or player data is bundled.
3. **S684 preserves preferences from S675 through S683.** If setup has never run or your installation predates S675, the existing one-time Recommended setup applies. On writable Gen 1 and Gen 2 installations it sets 104 options. These include 3D Fronts, visible clouds, 46 trials on, 35 off, 32 viewing samples and Early Cloud Culling off. Existing choices in those 104 options change. Sealed cartridges and Gen 3 skip the upgrade. Enabling the mod and granting host permissions remain your choice.
4. Recommended selects **every Auto value**. Graphics Quality, Weather Strength, Season and Time Source use Auto. Active Weather uses the automatic RANDOM value and clears a manual weather pin. Stronger Battle Weather uses DEFAULT, which follows the installed configuration. The hidden rendering compatibility setting stores Auto while the current style stays 3D Fronts. The weather ladder also returns to its automatic position. Seasons and the day/night system turn on. The clock follows the host if available, including a pinned host time. Weather FX does not change the host clock.
5. Automatic front control uses the full Director. Cloud type and family preview return to Director control. Auto Performance uses Balanced and Adaptive Subsystems is on. Weather texture and reflection detail, effect distance and simulation detail follow quality. Particle limits follow the active tier. A custom config.lua quality override still takes precedence. Cloud height, puff detail, target FPS and unrelated settings retain their previous values on upgrade.
6. Settings are shared across save slots in this installation. Once saved, later edits persist. Using a separate installation or restoring an older options backup can cause the upgrade to run again. To reapply the 104 choices, open **Experimental Settings → USE RECOMMENDED**. Press **A** twice when it says APPLY. ACTIVE means the choices already match. The main menu's Restore Recommended command also resets other Weather FX options.
7. To roll back, close the game and restore the matching previous mod, host options, profile and save. The recovery kit can reconstruct the exact S683 mod ZIP. Extract it alongside this ZIP and run `python3 recover.py s684_to_s683 Weather_FX_S684_FULL_INSTALLABLE_EDITABLE_NO_ROM.zip recovered-S683.zip`. On Windows use `py -3` in place of `python3`. A rebuilt installer cannot restore your previous settings or game progress.

## What to expect

On companions that draw the world and character shadows in separate passes, Weather FX now keeps both passes intact. The sun direction and shadow strength follow the celestial lighting when available. Older single-pass companions retain the existing fallback.

Three layers move with a regional wind forecast and local variation. Follow individual crowns and thinning edges past a fixed landmark. A storm can pass nearby without producing rain at the player's position. Rainbands, hail contacts and strike eligibility follow the storm. Hiding clouds keeps the regional simulation running.

**3D Fronts → Cloud Decks** controls height, puff detail and ray steps. Height changes affect new precipitation and strikes. Airborne particles retain their trajectories. Puff detail affects puff counts where used. Weather owns the area of cloud cover. Ray detail affects the view through supported volumes. Some rain and storm passes set separate limits. Try 24 steps if large banks slow down.

**Experimental Settings** has nine pages. SELECT shows the ID, dependencies and default. Counts show saved choices. NEEDS names a missing dependency. CULL BLOCKS means the mixed breakup queue is unavailable. FALLBACK means ordinary clouds use standard rendering on the reported device. Shader Memory and 22 specialized options report device support separately. This path is enabled on supported llvmpipe configurations. On other devices see Desktop Shaders below. These include separate Sun and Moon volume rays, cloud-on-cloud projection, smooth sampling and advanced rain optics. Shader identity, scene depth and the type of cloud also affect availability. The world forecast, general sky light and terrain projection work independently of this specialization.

### Performance in S684

During the initial outdoor load, two standard clouds can share the same background job. Each cloud keeps its own shape, identity and two growth stages. Only one job can be in flight. The game still controls when terrain is ready to show. An unavailable worker leaves the normal generation path available.

Projected light skips transparent parts of the shadow map. Uniform rain and hail can use a smaller program in ordinary 3D. Regional precipitation and contact textures still use their dedicated paths. The first use of a shader can still pause the game. No new setting or reset is required. See the accompanying test report for results.

### Performance in S683

When returning to Fronts, compatible cloud programs can stay in use while the next projected shadow field is prepared. The temporary lighting uses the same Sun and Moon colors as the previous fallback. If a program is missing or rejects a binding, the original path remains available. A first visit can still involve shader compilation.

This update also reduces repeated cloud calculations and water mesh work during movement. No new option is needed. See the engineering report for timing results and remaining limitations.

### Performance in S682

This checkpoint reduces work in the 3D Fronts cloud queue and in water geometry. The new Weather FX material covers only generated water details on supported outdoor OpenGL scenes with DramaticShapeVoxelMod 1.11.2 for Yellow. Consecutive details share shader bindings. Terrain, reflective liquid and characters retain their existing renderers. Scenes with additional lighting, special views or a visible voxel grid use the original detail path. Other companion versions keep that path as well. First-use shader and terrain costs can still be substantial.

Use the accompanying engineering report for measured results. Keep a copy of your original installer and profile.

### Performance in S681

The renderer spends less CPU time preparing cloud shapes, projected bounds and sunlight and moonlight. The simulation still updates offscreen clouds. The cloud sampling and lighting settings have not changed.

The water surface now resists very small wind fluctuations at the boundaries between 15° directions. The extra margin is 1° on supported renderers. A sustained shift still turns the waves and can require another shader compile. The near and distant surfaces now change direction together even during the same wave tick. Isolated ponds avoid unnecessary geometry uploads. On Gen1 renderers with a dedicated sky-only shader, ponds can continue reflecting the sky when depth textures are unavailable.

This work does not remove all first-use shader stalls. Keep the matching previous build, options and save while testing.

### Performance in S680

The sky reuses the weather simulation's cloud descriptions and limits screen work on supported OpenGL canvases. When the first precipitation is rain or hail, the game can use a smaller program. A later change to sand, ash or sleet can still require a shader compile. Existing skies, cloud ray counts and Recommended preferences are preserved.

### Performance in S679

Intact clouds skip a calculation that only changes their shape during dissipation. The sky and its shadows use the same rule. The world continues to advance all cloud layers at the same cadence. Dry skies can now skip two precipitation shaders. The first use of a new precipitation type may still pause briefly while its shader is built. Graphics caches may also need to refresh on the first run after an update.

### Performance in S678

Cloud preparation now sends smaller background jobs. The sky renderer reuses spatial lookup keys as the camera turns. The world continues to advance offscreen and the cloud sampling budget is unchanged. Connected coastlines use fewer draws and the water pass reuses fish geometry buffers. Changing a full preset can still take time while the renderer sets up new materials.

### Rendering improvements from S677

The renderer spends less work preparing cloud shaders, checks the experimental choices together, and reuses temporary shadow data. Cloud preparation rechecks source identity as the world moves. These changes keep the same cloud samples and the same weather settings. The first draw of terrain and water can still take several seconds with a cold graphics cache. A shader change can require another compile on the first run.

### Background preparation and water from S676

On compatible hosts, Background Cloud Generation (expS669) starts preparing nearby cloud pairs while the first outdoor area loads. It uses one worker and reserves up to 5,308,416 bytes of raw paired cloud data from the existing cache budget. This is a raw material limit. Working memory for recipes and the sampler is separate. The mod observes the existing loading screen without controlling its duration. The renderer still uploads both ages together. If permission is unavailable or a cloud is needed before preparation finishes, the normal path handles it.

Auto High uses the same four small texture sizes as Max when water texture detail follows quality. That uses up to 23,296 more texture bytes while on High and avoids a rebuild at promotion. Manual texture choices and manual tiers are unchanged. The renderer also reuses unchanged shoreline samples and terrain geometry. It checks the terrain heights before reusing a mesh and still redraws the moving cloud shadows. Shader changes may invalidate some driver caches on the first run. Initial terrain and water setup can still be slow.

### Rendering retained from S675

The renderer skips a single ordinary cloud only when the actual volume lies beyond the view and its 15-degree margin. The world keeps its clouds and shadow sources. Turning back can still require an upload. The separate Early Cloud Culling experiment stays off. It uses earlier, less accurate bounds.

This build also reduces repeated shader parameter transfers, prepares stratocumulus more efficiently, and checks cloud shadow geometry once per sun shaft mesh. Water creates ice and spray resources when those effects need them. The first appearance of a new effect or a new shader can take additional time. Driver caches can rebuild after a mod update.

### Startup changes retained from S674

Fronts no longer builds five legacy effect shaders during setup. The host menu and night sky share more work, and the generator skips provably empty regions. The visible clouds still use full paired volumes. On verified paths, generated cloud shaders omit unused storm code and compatible layers can reuse the same compiled program. Rain shields, disintegrating banks and diagnostic passes retain their own material rules. The voxel companion still prepares terrain and water on first entry. First use of a new material can take time.

**Detail & Speed → Shader Memory** (expS631) is part of Recommended. ON / COMPACT indicates eligibility for smaller standard cloud programs on supported desktop OpenGL 4.1+ devices. The optional advanced desktop lighting test stays off. The compiler checks the source and driver and keeps a fallback if the compact program is rejected. Disable Shader Memory and restart to compare the original desktop path.

### Cloud detail and shadows from S673

**Seeded Edges** refines small lobes and thinner fringes in the advancing cloud volume. Light and view rays use the same evolving density. On compatible clouds the directional light calculation now follows the viewing budget, from four intervals at 24 steps to five at 32 and seven at 48. Stratocumulus has its own finite path calculation. Its extra detail needs Stratocumulus Resolved Light and its specialized program. Enabling Independent Cloud Fragment Research pauses fine bank detail during breakup.

**Terrain shadows** now check for a surface both in front of and behind the estimated ground depth on supported opaque depth buffers. This keeps open sky and deep gaps clear. A second pass uses a temporary half-float mask. Unsupported setups keep the existing terrain path. Readable depth is unchanged.

**Generation and contact processing** take less CPU work on the reference setup. Fast travel and cold shader compilation can still stall. Contact research remains optional.

### Existing controls

**Cloud Shapes → Sheared Layers** (expS672Layers) gives cirrus, cirrostratus, cirrocumulus, altostratus and stratus different vertical shapes and gaps. Each volume uses the cloud's existing seed, species and shear. Cumulus grows through narrower rising cores into wider crowns. The cloud shader samples sunlight, moonlight and diffuse skylight separately. Passing organized storms develop shelves, surface gusts and spreading ice aloft.

**Detail & Speed → Efficient 24** selects 24 viewing steps and standard source resolution. It preserves your current seeded edges and lighting choices. If Occupied Grid uses fine cumulus, switch off that contact experiment first. **Cinematic 48** selects 48 steps, fine cumulus and the detailed shape options. It uses more memory and takes longer to build clouds. Neither shortcut changes your weather or time. Use Recommended reapplies the full 104-option profile described above.

**Background Work** uses the host's restricted job API on 0.4.12. The foreground path still handles visible demand, retries and texture uploads. Rapid turns and travel can cause stalls. A failed or unavailable worker leaves cloud generation on the main thread.

**Light & Shadow → Light Paths** uses the available scene depth. Voxel 1.11.2's normal TEST266 mode keeps an opaque depth buffer. Weather FX shades a bounded mesh following local terrain in this mode. Under readable depth, it can reconstruct visible surfaces such as buildings. No companion setting change is needed. Rain, hail and snow also test local support surfaces. Thin props and overhangs remain approximate.

### Seeded edges and desktop shaders

**Cloud Shapes → Seeded Edges** (expS671) starts on. It requires Crowns & Layers and Seeded Structure. It shapes both ages of the actual volume, including low banks with Low Cloud Banks on. Cumulus and altocumulus use the same fine detail for the silhouette and incoming light. Find Contacts pauses that extra shader detail so the material used for contacts stays consistent. The packed folds remain active. Changing this setting rebuilds affected volumes. Switch it off first if you notice new stalls or excess softness or grain. Other bug fixes remain active.

**Detail & Speed → Desktop Shaders** (expS671GPU) starts off. It requires Shader Memory. This test lets qualifying desktop OpenGL 4.1+ drivers try the specialized cloud lighting, moving shadows and rain optics. Expect possible first-use stalls. ON / GPU TEST means the device passed initial checks. Individual programs still require recognized source, driver and texture support. FALLBACK retains standard rendering. On llvmpipe the software path runs independently. For testing, apply Use Recommended first and enable Desktop Shaders last. Disable it and restart if unstable. No physical GPU has been verified here.

Repeated long trips can free capacity by rebuilding distant untouched clouds from their saved forecast. Clouds with changed material keep their state. Short, steep terrain transitions receive projected shadow strips. Rain checks the type and footprint of the cloud above each contact site. Thundersnow can use the storm canopy lighting.

### Recommended profile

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

This is a private development build. Native testing used Yellow on Linux with Mesa software rendering. The QA archive distinguishes native runs from fixed cloud studies. Crystal gameplay, hardware GPU speed, mobile stability, long sessions and artistic approval remain open. Keep matching settings and save backups. Public 8.5.6 remains unchanged.
