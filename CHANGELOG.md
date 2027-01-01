## 8.5.14 — Simpler Dynamic Fronts settings

- Open Clouds and Light for the main cloud controls. Find storm movement under Storm Settings and optional cloud tests under Advanced.
- Combine related experimental switches into effects with one confirmation. Custom keeps a mixed selection. Press A twice for the complete effect or Left then A to switch a mixed effect off. Select shows requirements. Moving away cancels confirmation.
- Cinematic Clouds restores sculpted edges, layered banks, fine cumulus, lighting, shadows, wisps and rain detail with at least 48 ray steps. It keeps higher step counts and the saved switches for optional tests. A selected test can resume when its requirements return. It can cost more memory and time.
- Keep existing saved preferences, first-install settings and rendering code. Only show fallback controls when they can be useful. A previous Early Culling selection can be turned off under Performance, Cloud Rendering.
- Fix help text cut off after ten lines. Use Left and Right to read additional pages.
- The flat compatibility schema retains individual keys for older hosts and existing saves.

## 8.5.13 — Dynamic Fronts storm activation and camera turns

- Draw the first regional cloud immediately. On a cold economy program, start distant rain shafts one rendered frame later and detailed terrain shadows after two frames. Local precipitation and lightning stay active.
- Share the full storm density evaluator across direct and sky lighting. Keep the original six sky directions, near-face relief and cloud material. Fall back to the earlier lighting program if the driver rejects the shared version.
- Use a 40% linear resolution first pass on eligible overhead storms. High and Max still trace contours, the horizon and sharp contrast at native resolution. Pair interior lighting samples while retaining density integration. Keep full-detail refinement on active flashes.
- Reuse the terrain shadow shader after Clouds is switched back on. Handle split ground meshes, bound shadow grid work and reduce unnecessary calculations in rain and precipitation.
- Reuse compatible programs when switching Cloud Evaporating Wisps and, on the verified software renderer, Cloud Shader Memory Fix. The desktop Off option keeps the full original shader and can still pause on first use.
- Keep saved settings, 2D and Standard 3D mode selection, and the existing game and voxel installations.

## 8.5.12 — Dynamic Fronts cloud formation and storm settings

- Reuse compatible cloud shaders when changing smooth sampling, cloud layer light paths, breakup, dawn and night lighting, or stratocumulus variation. Keep the selected ray count, light sources and adaptive sampling behavior.
- Spread initial shader preparation and drawing across separate frames early in the clear-sky fade. Delay the first light rays if they would start alongside a new volume.
- Skip half-resolution lighting setup for ineligible cloud banks. Keep the original shader as a fallback for unsupported graphics drivers.
- Reuse the storm volume program when moving from lower presets to Max with render economy enabled. Max still refines cloud edges at full resolution.
- Keep existing settings. First use of a new effect can still cause a pause.

## 8.5.11 — Dynamic Fronts and rain performance

- Schedule cold cloud programs across frames, reuse compatible cloud shaders and spread cloud texture generation over smaller batches.
- On Potato, Low and Medium, large overhead storms with render economy enabled use a half-resolution volume with a depth-tested composite. Lower tiers also reuse directional shadow samples across nearby terrain.
- Keep the original sun, moon and sky directions. Share the last diffuse sample calculation and skip unused rain shaders.
- Stop drawing cloud volumes and cloud shadows while Clouds is off. Apply experimental presets with one dependency refresh.
- In Standard 3D, skip offscreen rain, compact active splashes and reuse frost geometry. Preserve saved choices.

## 8.5.10 — Standard 3D and Dynamic Fronts

- Standard 3D draws one fixed volumetric cloud layer when the weather calls for it. Clearing the sky removes the layer even while rain fades out.
- Improve cloud shading at night and star visibility near buildings. Skip unnecessary cloud shadow preparation and repeated experiment checks.
- Rename 3D Fronts to Dynamic Fronts. Existing mode choices and settings carry over.
- Hide 2D weather particles while the pause menu is open.

## 8.5.9 — Weather FX Simulator

- First Simulator update after the 8.5.8 handoff from MrKrisSatan. The mod ID, saved options, renderer, audio and assets stay the same. Future updates use this repository.

## 8.5.8 — Weather FX update handoff

- Keep Weather FX's existing ID and use Weather FX Simulator for subsequent launcher checks.
- Preserve saved choices on upgrade, including older profiles without a preset marker. Apply minimum graphics once on empty profiles. Leave Recommended and the session-only minimum available from the menu.
- Restore named weather before the first simulation or HUD tick, including weather whose position moved in the engine list. Preserve manual choices while 3D Fronts is active. Ignore replayed preset and recorder commands during profile loading.
- Keep Test Rain temporary when weather is off. Leave unrelated pipelines alone when restoring weather.

## 8.5.7-dev.586 / S717 — Night storms, precipitation and sound

- Reuse compatible procedural and generated layer programs with a live cloud family selector. Keep both half-float ages in the same format at ordinary single-light budgets. Preserve high-ray and dual-light packing, probes, explicit fallbacks and existing tornado geometry.
- Apply contour edits in one pass to reduce temporary shader strings. Skip cold weather fields outside the view, reuse roof calculations and page wet particle seeds without changing the particle quota.
- Anchor Psychic Storm and Haunted Mist motion to the storm. Soften edges on dust, ash and haze. Add turning snow crystals and sheared virga. Align flocks and swarms with their actual paths.
- Keep the active scene shader for lightning hits on characters. Retain the white flash, charred silhouette, smoke and eye effects.
- Correct duplicate indoor damping and wind-dependent sand transitions. Vary spindrift and canopy rain, keep wind streams through quick reversals and avoid redundant weather queries in the mixer.

## 8.5.7-dev.585 / S716 — Dragonstorm rendering, tornado motion and thunder

- Reuse consecutive core records and avoid empty shelf, fan and connecting ice calculations in regional storms. Keep full density sampling, edge detail, illumination and shadow settings.
- Replace the flat tornado rim with rotating cloud fragments. Broaden the funnel and touchdown plume, taper the forming tip and improve near-side blending in Dynamic and Cinematic while using fewer vertices.
- Vary Dragonstorm thunder with each strike and its distance. Smooth the change from nearby to distant Psychic thunder. Keep quieter echoes from drowning out a main strike. Track sounds behind the listener and soften indoor thunder.
- Reuse the camera basis across active voices. Smooth charged-air pitch, follow nearby strikes and retire stale queued local thunder on transitions.

## 8.5.7-dev.584 / S715 — Fantasy storms, tornadoes and weather sound

- Add a curling, ice-lit crown and a sculpted rain base to organized Dragonstorms. Keep lightning tied to the original strike events. Give psychic lightning and Dragonstorm lightning distinct branches and colors.
- Shape Psychic Storm into moving sheets with luminous folds. Let cold wisps drift across low Haunted Mist. Honor the screen-effects control for the 3D psychic wash.
- Rebuild Dynamic and Cinematic tornadoes with continuous rings, wind shear, lowering clouds, dust, spray and a thinning rope-out. Align leaf motion with the vortex. Respect the waterspout switch from the first frame.
- Add local vortex, canopy, blowing snow, flock, swarm and charged air sounds. Preserve timing and direction through thunder tails. Remove the outdoor thunder volume floor, stream long weather beds, filter far rain, and correct audio loading from mod bytes.

## 8.5.7-dev.583 / S714 — Distant rain and low cloud outlines

- Let dry channels cut through the depth of generated stratus and altostratus. Carry the change into the optional layered generator.
- Reuse existing moisture and wind data to bend ordinary rain edges. Let the upper surface recede in drier areas while protecting the wet core.
- Reject empty corners before evaluating the rain texture. Reuse the column water budget and crown height in the integrated lighting path.
- Preserve cloud ownership, storm speed, ray settings, clear start, minimum launch settings, Recommended Auto choices and experimental defaults. Private preview pending visual and Windows testing.

## 8.5.7-dev.582 / S713 — Approaching storm light and edges

- Shape the rain margin with existing condensation and breakup samples. Skip the broad edge sample in the protected interior and reject empty margins before shading.
- Stop warm light leaking into unlit standard rain. Tie the bright rim to direct intensity and the camera ray's alignment with the light.
- In integrated rain, compress bright highlights before display conversion. Compute the sun and moon phase functions once per view ray in modes 33 and 34.
- Concentrate organized storm scattering toward the light and reduce the diffuse tail beneath thick cloud. Keep the existing cloud volume, step settings and light sample budget.
- Preserve the clear start, minimum launch profile, Recommended Auto selections and experimental defaults. Private preview pending visual and Windows testing.

## 8.5.7-dev.581 / S712 — Rain margins and cloud depth

- Use the motion of the weather system and the existing moisture field to shape the rain bank. Keep the wet interior connected and align the shelf with the changing edge.
- In stratus and altostratus, the base rises and the top thins along dry inlets. Use the same field at both ages of the volume and in the optional layered path.
- Correct reversed dry-air entrainment in both storm samplers. Normalize eased sun and moon directions for storm shadows, rain and ground lighting. A fully cancelled direction supplies zero direct light.
- No added cloud owners, ray steps, texture reads or noise samples. Keep S711 settings, clear start and 2D and ordinary 3D behavior. This is a private engineering build pending visual review.

## 8.5.7-dev.580 / S711 — Cloud setup and rain at map crossings

- Reuse stable puff data within a standard 3D draw and update nearest distances incrementally while ordering cloud sheets.
- Warm the primary instanced path first. Keep compatibility shaders available on demand. Use 128 seed rows for 8,192 precipitation cards on the paged uniform path.
- Size ordinary water arrays on supported hosts. Rebind rain rings only to the same surviving water cells on a connected map change, and support all 64 rings on fallback meshes.
- Includes the S710 ZIP texture compatibility fix. No changes to quality budgets, settings, 3D Fronts tuning, the game or the voxel companion. This private preview still needs Windows handheld and visual checks.

## 8.5.7-dev.579 / S710 — Water geometry on return visits

- Keep up to 32 verified water layouts in a bounded cache on ordinary voxel maps. Reuse detached vertex rows at compatible handoffs and release graphics resources indoors.
- Size transient water indices and particle arrays, and restore fish births from verified layouts with fresh live cells.
- Avoid redundant material noise, repeated wave-bound lookups and some invisible rapid samples. Preserve the same texture sizes and particle budgets.
- First voxel entry can still pause. No new settings or 3D Fronts tuning. Private build, ART NO-GO. See README_S710_PRIVATE.md.

## 8.5.7-dev.578 / S709 — Map crossings and particle pools

- On ordinary voxel maps, reuse verified water cell keys on return visits, with at most two offsets per qualifying region. Keep fresh terrain, ice ownership and fish state.
- Pack shoreline and wave candidate data, share repeated foam and spray corners and retire unused scratch rows on capability loss.
- Skip scanning inactive 2D splash and ground pools. Build the snow lookup at first use, drop unused particle fields and retain the existing random sequence.
- No new settings or quality changes. First voxel entry can still pause. Private engineering build, ART NO-GO. See README_S709_PRIVATE.md.

## 8.5.7-dev.577 / S708 — Camera visibility and precipitation preparation

- Skip building offscreen foam and spray on supported ordinary voxel views. Preserve time, order and the original cap. Recheck the camera before drawing and reuse the foam mesh on compatible outdoor changes.
- Load the same 2D precipitation atlas from packed pixels when supported. Keep procedural generation as a fallback.
- Prepare ordinary precipitation shaders without unused 3D Fronts contact code. Avoid preparing unused fallback and disabled effects. Keep the existing contact path available when needed.
- No new settings or quality changes. Private engineering build, ART NO-GO. See README_S708_PRIVATE.md.

## 8.5.7-dev.576 / S707 — Weather controls and connected shores

- Avoid rewriting unchanged manual weather options and regenerating derived settings on each tick. Keep weather transitions and live control changes.
- Reduce repeated topology checks, sorting and temporary keys when entering wet maps. Reuse compatible vertex storage across ordinary map changes within a fixed limit.
- Speed up integer-grid water geometry. Reuse the current surface for foam and specialize height-only wave samples. Keep the existing wave trains, spray, quality settings and 3D Fronts tuning.
- Private engineering build, ART NO-GO. See README_S707_PRIVATE.md.

## 8.5.7-dev.575 / S706 (revision B) — Precipitation, wind and water on ordinary maps

- Skip offscreen 2D particle submissions inside verified clip bounds. Prepare the precipitation atlas when a draw needs it. Keep the same particle simulation, weather choices and fallback rendering.
- Sample drag and wind exposure without requesting unused ground height and climate values. Compute both shelter neighbourhoods in one pass on ordinary maps.
- Avoid a second list of fully liquid cells and skip inactive melt calculations on supported water. Preserve mixed ice, Surf and winter transitions.
- Build ordinary ocean meshes with less temporary data. Index only relevant boundary stations for shoreline joins. Keep live waves, static ice and the full horizon.
- Retain the previous small ocean mesh on compatible outdoor handoffs and batch the built-in shoreline exposure sampler. Recheck the coast and refresh the wave phase before reuse.
- Settings, quality defaults and 3D Fronts tuning are unchanged. Private engineering build, ART NO-GO. See README_S706_PRIVATE.md.

## 8.5.7-dev.574 / S705 — Ordinary weather and map performance

- Reuse validated shoreline layouts and avoid duplicating physical boundary work during compatible map changes.
- Submit one record per standard 3D cloud billboard or mote on compatible drivers. Build the fallback shader and full mesh when needed.
- Batch 2D fog and reuse particle budgets and actor records. Keep painter order and public snapshots.
- Launch behavior, settings and Fronts tuning are unchanged. Private engineering build, ART NO-GO. See README_S705_PRIVATE.md.

## 8.5.7-dev.573 / S704 — 2D and standard 3D room and shoreline performance

- Use a small depth-writing floor pass for ordinary Gen1 voxel interiors on the tested Battle Art 1.11.2 path. Retain the resolved border color, camera and world curvature even when decorative indoor water finishes loading first. Other scenes and unsupported devices keep their existing fallback.
- Cut temporary allocations when clipping 2D weather around text and updating actor reactions.
- Reduce shoreline classification, island distance and fish placement work on supported maps. Preserve live ice and fish state.
- No new settings or Fronts tuning. Private performance checkpoint, ART NO-GO. See README_S704_PRIVATE.md.

## 8.5.7-dev.572 / S703 — 2D and standard 3D map transitions, private, ART NO-GO

- Avoid unused 3D precipitation and puddle startup during flat weather. Keep independent 3D lightning available.
- Stream ordinary rain, wind and long thunder effects. Reuse 2D particle buffers and lighting across compatible draws.
- Resolve building lights without full terrain elevation queries. Refresh building shapes on re-entry. Reuse local water classification, unchanged shoreline layouts and compatible water programs across connections. Keep ice, collision and current wave state live.
- Reduce standard 3D snow and puddle mesh work. Keep established graphics compatibility paths. No new setting or change to Fronts defaults. See README_S703_PRIVATE.md.

## 8.5.7-dev.571 / S702 — Heavy rain and camera turns, private, ART NO-GO

- Reuse the overhead rain cloud profile for vertical skylight. Keep displaced sun and moon samples independent. Retain the previous shader on a driver rejection.
- Build just the required precipitation shaders and sample only the rain field when updating rain textures. Share storm footprint calculations without creating one function per pixel.
- Reuse empty cloud parameters and select stratocumulus options once per visible formation. Keep all detail controls and launch defaults. See README_S702_PRIVATE.md for installation and rollback.

## 8.5.7-dev.570 / S701 — Storm lighting, private, ART NO-GO

- Compile the five physical self-shadow probes in a loop. Evaluate solar and lunar scattering through a common path, skipping the edge lookup for an inactive light.
- Use the new lighting routine for the structured storm view and its adaptive interior pass. Keep the S700 program as a fallback if the graphics driver rejects the new shader.
- Preserve the original probe positions, cloud material, rain attachment, terrain shadows, ray and quality settings. See README_S701_PRIVATE.md for testing and rollback.

## 8.5.7-dev.569 / S700 — Storm activation, private, ART NO-GO

- Combine the chosen storm body, towers, evolution, illumination and seeded variation before compiling the shader. Preserve the original fallback sequence for drivers that reject the selected features.
- Reuse the program across storms while keeping parcel, light, strike and rain data separate. Keep S699 cloud streaming and the S698 formation shapes. No settings or defaults changed.
- See README_S700_PRIVATE.md for installation and rollback. First use of the final shader can still pause the game.

## 8.5.7-dev.568 / S699 — Cloud layer streaming, private, ART NO-GO

- Prune unreachable front, tower and distant cloud work while compiling the appropriate rain and layer shaders. Reuse a compatible ambient erosion shader for ordinary layers when its extra branches are disabled.
- Reduce sampling and scratch work in the low and middle layers and seeded stratocumulus. Preserve owner identity and both density ages.
- Upload completed layers directly. For eligible stratus and altostratus, keep empty filter guards, omit verified empty edges and restore full textures on incompatible receivers. Keep adjacent cloud volumes in a consistent texture size class where possible.
- Preserve S698 profiles, all settings and the clear opening. See README_S699_PRIVATE.md for limitations and recovery.

## 8.5.7-dev.567 / S698 — Cloud and storm profiles, private, ART NO-GO

- Let dry air cut inlets through low and middle cloud layers. Vary the rolls of stratocumulus between seeds and avoid evaluating the interior of empty edge columns.
- Reshape the edges of rain systems using existing moisture fields. Keep the accepted perimeter when a compatible general shader is specialized.
- Taper organized storm volumes and towers with the same support on CPU and GPU. Reject empty corners before sampling the storm.
- Skip incompatible terrain batches before preparing storm shadow resources. Keep normal textured meshes on the existing receiver.
- Keep the launch profile, clear opening, quality controls and simulation timing. Some broad domes remain. See README_S698_PRIVATE.md for test limits and rollback.

## 8.5.7-dev.566 / S697 — 3D Fronts stability, private, ART NO-GO

- Restore Minimum in Experimental Settings → Detail & Speed restores the launch profile as one session edit. Keep all seven Recommended Auto selections. Preserve the launch floor, saved options and clear opening.
- Reuse verified generated ambient shader families on supported desktop receivers. Prefer a compact compatible shader if dual lighting is rejected. Apply the existing guarded offscreen test to eligible unrelated clouds while preserving contact receipts, split registration, insertion plans and world simulation.
- At 12 steps reduce low-bank Sun and Moon light taps above the horizon while integrating the whole beam on both sides of breakup. Preserve the primary density samples.
- Bound cloud contact reconstruction, reuse packed source data and avoid uploading textures that cannot be drawn. A late contact restore can move admission to a later check.
- Spread cloud split searches across updates. Retire stale scans. Preserve real source boundaries on cropped fragment volumes.
- Reuse seeded generation work and reduce foreground allocations for regional cloud banks and ice. Some large sources can take additional updates to finish.
- First draws, game entry and concurrent terrain work can still stall. Windows handheld verification and final art review are open. See README_S697_PRIVATE.md.

## 8.5.7-dev.565 / S696 — 3D Fronts performance, private, ART NO-GO

- Add Adaptive Cloud Light Sampling (S696, off by default). At 48 to 128 ray steps the verified ambient shader can share Sun, Moon and sky light integrations over adjacent occupied cells while preserving every view-density sample. It uses the current ray only. No second pass or history buffer is required.
- During light-quality changes keep the compatible existing cloud shader drawing while compilation is paced. Require the same material, packed texture format, depth and projection.
- Keep the lower-resolution S695 experiment separate. Skip its program at 32 steps and above and retire its scratch target on the high-detail path. Preserve the ordinary lighting program for unsupported materials, fragments and fallback.
- Reuse cloud columns and skip provably empty portions of generated volumes during prewarming. Preserve cloud identities, the two stored ages, queue budgets, visible-time opening and background worker fallback.
- Cull whole precipitation cards outside the actual view before building vertices. Reuse corners and retire scratch rows on suspension. Remove an unused snow prewarm path and a redundant shader lookup. Draw the shared lens specks once in mixed rain and snow.
- Batch procedural snow and rain particles using the existing seed order. Reject transparent instances early. Repair the legacy snow shaders and defer storm precipitation graphics setup until there is an active field.
- Keep the minimum launch profile, clear opening, SIMPLE water and all seven Recommended Auto settings.

## 8.5.7-dev.564 / S695 — 3D Fronts lighting, private, ART NO-GO

- The new Half-Resolution Cloud Light experiment (S695, off by default) can shade eligible nearby banks at half width and height, using the same packed cloud ages, then resolve exact full-size extinction and local brightness in the original draw. Reuse a single RGBA16F target. Preserve world depth, owner order, weather and cloud silhouettes. Keep the original path for precise depth, fragments, remote or small clouds, diagnostics and unsupported states.
- Recheck the target once per resident pass. Reuse the projection clip within an owner. Skip redundant Sun and Moon vector uploads within a compiled shader. Continue validating live textures and projected lighting.
- Avoid rebuilding empty cloud slot recipes until their exact next birth time. Share per-step retention and relaxation factors across parcels. Avoid an immediate second zero-time integration on an empty regional bootstrap.
- Reuse preparation queue records, postpone ranking when no work can start and trim unused recipe-building code from the background worker. Original simulation order and seed data are retained.
- Keep clear entry, POTATO, 12 steps, SIMPLE water and seven Recommended Auto choices. Normal lighting remains available with S695 off. No global collector changes.

## 8.5.7-dev.563 / S694 — 3D Fronts cloud rendering, private, ART NO-GO

- Restrict ray marching to conservative on-screen bounds when a cloud crosses the camera plane. Expand bounds for the precision guard. Keep the cloud and its simulation running and retain the previous fallback for uncertain projections.
- Extend the existing OpenGL scissor to ordinary single-light and verified compact desktop receivers. Respect a caller's clip, unsupported targets, diagnostics and the separate depth pass.
- In Stratocumulus Resolved Light, estimate diffuse sky extinction along the full zenith path with one midpoint below 24 view steps and two at 24 through 31. The Sun, Moon and all budgets at 32 or more remain unchanged. Shared parent and breakup logic preserves the transition.
- Keep S693 memory changes, minimum launch profile, clear opening, Recommended Auto choices, original volumes and ray positions. No new setting or extra texture.

## 8.5.7-dev.562 / S693 — 3D Fronts garbage collection, private, ART NO-GO

- Reuse bounded per-frame aggregation records for sheets and cumulus. Clear all draw receipts and old members on reuse. Drop frame references on world change and suspension. Release the resident renderer and shader variants on hard graphics invalidation.
- Reduce allocations building shader variants and packing both stratocumulus ages. Release temporary upload buffers explicitly. Keep shader fallback and exact density data.
- Cut temporary tables during regional air sampling, initial cloud supply, owner lookups and save restoration. Reuse compatible calculation scratch during cloud generation.
- Request one incremental GC step after each reply on the isolated legacy LÖVE thread. The shared game collector and normal managed job settings remain untouched. No new settings.

## 8.5.7-dev.561 / S692 — 3D Fronts overhead cloud performance, private, ART NO-GO

- Combine two stratocumulus ages in separate half-float channels of a single 3D texture for verified shaders. One filtered lookup returns both densities. Preserve the two-texture fallback. Skip cropping uploads that a renderer would immediately have to reconstruct.
- Set the optional Stratocumulus Resolved Light sample budget independently of the live edge switch. Use the same midpoint integration for the original bank and its breakup. Protect low Sun and Moon beams and the full 48+ view-step path.
- Compress CPU copies of idle stratocumulus and cumulus generation data losslessly. Restore both ages together on demand for the optional simulation readers. Keep cloud populations, timing, camera coverage, launch limits and save format unchanged.

## 8.5.7-dev.560 / S691 — 3D Fronts layer textures and lighting, private, ART NO-GO

- Remove empty outer slices from paired GPU textures for five cloud families. Retain a filtering border and restore both full textures if a shader cannot remap the sample. Keep original 16-bit densities, cloud coordinates, CPU replicas and cache limits.
- Remove the empty-height test from dedicated dense cumulus and stratocumulus programs and the shared thermal shader. Preserve the corresponding full textures. Repair the optional cirrus calibration for compact records.
- Carry parent lighting contrast into the first stratocumulus breakup frame, then fade it out through the existing transfer. Keep saved material and opacity unchanged.
- Avoid drawing a second opaque sky behind Weather FX on eligible world frames with the verified 1.11.2 voxel companion. Keep the usual sky path for unsupported contexts and if SmoothSky cannot draw.

## 8.5.7-dev.559 / S690 — 3D Fronts cloud rendering, private, ART NO-GO

- Keep the exact paired 16-bit density volumes. Reduce completed column maps to the values used by cloud lighting and coverage. Compress CPU replicas for six families with LZ4 when supported and worthwhile. Live contact and fragmentation data stay directly readable.
- Check the occupied heights across both cloud ages before evaluating expensive density, including light rays. Allow room for interpolation and wind-shaped edge displacement. Unrecognized shaders and missing bounds fall back to the full volume.
- Sample segment midpoints on the continuous ray paths, including the cloud breakup handoff. Repair distance sampling for an affected ambient lighting program with a conservative floor. Keep existing visible startup, weather timing, recommended options and quality settings.

## 8.5.7-dev.558 / S689 — Overcast and storm passage, private, ART NO-GO

- Replace smooth oval supports on detached, continuous layer clouds with moisture channels shaped by wind and local erosion. Vary the ends of low rolls and the thickness of high veils. Retain natural lens-shaped species and source footprints.
- Remove rectangular corners in procedural rain shields and fallback decks. Soften outer edges on organized storm bodies and towers in both visual and CPU samples. Preserve the storm interior and source identity.
- Let new tracked precipitation systems build according to size and lifetime. Extend compact shower lifetimes and retain trailing cloud while rain recedes. Slow the change in atmospheric haze and dimming in natural 3D Fronts. Keep save compatibility.
- Include S688 clear entry, live cloud edge controls and paced settings activation. Fade organized storm material and procedural rain clouds into the opening. Retain S687 distance detail and S686 first-person coverage.

## 8.5.7-dev.557 / S688 — 3D Fronts startup, private, ART NO-GO

- Start a world with a clear outdoor sky. Count three seconds of visible outdoor play, then fade generated cloud cover and sky lighting in over three more. Leave the saved weather, clock, seed and moving systems intact.
- Keep the cloud renderer out of loading and the first outdoor view. Space background volume requests and new resident shader variants. Defer the solar shaft shader until a shaft actually has geometry to draw.
- Reuse verified resident shaders when toggling Seeded Cloud Structure (expS658), Cloud Crowns and Layers (expS668) and Seeded Cloud Edges (expS671). Use one light sampling path across both edge states. Generic fallback retains CPU edge geometry.
- Keep same-birth material visible while replacing it, cap new foreground recipes and spread seeded column preparation. Ignore duplicate option events. Separate first higher water reflection activation from new cloud programs.
- Keep S687 distance detail, S686 first-person coverage, POTATO launch and Auto choices in Recommended. No changes to Gen1Recomp, the voxel companion or save format.

## 8.5.7-dev.556 / S687 — distance detail for 3D Fronts, private, ART NO-GO

- Spend fewer samples on distant generated cloud rays. Increase detail continuously toward the player, retaining extra samples on long crossings and thin ice. Clip the last interval to preserve the optical path. Keep the S686 turn fix.
- Reduce distant direct light samples on supported detailed beams. Share lighting between adjacent intervals in distant organized storms while retaining their density samples. Restore full evaluation for lightning.
- Scale distant precipitation sampling, skip empty regions of rain shafts, avoid unused snow or rain calculations and skip fully out-of-range particle batches.
- Front Cloud Ray Detail sets the near budget. Launch still starts at minimum. Recommended retains its Auto settings. No new experiment, save format, host, voxel companion or public release changes.

## 8.5.7-dev.555 / S686 — private first-person visibility and loading update, ART NO-GO

- Use the final volume bounds for ordinary perspective cloud rays. A cloud can now remain visible when its center passes behind the player. Keep the optional readable-depth and wet-light programs separate.
- Keep simple water independent when raising Graphics Quality in the minimum launch profile. Water Reflection Detail can still select Follow Quality, Sky or Full. Use a compact material for eligible Weather FX water surfaces.
- Resolve nearby structures when precipitation actually needs their shape. Avoid duplicate Weather FX work during synchronous menu callbacks.
- No host, companion, ROM, world save format or public release changes.

## 8.5.7-dev.554 / S685 — private startup hotfix, ART NO-GO

- Start 3D Fronts at minimum graphics on each game launch, including existing installations. Raise individual choices in the Weather FX menu for this session. The explicit Recommended action restores the Auto profile.
- Schedule visible ambient volume misses over frames, retain healthy background work, allow only a complete pair onto the GPU and fade in newly prepared clouds. Reopen preparation when a different save is loaded.
- Defer a new desktop shader variant when the compilation budget is empty. Avoid requesting the full legacy program just because compilation credits are exhausted.
- No host, voxel companion, saved world format or public release changes.

## 8.5.7-dev.553 / S684 — private, ART NO-GO

- Prepare adjacent standard cloud volumes in pairs on hosts with managed jobs during covered startup. Keep independent ownership, validation, cancellation and the existing 32-pair byte budget. Visible demand, high-detail and legacy requests retain their own paths.
- Pack only the affected intervals in each projected sunlight and moonlight channel, including a full reset as shadows move away. Preserve the 280 × 280 chart and the original optical equations.
- Use a smaller rain and hail shader for eligible uniform world grids. Keep the existing regional and contact paths, mixed weather and CPU fallback.
- Preserve Recommended, Auto selections, cloud counts, volume resolution, ray steps, draw distance and simulation rates.

## 8.5.7-dev.552 / S683 — private, ART NO-GO

- Reuse matching cloud shaders during the short gap before projected lighting returns. Supply neutral absorption, then resume live sunlight and moonlight as soon as the field is ready. Preserve the original paths for unsupported materials, disabled trials and binding failures.
- Reuse deterministic cloud lattice samples and validate current depths before reusing a previous ordering. Keep the existing sort for ties and crossings.
- Build water grids using numeric stations. Limit wave recalculation to the perimeter when only the outer sea changes. Refresh the full surface when the wave source changes.
- Preserve cloud count, ray steps, shadow resolution, draw distance, simulation rates, Recommended settings and existing preferences.

## 8.5.7-dev.551 / S682 — private, ART NO-GO

- Use a dedicated lit material for generated fish, submerged beds, shoreline seals, foam, spray, ripples and ice on supported outdoor Gen1 scenes. Keep world shadows, depth, atmosphere, curvature, day tint and fog. Avoid applying building glass to procedural textures. Fall back to the original draw path if the scene or renderer is incompatible.
- Reuse exact aligned wave components across mesh columns. Oblique wave trains keep their existing equations.
- Reuse compact cloud identity lookups and cleared work tables while checking each live owner and revision. Keep birth, scheduling and upload limits.
- Keep the current Recommended and Auto choices, player settings, draw distance, cloud count and lighting budgets.

## 8.5.7-dev.550 / S681 — private, ART NO-GO

- Keep wave direction steady during small gusts at a sector boundary. Refresh near and distant meshes together when a turn occurs within one wave tick. Retry incomplete shoreline samples and failed uploads. Restore the incoming draw color after pond rendering, including failed underwater submissions.
- Avoid building an ocean index for isolated lakes and reusing unrelated ocean changes to trigger pond uploads. Use direct sky lighting for ponds on supported Gen1 renderers when a scene copy is unavailable.
- Reduce CPU time and temporary allocations in cloud bounds, material and Sun/Moon lighting submission. Reuse cloud footprint radii and common recipe revisions while preserving live weather motion and queue priorities.
- Preserve Recommended, player choices and the existing simulation and rendering budgets.

## 8.5.7-dev.549 / S680 — private, ART NO-GO

- Use the world cloud owner's existing lifecycle when building visible descriptions. Avoid redundant birth calculations and temporary blend tables.
- Bound the OpenGL fallback cloud draw on compatible canvases. Keep the full draw for eye crossings, unknown targets and pre-existing clip regions. Preserve the scene depth path, lighting, volume shape, samples and shadows.
- Use a smaller program when rain or hail is first to arrive. Keep all realism levels, terrain tests, instance limits and validation. Use the original program for other families and mixed first storms. Adding another particle type later may require a compile.
- No change to Recommended, player settings, the game or the voxel companion.

## 8.5.7-dev.548 / S679 — private, ART NO-GO

- Skip redundant S644 erosion calculations for intact clouds in the main view and shadow rays. Keep dissolution active from the first positive age.
- Reuse exact cloud birth boundaries and local flow samples. Share coverage lookup keys and avoid computing unused wind values.
- Wait until there are distant weather sources to initialize distant precipitation. Skip the particle shader and instancing validation for empty hail, sand and ash populations. Rain retains its own readiness check.
- Preserve cloud sample counts, rendering distances, existing preferences and all seven Recommended Auto choices. No new settings migration.

## 8.5.7-dev.547 / S678 — private, ART NO-GO

- Reduce cloud worker setup by transferring just the sampler and constructing its exact half-float table directly. Reuse temporary cloud queue storage while retaining live movement, memory limits, ties and expiry.
- Reuse bounded spatial keys for the ambient cloud population. Resolve common quality and rendering decisions once per descriptor pass.
- Batch adjacent shoreline draws in their original order and release old coastline meshes on topology changes. Retry separate meshes if the larger upload fails.
- Reuse separate ocean and pond fish buffers, geometry and texture coordinates. Index water cells numerically for swept collision tests. Reject refused uploads and draws before allowing transparent pond rendering.
- Keep water detail consistent within each foam pass, skip side samples for inactive whitecaps and evaluate the five wave trains in order. Reject failed foam, mist and ripple uploads and failed draw range changes, including binary streams.
- Preserve all existing settings and seven Recommended Auto choices. No new install migration, host edits or companion edits.

## 8.5.7-dev.546 / S677 — private, ART NO-GO

- Simplify validated cloud shaders by removing calculations whose results the active lighting path replaces. Preserve both cloud ages, ray counts, sampling and the selected light integration.
- Delay creation of a fallback shadow shader until needed. Reuse temporary storage for shadow geometry and keep checking live terrain heights.
- Reuse the source identifier for an unchanged cloud when scanning ahead. Recheck the owner, recipe revision and birth parameters on each scan. Continue evaluating movement, residency and memory limits.
- Resolve experimental dependencies from one set of choices per renderer update. Reuse decoded option strings and avoid per-option temporary functions. Preserve all seven Recommended Auto values and later user edits.
- No new settings, one-time setup marker, host changes or companion changes.

## 8.5.7-dev.545 / S676 — private, ART NO-GO

- Prepare nearby cloud pairs with the existing worker while the host covers the first outdoor scene. Keep the normal renderer in charge of texture uploads. Retain exact world seeds, both material ages and the selected sampling budget.
- Send smaller background jobs and reuse worker code where supported. Remove redundant density calculations from verified ambient shader variants.
- Avoid a second set of water textures when Auto moves from High to Max. Reuse shoreline data, preserve snow draw ranges and reduce repeated matrix uploads.
- Reuse cloud shadow terrain geometry only when all sampled heights and the support grid match. Continue updating the terrain depth mask, shadow motion and sunlight every frame.
- Preserve S675 preferences and Recommended, including all seven Auto values. No new settings, install marker or changes to the host or companion.

## 8.5.7-dev.544 / S675 — private, ART NO-GO

- Apply all seven Auto values with Recommended, including weather strength and time. Select automatic Director and cloud choices, adaptive performance and Follow Quality controls. Replace previous selections once on upgrade, then preserve edits.
- Avoid preparing and submitting individual cloud volumes entirely outside a guarded view. World simulation, cloud shadows and background preparation continue. Keep Early Cloud Culling off.
- Reduce repeated shader updates, strip unused declarations on verified programs and reuse cloud bounds while computing sun shafts. Speed up resident lookup and seeded layer preparation. Defer sea ice and spray resources until needed.
- Preserve both shadow passes on split-renderer companions and apply the celestial shadow direction and strength. Keep 32 viewing samples and full paired source data. No new trial switches.

## 8.5.7-dev.543 / S674 — private, ART NO-GO

- Apply Recommended 3D Fronts and show clouds once on new and upgraded writable Gen 1 and Gen 2 installations. Choose 46 of 81 trials, 32 view samples and Early Cloud Culling off. Keep later edits and unrelated preferences. Back up your old options before upgrading.
- Avoid duplicate menu setup and star generation. Let unused effects wait until needed. Skip empty space during cloud generation while retaining the original paired volume textures.
- Compile smaller shaders for generated clouds. Compatible layers can share a program while retaining their own light, shape and motion. Shader Memory also supports standard rendering on eligible desktop OpenGL 4.1+ drivers. Desktop Cloud Shaders remains a separate opt-in test.

## 8.5.7-dev.542 / S673 — private, ART NO-GO

- Refined wisps and denser lobes on cumulus, altocumulus and compatible low stratocumulus banks. The same seeded condensate shapes both incoming light and the visible surface. Higher viewing budgets now sample more of each directional light path.
- Checked terrain depth from both sides to keep ground shadows out of open sky and deep gaps when the voxel host keeps its depth buffer opaque.
- Reduced cloud volume generation and optional contact solver CPU work. Existing seeds, paired texture data and saved contacts remain compatible.
- Updated Seeded Edges help. Retained 46 of 81 trials on fresh installs and 32 viewing steps. See README_S673_PRIVATE.md.

## 8.5.7-dev.541 / S672 — private, ART NO-GO

- Added Sheared Layers for five ice and layered cloud families. Reworked cumulus growth, seed detail, incident lighting and the cost of tracing fine cloud edges.
- Added Efficient 24 and Cinematic 48 under Experimental Settings. A clean 3D Fronts install selects 46 of 81 trials with 32 viewing steps. Saved choices remain authoritative.
- Restored background generation on Gen1Recomp 0.4.12 through the restricted background job permission. Validate paired volumes and their material summaries before upload.
- Smoothed regional pressure and temperature changes. Added windward and leeward effects and corrected neighboring terrain and water coordinates.
- Corrected overlapping cloud shadows, terrain coverage and low lunar lighting. Added roof and surface tests for nearby precipitation and drainage.
- Linked regional gusts, spreading upper ice, shelves, lightning and GALE funnels to their storm sources. Optional contact processing can form persistent liquid pairs outside the renderer.
- See README_S672_PRIVATE.md for install and rollback instructions.

## 8.5.7-dev.540 / S671 — private, ART NO-GO

- Added Seeded Edges (expS671) to the recommended 3D Fronts profile. Cloud folds evolve in both volume ages. Cumulus and altocumulus share fine detail between viewing and lighting rays. See README_S671_PRIVATE.md.
- Added optional Desktop Shaders (expS671GPU). Eligible desktop OpenGL devices can try the specialized lighting and wet cloud programs. Kept this off pending physical device tests.
- Fixed missing nearby clouds after repeated travel by reconstructing eligible distant sources from their original weather history.
- Kept projected shadows on compact cliffs and applied canopy light to additional storm types including thundersnow.
- Corrected overlapping precipitation types, storm emission height, stale indoor drops, roof contacts and lightning coordinates.
- Verified 80 experimental options across both generations. A clean private install selects 45 trials and 32 viewing samples. Preserved saved choices.

## 8.5.7-dev.539 / S670 — private, ART NO-GO

- Fresh 3D Fronts profiles select 44 compatible trials and 32 view samples. Existing choices are retained. Experimental Settings has nine pages, USE RECOMMENDED, ALL TRIALS OFF and confirmed advanced tests. See README_S670_PRIVATE.md.
- Retired duplicate source switches S582, S583, S585, S586, S587 and S641. Kept their successor materials. Expose unmet dependencies, alternative methods and renderer fallback.
- Aligned the mod manager and grouped menus. Corrected preset, replay, style changes, inactive controls and settings event delivery. Performance keeps Fronts. Classic preserves cloud visibility and sky preferences.
- Fixed startup sunlight, time jumps, shaft transmission, weak shadow flicker, high-DPI wet depth, projected terrain height, map seams, owner identity and recovery from shader failures.
- Corrected height range, viewport-dependent rain and storm placement, ignored ray sample choices, distant shadow reach and repeated cloud geometry work.
- Repaired empty skies after distant travel, local flow continuity, rain-source selection during overlapping storms and late storm drift. Reduced redundant contact decoding and fragmentation scans.

## 8.5.7-dev.538 / S669 — private, ART NO-GO

- Background Cloud Generation (expS669) prepares approaching paired volumes on a CPU worker. Graphics stay on the main thread. Cancel stale work on demand, eviction, save changes and shutdown. Fall back to the existing scheduler when needed.
- Smooth Cloud Sampling (expS669B) keeps sample locations continuous across phase boundaries on S632 ambient clouds and their S654 handoff. The number of ray steps stays fixed.
- Added two confirmed 3D Fronts menu actions, SEEDED SKY and CLOUD SPLITS. Seven new trials default OFF. See README_S669_PRIVATE.md for individual dependencies, save notes and rollback.

## 8.5.7-dev.537 / S668 — private

- Cloud Crowns and Layers (expS668) uses seeded local uplift to vary cumulus turrets, taper stratocumulus shoulders and separate altocumulus heads at both source ages. Requires S658.

## 8.5.7-dev.536 / S667 — private

- Evolving Storm Rainbands (expS667) moves precipitation and electrical activity with developing regional thunderstorm and thundersnow towers. Requires S660.

## 8.5.7-dev.535 / S666 — private

- Moving Cloud Shadows (expS666) projects separate solar and lunar transmission across cloud receivers. Requires S632 and S662. Releases projection resources on slot changes and falls back to the prior light packet on failure.

## 8.5.7-dev.534 / S665 — private

- Regional Cloud Forecast (expS665) integrates layered winds and moisture on the world clock. Requires S657. Saves partial climate transitions.
- Preserve a retired parent's empty cell until natural expiry when its last saved fragment disappears. Correct cross-slot state and rejected writes.

## 8.5.7-dev.533 / S664 — private

- Mature Cloud Breakup (expS664) watches persistent separation of previously joined stratocumulus cores before late evaporation. Requires S655. Preserves the existing material and ownership checks.

## 8.5.7-dev.532 / S663 — private, ART NO-GO

- Fixed seeded high-detail layers getting stuck behind the full-size queue. Prewarming now uses the rendered patch positions. S662 light paths follow the same altocumulus patches.
- Accelerated folded cumulus, tilted altocumulus parcels and tower lobes. Kept both R16F ages, source resolution and original sampling order.
- Retain resident clouds’ contact and fragment data under pressure. Release procedural work buffers once packed. Recover from partial uploads without regenerating density or reporting an old texture as a new completion.
- No switch, default, save format or public-release change. See README_S663_PRIVATE.md for installation and rollback.

## 8.5.7-dev.531 / S662 — private, ART NO-GO

- Cloud Layer Light Paths (expS662) traces separate Sun and Moon paths through moving higher decks, normalizes the generated scattering response and softens two twilight steps. Requires S629.
- Fixed star and solar discontinuities at accelerated midnight and across running clock rate changes. Existing celestial positions may change.
- Fixed cross-slot forecasts, observer origins, suspended style state, stale settings and outdoor weather leaking into indoor battles. Six new experiments default OFF. See README_S662_PRIVATE.md for dependencies, limitations and rollback.

## 8.5.7-dev.530 / S661 — private

- Front Precipitation Contact (expS661) resolves physical rain, hail and snow contacts against their moving track, local phase and receiving surfaces. Fixed wind coordinate conversion and stale remote thunder.

## 8.5.7-dev.529 / S660 — private

- Regional Storm Tracks (expS660) schedules source regions, anchors storm motion and restores fractional forecast time, track receipts and surveyed lanes. Keeps local precipitation tied to the footprint.

## 8.5.7-dev.528 / S659 — private

- Retain Mixed Cumulus (expS659) reclaims empty grid space and coarsens mixed material conservatively under pressure. Improved texture retry and bounded transport.

## 8.5.7-dev.527 / S658 — private

- Seeded Cloud Structure (expS658) uses parcel lift, humidity, shear and eddies to evolve three genera in 3D. Repaired birth-dependent texture identity, reduced lattice lookup overhead, split expensive warmup work and added atomic retry after upload failure.

## 8.5.7-dev.526 / S657 — private

- World-seeded Cloud Births (expS657) assigns air-cell identities, ages and lifetimes independently of admission order. Preserves existing owners, with bounded forecast history and checked save data.

## 8.5.7-dev.525 / S656 — private, ART NO-GO

- Remember Split Clouds (expS656) stores committed ordinary stratocumulus material in a checked per-slot extension. Reload restages textures and preserves expiring reservations and optical sampling deadlines. Use disposable save copies.
- An explicit 3D Fronts selection now overrides a stale hidden Fronts OFF value without changing the stored manual weather. The experimental submenu follows registry order.

## 8.5.7-dev.524 / S655 — private, ART NO-GO

- Persistent Cloud Breakup (expS655) checks previously joined material for a sustained separation of dense regions. Keeps weak wisps and records the density-volume ledger.

## 8.5.7-dev.523 / S654 — private, ART NO-GO

- Cloud Breakup Lighting (expS654) checks the submitted parent optics. One volume draw transfers density over eight simulation seconds, retaining depth, solar and lunar lighting. Bounded staging retries and conservative rejection keep pending parents available.

All three new experiments default OFF. See README_S656_PRIVATE.md for support, dependencies and rollback.

## 8.5.7-dev.522 / S653 — private, ART NO-GO

- S652 / dev.521: bind actual source lifecycle receipt; hold pending density and translate with parent until successful transfer; reject stale source geometry and dissolution.
- S653: selectively erode thin fragment material after commitment; CPU voxel-centre mass ledger, GPU ray sampling uses the same density law; no bounding-box shrink or new texture uploads. Both experimental settings default OFF. Natural breakup, cross-owner optics and visual qualification remain open.

## 8.5.7-dev.520 / S651 — private, ART NO-GO

- S650 / dev.519: independent multi-group ordinary fragment planning, stable original queue order, detached-only queue.
- S651: bounded fresh-source lease, oversized split rejection, atomic retry for never-presented groups; successful submissions commit simulation-owned material. Both experiments OFF by default. No general storm support or cross-owner light transport.

## 8.5.7-dev.518 — S649 (private ART NO-GO)

- Experimental single staged Sc group in the ordinary ambient cloud draw queue: parent slot replacement or a transient detached slot. Preserve other region order and claims; exact intra-group optical integration, approximate inter-owner compositing. No storm/multiple-group qualification. OFF preserves S648.

## 8.5.7-dev.517 — S648 (private ART NO-GO)

- Isolated staged stratocumulus group visual trial (up to four volumes): one ordered depth-clipped ray integral using source-owned extinction and independent Sun/Moon/sky light. Original parent claimed only after successful submission. Mixed skies and seamless transfer remain unqualified; default OFF.

## 8.5.7-dev.516 — S646/S647 (private ART NO-GO)

- S646 optional simulation-owned Sc material partition after localized breakup; exact representable nonzero cells, cropped independent fragments, bounded world-clock advection and evaporation, session persistence independent of parent residency/retirement. Original visible material remains authoritative.
- S647 optional incremental, atomic fragment-volume staging; no per-frame texture rebuild, bounded GPU bytes and upload rate, exact component identities, fail-closed cleanup. No visible draw-lease transfer yet.

## 8.5.7-dev.514 — S645 (private ART NO-GO)

- Experimental stratocumulus moist-core loading separates horizontal coverage from local condensate loading, preserving dry thin clouds. Distinct immutable source-cache revision. Existing extinction, lifecycle, and lighting remain unchanged.

## 8.5.7-dev.513 — S643/S644 (private ART NO-GO)

- S643 optional varied, nonperiodic stratocumulus fields with thin, broken, and thicker merged structures; immutable owner and revision-specific density cache.
- S644 optional bounded local evaporation with faint residual wisps. Preserves chronological terminal fade and does not create independent fragment objects. Existing shader fallback retained.

## 8.5.7-dev.511 — S642 (private ART NO-GO)

- Optional resolved incident-light quadrature through S641 compact stratocumulus. Independent bounded Sun/Moon/zenith paths; no added opacity or illumination. Prior valid receiver retained when the optional shader is rejected.

## 8.5.7-dev.510 — S641 (private ART NO-GO)

- Optional connected flattened stratocumulus rolls and finite irregular support. Birth coverage/moisture govern the layer. Separate revision-keyed compact material; no optical coefficient or celestial changes.

## 8.5.7-dev.509 — S640 (private ART NO-GO)

- Experimental owner-specific compact stratocumulus material and immutable birth cache keys. Existing regional bank route, other genera and public defaults unchanged.
- Use the persistent owner growth, optical material and dissolution route for admitted Sc volumes.

## 8.5.7-dev.508 — S638 (private ART NO-GO)
- Optional occupied-layer view quadrature, 24–48 samples in the real clipped rain slab instead of its padded storm volume. Preserves material, dual celestial illumination, extinction and full-column diagnostics.

## 8.5.7-dev.507 — S637 (private ART NO-GO)
- Optional patch-correlated lower condensate pockets, correcting cancellation in the S636 remap and preserving the pre-clamp vertical budget. No new owner, exposure or artificial emissive layer.

## 8.5.7-dev.506 — S636 (private ART NO-GO)
- Optional conservative lower-layer material remap for ordinary wet shields, using world-owned correlated relief. Same view/incident density and existing optical calibration; no new cloud or opacity boost.

## 8.5.7-dev.505 — S635 (private ART NO-GO)
- Optional reciprocal diffuse transport approximation restores scattered incident light in S634 optically thick rain material without changing view extinction. No new density, sky mask or emissive floor. Exact software modes only.

## 8.5.7-dev.504 — S634 (private ART NO-GO)
- Opt-in ordinary rain shield extinction normalization on the same density and optical rays; lunar/solar silhouettes no longer rely on a global weather mask. No new geometry or global exposure. Exact software modes only.

## 8.5.7-dev.503 — S633 (private ART NO-GO)
- Retire inaccessible compiled variants and material uniform references when the exact receiver LRU releases a master. Preserve cache hits across continuously changing celestial packets; assemble full discrete constants only on cache miss. No change to S632 shader source math.

## 8.5.7-dev.502 — S632 (private ART NO-GO)
- Optional independent Sun and Moon incident paths and a separate zenith approximation through the same generated volume or admitted ordinary rain shield. Exact software receiver, no opacity or world exposure change; diagnostic modes excluded.

## 8.5.7-dev.501 — S631 (private ART NO-GO)
- Optional exact receiver admission for the non-phase companions of S563 shader variants; same 344-uniform ABI. Avoids accidental monolithic software compilation. Hardware and unrelated source variants unchanged.

## 8.5.7-dev.500 — S630 (private ART NO-GO)
- Owner-scoped celestial uniform isolation, honest trace packet, explicit fallback. Optional cloud-facing twilight and lunar lighting for admitted ordinary wet shields. Severe storm and legacy routes unchanged.

## 8.5.7-dev.499 — S629 (private ART NO-GO)
- Optional current celestial cloud-facing light: single sky energy, altitude-aware horizon shadow, independent lunar and solar transport on shared volumes, one display transfer. Existing ordinary physical path uses per-family dominant light; wet/storm/legacy paths unchanged.

## 8.5.7-dev.498 — S628 (private ART NO-GO)
- Optional one-octave local indirect scattering approximation based on the same incident optical paths. No material/extinction changes. Requires native art qualification.

## 8.5.7-dev.497 — S627 (private ART NO-GO)
- Optional tighter occupied-cell contact support with 4x4x3 world cell pitch, capped admission, exact material checks and coarser fallback.

## 8.5.7-dev.496 — S625/S626 (private ART NO-GO)
- S625: optional material-space folded cumulus interfaces, separate source revision and contact state invalidation.
- S626: optional voxel-pitch incident quadrature in the shared volume, separate shader route.

## 8.5.7-dev.494 — S624 (private ART NO-GO)
- Optional 64x48x32 native Cu density, 6x6x4 contact cells, bounded raw cache bytes and weighted prewarm budget.

## 8.5.7-dev.493 — S621–S623 (private, ART NO-GO)
- S621 compact cumulus connected 3D crest and condensation edge research; independent source revision.
- S622 bounded conservative monotone piecewise-linear contact advection.
- S623 local occupied-interface tracer mixing and weak material transport.
- All three new experiments default OFF; no public promotion.

# S620 / 8.5.7-dev.490 (private; ART NO-GO)

- S619: opt-in native-resolution contact source, bounded finer material grid, separately weighted extinction by owner.
- S620: opt-in previous/current world-space material interpolation with comoving transport; one ray integral, no duplicate presentation.

# S618 / 8.5.7-dev.488 (private; ART NO-GO)

- Opt-in isolated two-owner shared 3D material ray march, actual scene depth, coherent celestial and sky light transport, atomic current-frame ownership. Mixed queues retain S617.

# S617 / 8.5.7-dev.487 (private; ART NO-GO)

- Opt-in packed-source world-space contact discovery and bounded shared R16F upload preparation; visible cloud ownership unchanged.
- Explicit temporary volume-upload allocation release and transactional failure handling.
- Experimental settings OFF by default. See research/S617_PACKED_CONTACT_SHARED_MATERIAL.md.

## S492 / 8.5.7-dev.362 PRIVATE / OFF DEFAULT (2026-11-02)
- Research-based, deterministic 3x3 world macro-cell cohort-selection trial.
- Cloud layer admission now can increase without evicting earlier world owners when coverage rises; no new weather or GPU authority.
- Opt in ONLY with S490 and S491 cohort trials; S492 flag false by default.
- Native Yellow/Crystal cloud visual approval and hardware speed pending.

## S434 / 8.5.7-dev.309 — STRICT STORM-EDGE OPTICAL AUDIT, PRIVATE (2026-10-28)

- Corrects an important S433 diagnostic qualification problem: previously the shader could emit readouts while S427 finite regional Ns footprint optics were OFF, so the displayed opacity could contradict the exterior plan based on that same footprint. Strict audit now requires true S427 qualification before binding a nonzero audit mode.
- Requires the CURRENT actual S430 single-presentation sky draw for the SAME world/source key, real S428 parity, directional shader, correct draw serial, and the original owner. No sky/physical double counting, unrelated source, missing sky shader, legacy Cb-only/Ns-only ablation, detached cloud or E1/trace branch may silently appear in S433 diagnostic images.
- Fixes the diagnostic's first-hit Ns-behind/ahead calculation: if Ns precedes the first daughter Cb *within the same physical ray segment*, it contributes to actual pre-daughter optical depth. Homogeneous coincident material is not falsely classified as Ns-first.
- Prints the actual current-camera three-source daughter sightlines (source-relative world azimuth, physical target pitch, projected angular diameter, finite Ns slab path) once per 100-world-unit camera bucket, only under qualified developer audit; never guesses that a source-coordinate outside the map is reachable.
- No artistic shader code path, density/opacity, cloud geometry, sky color, source VDB, weather state, render passes, ray budget, camera, or default cloud behavior changes. All developer diagnostics OFF by default. Native Yellow/Crystal NOT rerun; art unapproved.

## S433 / 8.5.7-dev.308 — SOURCE-ONLY STORM EDGE AUDIT, PRIVATE (2026-10-28)

- Adds strict OFF-by-default S433 true daughter-Cb vs Ns optical forensic output in the EXISTING ordered source S108 shader, using actual source-registered daughter competition and front-to-back transmittance.
- Adds read-only six-view exterior camera/target waypoints from the registered S424 field and S429 daughter centers; geometry-only possible Ns path lengths, not asserted optical visibility.
- No source-owned density/light/material/geometry/weather/camera changes, no public build, no extra cloud pass or 3D density fetch. Native dual-game art, >128-ray GPU performance and real edge occlusion percentages NOT measured.

## S413 / 8.5.7-dev.288 — Private research, art unapproved (2026-10-27)

- Introduced one source-integrated, OFF-by-default WMO-ten-family cloud-formation grammar: deterministic individually seeded multi-lobe structures for persistent StormCell and ambient lattice descriptors; humidity, shear and convection shape each birth.
- Existing CloudArchitecture, CloudShapeGenome and StormCells remain the ONLY family, structural genome and world/weather authorities; no independent weather tick, cloud owner, camera-bound shape, new draw, texture, VDB or per-frame RNG.
- Family-constrained macro branching, asymmetric 3D lobe offsets, moisture-dependent gaps and stage-envelope sampling. Physically-owned specialist storm attachments excluded from geometry remapping.
- Lua system regression: 360 unique cloud owners (36 for each genus), 6,840 bounded morphology remaps, verified world-ID/rewind/cull determinism; native QA/AAA art acceptance remain separate.

# 8.5.7-dev.280 — S405: S290 morphology meets S402 footprint (PRIVATE, UNAPPROVED)
Research-only TWO separate 128×96×24 source-space Field8 Cb options assembled from protected S290 conditioned material and S400 lobe assets.
Softened upper terraces, temporally stable source-space erosion, retained world identity and ray/lighting integrity; all defaults OFF.
Never replace original S290, S400, or public 8.5.6. Native dual-game A/B before any art approval.

# Weather FX — private development changelog

## 8.5.7-dev.279 — S404: actual GPU draw submission receipts and density/light coupling guard
- Adds bounded opt-in draw receipts with real producer, shader path, owner, bound source and light profile.
- Rejects mismatched density/light profiles or frame pairs; S402 world enlargement cannot silently use unregistered matched 3D lighting.
- Ten genus route contract stays protected; no private cloud artwork automatically enabled.
- Still private/unapproved; no physical GPU performance certification.


## 8.5.7-dev.278 — S403 PRIVATE, ROUTING SAFETY (AAA ART UNAPPROVED)
- Physical StormCell sources are not ambient genus shader modes: mode-2 nimbostratus rain shields own embedded physical Field-8 cumulonimbus volumes; orphan deep Cb and detached fragments use their special dedicated front source pathways. Mode-9 is NOT the Field-8 physics owner.
- Added `CloudRouteContractS403` as a single ten-genus weather/renderer routing authority and negative controls for other storm Field IDs.
- The 3D front-family safety filter is ON: source families cannot leak into ambient when their physical front owner is active. Front-carried ambient ice genera retain their correct 3D rendering. New cloud-art trials remain OFF.
- Field-8-specific cumulonimbus source scale, ray/lighting and legacy S377/S128-E1 shader trials now require catalog-confirmed field=8/mode-2 source ownership and a bound voxel source where applicable. Source mode is reset before each draw.
- Cumulus remains separate source-owned 3D mode-4 volume, not forced through ordinary stratiform aggregation; family tag added to source-owner descriptors for accurate telemetry.
- Public 8.5.6, protected S402 and all original cloud/VDB source imagery remain byte-for-byte untouched. This is not visual approval.

## 8.5.7-dev.277 / S402 — actual Field8 mode-2 source scale routing (private OFF)
- Resolved earlier S392/S393 mode-9-only gate failure: genuine Field8 StormCell with mode 2 explicitly qualifies via Lua owner.field==8, s88-enabled, valid VDB, source material mode.
- S401 world footprint now offers OFF / 1.0x physical / 1.35x / 1.75x physical with exact UVW/prism/CPU-proxy parity, no other family receives this trial.
- Isolated matched native game A/B and conservative rotated geometry tests required before any visual acceptance; original S400 density/light assets preserved.

## 8.5.7-dev.276 / S401 — actual storm scale and conservative bounds (private OFF)
- Derived source world sizing from SAME StormCell half-widths, tested 1.35x and 1.75x before any promotion.
- Aligned physical atlas UVW, shader ray intersection prism and CPU outer volume proxy in a single world-space owner frame; 2D clouds, VDB assets and existing lighting unchanged.
- Added read-only geometry trace + distinct source material G1 diagnostics; all new knobs OFF by default, no art approved.

## 8.5.7-dev.275 / S399–S400 — storm-source AAA morphology experiments (private OFF)
- S399: asymmetric volumetric billows with altitude-varying three-tower trunks, real 3D valley erosion, and coherent static-in-world texture detail.
- S400: same model plus finite downwind multi-lobed glaciated anvil; both eight-frame native original VDB-rooted atlases have exactly matching four-azimuth 3D sunlight data.
- All experimental flags OFF; no public release; do not call art approved before genuine Yellow and Crystal QA.

## 8.5.7-dev.274 / S398 — root-connected naturally lobed multi-turret Cb (PRIVATE OFF)
- The diagnostic 3-tower spatial separation is reauthored into eight continuous, source-derived 3D moisture volumes with varying-height connected cauliflower-like lobes and an upper downwind glaciated anvil.
- Eight matching RGBA16F source-space sunlight volumes from the exact new density, no procedural sky overlays or change to public outputs.
- All new source and lighting flags OFF, native Yellow/Crystal visual acceptance still required. Original Field-8 source byte-identical and all previous S396/S397 parents protected.

- S397B separated XYZ erosion caverns and original-root connected valleys (private OFF, same coded S397 research checkpoint).
## 8.5.7-dev.273 / S397 — authored multiturret cumulonimbus, private OFF
- Separate world-anchored eight-frame 3D voxel candidate with connected updraft trunks, individually modeled billows/cavities, and physically rooted anvil. Original storm voxel source and its bottom 4 layers preserved.
- Eight source-matched four-direction 3D sunlight optical volumes, same frames and owner; the matched light cannot activate for mismatched sources.
- Both trials disabled by default, S396 parent unchanged. Pending genuine Yellow/Crystal multi-angle native visual acceptance. No release.

## 8.5.7-dev.272 / S396 — source-matched 3D cumulonimbus sunlight (PRIVATE / OFF)
- Eight exact S395 Field-8 density frames get matching 3D RGBA16F directional solar opacity volumes using existing four-azimuth source-space S322 baker, not screen shading.
- Real source-light profile dynamically selected only after successful S395 exact atlas binding; no use of mismatched original Field-8 sunlight under opt-in mode, full two-probe fallback when OFF or data unavailable.
- All original source assets preserved; S394/S395, S322 original source profiles, default game visual output unchanged.
- AAA cloud art unapproved until actual native Yellow/Crystal source-light A/B, multi-angle, distance, sunset and physical GPU profiling.

## 8.5.7-dev.271 / S395 — source-verified cumulonimbus renderer diagnosis (PRIVATE / OFF)
- S394: correct inconsistent storm atlas footprint/ray intersection when S289 mode-2 and S393 opt-in are both active; shared world source geometry remains StormCell-anchored.
- S395: independently gated connected source-owned 128x96x24 R16F 3D cumulonimbus updraft/anvil candidate, 8 native frames. All original source VDB frames unchanged, original first four voxel planes preserved exactly, all added density connected, edges fade out.
- Genuine Gen1Recomp 0.3.20 Yellow/Crystal isolated native source A/B matched views; S395 increases visible storm mass, but remains blurred/wispy and AAA visual approval withheld.
- This is a diagnostic research branch, NOT the public release. Existing runtime default toggles OFF. 12/24/128 physical ray and long-range storm lifecycle performance still require separate qualification.

## 8.5.7-dev.269 / S393 — AAA source-ray parity research (PRIVATE / all OFF)
- Built two original-VDB-derived 3D Field-8 Cb atlases, warped Cc fine cloudlet research, continuous Cs veil research.
- Isolated original VDB-only material and uncovered old source footprint scaling and core-ray prism mismatch.
- S392/S393 synchronize StormCell-relative source-space voxel geometry and the ordered physical Cb ray prism (both opt-in).
- Protected previous S381 and original assets, user approval pending; NOT public and not AAA visual approved.

## Weather FX 8.5.7-dev.264 — S378–S381 physical occupancy cloud anatomy (PRIVATE)

- S378 Ns shield height support and ray-slab parity, S379 VDB occupied Cb material, S380 isotropic 3D Cc grain, S381 connected 3D Cs ice carrier.
- Exact rollback S377, private family trials OFF, no cloud art approved; genuine Yellow/Crystal native acceptance pending.

## 8.5.7-dev.242 — S352 experimental nimbostratus ray interval registration (PRIVATE)

- Corrects two independently clipped world-space integration intervals that remained at the old low-deck top while opt-in S349 increased the nimbostratus material roof.
- Uses existing physical StormCell top and low-deck bounds, never a screen-space mask, added cloud or new owner.
- OFF unless private S352 + S349 + S341 flags are all enabled. Existing source densities, rain ownership, sunlight and protected assets unchanged.
- Genuine native Yellow+Crystal visual and GPU performance validation required before any promotion.

## 8.5.7-dev.241 / S351 — private source-registered veil density

Native Yellow S347 revealed an under-exposed ice veil. Increase visible participation only inside the same continuous 3D source opacity and supported height, preserving the soft, nonpolygonal high-cloud material. Off by default, requires Yellow/Crystal native A/B.

## 8.5.7-dev.240 / S350 — private cirrocumulus ray-sample correction

Reduced overly high-frequency non-lattice Cc ice detail and thickened real volumetric support after original Yellow A/B exposed vertical streak aliasing with eight ray steps. Source-only, off by default, no camera-relative grain impostors; requires native Yellow/Crystal visual review.

## 8.5.7-dev.239 — S349 private family-material reconstruction (NOT AAA approved)

- S347 OFF: genuine volumetric Cirrostratus continuous high-ice extinction, gentle single-bank 3D density and anisotropic world-anchored fibril, replacing thresholded polygon-cloud topology. No cards, no extra weather owner.
- S348 OFF: genuine volumetric Cirrocumulus from non-lattice advected, world-sheared multifrequency ice-grain density. Avoids indexed 2x2 ellipsoid grid; no extra weather owner.
- S349 OFF: deepen existing world-owned physical Nimbostratus roof, retaining live StormCell footprint and precipitation-aligned base; dependent on S341 separation. No change to Cb source.
- All experimental toggles OFF by default; new Yellow/Crystal visual A/B and physical GPU qualification required before art promotion. Original source/VDBs and protected public 8.5.6 unchanged.

## 8.5.7-dev.236 / S346 — PRIVATE experimental cloud family geometry
- S344: source-owned Nimbostratus shield thickness and genuinely 3-D correlated underside. Requires S341 family material separation. OFF by default.
- S345: continuous, non-grid Cirrostratus synoptic/fibrous source density. OFF by default.
- S346: anisotropic 3-D cirrocumulus clustering and irregular source density. OFF by default.
- All changes share eye/light density; protected VDBs unchanged. Visual/gpu unapproved pending native QA.

## 8.5.7-dev.233 / S343 — private experimental cloud-family silhouette checkpoint (NOT RELEASE APPROVED)

- S341: An opt-in 3D source-material gate prevents the embedded convective Field 8 source being automatically applied to physical Nimbostratus-mode shield density while retaining that same VDB for a true Cumulonimbus-mode owner. No StormCell, weather, rain or wind authority changes.
- S342: An opt-in world-anchored, noise-bent superellipse support perimeter replaces conservative axis-aligned edge support for resident ambient stratiform veils; interior density and coverage authority unchanged.
- S343: An opt-in cirrocumulus source-density experiment introduces mass-local anisotropy and mesoscale condensation variation into existing 3D ice cloudlets without changing cloudlet count, persistent IDs or camera placement.
- All trials default **OFF**; S340 is preserved unchanged. Lua syntax and both legacy/source shader compilation checked with software OpenGL. Native Yellow/Crystal A/B screenshots obtained for cirrocumulus and cirrostratus, but visual bar still unapproved. Physical storm S341 A/B not finished due to software renderer stall.

# 8.5.7-dev.230 — S340 source-zenith cloud transport, PRIVATE OFF

- S337: 102 true source-owned, height-integrated vertical optical-depth R16F 3D atlas frames. Original 71 VDB frames, earlier S316/S318/S326/S329 source and diagonal light banks byte-identical. Source-matched animated A/B pair, independent four-texture LRU, negative failure cache, disposal and zero work OFF.
- S338: overhead-sun optical transport smoothly transitions the existing source-local four-way diagonal sunlight depth to exact vertical density integration at high solar elevation. Requires S322, S333 azimuth repair, S335 metric path, and S337 upload. Does not change view alpha or geometry.
- S339: optional source-vertical sky aperture replaces heuristic diagonal-sun mean for diffuse ambient color, using the same already-uploaded zenith pair and source UVW, no additional shader texture reads beyond S338. Requires S330 sky transport.
- S340: real LÖVE 11.5/GLSL 3D source/RGBA16F directional/R16F zenith GPU upload-and-sampling verification, Lua source syntax/cache/fallback and source optical QA. Native game startup is separately scoped.
- Explicitly OFF for all ordinary play. This is a private source experiment, **NOT** visually AAA-approved or physical GPU qualified. Keep public 8.5.6, preferred S282, native-tested S312, and complete editable S336 as recovery.

## 8.5.7-dev.226 / S336 PRIVATE — source-registered sun, shell normal, metric Beer, transactional light pairs

- S333: opt-in correction for world-to-source sunlight azimuth (source atlas Z reverses storm-local forward). Fixes a real shadow-axis registration error in prior experimental source lighting. Original OFF/default is unchanged.
- S334: opt-in two-probe directional source-density slope at real world points to reveal sun-facing billow surfaces. Bounded colour-only correction, two additional reads when active, none otherwise.
- S335: opt-in sunlight Beer optical depth using real voxel-world thickness divided by cloud mean-free-path; preserves the special 32-layer basal atlas mapping of original 24 physical layers.
- S336: opt-in atomic matched A/B sunlight pair retrieval. No half-frame shadow atlas binding; same four-image resident cache and negative-missing-resource protection.
- All trials OFF by default; source and rollback protected. NO original VDB modification, NO alpha boost, NO billboard, NO new cloud owner. Requires original native Yellow/Crystal AAA visual A/B and physical-GPU qualification.

## 8.5.7-dev.222 / S332 — PRIVATE: source-connected 3D lobe-definition + source-sky transport + sunset ray

- S329: new OFF-by-default 256×192×32 source-rooted Field8 anatomical bank, 8 frames. Height slices z3–8 are widened by source-connected same-layer morphological definition; z0–2 and z9–31 remain byte-identical to S326. No original VDB, S316 or S326 asset overwritten.
- S329: 8 new source-matched RGBA16F directional optical columns and a conservative original-source swept-A/B hull, renderer selection and bounded volume LRU, disabled until visual approval.
- S330: directional cloud scattering and diffuse sky visibility are derived from the same four source-light channels without more render passes or light texture lookups; existing cloud view extinction is unchanged. OFF default.
- S331: matched source/light atlas profile-switch invalidation, fast fail on missing/unsupported frame within a trial session, explicit GPU release on rollback. Low/failed assets fall back to original source lighting. OFF default.
- S332: near-sunset exact world-space solar-source taps, applied to the matched parent VDB and safely faded back to the old cache at high sun. OFF default pending GPU speed qualification.
- Original view-ray core, Ns ownership, 15° cull, sky / weather state, source-frame A/B persistence and precipitation identity remain unchanged outside these private trials.
- No physical GPU FPS/VRAM qualification or new real-play visual approval yet. This checkpoint MUST NOT be publicly released or called AAA-approved.

## 8.5.7-dev.218 / S328 — PRIVATE SOURCE-ROOTED 3D OPTICS (NOT VISUALLY APPROVED)
- S322: source-matched offline RGBA16F sunlight columns for 71 original VDB frames, 8 S316 Field8, 7 S318 Field6, and 8 new S326 lobe-bridge Field8 frames (94 frames total); bounded four-resident-texture GPU LRU; genuine source A/B interpolation; source-mismatch fallback to inherited lighting. Shader samples the actual camera ray's 3D density asset, no 2D cutouts or owner teleport.
- S323: world-stable raymarch intra-segment samples, same original ordered ray budget.
- S324: conservative source-voxel occupied hulls, union for both animated source frames; no extra camera-owned geometry.
- S325: bounded second scattering term based on same source shadow column. Alpha, extinctions and cloud topology remain density-owned.
- S326: fixed documented visually empty three-layer seam between descending Field8 lobes and original cloud base. Source-nearest-parent 3D loft; no random noise. Original 71 VDB and all S316 assets remain byte-identical. New bank only changes seam z=6,7,8 (z=8 is the copied original bottom plane); copied upper z=9..31 and lower z=0..5 remain byte-identical. >99.1% lower voxel connectivity to source cloud at >=.12 all 8 frames, vs clear cutoffs in previous bank. Not a visual quality approval.
- S327: independent S326 3D texture-bank with exact matching S322 sunlight-profile and S324 hull. OFF by default. Cache release, profile-switch and source checks added; 15° culling guard remains unchanged.
- S328: Lua static/regression, S317 15k ray budget cases, shader compiled in native LÖVE under software OpenGL, source 3D R16F and light 3D RGBA16F uploaded, sampled and released in a live GPU context. Full dual-game gameplay and physical GPU performance/AAA visual approval remain outstanding.
- Existing public 8.5.6, S312/S314/S315/S321 protected source and native QA evidence are NOT overwritten or deleted. No ROM or save files are included.

## 8.5.7-dev.211 / S321 — PRIVATE ALL-TEN-FAMILY ORIGINAL VDB PROVENANCE QA
- Read-only 71-frame, ten-family original authored VDB source integrity, atlas-edge, disconnected-cell and height/development diagnostics. No automatic, generic art reskins, no changed original source assets; family-specific warnings guide future distinct changes.
- Added executable protected S315 archive-diff regression plus S316/S318 source-topology, S317 ray-budget and S320 Lua cache parity tests. Original 850 of 853 S315 archive files remain byte-identical.
- No new screenshot work; actual Yellow/Crystal render verification and physical GPU qualification not claimed. Everything new remains OFF by default.

## 8.5.7-dev.210 / S320 — PRIVATE DISTANT RAIN/SNOW CPU PERFORMANCE
- Reuse exact camera-matrix-inverted corner rays for multi-owner world-space far precipitation only while all 16 VP entries and all 3 camera coordinates remain bit-identical. Cache conservative StormCell-scissor only while parent owner geometry, direction and view state unchanged.
- Shader, 16-step Beer transport, shafts, near/far fade, storm authority and visual handoff byte-identical to protected S274. `FarStormBounds320` opt-in; originals untouched.
- Physical GPU performance unverified.

## 8.5.7-dev.209 / S319 — PRIVATE MEMORY LIFECYCLE
- Limit S316 source bank to four resident 256x192x32 R16F frames instead of eight (12 MiB vs 24 MiB gross GPU atlas footprint, before driver overhead) while retaining original frame A/B blending.
- Release S316/S318 GPU atlases when trial owner is switched OFF or leaves the eligible renderer; no public / protected source texture touched. Require actual physical VRAM/FPS measurement for performance claims.
- Retain original 15-degree view admission and CPU weather lifecycle even when draw culled.

## 8.5.7-dev.208 / S318 — PRIVATE / NOT VISUALLY APPROVED
- S318: separate Field6 authored-VDB-conditioned 3D bank (seven frames), voxel-boundary taper without hard rectangular slab, needle-support taper and anisotropic 3D condensate smoothing. Source owns the geometry, no new cards/no generic cloud replacement. 99.7%+ source-base connected at 0.025. Original Field6 VDB and S294/S300 rollbacks untouched. Opt-in only for native 128x96x24 sources.

## 8.5.7-dev.207 / S317 — PRIVATE / NOT VISUALLY APPROVED
- S316: repair short disconnected source-tissue bridges in eight 32x192x256 R16F Field 8 volumes; remove unsupported tiny lobes, preserve all original upper 24 slices. Numerical 6-neighbour .018/.025 rooting tests.
- S317: optional physically split core ray partition at original VDB basal seam, reusing exactly the existing Ns/Cb ordered Beer path and fixed ray budget; no extra draw pass or density samples. Source-owned and OFF by default.
- No changes to precipitation authority, existing 15-degree offscreen rule, source originals or public release. Native visual acceptance still required.

## 8.5.7-dev.205 — S315 (private / OFF by default)

- Source-rooted 3D pannus appendage variation for Field 8, preserving S314 and S312 selectors.
- Separate VDB-derived low volume atlas and per-depth root-advected support; original 24 layers unchanged.
- No sky/precipitation, renderer shaders, owners or culling changed.
- **NOT visually approved; native QA required.**

# Weather FX S178 / 8.5.7-dev.89 — PRIVATE SKY CACHE EXPERIMENT, ART VETO

Field8 only, OFF by default. Computes upward hemispheric source-registered sky access OFFLINE from unchanged S175 3D density; uploads 56x56x60 half-float (~368 KiB) only under full S176 S175 S173 valid paired gate. S178 gets one extra cached 3D sky-volume lookup per active core sample; no added shadow/ray steps, no edited alpha/opacity/geometry, no new light/weather owner. Sky proxy static—not full evolving cloud irradiance. Exact S176 output when OFF/missing. Hardware/AAA acceptance still required. Research-first S177 rejected heatmap remains excluded.

# Weather FX S176 / 8.5.7-dev.88 — PRIVATE ART VETO, NOT PUBLIC

Experimental S175 source-registered Field8 bounded local diffuse-scattering trial; off by default and only active under S175+S173. Retains source-registered density, two sunlight probes, ice material, world owner and light authority. Zero added shader ray-march samples, no global exposure/opacity change. Native comparison and performance/AAA acceptance required. Public 8.5.6, S174/dev.86 and S175/dev.87 protected.

# Weather FX S175 / 8.5.7-dev.87 — PRIVATE, ART VETO

- Replaced the repeated regularly spaced horizontal S174 cloud billows with bounded three-dimensional advection-distorted uneven convective towers. True 3D entrainment cavities; no globally reduced opacity or new screen-facing clouds.
- Replaced the S174 periodic ice tiers with a physical connected 3D glaciated crown and six differently curved directional ice outflow filaments. One registered density and material phase pair; unchanged S173 sunlight scattering.
- Preserved the original S170 connected lower source-derived body, all 71 animated VDB derivatives and all 10 original VDB families, existing renderer/StormCell owner, all public files and read-only campaign/QA saves.
- OFF by default; paired S175 failure falls back to unchanged S174, no new raymarch samples. This is ONE Field8 visual experiment; full all-ten-family procedural diversity and actual multicell simulation are still unfinished.
- Native Yellow/Crystal visual and performance acceptance mandatory before promotion. Public 8.5.6 and private S174 direct rollback remain protected.

# Weather FX S174 / 8.5.7-dev.86 (PRIVATE, ART VETO)

- A *new*, OFF-default Field8 3D cumulonimbus sculpt replaces only the experimental S171/S172 density/phase pair when explicitly enabled; no default gameplay or shader/lighting edits.
- Actual original VDB source-root derived THREE unequal rising plumes, uneven scalloped lobes and dry-air entrainment gaps; finite-thickness 3D sheared fibrous ice outflow shares the SAME physical coordinates and material-density support.
- Existing lower connected mass preserved below z=29. Distinct texture owners from S173 have not changed. Seven S169 storm recipes remain data-only descriptors; no false claim of completed multicell clouds.
- AAA art acceptance PENDING native Yellow/Crystal match-view silhouettes; all ten VDB families and unlimited render-perceptual genotypes still FUTURE work.
- Public 8.5.6, S173/dev.85 protected rollback, original 71 animated VDB files, host, golden saves and BA assets unchanged.

## 8.5.7-dev.85 / S173 — PRIVATE source-registered Cb scattering prototype / GREY-MASS ROOT-CAUSE QA

- Native Yellow Cb/Ns ablation identifies the dark grey storm body as Cb-core dominated; unlike older diagnoses, removing Ns hardly changes it. Add OFF-by-default `_S173CoreScatterTrial` restricted to genuine S172 phase+source-carrier tests.
- Use ONLY the existing S172 two sunlight attenuation taps and the true source-rooted carrier, recombining a bounded first multiple-scatter approximation with sunward-density falloff and explicit ice-phase sunward response. Does NOT change density, alpha, occlusion geometry, cloud seeds/owners, global palettes/exposure/time/weather/ray count, or original VDBs. If new option OFF, exact S172 shader outputs are preserved.
- RESEARCH/NATIVE ART GATE required; not a public release or complete AAA weather system. Original S171/S172 intact for controlled rollback. Desktop hardware/performance acceptance pending.

## 8.5.7-dev.84 / S172 — PRIVATE Field8 material-phase and source-matched solar optical experiment; NOT art-approved

- S171 scalar density combined `wet` and `ice` into one MAX texture, losing material classification. New deterministic 56×56×60 R16F **material-only** phase atlas retains the S171 source-root shape and uses existing S169 world-space inverse warp. It does not add density, clouds, particles or lighting instances. No changes to original 71 VDB derivatives.
- Adds gated `CinematicAtmos._S172IcePhaseTrial` (OFF by default and only valid with S171), loader fallback to exact S171, and a bounded wet/ice-dependent core-scatter color response with unchanged extinction and alpha. Adds independent OFF-by-default `_S172CarrierLightTrial`: inexpensive source-rooted coarse SUN probes from the identical S171 carrier, avoiding the old unrelated S94 shape while intentionally approximating original animated VDB modulation. Existing exact S164 option stays independent and is NOT automatically forced (its CPU/GPU cost is significant in software native QA). Controlled A/B separates phase from lighting.
- This experiment is not performance-qualified, is Field8-only, and does not finish the AAA tower/ice artwork or all-ten-source generalization. Public 8.5.6 unchanged; S171/dev.83 remains protected rollback.

## 8.5.7-dev.83 / S171 — PRIVATE Field8 tower/anvil experiment; NOT art-approved

- Preserves exact S170 lower wet mass and source-root continuity, replaces upper broad rounded envelope with different-height source-rooted convective turrets and 3D dry slots.
- Adds an asymmetric, downwind sheared, genuinely finite-thickness glaciated anvil with separated geometric fibrous streamers and a small connected overshooting top. Offline geometry is diagnostic only.
- One opt-in `CinematicAtmos._S171TowersIceTrial`, defaults OFF. The original 71 VDB animations, S169 StormCells genome, UV registration, shader lighting, saved data, renderer, and public 8.5.6 remain unchanged. Failure falls back to S170.
- No universal preset or all-ten-field generalization, no cloud lighting approval, no release promotion.

## 8.5.7-dev.82 — S170 Field8 source-rooted mesoscale envelope (PRIVATE, ART UNAPPROVED)

- Added one opt-in source-conditioned three-dimensional mesoscale mass experiment for the existing Field8 owner; three original VDB condensate roots, animated original frames and persistent cloud genotype preserved.
- Corrected near-collinear root silhouettes by connected lower/mid convective lobes, negative-space cavities, finite-thickness sheared ice anvil; **geometry only**, no cloud global alpha/lighting/density transfer gains.
- New gated `StormTowerS170` R16F asset is loaded only when `_S170SourceEnvelopeTrial==true` together with S168 prerequisite flags. Default OFF, automatic old S168 fallback if texture unavailable; no other cloud styles touched.
- Native Yellow/Crystal and hardware performance still required for visual acceptance. Public 8.5.6 unchanged.

# S169 — PRIVATE data-only storm composition infrastructure (ART NOT APPROVED)

- Adds `StormRecipeCatalog.lua`: seven extendable, validated organization recipes, bounded seeded compositions, and fixed life-phase semantics.
- StormCells chooses recipe once when a world-owned cell is born; preserves it across motion, camera changes and saves (new optional 34th field, legacy saves supported).
- Exposes `StormCells.stormCompositionInto(c,out)` descriptors without spawning additional weather owners or rendering extra clouds. This is scaffolding, not physically simulated squall lines or unlimited visible cloud silhouettes.
- Opt-in per-cloud seed-locked inverse 3D macro warp connects persistent `CloudShapeGenome` to the actual S168 Field8 source body and live VDB frame sampling at the same warped XYZ; art unapproved, OFF default.
- S168 Field8 optical/art experiment remains OFF by default; 8.5.6 public remains untouched.

## 8.5.7-dev.80 — S168 original Field8 VDB-rooted geometry (PRIVATE, OPT-IN, ART VETO PENDING)
- New *source-derived* 112x112x120 float16 3D anatomy, root positions from 5 developed original Field8 VDB frames (8 source frames preserved unchanged). Replaces S162 volume only in an explicit isolated gate; no host/weather-owner/lighting/UI change.
- Camera and authored source atlas sample the SAME StormCell world XYZ and ORIGINAL VDB yaw/shear; original A/B animated VDB density modulates the core without `max()` restoration of dry cavities.
- Source-carved deep negative-space notches and volumetric upper ice anvil. S168 native multi-angle visual QA required; *not* release approved.
- S167 forensic audit modes and S166/S145A/public 8.5.6 preserved; S168 OFF by default.

# S167 / dev.79 — PRIVATE Field8 matched-ray source-ownership forensic

- Adds an OFF-by-default developer-only `CinematicAtmos._S167OpticalAuditMode` (0..5) for a genuine bound S162 Field8 storm. No public setting, light/opacity/weather/render-owner or asset change.
- Integrates Ns, S162 authored R16F, original temporally blended VDB and S113 prototype optical depths at identical world-camera-ray XYZ/segments. Modes 1..5 visualize optical attribution/isolates, not finished cloud art. Developer-only mode-2 negative control `_S167RawOriginalVdbTrial=true` selects un-eroded, same-frame VDB source to test whether legacy erosion discards genuine source mass; default OFF. Source VDB remains suppressed in **normal S162** mode; diagnostic does not fix that.
- Fronts/3D/2D default paths unchanged. No color, brightness, cloud shape or renderer rework; art still unapproved. Native game QA required before claims.

# S166 / dev.78 — PRIVATE receiver sunlight and moonlight optical accounting

- Reuses existing CelestialEngine/AtmosphereModel/CloudField and upper-deck records. Under `_S166ReceiverOpticalTrial=true`, separate atmosphere extinction from regional cloud extinction and account for each once in receiverSun/MoonIntensity.
- Projected WorldCelestialLighting shadows compare against raw astronomical sun, not already-overcast CelestialEngine.sunLight, only under this private trial.
- OFF by default; S165 source/render behavior unchanged when OFF. Not release-ready, not proof of correct cloud artwork or spatial cloud-shadow density. No sun/moon disc changes.
- Existing world lighting, sun/moon, sky direction and VDB assets otherwise untouched. Source differences isolated to this test, manifest, notes.

## 8.5.7-dev.75 S162 PRIVATE (2026-10-17, ART NOT APPROVED)
- Field8 3D source-conditioned subtractive trial; opt-in gated and OFF by default. New original R16F authoring atlas, test loader registered with existing 3D owner; no host modifications. Native Yellow and Crystal 12/12 scripted screenshot QA; visually not release-ready. Original 71 VDB frames preserved.

## S160 / 8.5.7-dev.74 — PRIVATE, experimental, visually unapproved
- Add independent 3D source-conditioned tower volume (generated from preserved S113 source with advected/tapered root peaks), using the existing co-ordered material path; no separate weather owner or pass.
- Trial `_S160TowerAnatomyTrial` is OFF by default, Field8/staged source registration only. Existing material and VDB unchanged.
- No lighting, particles, renderer, host, 2D or ordinary 3D changes. Visual/native/perf approval pending.
- Preserve public 8.5.6, S145A fallback, S156 engineering rollback and S157 AAA gap audit.

## 8.5.7-dev.73 S159 (PRIVATE AAA Gate A read-only GPU source provenance)
- Opt-in world-space constant-height GPU slices at exactly one XYZ per pixel for original VDB, S94, wet liquid, ice, StormCells rain, updraft and clear sectors. Single qualified owner, no alternate cloud, no new render texture, unchanged direct/ambient lighting and optical transport when OFF.
- S158 source registration and S157 36-gap AAA research remain authoritative. S156 last protected height-geometry reference. Native QA is mandatory before promotion; NOT cloud art.

# 8.5.7-dev.72 / S158 — private AAA source-truth gate (NOT ART APPROVED)

- Preserves and branches the exact verified S156/dev.71 source; protects S157 36-gap AAA research roadmap.
- Adds opt-in read-only live StormCell source/voxel-index/actual shader-height contract; checks persistent owner identity and actual S156 tracer interval in the existing CinematicAtmos 3D Fronts rendering path.
- Adds no cloud density, new owner, ray-march steps, GLSL shader instruction, opacity, lighting, precipitation, host or voxel renderer change. OFF by default.
- Ten distinct VDB families/71 animated frames externally measured in a source-asset QA atlas, not transformed/replaced/relicensed.
- S158 Gate A is a diagnostic step, NOT a cloud artwork fix or release qualification. Refuse to promote cloud art until genuine connected towers/anvil morphology is proven in Yellow and Crystal.

## 8.5.7-dev.71 / S156 — PRIVATE exact-3D-root-bound geometry candidate, VISUAL VETO REQUIRED
- Corrects the S153 probe's core-height inference: the actual S88 shader uniform is independently expanded toward frontStormTop rather than r.coreTop alone; logged in the actual native binder.
- In fully qualified S155 Field 8 experiments only, bound the triaxial wet root above the low deck and enlarge the Ns material ray integration interval to the original 3D root's mathematically conservative Y extent. This is NOT a pasted-in slab, added alpha, lighting change or sample-count change. The wet material remains source-gated and StormCells rain is unchanged.
- New `_S156RootBoundsTrial` and `_S156HeightProbe` are nil by default. No release promotion until genuine Yellow/Crystal multi-angle and lifecycle art acceptance.

## 8.5.7-dev.70 / S155 — original-density-registered lower wet terminus, PRIVATE UNAPPROVED
- After S154 native material isolation confirmed residual gray patch belongs to the lower condensate, not core, source re-registers the sweept wet-root terminal to original S94/VDB-bearing columns.
- Existing StormCells rain footprint, source VDB frames, all other genera, 3D mode isolation and lighting remain unchanged. Experimental gate OFF by default.
- Native artistic acceptance requires both Yellow and Crystal; pending at coding time.

## 8.5.7-dev.69 / S154 — PRIVATE controlled geometry hypothesis, UNAPPROVED
- Adds source-registered 3D swept wet-root field replacing S150 low liquid only when all Field8 owner/S149/S150/S152 gates plus `_S154ConnectedRootTrial=true` are present.
- Original core VDB frames, S113 anatomy, world ownership, sun/shadow/phase, actual StormCells rain, ray budgets, 2D/3D Weather, host and voxel renderer unchanged. S154 OFF by default.
- QA status: experimental; retain S152B/dev68 as precise image and source baseline.

# S131 E1d PRIVATE CAUSAL ABLATION, NOT AN ART PATCH
- In isolated Field8 shared march mode 12 = arcus density only, mode 13 = main Ns parent density only.
- Normal source code path unchanged. No new cloud, model, host upgrade, weather authority, or asset change.

# S130 E1c private causal diagnosis (not an artwork patch)
- Three diagnostic-only Field8 same-march Ns-only views: mode 9 removes height envelope; mode 10 removes planform; mode 11 removes both.
- Source core, material transfer, shader sample positions, world bounds, rain ownership and normal mode unchanged.
- All previous S128–S129 research findings retained; no external source/host/Battle Art changes.
- Public 8.5.6, playable S30, engineering rollback V10R363, retained private S117 not replaced.

## 8.5.7-dev.39 / S129 E1b — private connected-lobes / floor negative controls
- Builds on verified S128 E1 same-ray instrumentation; **NOT an artwork fix**.
- Modes 7 and 8 remove only macro connected lobes, or both lobes and floor, respectively, on the Field8 shared Ns ray.
- Same clipping, samples and optical material rules, with no host/voxel modifications.

## 8.5.7-dev.38 / S128 E1 — private same-march optical diagnostic
- Same S117 volume/materials; **no gameplay or art enhancement**.
- Six debug display/ablation cases inside Field8 S108 mode4; defaults to 0 (legacy unchanged).
- Exposes before-clamp Ns/Core tau using log-scaled color heatmap; proves floor impact.
- Never update Gen1Recomp, voxel host or protected builds.

## S108 — Private optical-material research (8.5.7-dev.20)
- Source-owned JangaFX CC0 Field8 volume and physical StormCell-owned nimbostratus shield now co-march in a single depth-ordered front-to-back medium.
- Separate local density/extinction/light responses, a shared Beer–Lambert transmittance, and a conservative physical low-shield slab prevent approximate near/far alpha overpainting.
- Quality bounds: 20 world samples at regular quality (4 + 12 + 4), 28 at optional 24-step Front quality (6 + 16 + 6). Existing non-Field8 tiers unchanged.
- Source-only, shield-only, legacy S107 split and new joint-ray modes kept PRIVATE for native comparisons.
- THIS IS NOT APPROVED CLOUD ART. Next: eliminate unnatural flat shelf, add independently sourced core/anvil features, multisystem/camera/lifecycle and hardware timing qualifications.

# S30 private: guard exact save-bucket snapshot; rearm Fronts restore on every save.loaded.

# S29 private: guard pre-restore save callbacks and defer catalogue restore until native 3-D namespace exists; clear world-owned records when switching saves.

# Private S27/S28 developer changes (October 12, 2026)

- S27 read-only GPU catalogue when a cloud is world-owned; VDB frame advance tied to simulated age, not ahead-of-simulation render time.
- S28 persist last wind/environment for world-owned clouds and parent-free wisps, with backward-compatible old-save fallback.
- Strictly private/unpromoted; preserve previous S26 archive.

# S26 PRIVATE: preserve bounded evolution catch-up backlog as tagged state when saving and reloading; support older S23 saves without the marker. No visual morphology changes.

# S25 PRIVATE integration correction: resolve the single DramalessAtmos._ns cloud catalogue for world ticking and persistence; no silent root namespace fallback.

# S24 PRIVATE MULTI-PASS RESEARCH CANDIDATE (UNPROMOTED)

- S21: deterministic, order-independent source-field assignment; all ten source assets remain reachable.
- S22: event-aware, bounded long-gap integration with explicit catch-up backlog and deterministic 0.5-s lifecycle deadlines.
- S23: StormCells world-tick authority plus save/reload of live VDB evolution and detached fragments.
- S24: standalone world-space 3-D density proxy per live wisp, even after parent storm is gone.
- No public distribution: original converted VDB rights are unverified. These are private experiments needing native visual and GPU acceptance.

# 8.5.6 — World-Simulation Front Authority + Cinematic Presentation (2026-10-04)

- Rework **3D FRONTS** so the Weather Director no longer selects a separate player-local weather target. Local rain/snow/storm conditions now come only from physical world-space StormCell/front footprints reaching the observer.
- Stop distant rain/storm systems from making it rain over the player merely because the regional forecast changed; multiple independent systems can coexist while the observer remains clear.
- Decouple the ordinary persistent cloud lattice from storm weather IDs in 3D Fronts, preventing whole-sky bank reinterpretation/rebuilding when a front changes weather. Front-owned cloud descriptors evolve with their own cells; independent ambient clouds continue drifting naturally.
- Admit additional neighboring systems while another front is active and seed incoming fronts from deterministic world-edge lanes rather than aiming them through the player-sector center.
- Strengthen sunrise/sunset cloud-base illumination using directional low-angle solar color so lower faces/edges warm naturally while upper and shadowed cloud mass remains neutral/cool.
- Add **SUN LENS FLARE = OFF / LOW / NORMAL / ENHANCED / STRONG** to 2D Weather, 3D Weather and 3D Fronts, with separate lightweight 2D and world-space 3D lens responses.
- Add shared **CINEMATIC** presentation controls with NORMAL (true no-op), CINEMATIC preset, CUSTOM film color/lighting/contrast/vignette controls, plus **MOVIE MODE** weather time-compression at 2x/4x/8x without fast-forwarding player controls or precipitation particle motion.
- Add a non-interactive **----------** divider immediately below the master **WEATHER STYLE** row and shorten presentation labels/status text so Yellow/Crystal Game Boy menus remain fully readable.
- Release gates: maintained wall 437/437, deep audit 110/110, engine architecture 11/11, strict audit 0 HIGH, Lua syntax 787/787; native Yellow/Crystal world-simulation, distant-front, low-Sun, lens/cinematic and settings-menu evidence is green. Physical Android hardware qualification was not run and was explicitly waived for this release on 2026-10-04.

# 8.5.6 WIP — Capability-Based Style Menus (2026-09-29)

- Corrected the 8.5.5 style-first menu so settings are hidden only when they genuinely have no effect in the selected 2D / 3D / 3D + Fronts weather system.
- Shared enhanced water/Surf, wind and world-effect controls are reachable from all three style trees using the same canonical stored settings.
- 2D now has its own tornado controls while 3D-only tornado detail/duration remain hidden there. Plain 3D hides Front/Director controls; 3D + Fronts exposes them.
- Moved WEATHER CHANGE SPEED out of the Front-only page because it controls ordinary weather transitions as well.
- Added executable capability-matrix regression coverage.

# 8.5.5 — Unified 2D/3D/Fronts Release

- Promote the September 2026 8.5.5 development line to the Yellow/Crystal desktop baseline on Gen1Recomp 0.3.20.
- Rebuild Weather FX settings around **WEATHER STYLE = 2D WEATHER / 3D WEATHER / 3D + FRONTS**, quick-access weather/strength/quality controls and dynamic style-specific submenus backed by one canonical value per setting.
- Fix AUTO quality being pinned at HIGH in explicit 3D modes; measured-headroom AUTO now runs from the always-active runtime budget phase and can reach MAX on capable hardware.
- Fix FPV 3D rain recycling above the visible floor by using live voxel ground support for precipitation lifetime/floor authority.
- Fix live 3D leaves sticking to scenery for 90–180 seconds; airborne leaves now deflect, skip, tumble and re-lift while persistent ground leaf accumulation remains separate.
- Add authored BASIC / ENHANCED / DETAILED / ADVANCED / REALISTIC construction for rain, snow, hail, sleet, sand, dust, ash and debris/leaves in both near and procedural fields; sleet and dust have distinct family routing.
- Add EXTREME weather intensity, expanded cloud types/bank heights, Weather Director CUSTOM ownership, stronger snow/front cold-boot continuity, bounded Hyper tornado structure and Psychic Storm hot-path reductions.
- Preserve the 8.5.5 water/ice/Surf/fish, audio-transition, indoor-world-event and battle-weather continuity repairs accumulated across the WIP line.
- Reject 16K/32K procedural seed-page experiments after Crystal native compatibility trouble; retain the proven 8,192-instance fallback architecture rather than trading compatibility for synthetic throughput.
- Android physical hardware remains untested; FireRed remains a Gen3 beta.

# 8.5.5 WIP — Weather Director

- Add one top-level `WeatherDirector` that becomes the automatic weather authority whenever **WEATHER FRONTS = ON**.
- Coordinate regional forecasts, physical storm-cell precipitation cores and approaching cloud shields through one decision path instead of allowing independent schedulers to compete.
- Add confirmation windows, minimum ownership times and enter/exit hysteresis so route boundaries and weak front edges cannot rapidly restart weather.
- Keep physically arriving precipitation cores responsive: a strong real world-space cell can take prompt authority without waiting through the full regional hold.
- Keep cloud/front motion independent from scheduling. The director never writes front targets, headings or cloud positions; existing wind-integrated world-space advection remains authoritative.
- Fix regional forecast history so each region weights its next weather from **its own previous weather**, not the player's unrelated current global weather.
- WEATHER FRONTS OFF fully relinquishes director/front-cell authority; named manual weather remains authoritative and continues to turn fronts off.
- Add director status to the full Debug HUD and expand WEATHER FRONTS help text.
- Genuine Gen1Recomp 0.3.20 native 35-degree proofs pass in Yellow + Battle Art 1.11.0 and Crystal + Battle Art Gen2 2.1.2; both demonstrate active director authority, queued anti-thrash handoff and zero CinematicAtmos draw errors.

# 8.5.2 — Surface Reactivation + Celestial Projection Repair

- Fix compacted EnvironmentSurface chunks crashing after sleep/reactivation; unpack before active iteration and normalize legacy temperatures defensively.
- Preserve 8.5.1 fused-host `0.0.0` compatibility and all 8.5.0 Weather Engine Cohesion behavior.
- Fix projected celestial and Rainbow shaders applying vertex colour/alpha twice.
- Attach the real host FirstPerson basis to the main 2D NightSky owner and restore shared star-vault rotation in 2D.
- Add 2D aurora/constellation/rainbow presentation parity, including a reversed secondary rainbow and continuous 2D/3D Rainbow simulation.
- Final post-repair qualification: 1,800/1,800 weather cases, 180/180 core celestial cases, 136/136 constellation/planet targets, 12/12 rainbow cases, 167/167 maintained wall, and 60/60 exact-package host smoke.

# 8.5.1 — Fused Host Compatibility Repair

- Built directly from exact qualified 8.5.0.
- Manifest `game_version` now explicitly accepts fused hosts that report `0.0.0`, while retaining `0.0.0-dev` and the supported `>=0.1.37 <2.0.0` release range.
- No weather simulation, renderer, settings, audio, battle, surface, or gameplay authority is intentionally changed.
- Requires fresh live Yellow/Crystal verification before promotion.

# 8.5.0 — Weather Engine Cohesion

- Shared six-stage storm lifecycle and physical cloud architecture with multi-layer decks.
- Classed immutable lightning records, internal cloud illumination and direction-aware thunder.
- Renderer ownership/provenance, layer isolation and player-centred geometry invariant.
- Deterministic weather incident record/replay diagnostics.
- Pressure/humidity/dew-point authority, freezing rain, stronger climate identity and post-storm atmosphere.
- Forecast/radar/history/warnings and exposed Living World/audio/banner/battle controls.
- Presets, accessibility, submenu/global reset, dependency-aware rows and subsystem profiling/adaptation.
- Permanent Yellow/Crystal camera matrix and honest golden-framebuffer gate.

# 8.4.10 — Thunder Reaction Stick Removal

- Removed the 3D `thunder_reaction` stick burst: 18 tall thin blue-white player-centred billboards were being spawned on the same lightning serial that drives thunder audio.
- `thunder_reaction` remains available to event history/SDK consumers but is a visual no-op in 3D; real bolt/cloud/ground lightning presentation remains authoritative.
- Split `storm_arrival` from `thunder_reaction` so ordinary storm-arrival choreography remains intact.
- Preserves all 8.4.5–8.4.9 sky, Crystal, Yellow and lightning-plane repairs.

# 8.4.9 — Storm Lightning Solar-Shaft Isolation

- Fixed the second source of Crystal thunder/lightning sky-line artifacts: storm pulses no longer recolour volumetric solar/god-ray planes blue-white.
- Sealed electrically active storm decks suppress solar shaft geometry entirely; direct-sun shafts cannot cut through STORM/PSYSTORM/DRAGONSTORM/THUNDERSNOW cloud ceilings.
- Preserves localized jagged world lightning, cloud-source and terrain-impact illumination, fog/cloud flash response, thunder timing, and the 8.4.8 Yellow guard.
- Reconfirmed 8.2.14 RAVE removal: no RAVE laser/fog/show runtime remains.

# Weather FX changelog

## 8.4.4 — Full Visual Audit Repairs

- Fix Gen1 outdoor classification to prefer the host's `Map.isOutside()` gameplay predicate, restoring Weather FX on PLATEAU surfaces such as Indigo Plateau / Route 23 while preserving explicit interior and ship suppression.
- Fix **SPECIAL EVENTS = OFF** so NightSky shooting stars, meteor showers and bolides stop immediately, active meteors are cleared, and re-enabling does not burst a backlog of missed events.
- Fix classic 2D battle precipitation drawing through cartridge UI. Rain/snow/hail/sand/ash/debris now remain on the battle field and are masked out of enemy/player HP panels, battle text/command boxes, and the Gen2 TYPE/PP move panel.
- Real visual qualification covers all 223 Yellow maps and all 388 Crystal maps, all 29 Weather FX types in 2D, MAX-quality representative 3D channels, extreme camera pitch, celestial day/night, lightning, tornadoes, dialogue, pause menus, Yellow 2D/3D battles and Crystal battle text/command/move UI.
- Preserve the 8.4.3 world-anchored Smooth Sky repair and all 8.4.2 Gen2 battle ownership/lifecycle repairs.

## 8.4.3 — World-Anchored Smooth Sky

- Fix Smooth Sky being locked to the camera in 3D/first-person views.
- Map the sky gradient by world elevation using the host's true projected horizon and vertical FOV instead of treating the screen top as the zenith.
- Cover the complete pre-world sky framebuffer so the old host sky cannot bleed in from the bottom when the camera pitches upward and the horizon moves below the screen.
- Preserve normal terrain/building rendering: the full sky is painted only as the background layer before world geometry.
- Recreate the cached gradient mesh when switching between screen-space fallback and world-space projection vertex counts.
- Add world-projection telemetry (`mode`, `horizon`, `fovY`) and regression coverage for horizon-below-frame camera pitches.
- Qualified visually in real Gen1Recomp 0.2.59 + Pokémon Yellow + Voxel Nexus 2.0.24 at level, -20°, -40° and -50° pitch with no bottom-edge host-sky bleed.

## 8.4.2 — Gen2 Battle Lifecycle + Weather Ownership

- Normalize duplicate Gen2 `battle.started` / `battle.ended` events to one logical battle.
- Detect Gen1Recomp 0.2.59 native Gen2 weather ownership from the real Gen2 battle module.
- Leave native Rain, Sun, and Sandstorm mechanics to the host while Weather FX remains visual/presentation owner where appropriate.
- Keep Hail Weather FX-owned on Gen2 because the native 0.2.59 Gen2 battle engine does not implement Hail.
- Support direct Gen2 Pokemon battle records for type, HP, max HP, ability/item lookup, and residual Hail damage.
- Prevent Gen2 battle weather from leaking into later CLEAR battles and avoid counterfeit permanent native-weather state.

## 8.4.1 — Gen2 Voxel Weather Compatibility Fix

- Added `BATTLE_ART_VOXEL_GEN2` as a first-class voxel host for Gold, Silver and Crystal, including load ordering, voxel discovery, first-person detection, wide/3D battle ownership and Battle Art water-capability handling.
- Fixed the 8.4.0 failure where Battle Art Voxel Gen2 2.1.1 could be visibly active while Weather FX failed to attach its world-space atmosphere, leaving the 2D weather compositor on screen.
- Preserved fail-closed behavior: 2D precipitation remains available only while the voxel scene or a requested 3D family is not yet healthy; once 3D submission succeeds the corresponding 2D family is suppressed.
- Live-qualified the exact Battle Art Voxel Gen2 2.1.1 host under Gen1Recomp + Crystal with heavy rain, blizzard snow, hail, sandstorm, ashfall and Gale debris. All six families produced nonzero world-space populations and successful mesh submissions with the 2D family filtered to zero.
- Preserved all Weather FX 8.4.0 World Event Director, Living World, flat-world, opaque-window and story-safety behavior.

## 8.3.0 — Living World Expansion

- Added bounded, map-scoped persistent surface trails: Pokémon footprint classes, bike wheel tracks and short-lived Surf wakes, with fresh snowfall naturally burying exposed tracks.
- Added species/body-style footprint profiles and species-aware weather personalities while retaining call-time Gen1/Gen2 Pokémon-data resolution.
- Added gradual actor wetness and snow-cover state, shake-dry state and a bounded post-storm living-world recovery window for companion renderers/actors.
- Upgraded summer fireflies and spring petals to respect the existing flat-world water/canopy/built microclimate instead of behaving as broadly global seasonal particles.
- Fixed the flat-2D Living World path so its existing puddle-splash/snow-kick ground interaction is actually invoked while actors move; 2D and shared voxel-3D paths now both render persistent surface history.
- Upgraded `AcousticModel` with material-aware precipitation response and connected that outdoor response to `Audio` instead of calculating it and discarding it outside interiors.
- Environment SDK advances to v7 with actor surface profiles, surface-mark queries and trail diagnostics while preserving v6 APIs.
- Removed legacy active mountain-backdrop selection and terrain-height/orographic climate wording/assumptions. Weather FX remains a flat voxel-world system; canonical Pokémon place names are unchanged.
- Preserved opaque-window behavior: no transparent through-window exterior rendering was introduced.
- Preserved story/script safety: Weather FX still does not move story NPCs, mutate Pokémon stats or take ownership of external actor AI.

## 8.2.15 — Living Pokémon Weather

- Added a renderer-neutral `LivingWorld` authority driven by Weather FX's existing microclimate, surface, season, lightning and shelter state.
- Added flat-2D and voxel-3D presentation for summer fireflies, spring petals, visible cold breath, Fire-type rain steam and Electric-type lightning reactions.
- Added movement-driven puddle splash and snow-kick presentation for supported actors; Water/Ice/Flying/human reaction intents are also exposed to companion mods without moving actors or changing stats.
- Added `LIVING WORLD` player control under **WILD POKEMON**; 79 settings now remain uniquely grouped and live.
- Environment SDK is now v6 and includes Living World state plus actor/Pokémon/follower weather-reaction queries.
- Removed the accidental 3D-only runtime gate from `EcosystemEngine` and `EnvironmentalEvents`, keeping read-only ecosystem/event APIs current in ordinary 2D play.
- Added private `LivingWorld3D` ownership to every supported voxel host while keeping generation-specific Pokémon registry access call-time safe for Gen1/Gen2.
- Explicitly preserves the flat-world contract: no mountain/elevation/orographic simulation was added.
- Preserves 8.2.14's complete RAVE removal and all ordinary Weather FX systems.

# 8.2.13 — MAX T-SNOW 3D Rebalance

- Rebalanced THUNDERSNOW/TSNOW only: steep deterministic far-population taper removes the MAX-distance white-fuzz wall while preserving nonzero full-distance continuation.
- Expanded and densified the detailed near/overhead snow shell with a hard +4096 detailed-submission cap.
- Preserved logical snow counts, CPU interaction/accumulation work, ordinary SNOW/BLIZZARD profiles, lightning, and Gen1/Gen2 3D host compatibility.
- Added focused 8.2.13 TSNOW visual-shape regression and fresh real Yellow + Crystal MAX-quality framebuffer qualification.

# 8.2.12 — Native Gen2Recomped 3D Weather Host

- Adds `Gen2Recomped-DramaticShapes` as a first-class voxel host. This is the voxel renderer bundled directly with Gen2Recomped 0.7.40, so Gold/Silver/Crystal no longer need an external Gen2 voxel mod for Weather FX 3D atmosphere.
- Orders Weather FX after that optional host and treats its live-world battles as wide/3D battles.
- Routes first-person detection through either a host-level `require` or the public `exports.lib.require` seam, matching the bundled Gen2 renderer.
- Preserves all existing Gen1 Battle Art/Dramatic Shape/Dramaless/Potato and external `STADIUM2_OVERWORLD_MODELS` integrations.

# 8.2.11 — Gen1Recomp + Gen2Recomped Six-Game Compatibility

- One Weather FX install now explicitly targets Pokémon Red, Blue, Yellow, Gold, Silver, and Crystal.
- Added call-time edition/generation detection shared by Gen1Recomp and Gen2Recomped.
- Fixed the Gen2 WEATHER options row so it no longer depends on the optional CRYSTAL_251 companion mod.
- Integrated Gen2Recomped native `RAIN` / `SUN` / `SANDSTORM` / `HAIL` battle weather without double-applying Weather FX mechanics.
- Added safe sidecar ownership for Weather FX-only battle weather on Gen2.
- Preserved all existing 8.2.10 Gen1 behavior and rendering/performance contracts.
- New compatibility qualification: six-edition 41/41, Gen2 battle ownership 20/20, static contract 18/18; maintained developer sweep 137/137.

# 8.2.10 — Dynamic 3D Leaf Size Continuity

- Removed spawn-distance scaling from the intrinsic size of 3D wind-blown leaves.
- Leaves born at the far edge now grow to the correct presentation size as they approach the player instead of remaining permanently tiny.
- Leaf opacity is likewise no longer permanently biased by spawn distance; current-distance fading remains in the draw path.
- Preserves authored leaf size variety, world-space motion, wind response, collision, settling/piles, seasonal color, and debris counts.
- Adds an on-demand live leaf-size diagnostic and a dedicated regression proving base size depends only on the leaf identity while current eye distance controls presentation.

# 8.2.9 — Pitch-Stable 3D Clouds + Real Weather-Strength Particle Counts

- Removed remaining bottom-up cloud clipping during upward camera motion by making cloud descriptor existence/opacity pitch-independent.
- WEATHER STRENGTH fixed choices now scale actual 3D logical particle populations: SOFT 45%, NORMAL baseline, HEAVY 150%; AUTO keeps natural oscillation.
- Fresh Battle Art qualification held 73 cloud descriptors from level through -50° and verified live rain/blizzard count scaling.

# 8.2.8 — 3D Cloud/Celestial Continuity + Localized Snow Fields

- Widened the bounded world-space overhead cloud shoulder so volumetric clouds remain present through repeated first-person up/down/up viewing instead of thinning/disappearing at zenith.
- Full 3D weather now always keeps the world-space celestial vault active, even when the separate CELESTIAL RENDERING selector is set to 2D.
- Removed global celestial alpha suppression from a single 3D cloud-transmission sample. Sun, moon, stars and constellations continue to exist/move behind the cloud field and are occluded by cloud geometry itself, so they show through real gaps but not through cloud bodies.
- Preserved the coarse cloud ray for direct optics such as glare/god-ray attenuation.
- Added a player-centred 3D population taper for SNOW_LIGHT / legacy SNOW and BLIZZARD only: full near-player/overhead density, progressively fewer actual particle identities outward, and an extremely sparse nonzero full-distance continuation with no hard cutoff ring.
- Retuned the taper after real framebuffer review showed that the first far-edge reduction still produced a fuzzy white-noise horizon.
- Replaced the taper's initial `length()` distance with a sqrt-free octagonal radius approximation so millions of procedural snow vertices retain the mobile/low-end hot-path performance contract.
- Fresh Gen1Recomp 0.2.53 + Battle Art Voxel Fork 1.10.4 fixture evidence verifies repeated zenith cloud persistence, FRONT OFF day/night cloud-gap astronomy, live sun/moon cycle motion, stars remaining live at night, and sustained SNOW_LIGHT/BLIZZARD near-to-far distribution.
- The official ROM-free fixture is not Pokémon Yellow; no fresh Yellow 8.2.8 run is claimed without legitimate user-provided game input.

# 8.2.7 — Battle Art 3D Compatibility + Procedural Snow Recovery

- Registered Weather FX private 3D `GustFront` and `WorldInteractionPrecip` helpers so Battle Art 1.10.4 does not resolve them through absent host/root paths.
- Pinned Weather FX-owned battle/snow-surface/world-interaction/RAVE APIs to the Weather FX root namespace and made optional host discovery non-telemetry protected probes.
- Feature-detected Battle Art's optional puddle-mask character-reflection seam, skipping only that cosmetic subpass on hosts that do not expose it.
- Removed dead procedural-snow `fieldIntensity` GLSL uniform/upload. Real GLSL optimized the unused uniform away, causing `Shader:send` to fail and dropping 3D snow to sparse CPU fallback; intensity remains authored through `fieldFallScale`.
- Uniform upload failure telemetry now identifies the exact failed uniform.
- Fresh real Gen1Recomp/LÖVE + Battle Art 1.10.4 fixture qualification: 30/30 3D weather entries, 30 seconds per weather, 60/60 long-dwell captures, 30/30 movement checks, and route->town->route persistence for heavy rain/blizzard/sandstorm/RAVE, with zero Weather FX failures.
- Fresh 2D fixture qualification covers all 30 weather entries, 80 settings / 357 choices, pause/map transitions, and in-battle FULL/OFF/FULL visual proof.
- The official ROM-free fixture is not Pokémon Yellow; no fresh Yellow 8.2.7 run is claimed without legitimate user-provided Yellow input.

# 8.2.6 — All-Weather Phone + MAX Performance Qualification

- Deep-audited the complete 3D weather stack for low-powered phones and 16 GB desktop/MAX use rather than limiting performance work to snow.
- Rain, hail, sand and ash now use proven procedural GPU visual ownership at every nonzero density, eliminating the old low-count CPU-only threshold.
- If the procedural rain/grain backend is unavailable or fails proof, visible CPU fallback is bounded by the established quality-tier budgets before simulation allocation; it can no longer inherit world-scale rain/hail/sand/ash populations.
- Leaves/debris retain their physical collision/settling path and established authored quality caps.
- Shared procedural rain/hail/sand/ash geometry is 4 unique strip vertices instead of 6 duplicated triangle vertices, reducing vertex work by one third at identical logical population.
- Shared precipitation hashing, hail/sand wander and storm-band modulation use continuous trig-free math; ash silhouette no longer performs per-pixel atan/length/sine work.
- Wet-weather puddle-reflection scans reuse bounded descriptor pools instead of allocating fresh candidate tables every reflected-character scan.
- Re-qualified existing efficient systems without needless rewrites: compact-instanced/cached volumetric clouds (including RAVE), fog ownership, water hot-path caching, tornado off-screen culling, world lightning, RAVE/battle persistence, celestial stress/zenith behavior, rain continuity, sand pitch, leaves, and all 8.2.5 snow behavior.
- New all-weather performance ownership regression passes 12/12; exact 8.2.5 fails 10/12. Sequential subsystem qualification passes 25/25 programs; maintained developer sweep passes 124/124 before final package replay.

# 8.2.5 — Requested 3D Snow Density Multipliers

- SNOW (`SNOW_LIGHT`, plus the legacy `SNOW` alias): exactly 2x the 8.2.4 logical 3D snow population.
- TSNOW (`THUNDERSNOW`): exactly 2x the 8.2.4 logical 3D snow population.
- DRAGON (`DRAGONSTORM`): exactly 2x the 8.2.4 logical 3D snow population.
- BLIZZARD: exactly 4x the 8.2.4 logical 3D snow population.
- No other snow-bearing weather is multiplied. WHITEOUT, SLEET, FROST/ICE variants and other weather remain unchanged.
- 8.2.4 CPU fallback caps, accumulation behavior, LOD, smooth motion, render distance, cloud/RAVE/celestial/battle behavior and every other runtime system are unchanged.

# 8.2.4 — Full 3D Snow Path Performance Repair

- Full executable audit of all 12 snow-family weather IDs, every quality tier, accumulation OFF/ON, proven procedural GPU ownership, forced GPU failure, first-person interaction probes, and a rain control.
- With **SNOW ACCUMULATION OFF**, pure 3D snow now skips SnowPack support-context construction, exact terrain sweeps, SnowPack updates, ground/foot staging, and rain-only WorldInteractionPrecip work.
- With accumulation ON, exact support context plus ground/foot staging is reused and refreshed near 10 Hz unless map change or meaningful movement requires immediate refresh; procedural visual flakes do not individually exact-sweep terrain.
- Proven procedural GPU snow keeps one third-person telemetry identity or at most 16 first-person face-contact probes instead of the old 16–96 invisible probe loop.
- If the procedural GPU snow renderer is unavailable or fails proof, the legacy CPU-visible fallback is hard-capped by the existing quality budgets: POTATO 360, LOW 720, MEDIUM 1640, HIGH 3200, MAX 4800. It can no longer integrate the complete logical 100,000/200,000 storm on the CPU.
- Preserves 8.2.3 point/detail LOD, smooth per-render-frame snow motion, full render distance, continuous no-emitter/no-handoff behavior, and all established non-snow weather functionality.
- Added `snow_full_path_8204_test.lua`; exact 8.2.3 fails 6/7 new full-path checks.

# 8.2.3 — Mobile 3D Snow Raster/CPU Architecture Repair

- Keeps the full logical 3D snow field and smooth per-render-frame movement, but renders distant subpixel flakes as one-vertex GPU points and reserves detailed crystalline billboard cards for the area-matched near field.
- POTATO 1,600 snow: 1,600 far point carriers + 64 detailed crystals; MAX 100,000 SNOW: +1,778 detail; MAX 200,000 BLIZZARD: +3,556 detail. Effective falling-snow vertex work is under 30% of the previous all-card renderer.
- Preserves authored snow counts, render distance, weather intensity, wind/tumble motion, and continuous no-emitter world wrapping.
- Non-instancing phones use immutable 8,192-point pages plus bounded 2,048-crystal detail pages; no per-frame snow geometry rebuild/upload.
- SnowPack ground staging is capped at 10 Hz with immediate meaningful-movement/map refresh; cached ground-bank meshes are rebuilt only when staged data changes.
- Snow-surface coverage skips identical CPU raster + GPU texture uploads.
- Invisible exact-terrain interaction probes scale from 16 POTATO / 28 LOW / 48 MEDIUM / 72 HIGH / 96 MAX without reducing the visible GPU snow population.
- Added dedicated 8.2.3 LOD and secondary-system performance regressions; exact 8.2.2 negative control fails them.

# 8.2.2 — Mobile 3D Snow Universal GPU Path + Zenith Sky Repair

- All nonzero 3D snow densities probe the procedural GPU renderer before any CPU snow mesh build.
- Non-instancing/legacy phones use immutable 4,096-flake GPU pages instead of per-frame Lua geometry construction and uploads.
- 3D snow fragment and vertex hot paths remove costly angle/length/trigonometric operations while preserving continuous smooth animation and full authored populations.
- Shared cloud billboards use a zenith-safe VP-derived basis.
- Sun/moon projection uses a real perspective VP transform when available and a compatibility basis otherwise, preventing steep-pitch disappearance without breaking constellations/planets.

# 8.2.1 — Mobile 3D Snow Performance Repair
- Preserves 8.2.0 continuous no-emitter SNOW/BLIZZARD world tiling and smooth per-frame motion.
- Snow quad 6 -> 4 vertex executions via triangle strip (33.3% vertex workload reduction).
- Hoists tile/fade/patch/front constants and patch-wind normalization out of the per-vertex shader.
- Uses algebraically equivalent normalized tile-phase wrapping with no old dynamic tile divide/floor selector.
- Fronts-OFF/uniform snow skips storm-band trigonometry.
- Native GLSL3 snow uses sine-free 32-bit integer bit-mix hashing; legacy compatibility shader remains available.
- Authored ceilings unchanged: SNOW 100,000; MAX BLIZZARD 200,000.
- Runtime Lua delta vs 8.2.0: `lib/ProceduralSnowField.lua` only.

# 8.2.0 — Global Cloud Zenith + Continuous Snow Field + RAVE Mixed/Battle Presentation

- Fixed cloud-bank edge disappearance while looking up across **all 3D weather**, not only RAVE/sealed decks. Cloud candidate search is now centered on the gameplay/world anchor instead of the camera eye/focus corridor, and physically overhead clouds receive a bounded camera-independent world-space admission shoulder.
- Doubled RAVE's actual volumetric cloud-lobe population after normal quality/player-density scaling.
- RAVE now works while **WEATHER RENDERING = 2D**: dedicated RAVE fog, floor pools and lasers stay world-space while ordinary precipitation/fog/puddles/rays remain 2D-owned.
- RAVE lasers persist in world-backed battles without replacing battle weather mechanics. Opaque/classic battle canvases get a dedicated additive laser fallback.
- Replaced the SNOW/BLIZZARD finite player-centered disk + 24-unit whole-field anchor handoff with a continuous periodic world-tiled snow field. Individual flakes wrap only at the far tile boundary, eliminating the moving overhead emitter and whole-field snow off/on cycle while walking.
- Preserves the 8.1.99 native `love_InstanceID` backend and full 200,000-flake MAX BLIZZARD population.
- Added `weather_cloud_rave_snow_8200_test.lua`, covering global zenith cloud persistence, exact RAVE 2× lobe density, 2D-weather RAVE routing, battle carry/fallback, and continuous SNOW/BLIZZARD world tiling.

# 8.1.99 — BLIZZARD + 2D Weather Repair

- Replaced the modern high-count procedural snow seed-window path with native `love_InstanceID`, preserving the full 200,000-flake BLIZZARD population while removing repeated 8,192-instance identity windows.
- Fixed 2D sun/moon camera locking by preferring real live camera orientation over host player/world focus anchors.
- Fixed the initial 2D snow dump by phase-distributing freshly allocated flakes through their normal visible lifetimes; recycled flakes still enter from above.
- Added **2D WEATHER LIGHTNING — 2D BOLTS / 3D BOLTS**. It affects only forced 2D overworld weather; 3D BOLTS wakes only world lightning and falls back to 2D when unavailable.
- Player-facing settings total is now **80** distinct controls.
- Maintained developer sweep: **115/115 programs PASS**; `test_mod.py --lua`: **195 passed, 0 failed, 0 skipped**.

# 8.1.98 — RAVE Cloud + Snow Continuity Repair

- Thickened RAVE's volumetric cloud bank with additional lobe density and overlap while leaving ordinary weather cloud populations unchanged.
- Added a RAVE-only wider bounded world-space overhead cloud admission/fade, preventing the sealed bank from disappearing as the camera pitches toward zenith.
- Tightened ProceduralSnowField's fixed streaming anchor from the old 256-unit/50%-radius rule to 4% of snow radius capped at 24 world units. Maximum centre lag is now 12 world units, eliminating the directional far-edge snow dropout without increasing the authored particle count or handoff draw budget.
- Added current/root snow-family ownership as a backstop for distant snow/blizzard slab retirement during transient channel publication gaps, preventing the stale remote slab from reappearing as a single-pixel/fountain emitter.
- Preserved incoming distant snow fronts while local weather is genuinely clear, and left rain/fog/lightning distant-front ownership unchanged.
- Added `rave_snow_continuity_8198_test.lua`, with exact 8.1.97 negative control failing 8/12 checks as required.

# 8.1.97 — Full Player Settings Audit + RAVE Accessibility

- Audited every player-facing setting for registration, persistence, allowed values, runtime consumption, submenu placement, help text, and maximum-load compatibility.
- Removed the duplicate **WEATHER VISUALS** battle row. **BATTLE WEATHER** is now the single battle-presentation OFF/SUBTLE/FULL authority; **WEATHER RULES** remains the separate battle-mechanics control.
- Renamed **3D WEATHER DISTANCE** to **3D PRECIP DISTANCE** and clarified that it controls precipitation reach as a percentage of the live voxel render distance, while **EFFECT DISTANCE** is the broader expensive-detail/performance radius.
- Added **RAVE STROBE — OFF / REDUCED / FULL**. OFF removes full-rig blackout flashes while retaining moving lasers, illuminated fog, color and beat-reactive motion; REDUCED prevents a full blackout while keeping softer outer choreography; FULL preserves each song's authored strobe.
- Added **RAVE MUSIC — OFF / 50% / 75% / 100% / 125%** underneath **WEATHER VOLUME**. OFF truly stops the RAVE stream/decoder and returns native game-music ownership instead of leaving an inaudible stream running.
- Updated the RAVE soundtrack regression for the new dedicated music sub-control while preserving authoritative weather-id ownership.
- Final audited player-facing count: **79 distinct controls** with no duplicate keys or labels and exactly one submenu placement per control.

# 8.1.96 — Pause-Menu Weather Visibility + Animation Freeze

- Added **PAUSE MENU WEATHER** to the in-game WEATHER settings page: **ANIMATED** (default) or **FROZEN**.
- START/pause menus and their pause submenus now keep the live overworld eligible for Weather FX rendering, fixing classic 2D weather disappearing while the pause menu is open.
- FROZEN keeps the current weather visible but stops Weather FX presentation animation until the pause stack closes. 2D precipitation/fog/wind phases, 3D precipitation, voxel atmosphere/tornado presentation, and RAVE light-show motion all honor the frozen animation clock.
- Weather simulation, scheduling, transitions outside the presentation layer, and audio continue in real time while paused.
- Unknown non-pause UI remains fail-closed so Weather FX still cannot cover arbitrary full-screen menus.
- Added `pause_menu_weather_8196_test.lua` and updated settings/3D pipeline release gates for the new setting and animation-dt ownership.

# 8.1.95 — RAVE Illuminated Fog + Strobe Qualification

- Strengthened only the laser-hit optical response of bounded RAVE fog so real beam intersections visibly illuminate fog bodies in the 3D framebuffer.
- Retained the same bounded fog lattice and world-space intersection logic; non-hit fog is not falsely lit.
- Re-qualified the production per-song strobe as a hard fixture gate. Laser Floor at 160 BPM visibly runs 56 fixtures ON -> 0 OFF -> 56 ON return.
- Added `rave_fog_strobe_8195_test.lua`; focused regression passes 13/13.
- Fresh Battle Art 1.10.4 / Pokémon Yellow / LÖVE 11.5 framebuffer QA confirms illuminated fog draw submission and the strobe ON/OFF/return sequence.
- Maintained developer sweep: 107/107 programs PASS.

# 8.1.94 — RAVE Soundtrack + Per-Song BPM Light Shows

- Added eight original procedural electronic songs: two techno, two rave, two dubstep and two house.
- Added streamed Fisher-Yates shuffle playback with no immediate repeat, EOF advance, fades and native-music ownership cleanup.
- Synchronized the RAVE presentation clock to the active song's exact BPM and streamed audio playhead instead of a fixed global 128 BPM.
- Added eight distinct song-specific light-show profiles with separate laser movement, strobe density, palette, fog response and floor-pool behavior.
- Added arrangement cues for authored breakdown/accent bars so the rig follows musical structure as well as tempo.
- Preserved legacy 128-BPM RAVE timing as the audio-unavailable fallback only; weather/gameplay simulation remains independent.

# 8.1.93 — Battle Art 3D NPC Lightning Repair

- Fixed current Battle Art 3D NPC lightning integration by consuming its public `CharacterRenderers.afterActors` actor stream instead of depending only on raw entity state while Battle Art keeps `posed` local to `VoxelScene.render()`.
- The exact host-resolved actor position, support height, animation lift, facing and sprite now drive eligible NPC strike endpoints and the temporary strike reaction.
- Weather FX does not call `pose()` a second time, does not claim/replace Battle Art character rendering, and never mutates NPC gameplay state.
- When Battle Art's live actor bridge is active, raw actors not presented by the host are not appended as strike candidates. Older hosts retain the existing raw-coordinate fallback.
- CHARACTER STRIKES and STRIKE CHANCE semantics are unchanged (default ON / 10% per eligible 3D bolt); misses and no-candidate rolls still strike ordinary terrain.
- Added `npc_lightning_battle_art_8193_test.lua`: 8/8 PASS on 8.1.93; exact 8.1.92 negative control fails 6/8 checks. Existing NPC-lightning regression remains 43/43 PASS.

# 8.1.92 — Full-Render-Distance 3D Snow Coverage

- Fixed the 3D snow field being smaller than the voxel render distance when WEATHER FRONTS was ON. The old fronts-ON path still clamped snow reach to 750 world units, which exposed a dry field edge on longer render distances and made snow disappear/reappear as the player travelled.
- At **3D WEATHER DISTANCE = 100%** (default), falling 3D snow now reaches the exact live voxel render distance in both WEATHER FRONTS modes.
- 25% / 50% / 75% remain intentional weather-only reductions and now apply consistently to snow in either fronts mode.
- Fronts still control snow patchiness/density and quality still controls particle budgets; neither can silently reduce the 100% snow coverage radius.
- Procedural snow preflight now uses the same snow-specific live-distance radius as the main update path, preventing first-frame/proven-backend radius disagreement.
- Rain, hail, Battle Art water ownership, the 8.1.91 one-pixel snow fix, RAVE, clouds, gameplay and unrelated systems are unchanged.
- Added a dedicated 8.1.92 render-distance regression. Exact 8.1.91 fails 6 of its 8 checks; 8.1.92 passes 8/8. Maintained developer sweep: 102/102 programs PASS.

# 8.1.91 — 3D Snow + Battle Art Water Ownership Hotfix

- Fixed the remaining 3D snow one-pixel/fountain failure: once player-local snow is active, the finite distant snow/blizzard slab now retires completely instead of remaining partially visible at light/moderate intensities.
- Preserved genuinely distant snow fronts when local snow is absent; rain-front, fog and lightning ownership are unchanged.
- Updated `BATTLE_ART_VOXEL_FORK` water capability detection for current public Battle Art, which now exports `_trainSource`; that helper is no longer used to misclassify Battle Art as Voxel Nexus.
- Voxel Nexus is now identified by its Nexus-only `realisticWorld.WaterEngine.tideOffset` seam.
- Added explicit host-relief ownership transitions for Weather FX physical water. When Weather FX owns physical wave geometry, the host Water shader is invalidated on the transition after `WAVE_HEIGHT=0`, preventing already-compiled Battle Art wave relief from rendering as a second water surface.
- Added 8.1.91 regressions for light-snow exclusive ownership, current Battle Art capability shape, Nexus disambiguation, and compiled host-relief suppression.

# 8.1.90 — Feature-Aware Runtime + Full RAVE Atmosphere

- Added feature-aware presentation ownership: pure 2D no longer pays for unused 3D cloud/volumetric/surface work, and strict 3D releases unused flat-particle/NPC-lightning work. Individually enabled 3D cloud banks, celestial rendering, and enhanced water remain live over 2D precipitation.
- Rebuilt BLOCKY cloud presentation into connected stepped cloud masses instead of visible cube/tile grids.
- Removed the secondary instanced visible-snow path that could collapse into a narrow 3D snow fountain on some drivers; dense snow remains on the proven procedural GPU field and fallback snow uses explicit world-XYZ cards.
- Retires stale distant snow/blizzard slabs as soon as authoritative local snow is active, preventing duplicate perspective-compressed snow columns.
- Upgraded manual RAVE into a coordinated 128-BPM/16-beat light show: fan sweeps, opposing cross sweeps, rotating room sweeps, and drop/strobe sections.
- Added broad additive laser halos behind crisp world-space beam cores.
- Added bounded rolling 3D RAVE fog. Each fog body tests the live world-space laser centerlines and changes to the strongest intersecting laser color only for the duration of the hit.
- Added synchronized slow RAVE color motion to both volumetric and BLOCKY cloud banks.
- Added moving-head floor light pools at live laser target points and a phrase-linked master sky/atmospheric color wash so the entire RAVE state changes together.
- Added regressions for feature-aware gating, block-cloud coherence, snow-fountain ownership, and full RAVE show behavior.
- Maintained Lua wall: 88/88 programs PASS. Aggregate validator: 192/192 PASS.

# 8.1.88 — Weather-World Interaction + 2D/Options Repair

- Added bounded roof/eave runoff, retained canopy drips, material-aware precipitation impacts, travelling world-space gust fronts, post-rain shaft enhancement, and Environment SDK v5 vegetation/weather-load interoperability.
- Fixed all classic `2D OVERLAY` weather disappearing on voxel hosts by deferring forced 2D weather from intermediate `worldPresent` to the final-frame `present()` compositor.
- Fixed base OPTIONS WEATHER appearing inert until Mod Manager was opened by adding always-running ladder reconciliation independent of OPTIONS-row wrapper ordering.
- Fixed option-schema re-registration erasing live runtime mirrors while loader caches were stale.
- Fixed the custom Weather FX OPTIONS submenu not always updating the real core mod-loader caches when opened through a lightweight UI game facade.
- Added a dedicated negative-control regression for the 2D/options repair; the pre-fix candidate fails it.
- Maintained sweep: 92/92 programs PASS; aggregate validator 191/191 PASS.

# 8.1.87 — World-Space RAVE Lasers + 3D Battle Weather Continuity

- Fixed RAVE laser emitters being derived from the camera-filtered visible cloud list. Laser centerlines now come from a deterministic world/cloud lattice around the player/world anchor; camera heading/pitch only affects final ribbon facing/visibility.
- RAVE lasers now populate overhead, near, mid-distance, far-distance, and all horizontal quadrants instead of appearing only in a small camera-dependent patch.
- Fixed outdoor 3D weather disappearing on some world-backed battle transitions when the host temporarily reported `Scene.now.outdoor=false`. The 3D atmosphere now carries the last proven pre-battle outdoor/sky authority through the battle.
- True indoor/cave battles remain dry through the existing `Battle._startedIndoors` authority.
- Added executable regressions for camera-independent RAVE laser centerlines/coverage and for 3D RAIN_HEAVY persistence through the exact battle outdoor-gate failure mode.
- Preserves every 8.1.86 RAVE/manual-weather, cloud-style, settings, precipitation, battle, celestial, water, wind, tornado, lightning, audio, and performance contract.

# 8.1.86 — Manual RAVE Weather

- Added **RAVE**, a manual-only 3D weather selectable from both synchronized weather selectors.
- RAVE is `natural=false`, so AUTO, CYCLE, seasons, and regional fronts cannot schedule it.
- RAVE uses heavy-rain-class sealed cloud-bank occupancy without borrowing rain/snow/hail/sand/ash or lightning mechanics.
- Every cloud descriptor receives a deterministic rainbow hue; both volumetric and blocky cloud-bank styles pulse their colour/opacity on a shared 128-BPM visual beat.
- Added bounded world-space laser ribbons emitted from the live cloud descriptors. Lasers use multiple rainbow colours, sweep toward the world, depth-test against geometry, and strobe independently on/off around the shared beat.
- RAVE adds no music asset and no battle-weather mechanic; the party rhythm is visual presentation timing only.
- Preserves every 8.1.85 weather-distance, precipitation, cloud-style, settings, battle, celestial, water, wind, tornado, lightning, audio, and performance contract.

# 8.1.83 — Full Developer Sweep / Weather Ownership Repair

- Fixed 3D procedural snow fall stepping by moving visible snow animation to a monotonic presentation clock while preserving fall-speed and wind equations.
- Fixed fronts-OFF 3D hail, sand/dust and ash/black-ash being trapped in player-local columns: visual radius is now independent from the tiny GPU interaction/probe radius and uses rendered-world absolute-grid ownership.
- Fixed WEATHER OFF becoming sticky by reconciling new player menu authority into the engine weather ladder before WeatherState/runtime consumption.
- Fixed flat 2D battle weather leaking over world-backed 3D voxel battles; precipitation, grains, fog and lightning now share the same nonopaque-battle ownership rule while opaque/classic battles remain 2D-owned.
- Preserved battle-owned weather changes under 3D ownership by continuing BattleDraw easing and publishing battle channels/id into the 3D atmosphere.
- Fixed missing direct-look sun glare/god rays on hosts where `focus` is a player/world anchor rather than the camera look target. Optics now prefer true camera vectors or FirstPerson yaw/pitch and have a projection fallback.
- Added 8.1.83 release regression covering reversible OFF, grain visual coverage, snow presentation timing, world-backed battle ownership and executable sun-glare rendering.
- Modernized inherited static tests for the generalized rendered-world precipitation branch and glare diagnostics.

# 8.1.82 — Player Control Expansion

- Added LIGHTNING FREQUENCY, TORNADO DURATION, CLOUD DENSITY, NIGHT SKY BRIGHTNESS and WEATHER SCREEN EFFECTS.
- Expanded WET GROUND to DEFAULT/OFF/LOW/NORMAL/HIGH while preserving legacy `on` as NORMAL.
- Defaults preserve exact 8.1.81 behavior. No particle caps, weather distance, wind-driven water, tornado descent, assets or quality ceilings were reduced.

# 8.1.78 — Rendered-World Rain Coverage

- WEATHER FRONTS OFF rain is no longer represented by a player/focus-centred circular field. Validated procedural rain now fills the complete voxel render window from absolute world-grid cells.
- At 100% **3D WEATHER DISTANCE**, rain coverage is exactly the current live voxel render distance; 75/50/25% remain weather-only reductions and never alter voxel rendering.
- Absolute world-cell identity owns rain jitter, fall phase and personal drift, so moving the render window preserves rain already occupying overlapping world cells instead of translating/reseeding the storm.
- The rendered-world grid includes guard cells beyond every side of the active 2R × 2R window, preventing dry strips at map edges or after camera turns.
- Fronts-OFF rain population budgeting now uses the complete render-window area rather than πR², preserving density across the edges/corners of the voxel view.
- CPU fallback uses the same full square render-window coverage instead of radial spawning and recycles with a square-safe bound.
- WEATHER FRONTS ON keeps inherited regional/front-owned precipitation behavior.
- Preserves all 8.1.77 rain cadence/map-edge fixes and the 8.1.76 tapered translucent water-streak model.

# 8.1.77 — Map-Edge / Turn Rain Continuity

- CPU fallback rain now uses a fixed snapped world anchor and recycles against that anchor instead of the live player position.
- CPU rain no longer uses camera-forward/rear-hemisphere culling; GPU frustum/depth clipping is the only view-dependent visibility rule.
- Procedural rain phase uses a monotonic render clock so short map-streaming or turn-state update stalls cannot slow/freeze the field.
- CPU rain integration uses a bounded wall-delta catch-up through short host stalls.
- Procedural rain anchor cells are tightened (4% of weather radius, 24-unit cap, 4-unit minimum) so turning cannot expose a dry edge caused by anchor offset.
- Preserves 8.1.76 tapered water-streak appearance and ledge continuity fixes.

# 8.1.76 — Rain Ledge Continuity / Water-Streak Model

- Fixed 3D rain still pausing intermittently while walking with WEATHER FRONTS OFF. The draw pass no longer re-gates visible rain from a transient frame-local zero/clear bag after update() has already allocated the active stream.
- Fixed the reproducible ledge-hop pause: procedural rain no longer uses the player's current elevation as the lower phase boundary. A padded world bottom is frozen for the rain episode/map so hopping raised terrain cannot rephase the whole rain column at once.
- With WEATHER FRONTS OFF and no authored transition, explicit WEATHER selection/root Weather FX rain identity wins over transient frame-local CLEAR/zero pose bags. Explicit RAIN AMOUNT OFF and real authored transitions remain authoritative.
- Rebuilt the 3D rain streak model on both procedural and CPU fallback paths: substantially thinner geometry, longer motion streak, tapered silhouette, feathered ends, narrow specular core, lower opacity, and restrained blue-grey water tint. The old broad rectangular procedural rain mask is removed.
- Preserved 8.1.75 low-population procedural ownership, 8.1.74 fronts-OFF uniform coverage, 8.1.73 map-entry reprime/snow fountain fixes, 8.1.72 3D WEATHER DISTANCE, and 8.1.69 SNOW ACCUMULATION.

# 8.1.75 — Rain Walk Continuity / Low-Population World Ownership

- Fixed the remaining WEATHER FRONTS OFF rain start/stop while walking.
- Proven procedural world-space rain now owns the visible field at every nonzero fronts-OFF rain population, including sub-1,200-drop short-distance / low-budget cases that previously fell back to the legacy player-centred CPU visual stream.
- CPU rain is capped to <=96 interaction probes once the procedural backend is proven; it no longer becomes the low-population visual authority in fronts-OFF mode.
- Added a fronts-OFF stable-rain continuity latch for transient live-channel zeroes while the same authored rain weather remains active. Explicit RAIN AMOUNT OFF and authored transitions still stop/taper normally.
- Tightened procedural rain world-anchor cells for short/medium weather distances so the fixed field stays close to the configured weather-radius circle during walking and hands off between fixed anchors instead of exposing large dry sectors.
- Preserved fronts-ON low-population behavior and all 8.1.74/8.1.73/8.1.72 snow, hail, map-entry, distance and fountain fixes.

# 8.1.74 — Continuous Precipitation / Fronts-Off Uniform Field

- Fixed 3D rain starting and stopping as the player walks. WEATHER FRONTS OFF no longer lets player-position mesoscale shower-band samples scale rain/snow/hail intensity.
- Procedural rain, hail, and snow now force mesoscale patchiness to a full uniform field while WEATHER FRONTS is OFF, so the configured 3D weather radius remains continuously filled instead of containing invisible dry bands.
- WEATHER FRONTS ON keeps regional mesoscale banding, but active authored rain/snow/hail channels can no longer be pushed below the precipitation allocation threshold solely by mesoscale thinning.
- Preserves 8.1.73 fixed world anchors, map-entry reprime, full-distance SnowPack accumulation, first-frame snow/blizzard fountain protection, and the 8.1.72 3D WEATHER DISTANCE control.

# 8.1.73 — World-Anchored Precipitation / Map-Entry Reprime

- Fixed 3D rain translating with the player. Procedural rain/hail now use fixed world-cell anchors with a smooth identity handoff instead of rebuilding around the live player every step.
- Restored procedural rain proportions and ballistic motion closer to the proven CPU rain path so 3D rain reads as longer, depth-scaled world-space streaks instead of tiny camera-following particles.
- SnowPack aggregate deposition now samples across the full effective **3D WEATHER DISTANCE** radius, so snow accumulation no longer stays in the old ~108-unit circle while visible snowfall extends farther.
- Added pre-update procedural precipitation preflight. Snow/blizzard can prove and enter the distributed procedural path on the first visible frame instead of briefly exposing a large legacy overhead instance pool that could collapse into a fountain/tight circle on affected hosts.
- WEATHER FRONTS OFF now hard-gates stale distant-front precipitation renderers, removing another possible duplicate snow/blizzard plume owner.
- Map changes immediately re-prime and reanchor rain, snow/blizzard, and hail from the live gameplay player position; weather no longer waits for the player to walk before reappearing.
- Preserves the 8.1.72 3D WEATHER DISTANCE choices and fronts-OFF-only distance rule, 8.1.69 SNOW ACCUMULATION toggle, and approved snow-bank height profile.

# 8.1.72 — 3D Weather Render Distance

- Added player-facing **3D WEATHER DISTANCE** under **PRECIPITATION** with 25%, 50%, 75%, and 100% choices.
- 100% is the current voxel render distance when WEATHER FRONTS is OFF. Lower values only shorten Weather FX precipitation; they never change the voxel/world render distance and never extend weather past it.
- Rain, snow, and hail consume the reduced distance immediately in the live WorldPrecip frame.
- Fixed-budget grain families scale their visual population with covered area when the distance is reduced, preventing hail/sand/ash/debris from becoming artificially denser just because the field is smaller.
- WEATHER FRONTS ON keeps the inherited regional/front-owned precipitation reach.
- Preserves 8.1.71 exact-distance behavior at the default 100%, 8.1.70 snow-fountain/hail-tube fail-open protection, and 8.1.69 SNOW ACCUMULATION ON/OFF.

# 8.1.71 — Fronts-Off Exact Voxel Render Distance

- WEATHER FRONTS OFF now makes **rain, snow, and hail use the live voxel renderer far distance exactly** as their 3D field radius.
- Removed Weather FX's old 750-world-unit ceiling and 1.15× overlap multiplier from the fronts-OFF fallback path only.
- The current `Voxel3D.far` / camera far value is consumed in the same update frame, so changing voxel render distance immediately changes precipitation reach.
- WEATHER FRONTS ON is unchanged: regional/front precipitation retains its inherited quality/front radius budgets and handoff behavior.
- Preserves 8.1.70 procedural seed-collapse protection and 8.1.69 snow accumulation toggle behavior.

# 8.1.70 — Fronts-Off World Snow/Hail / Procedural Seed Validation

- Fixed WEATHER FRONTS OFF precipitation coverage so the fallback snow/rain/hail field spans the full rendered world instead of shrinking to a small player-local disk.
- Fixed hail CPU fallback coverage to use the same far-radius contract as the rest of the fronts-off precipitation field.
- Added one-time procedural instancing self-validation for snow and precipitation shaders; if a host collapses all instanced particles into one seed/tube/sky-plume, Weather FX now fails open to the proven full CPU renderer instead of showing a vertical shower column.
- Corrected procedural wind wiring so snow uses snow wind and hail/sand/ash use grain wind.
- Preserved the 8.1.69 SNOW ACCUMULATION menu toggle and all approved 8.1.68 snow-bank height/shape behavior.

# 8.1.69 — Snow Accumulation Toggle

- Added player-facing **SNOW ACCUMULATION** ON/OFF under PRECIPITATION.
- OFF clears existing Weather FX snow banks/footprints immediately and blocks new ground accumulation without disabling falling snow or snow weather.
- ON resumes accumulation from a clean field with the inherited gradual startup ramp.
- Snow-bank heights remain exactly unchanged from 8.1.68 / approved 8.1.67 values.

## 8.1.68

- Removed the old 4-pixel 9×9 player-local aggregate snow lattice that produced visible accumulation lines.
- Added a 45-second accumulation startup ramp and broad golden-angle support sampling out to 112 world units.
- Added true same-surface SnowPack coalescing so overlapping deposits merge into wider mass-preserving banks instead of stacked blobs.
- Flattened mature bank geometry with a broad interior and soft perimeter slope.
- Preserved persistent physical bank mass for the entire active snow-family weather, including while the player walks through it.
- Preserved the exact 8.1.67 accumulation-height profile; 8.1.68 changes only distribution, persistence and bank merging.
- Reduced mature aggregate exact-support work to an 18 samples/second maximum and bounded bank clipping/coalescing neighborhoods.

## 8.1.67

- Fixed live 3D snow using camera/focus Y as a fallback floor; SnowPack now follows the player's actual voxel support.
- Fixed authored raised ledges being flattened or starved by stale/mixed-cell SnowPack support state; real ledges retain independent repaint coverage without detached caps.
- Fixed 2D Gale tornado opportunity timing: NORMAL is 90 seconds / 1.5 minutes and keeps the independent 10% NORMAL carry roll.
- Added player-facing TORNADO FREQUENCY with RARE 180s / NORMAL 90s / OFTEN 60s / EXTREME 30s opportunity spacing.
- Fixed screen-space 2D sun/moon projection following the camera by projecting through the active voxel camera basis.
- Added independent CELESTIAL RENDERING: MATCH WEATHER / 2D SKY / 3D WORLD, including 2D weather + 3D world-space celestial support.
- Added exact 8.1.66 negative controls and real Gen1Recomp/Voxel Nexus framebuffer qualification for the snow/ledge repair.

## 8.1.65

- Fixed 3D Gale tornadoes freezing when the player moved more than one connected outdoor map away.
- Added persistent map-local funnel coordinates and authored outdoor connection traversal while off-screen.
- Remote tornadoes keep aging/moving but submit no invisible Tornado3D geometry.
- The same entity re-enters the current/neighbor render set without respawn or lifecycle reset.
- Added positive regressions plus exact-8.1.64 negative controls for remote roaming and render culling.

## 8.1.64

- Complete player/settings/visual/performance/system audit.
- Restored bounded exact-support live SnowPack banks and real player footprints.
- Preserved GPU/procedural snow ownership and strict interaction budgets.
- Requalified 29 weather types in 2D/3D and major special events.

# Weather FX 8.1.63 — Tornado Pickup Ownership / Committed Seeker

## What is fixed

- **2D remains screen-space only.** No 3D/world-space tornado is created in 2D presentation. When the configured pickup chance succeeds, controls lock before the funnel approaches, the funnel sweeps left-to-right, carries the player through blackout to a different proven-safe visited map, sweeps the player into the destination, then releases controls.
- **3D walk-in pickup is physical.** Walking into the visible footprint of an ordinary mature roaming funnel triggers suction/pickup independently of the 10% seeker roll.
- **3D seeker is now committed.** The NORMAL 10% roll creates one seeker at the normal 150–250px spawn distance. It homes toward the live player and static scenery can no longer kick it sideways forever. Ordinary non-seeker tornadoes retain scenery deflection.
- **Native control ownership is complete.** Weather FX asserts `player.inputLocked` for the full 2D sweep and 3D pickup/carry/landing and also guards Gen1Recomp's overworld input seam, preventing directional input, Voxel Nexus FreeMove, A, or START from being accepted during carry—including the frame after `setMap` reconstructs/reset player state.
- **Pickup matches the visible funnel.** Both walk-in contact and committed seeker capture use a minimum 30px physical footprint instead of an invisible 13–14px centre bullseye.

## Real-runtime qualification

Using preserved Gen1Recomp 0.2.53 / LÖVE 11.5, the preserved user-provided Pokémon Yellow input, and exact Voxel Nexus 2.0.16:

- **2D:** zero 3D tornado objects; `approach → sweepout → blackout → sweepin → exit`; Pallet Town → Viridian City; real UP + START attempts rejected during source and destination carry; controls restored after drop.
- **3D walk-in:** ordinary non-seeker at 32px; real held UP moved the player into the footprint (`py 224 → 222`); pickup began with `player touched active tornado / suction pickup`; visible lift increased `2.32 → 5.49`; movement + START rejected; Pallet Town → Viridian City; controls restored after landing.
- **3D seeker:** NORMAL pickup chance verified as 0.10; seeker spawned at exactly 150px; with the player stationary it closed `150 → 0` in 484 logic observations, began pickup by itself, visible lift increased `2.00 → 3.88`, movement + START were rejected, and Route 1 → Viridian City completed before landing/unlock.

The permanent 8.1.63 regression deliberately marks the seeker's entire approach corridor as solid scenery. Exact 8.1.62 fails that corrected pickup-semantics test (11 failures); 8.1.63 passes 20/20.

# Weather FX 8.1.62 — Tornado Walk-In Contact

- Fixed the remaining real-player 3D tornado contact defect: walking into a roaming mature funnel now reliably starts the existing safe relocation sequence.
- Gameplay collision reads the live overworld player before the voxel render snapshot, so a copied/stale renderer pose cannot make the tornado miss the player.
- Contact matches the visible ground circulation (debris/waterspout footprint + player body) instead of requiring the player anchor to enter the old 14px core.
- Swept relative-motion contact prevents fast/free-move traversal from tunneling through a tornado between update samples.
- The 10% CARRY CHANCE still controls seeker/hunting tornadoes; deliberate physical contact with any mature active 3D funnel is hazardous independent of that random roll.
- 8.1.61's verified live Gen1/Gen2 map-transfer authority, visited-map safety, 2D tornado relocation, Surf safety, persistence, and unrelated weather systems are preserved.

# Weather FX 8.1.61 — Tornado Real Map Transfer

- fixes the original shared carry defect that let 2D and 3D tornado sequences run without making the destination map become the live overworld;
- uses the real live Gen1 `setMap` / Gen2 `warpToMapId` transfer primitive first and requires a destination-map postcondition before synchronous success;
- retains public/private warp APIs only as compatibility fallbacks for hosts without a direct live transfer primitive;
- replaces the incorrect assumption that Gen1Recomp `save.visited` is complete map history with Weather FX's own persisted validated outdoor landing history, merged with engine visit flags for compatibility;
- preserves escape-safe landing validation, Surf restrictions, current-map exclusion, movement lock, blackout/arrival choreography and all 8.1.60 NPC-lightning behavior;
- adds a hostile no-op-warp regression proving both 2D and 3D still change maps and that non-fly outdoor visits remain eligible.

See `RELEASE-NOTES-8.1.61.md`.

# Weather FX 8.1.60 — 2D NPC Lightning / Visible Strike Smoke

- lets normal scheduled 2D lightning independently redirect onto a real visible outdoor NPC using the existing CHARACTER STRIKES / STRIKE CHANCE authority;
- aims at the live current NPC sprite's head/upper body and respects the real letterboxed 160×144 playfield;
- excludes the player, item balls, boulders, fossils and off-screen entities; a missed roll leaves ordinary terrain lightning unchanged;
- gives struck 2D NPCs the existing presentation-only cartoon electrocution treatment: white/black flash, skeleton silhouette, charred state, bright eyes, then automatic restoration;
- adds large high-contrast 2D head smoke after the initial electrical flash and keeps it emitting through the charred state;
- increases 3D post-strike smoke from a barely visible sub-pixel smudge to six bounded dual-layer world-space puffs, still depth-tested and anchored above the NPC;
- keeps the existing default character-strike rule at 10% and reaction duration at 3 seconds;
- does not mutate NPC movement, collision, dialogue, scripts, save state or authored sprite assets.

See `RELEASE-NOTES-8.1.60.md`.

# Weather FX 8.1.59 — Snow Point-Plume Repair

- Fixed the 3D snow "one-pixel fountain" / narrow vertical plume reported in live Voxel Nexus gameplay.
- The plume was duplicate presentation: a perspective-compressed distant StormCell snow/blizzard slab remained visible while the broad player-local WorldPrecip field was already active.
- Added a smooth snow-only visual-ownership handoff: distant snow remains intact while genuinely remote, fades as local snowfall becomes visible, and reaches zero once local snow owns the view.
- Preserved exact local snow/blizzard particle populations, fixed-world anchors, motion, collision-probe virtualization and quality ceilings.
- Rain-front precipitation, fog, cloud banks, lightning and audio are unchanged.
- Added `DistantFrontPrecip` to Weather FX root-owned modules in the shared multi-host bridge, preventing failed host lookups and avoidable CPU front-particle fallback.
- Added executable 8.1.59 regression and negative-control coverage for the point-plume failure.

See `RELEASE-NOTES-8.1.59.md`.

# Weather FX 8.1.58 — Tornado Relocation Completion / Waterspout Contact

- completes the 2D GALE tornado sequence with source-camera lock, real-player sweep-off, destination-confirmed blackout, left-side sweep-in, drop, then tornado exit;
- removes the old four-visited-map availability gate; one other visited destination is sufficient when it independently passes the existing escape-safe proof;
- derives safe inward landing candidates from real outdoor map connections when Weather FX has not already remembered a cell and no authored Fly cell is available;
- adds visible 3D departure and destination-arrival stages around the real cross-map warp;
- makes every sufficiently formed 3D funnel a direct-contact relocation hazard while preserving the separate random seeker/hunting chance;
- uses the public warp completion callback plus destination-map proof before arrival is shown;
- makes live map water tiles authoritative for waterspout conversion;
- adds explicit 3D rotating water-contact annuli, spray collar and blue-white ingested droplets, suppressing the land dirt skirt over water;
- adds matching 2D water-twister spray rings/droplets during relocation;
- adds deterministic relocation/choreography/waterspout regressions and updates the maintained 3D tornado regression for the new depart/arrival stages.

See `RELEASE-NOTES-8.1.58.md`.

# Weather FX 8.1.57 — 2D Gale Relocation Tornado

- adds a true 2D tornado carry event during authored GALE;
- 2D tornadoes are relocation-only and never spawn as ambient/roaming scenery;
- carry chance and a valid previously visited destination are resolved before any 2D funnel becomes visible;
- tornado enters from the left, crosses the screen, engulfs the player near centre, relocates through the existing guarded visited-map path, and exits off the right on the destination map;
- player movement is locked for the short 2D carry sequence;
- STRONG WINDS/sand/dust cannot spawn the 2D tornado;
- CARRY CHANCE OFF or no safe visited destination means no 2D tornado is shown;
- centralizes Funnel.update under Tornado.update so the 2D animation advances exactly once per frame;
- preserves the full 3D Gale tornado system unchanged.

See `RELEASE-NOTES-8.1.57.md`.

# Weather FX 8.1.56 — Seamless Battle Precipitation Handoff

- fixes the snow/rain burst-stop-restart sequence when entering battle;
- removes the old 1-second cached battle check from WorldPrecip;
- suspends overworld precipitation before battle camera/focus re-anchoring can shift particle pools;
- suppresses the flat overworld precipitation layer during battle-opening transition frames;
- primes BattleDraw from finalized `battle.field.weather`, so inherited weather is already at the correct level on the first battle frame;
- preserves normal eased activation for weather created later by moves/abilities;
- preserves 8.1.55 snow density/motion and 8.1.54 GPU precipitation virtualization unchanged.

See `RELEASE-NOTES-8.1.56.md`.

# Weather FX 8.1.55 — Smooth World-Anchored Snow Motion

- fixes visible snow/blizzard fall stutter after 8.1.54 full-visual GPU virtualization;
- gives procedural snow a dedicated monotonic presentation clock so visible fall/tumble is not exposed to stepped/repeated simulation time;
- removes the old 64-unit player-following sliding anchor that made snow move with the player and snap back overhead;
- streams snow between immutable 256-unit world anchors, transferring the same authored instance population instead of translating the whole field;
- preserves the exact 8.1.54 snow/blizzard particle targets and full-GPU virtualization architecture;
- keeps snow ground collision/settling/banks/footprints disabled as requested.

See `RELEASE-NOTES-8.1.55.md` and `PERFORMANCE-AUDIT-8.1.55.md`.

# Weather FX 8.1.54 — Full-Visual Precipitation Virtualization / Snow Collision Suspension

- extends the proven procedural GPU precipitation fields from far-only ownership to the complete visual population on capable drivers;
- preserves all authored MAX counts: rain 12,000 / snow 100,000 / blizzard 200,000 / hail 45,000 / sand 43,200 / debris 3,600 / ash 10,800;
- caps CPU rain and snow interaction state at 96 probes each after GPU proof, while hail/sand/ash can run with zero CPU visual cards;
- keeps debris/leaves fully physical and preserves the complete CPU fallback until a real GPU instanced draw is proven;
- compacts retired high-water CPU particle pools after handoff so dense prior weather does not remain resident in RAM;
- temporarily disables broken snow ground collision/settling/banks/footprints while keeping falling snow fully visible;
- preserves 8.1.53 cloud/sun localization and all earlier storm-front, audio, water, celestial and settings behavior.

See `RELEASE-NOTES-8.1.54.md` and `PERFORMANCE-AUDIT-8.1.54.md`.

# Weather FX 8.1.53 — Spatial Cloud-Sun Terrain Lighting

- separates player-local cloud transmission from map-wide direct sunlight so one hole over the player cannot brighten the entire rendered world;
- samples regional cloud coverage from a bounded 3x3 world-space footprint across the rendered weather corridor;
- keeps local cloud transmission authoritative for sun/moon disc visibility, stars/deep sky and god-ray occlusion;
- projects rotated four-lobe terrain shadows from the same macro cloud bodies used by CinematicAtmos cloud occlusion, so covered terrain remains shaded while real openings stay bright;
- keeps the cloud-light pass bounded to at most 18 visible clouds / 72 terrain lobes with no per-pixel shadow map or cloud ray march;
- preserves all 8.1.52 storm-front, audio, map-persistence and weather-authority fixes plus 8.1.51's zero-upload precipitation performance contract.

See `RELEASE-NOTES-8.1.53.md`.

# Weather FX 8.1.52 — Independent World-Space Storm Fronts / Physical Audio & Cloud Continuity

- makes each StormCell an independent world-space entity: one spawn-time player snapshot, then constant heading/speed with no player-following steering;
- fixes camera-driven weather motion by preferring authoritative Scene/player coordinates over Voxel3D camera focus;
- updates the tiny distant-front descriptor observer every frame, eliminating the old ~0.18 s visible movement stepping;
- makes front rain audio full throughout the physical storm footprint and smoothly distance-attenuated only after the player exits;
- anchors front cloud banks to the physical leading edge and replaces lifecycle row/column swaps with stable continuous formation/parting;
- drives finite-front local sky occupancy through a continuous persistent-cloud gate so storm clouds form/part progressively instead of teleport-filling the sky;
- moves both distant precipitation render paths to a monotonic Weather FX clock, preventing apparent upward/reversed rain;
- caps automatic indoor weather attenuation at 60% so at least 40% of the distance-adjusted outdoor weather bed remains audible, with matching minimum retained high-frequency energy;
- keeps CYCLE weather and storm entities persistent across map transitions instead of rerolling or deleting them at map seams;
- gives WEATHER FRONTS exclusive authority over CYCLE while fronts are enabled, freezing the CYCLE timer until fronts are disabled;
- makes named WEATHER choices automatically disable fronts and remain authoritative until the player changes weather mode;
- preserves 8.1.51's 9,000-particle MAX front budget, zero-upload instancing path, 62% handoff, CPU fallback and all 68 settings.

See `RELEASE-NOTES-8.1.52.md`.

# Weather FX 8.1.51 — Zero-Upload Front Precipitation / Max-Settings Performance

- moves 8.1.50 remote rain/snow/blizzard particle synthesis from per-frame CPU mesh staging to shared-seed hardware instancing on supported hosts;
- preserves the exact 9,000 MAX front budget, 62% handoff, particle morphology/distribution and exact CPU fallback;
- uses an indexed four-vertex instance quad and reuses all steady-frame option/uniform scratch records;
- validates all 68 player settings simultaneously at their highest-load values without AUTO trimming or authored quality reduction.

See `RELEASE-NOTES-8.1.51.md` and `PERFORMANCE-AUDIT-8.1.51.md`.

# Weather FX 8.1.50 — Seamless 3D Front Precipitation

- Replaced distant rain/snow/blizzard hydrometeor cards with bounded discrete world-space 3D precipitation inside the real moving StormCell slab.
- Matched remote rain/snow particle scale families to local WorldPrecip morphology.
- Extended remote/local precipitation overlap to 62% of physical front penetration so local easing can establish before remote precipitation disappears.
- Preserved stable deterministic remote particle identities through the handoff; opacity/density changes without a particle-field teleport or morphology swap.
- Real Gen1Recomp + Pokémon Yellow + Voxel Nexus controlled approach runs passed for both rain and snow at natural physical front speed.
- Added `front_precip_continuity_8150_test.lua`; negative control against exact 8.1.49 fails 6/9 as expected, current 8.1.50 passes 9/9.

See `RELEASE-NOTES-8.1.50.md` and `FRONT-PRECIP-CONTINUITY-AUDIT-8.1.50.md`.

# Weather FX 8.1.49 — Professional Player Settings Audit

- reorganizes all 68 player settings into 11 shallow, task-based categories with no submenu-inside-submenu chain;
- replaces player-facing developer shorthand and ambiguous labels with plain language;
- hides the internal `config` sentinel behind the player-facing word **DEFAULT** without breaking existing saved values or config-file defaults;
- fixes the stale Legendary Events description so Gen 2-capable games are described correctly;
- publishes every setting/group description through `help`, `description`, and `desc` so compatible UI skins show the real explanation instead of generic fallback copy;
- validates every selectable value through the real menu persistence path and visually audits every player row in Gen1Recomp;
- preserves all non-settings runtime systems and assets from 8.1.48.

See `RELEASE-NOTES-8.1.49.md` and `PLAYER-SETTINGS-AUDIT-8.1.49.md`.

# Weather FX 8.1.48 — EngineRuntime Compile Repair

- fixes the 8.1.47 Mod Manager load failure caused by one missing Lua comment prefix in `lib/EngineRuntime.lua`;
- changes no behavioral code beyond that syntax repair;
- preserves every 8.1.47 zero-quality-loss pruning and all 8.1.46 graphics/settings/water/constellation behavior.

See `RELEASE-NOTES-8.1.48.md`.

# Weather FX 8.1.47 — Flat-Voxel Zero-Quality-Loss Runtime Pruning

- removes four SDK/debug-only advisory passes from continuous gameplay scheduling while preserving their public APIs on demand;
- replaces the unused resident 49-cell LightProbeGrid with the exact same analytic probe formula;
- preserves exact renderer-facing volumetric weather aggregates while keeping the 75 detailed cells virtual until explicitly requested;
- caches static flat-world building/tree/water footprint profiles so WindFlow/Hydrology stop rescanning the same 3x3/5x5 neighbourhoods;
- skips AUTO-only predictive/router bookkeeping under fixed manual quality;
- changes no authored visual quality, particles, textures, water, cloud/front, celestial, constellation, aurora, snow/leaf, audio or gameplay settings.

See `RELEASE-NOTES-8.1.47.md`.

# Weather FX 8.1.46 — Seamless Water + Adaptive Low-End Performance + Correct Constellation Dimming

- replaces 8.1.45's visually mismatched ordinary-scene far VOID water with Voxel Nexus' matching SKY-only Water shader while retaining zero far-ocean `beginWater`/depth-frame capture/FULL SSR transaction;
- keeps the 96px near VOID handoff and authored water FULL reflective and preserves exclusive Nexus tide ownership plus public Battle Art ownership;
- upgrades QUALITY PRESET to AUTO/MAX/HIGH/MEDIUM/LOW/POTATO whole-mod profiles covering particles, world precipitation/radius, clouds, generated texture resolution, water reflections, aurora tessellation, celestial disc layers, Weather FX shadow precision, snowpack budgets and background simulation cadence;
- adds AUTO PERFORMANCE policy, 60/50/40/30 FPS target, TEXTURE DETAIL, WATER REFLECTIONS, EFFECT DISTANCE and SIMULATION DETAIL controls in a dedicated PERFORMANCE submenu, all defaulting to FOLLOW QUALITY where applicable;
- keeps manual quality tiers exact and makes AUTO adapt only Weather FX workload with sustained-pressure hysteresis and slow recovery;
- removes fake town-centre/corner constellation light-pollution emitters and uses real voxel building/roof footprints where available, so constellations brighten monotonically as the player moves away from buildings;
- preserves all 25 constellation subjects / 8,507 traced stars and the exact equal 8.1.43 unobstructed maximum brightness contract.

See `RELEASE-NOTES-8.1.46.md`.

# Weather FX 8.1.45 — Voxel Nexus Exclusive Water + VOID Performance

- fixes Voxel Nexus curved-water double-height bleed by neutralizing its additive `WaterEngine.tideOffset` only while Weather FX owns the replacement, then restoring the exact native function;
- keeps the curved depth prepass and reflective pass on the same Weather FX tide datum, removing the lower old-water surface that could show through;
- removes the far synthetic 32K VOID ocean from a second Voxel Nexus FULL reflection/depth transaction and draws its already-deformed physical mesh once through the scene shader;
- keeps the exact 96px VOID handoff and all authored water on the full reflective Nexus path;
- preserves public Battle Art behavior and reflective fallback for other hosts/failures.

See `RELEASE-NOTES-8.1.45.md`.

---

# Weather FX 8.1.44 — Public Battle Art Exclusive Water Ownership

- distinguishes upstream/public Battle Art 1.10.x from Voxel Nexus by actual Water capabilities despite their shared `BATTLE_ART_VOXEL_FORK` id;
- recognizes public Battle Art's structured `WAVE_TRAINS`/`WAVE_SWELL`/`WAVE_BEND` + `_waveTime` contract even though it lacks Voxel Nexus' `_trainSource` export;
- enables Weather FX tessellated physical water on public Battle Art and sets native `Water.WAVE_HEIGHT` to zero after successful ownership, removing the second geometric relief surface;
- preserves the host reflection/depth pass, 8.1.40 WorldUnderlay suppression, ORIGINAL/fail-open behavior, authored water safety and every later weather/celestial feature.

See `RELEASE-NOTES-8.1.44.md`.

---

# Weather FX 8.1.43 — Exact Constellation Peak Brightness

- audits all 25 traced constellations / 8,507 traced stars rather than applying another global brightness bump;
- removes the 8.1.25 density-energy gain spread that left dense constellations visibly dimmer at maximum brightness;
- locks every constellation to exact 1.0 subject gain while preserving the approved .96/.73 landmark/trace alpha hierarchy;
- minimally luminance-normalizes each constellation tint to the same Rec.709 display-luma target, preserving distinct hues while equalizing perceived peak brightness;
- preserves building/cloud dimming, depth occlusion, twinkle, geometry, anchors and all 8.1.42 aurora/snowstorm behavior.

See `RELEASE-NOTES-8.1.43.md` and `CONSTELLATION-BRIGHTNESS-AUDIT-8.1.43.csv`.

---

# Weather FX 8.1.42 — Winter Snowstorms + Research-Grounded Aurora

- adds a research-grounded winter aurora system built from thin layered world-vault curtains rather than a flat green overlay;
- uses altitude-structured green / purple-blue / red emission, folded/rayed morphology, slow coherent motion and strong-event overhead corona geometry;
- strongly weights natural aurora toward winter while giving every spring/summer/autumn night an independent deterministic 5% aurora chance;
- makes clouds physically occlude aurora and lets moon/building light reduce apparent contrast;
- upgrades distant BLIZZARD / THUNDERSNOW fronts to dedicated wind-driven multi-band snow walls with ground blowing-snow veil instead of recoloured rain curtains;
- preserves the 8.1.41 world-scale reachability/interception engine and all 8.1.40 water ownership behavior.

See `RELEASE-NOTES-8.1.42.md`.

---

# Weather FX 8.1.41 — Reachable World-Scale Storm Fronts

- removes the old final-320-unit approach fade that caused storm fronts to dissolve as the player got close;
- adds cell, regional, broad and synoptic front-size classes with multi-map cross-front footprints;
- slows world translation substantially and makes larger weather systems move more slowly than compact cells;
- guarantees useful leading-edge lifetime and adds bounded connected-world interception steering so fronts can actually reach travelling players without teleporting;
- lets players physically intercept an incoming front sooner by walking toward it;
- anchors distant 3D banks on the physical leading edge and scales shared cloud-bank coverage from true front width instead of the old small visual cap;
- preserves the integrated cloud-bank handoff, cross-map continuity, 8.1.40 exclusive VOID-water ownership and all prior gameplay safety.

See `RELEASE-NOTES-8.1.41.md`.

---

# Weather FX 8.1.40 — Exclusive Void-Water Handoff

- closes the last Voxel Nexus/Battle-Art double-water path by owning the separate `WorldUnderlay.draw()` outer fill when Weather FX successfully owns `VOID FILL = WATER`;
- preflights the physical VOID ocean before suppressing the host underlay, preserving fail-open behavior if Weather FX cannot prepare;
- preserves `WorldUnderlay.drawFootprints()` safety floors beneath loaded maps so terrain holes do not reveal ocean through authored land;
- reuses the same prepared Weather FX water rows in the later reflective `VoxelScene.drawWater` seam rather than preparing a second copy;
- keeps `WATER STYLE = ORIGINAL`, non-water VOID modes, authored ponds, waves, reflections, ice, Surf/collision safety and all 8.1.39 multi-host compatibility unchanged.

See `RELEASE-NOTES-8.1.40.md`.

---

# Weather FX 8.1.39 — Universal Voxel Void-Water Ownership

- Generalizes `VOID FILL = WATER` from the Voxel Nexus-specific outer seam to the shared voxel-host bridge.
- Supports Battle Art / Voxel Nexus, Dramatic Shape, Dramaless Shape, Potato Voxel aliases and Stadium2/Gen2 overworld through one capability record.
- Uses call-time `Map.isOutdoor()` so Gen2 ROUTE/TOWN maps are eligible without a Gen1 `OVERWORLD` tileset.
- Probes optional `WorldUnderlay.RANGE` when available; otherwise uses the bounded universal 32768-unit physical horizon.
- Preserves each host's own `drawWater` reflection/depth function and variadic arguments when present.
- Adds a depth-tested synthetic-VOID-only fallback for compatible hosts/frames without `drawWater`.
- Preserves WATER STYLE ORIGINAL fail-open behavior and all 8.1.38 living-pond/fish/gameplay-safety behavior.

See `RELEASE-NOTES-8.1.39.md`.

# Weather FX 8.1.38 — Living Ponds / Complete Void Ocean

- authored POND-class connected water now uses a translucent reflective 46–54% surface pass with a shallow procedural pond bed;
- adds 2–6 deterministic tiny 3D fish per authored pond, capped at 24 whole fish, cell-confined and suppressed as pond ice closes;
- bypasses only the host's opaque curved-water prepass for the specialized pond path, with immediate fail-open to ordinary host water;
- extends `VOID FILL = WATER` ownership beyond the existing exact 96px apron across the current 32768-unit Voxel Nexus WorldUnderlay radius;
- outer void water shares the same physical tide/wave state, leaves holes for loaded maps, and remains strictly presentation-only;
- preserves `WATER STYLE = ORIGINAL`, Surf/collision/progression safety, all broad-water rendering and all 8.1.37 storm-cloud/weather/celestial behavior.

See `RELEASE-NOTES-8.1.38.md`.

---

# Weather FX 8.1.37 — Integrated Storm Cloud Bank

- Distant StormCell cloud fronts now join the ordinary live cloud-bank descriptor field instead of using a separate dark tessellated-ellipsoid renderer.
- Front cloud centers use the exact bank deck-height equation and CLOUD HEIGHT scaling; the live local deck becomes authoritative during handoff.
- Mature fronts gain staggered horizontal X/Z thickness and dense overlapping ordinary cloud formations instead of vertically stacked black rounded bodies.
- Distant precipitation/fog/lightning remains separate, but its curtain/bolt origin now uses the same front deck altitude as the integrated clouds.
- 8.1.36 world-front continuity, remote lightning/true-distance thunder, seasonal climatology, celestial continuity, water/ice ownership and zero-quality-loss performance work are preserved.

See `RELEASE-NOTES-8.1.37.md`.

---

# Weather FX 8.1.36 — World Front Continuity / Zero-Quality-Loss Performance

- persistent cloud-first distant weather fronts with continuous local handoff and remote lightning/thunder;
- true tessellated 3D storm/anvil volumes instead of flat-looking front cards;
- seasonal weather hard gates/biases plus naturally reachable celestial-event qualification;
- connected-world building-light continuity for stars and constellations;
- complete Weather FX ownership of host 8x8 water fragments and suppression of duplicate host water rendering;
- preserved seasonal freeze/thaw and load-bearing authored ice;
- fused one-pass physical wave sampling and low-allocation persistent foam construction with no quality/population reduction;
- defensive water safety only; no claim to fix Gen1Recomp's separate out-of-bounds issue.

# Weather FX 8.1.35 — Persistent Whitewater

- replaces fixed-point on/off whitecap quads with deterministic persistent crest-following foam tracks;
- makes foam grow and collapse smoothly and permits analytic lifetime resets only at effectively zero visible size, eliminating the apparent teleport jump;
- replaces square open-water patches with tapered, slightly crooked five-section foam ribbons;
- keeps raised curling lips attached to the same moving whitecap identity;
- changes river whitewater into downstream-moving tapered streaks with invisible lifecycle resets;
- removes the time-bucket random shoreline-break reroll and uses stable coastline identities with smooth pulse cycles;
- preserves 8.1.34 void-water ownership, WATER STYLE handoff, 3D wave relief, reflections, Surf bob, tides, rain ripples, progressive ice and gameplay safety.

# Weather FX 8.1.34 — Void Water Unification

- hooks Gen1Recomp's live `VOID FILL = WATER` authority and replaces the voxel host's flat synthetic border-water apron with Weather FX physical water;
- reproduces Voxel Realism's exact three-block / 96px current-map apron and strict connected-neighbour body masking;
- routes void water through the same tessellated 3D sea waves, crest/trough motion, reflections, whitecaps, curling lips and weather-driven sea state as authored water;
- keeps synthetic void water presentation-only: no cartridge `bodyByCell`, collision, Surf authority, freezing, load-bearing ice, SnowPack or progression effects;
- makes live VOID FILL WATER/TREES/BLACK changes rebuild water topology immediately without requiring a map change;
- extends the existing `WATER STYLE = WEATHER FX / ORIGINAL` handoff to void water, so ORIGINAL restores the host's untouched flat void-water draw and WEATHER FX reclaims it instantly;
- preserves the full 8.1.33 Professional Physical Water implementation and all prior weather/celestial/gameplay behavior.

# Weather FX 8.1.33 — Professional Physical Water

- replaces the flat connected-water silhouette on structured Voxel Realism with a true indexed dynamic 3D surface rather than another texture/ripple-only treatment;
- uses a Gerstner-inspired multi-train spectrum with real crest/trough displacement and bounded horizontal orbital motion for forward-leaning waves;
- pins horizontal displacement at the exact cartridge shoreline and blends it inward so waves cannot crawl under authored land;
- classifies connected water topology as pond, lake, river, or sea and scales calm heave/exposure/rapid behavior accordingly;
- adds depth-tested crest whitecaps, raised/folded curling foam lips, directional river rapid streaks, and impact-facing shoreline break foam;
- drives Surf/player presentation bob from the exact same moving surface sampler without changing gameplay coordinates, collision, Surf state, warps, or progression;
- keeps Voxel Realism's mature reflective shader as the reflection/material layer while the real mesh owns the visible silhouette;
- retains the 8.1.32 fail-open reflective-relief compatibility path if true structured dynamic meshes are unavailable;
- reuses dynamic surface meshes and uses 8-pixel tessellation for broad bodies / 4-pixel tessellation for small water to keep the new physical geometry practical without deleting authored visual features;
- preserves all 8.1.32 performance work and every unrelated Weather FX weather, celestial, ice, SnowPack, audio, battle, season, settings, and gameplay contract.

# Weather FX 8.1.32 — Mega Performance Audit / Zero-Quality-Loss Hot Path

- preserves every 8.1.31 real-wave, ice, Surf, WATER STYLE, weather, celestial, audio, battle, season, and gameplay behavior;
- caches successful ConnectedWater dependencies instead of protected-resolving WindEngine, CelestialSim, TimeOfDay, Microclimate, and Settings every tick/query;
- caches ConnectedWater3D host/private module handles between steady water frames, with invalidate/handoff clearing them so hot reload still re-resolves safely;
- reads connected-water wind direction directly from the published hydrosphere state rather than creating a public diagnostics snapshot every water render;
- reuses reflective-water draw rows and translation matrices on the verified structured Voxel Realism water API; unknown/older hosts retain their allocation-safe compatibility behavior;
- adds a permanent hot-path regression that proves module lookup, diagnostics, transform reuse, mesh stability, tide tracking, and hot invalidation behavior;
- does not reduce particle populations, water wave amplitude/resolution, rain-ripple cap, snow density, cloud/celestial/shadow quality, or any player-visible setting.

# Weather FX 8.1.31 — Real Rolling Water / Native Water Handoff

- centers compatible Voxel Realism relief water around the physical tide datum so troughs fall below mean water while crests rise above it;
- replaces equal-frequency bumping with a long dominant swell, oblique cross-sea, light opposing chop, moving wave groups, and curved crest bands;
- reaches up to one cartridge tile peak-to-trough at the strongest connected-water sea state while keeping calm water subtle;
- adds a below-datum, boundary-only shoreline seal so deep troughs cannot reveal void seams beside banks;
- makes a Surfing player and first-person eye ride the exact same wave field as presentation-only motion without changing gameplay coordinates, collision, Surf state, or warps;
- adds **WATER STYLE = WEATHER FX / ORIGINAL** to the in-game **ATMOSPHERE** menu; ORIGINAL immediately restores the voxel host's untouched water renderer/tuning and masks Weather FX ice-walking/frozen-water presentation, with no restart required;
- preserves 8.1.30 progressive realistic ice, cartridge shoreline authority, freeze/thaw physics, tides, rain ripples, SnowPack integration, and all unrelated Weather FX systems.

# Weather FX 8.1.28 — World-Scale Realism Phase 1

- Final live-host qualification: root-first Weather FX private voxel helpers and NpcLightning Voxel3D.size()/canvas() live-host compatibility.

- explicitly removes mountain/orographic microclimate assumptions for the flat voxel world;
- adds town/forest/water/open-route voxel-footprint microclimates and directional shelter/wind shadows;
- makes real 3D rain collide with roofs/raised props while tree canopy remains partially permeable;
- keeps post-rain wetness visible and rejects sheltered/water land-puddle deposition;
- redesigns and re-enables bounded SnowPack accumulation/melt on exact voxel supports;
- renders bounded depth-tested distant rain/snow/fog curtains from existing StormCells;
- adds local structure/canopy acoustic propagation and water-storm ambience authority;
- routes the real lightning flash envelope through DynamicLighting/UnifiedLighting/LightProbeGrid;
- replaces fake hydrology elevation with flat basin/outlet drainage;
- preserves 8.1.27 live-host fixes and all population/quality targets.

# Weather FX 8.1.27 — Live Host Repair

- fixed overhead sealed-cloud nil projection arithmetic found in a real Yellow/Voxel run;
- removed dead puddle shader uniform send rejected by live LÖVE 11.5;
- added grow-only fallback atmosphere mesh capacities to prevent `Too many vertices`;
- fixed NightSky celestial shader texcoord type mismatch with `VertexTexCoord.xy`;
- preserves all particle/cloud/celestial counts and quality settings.

# Weather FX 8.1.26 — Celestial Realism / Player Experience Repair

- replaced the flat emergency sun/moon body fallback with a dense detailed procedural CPU renderer;
- routed the 2D sun/moon path through the shared detailed celestial-body authority;
- reduced excessive radial limb shading while strengthening solar granulation/sunspots and lunar maria/crater/highland structure;
- widened direct-look solar optics to a gradual 18-degree onset with separate rays, warm sensor response and near-center whiteout ramps;
- fixed reversed physical sky-band interpolation in AtmosphereModel;
- strengthened directional dawn/dusk horizon scattering while keeping the zenith cooler;
- restored the full README/truth documentation accidentally truncated in 8.1.25;
- completed player-flow, 2D/3D weather, settings, compatibility, performance and code-bug audits.

# Weather FX 8.1.25 — Constellation Uniformity

- normalized whole-constellation perceived brightness across all 25 approved traced subjects while preserving the existing per-star hierarchy;
- added deterministic anchor spreading so closely packed constellations are separated more clearly in the sky;
- constellations now dim near buildings with the same BuildingLight star-scale rule as ordinary stars;
- preserved the 8.1.24 zero-quality-loss performance contract.

Compatibility truth retained: AUTO keeps the existing fail-safe behavior when strict 3D ownership is unavailable; explicit 3D remains strict only while an active voxel host can own the 3D weather compositor.

- 8.1.58: repaired 2D tornado relocation blackout at the final `render.hud` framebuffer seam; destination-map rendering can no longer overwrite the blackout during transfer.


## 8.1.85

- Added player-facing **CLOUD BANK STYLE** with `VOLUMETRIC` (default, exact 8.1.84 presentation) and `BLOCKY`.
- BLOCKY renders the existing authoritative cloud descriptors as flat world-space rectangular tile fields with a voxel/pixel silhouette and bounded translucency.
- BLOCKY reuses the same cloud height, density, wind advection, map persistence, WEATHER FRONTS descriptors, precipitation origins, lightning/tornado attachment and cloud transmission/occlusion authority as the volumetric bank.
- Block clouds remain in the 3D depth pipeline and fail open to the proven volumetric renderer if a host refuses the block shader/mesh.
- Player settings schema is now 77 controls.

## 8.1.84
- Unified base OPTIONS WEATHER and Weather FX Mod Manager WEATHER MODE into one live/persisted weather authority.
- Fixed OPTIONS weather changes being ignored by stale Mod Manager OFF/named state.
- Both selectors now mirror each other immediately and remain reversible from OFF.

## 8.1.89
- Fixed classic 2D weather periodically restarting from the beginning on hosts that rebroadcast unchanged WEATHER options.
- Same-value WEATHER events are now strict no-ops: they do not bump weather authority or call the pipeline setter.
- `pushWeatherToLadder()` and pending ladder reconciliation now avoid calling `setLevel()` when the engine already reports the requested rung.
- Real WEATHER changes still apply immediately exactly once.
- Added `weather_2d_restart_8189_test.lua`; fixed 8.1.89 passes 5/5 while exact 8.1.88 fails 4/5 checks.

## 8.1.96
- Added **PAUSE MENU WEATHER = ANIMATED / FROZEN** to the in-game WEATHER settings.
- Native START/pause stacks are recognized as world overlays, fixing classic 2D weather disappearing while START is open.
- FROZEN now holds all Weather FX update evolution at zero delta, not only motion clocks, so precipitation populations cannot change while the player expects a frozen frame.
- Real Yellow + Battle Art 1.10.4 flat/2D framebuffer qualification proves: weather visible under START context, ANIMATED changes, FROZEN is pixel-identical across 30 frames, and motion resumes after exit.
## 8.2.14
- Removed the former **RAVE** weather mode from Weather FX.
- Removed its manual weather selector entry, RAVE MUSIC / RAVE STROBE settings, RaveMusic module, bundled rave soundtrack, music-ownership hooks, 3D laser/fog/floor show, cloud rave tint, and battle carryover.
- Legacy saves containing `WEATHER = RAVE` now migrate safely to `AUTO`.
- Standalone **Poke Rave** is not part of this package and is unaffected.
- Preserved and requalified all ordinary Weather FX systems.


## 8.4.0
- Added a bounded 15-event World Event Director shared by classic 2D and voxel presentation.
- Added Environment SDK v8 world-event diagnostics and capability-based presentation-only actor reaction requests.
- Kept clear-weather events renderable when precipitation/fog channels are idle.
- Added world-space voxel presentation for directed weather moments across the shared supported-host pipeline.
- Fixed a release-blocking WorldEvent3D shader-preprocessor defect that allowed the pass to report healthy while drawing no visible pixels.
- Hardened voxel event rendering with host beginEffect/endEffect integration, checked mesh upload/fallback and complete render-state restoration.
- Rebalanced voxel event scale/readability after real Crystal framebuffer inspection.
- Live-qualified all 15 events in Yellow and Crystal 2D and all 15 events in Crystal + Dramatic Shapes 3D.

S113 PRIVATE: WMO-based connected liquid/ice anatomy; S112 causal low source slab trim incorporated as correlated ragged base in source geometry; WMO upper cap under existing glaciation authority. WIP art only.

S117 PRIVATE: WMO-aligned StormCell rain-cloud vertical contact; bounded 24 world-unit visual shaft docking by exact parent key. S116 attempted pannus unapproved/rejected.

### 8.5.7-dev.42 / S132 — PRIVATE ONLY, visual evaluation required
- Field8 3D Fronts OFF-BY-DEFAULT replacement for both planar parent nimbostratus and separate attached arcus: one persistent 3D front-relative condensate volume authored offline using bounded moisture advection, connected convective root channels and 3D voids (NOT atmospheric CFD).
- Reuse the original StormCell, 71 protected VDB frames, S113 core, S108 ordered material transport and S117 rain cloud docking. No Gen1Recomp or Battle Art modifications.
- No new public features or artwork acceptance; original shaders remain when the private _S132CondensateTrial flag is unset.


## 8.5.7-dev.43 / S133 BEST-OF PRIVATE SHOWCASE
- **One flat installable** from fixed-host S132 source, with retained S117 optical/rain path as the DEFAULT. No new weather owner.
- Visible 3D FRONTS / CLOUD DECKS / STORM CLOUD SHOWCASE setting: retained best, source-only, shield-only, 24/48 original VDB source unions, and experimental S132 lower-root variants.
- AMBIENT CLOUD FAMILY PREVIEW selects any of the ten existing ambient cloud families independently, without changing Director-owned storm geography or rain.
- Imported eight exact S124 48-layer Field8 conversion assets (original 71 baseline VDB frames untouched); lazily load only when a compatible mode is selected.
- Experimental connected lower condensate remains OPT-IN and ART-REJECTED. No claim of increased cloud realism. All other cloud families unchanged.
- Public 8.5.6, private playable S30 and engineering rollback V10R363 untouched. Do not redistribute privately supplied VDB derivatives without clearance.


### S164/dev.76 PRIVATE (2026-10-17)
- Field8 S162-only opt-in same-density two-sample sunward extinction; OFF by default.
- Opt-in raw astronomical sun/moon irradiance at cloud altitude; avoid duplicate primary-cloud extinction and transmission-only daytime energy at night.
- No host/BA, original VDB or public/rollback change; native visual acceptance pending.

### 8.5.7-dev.77 S165 PRIVATE research
- Added opt-in physically horizon-gated Sun and phase/elevation-gated Moon sky-direction source to WeatherLightingState, 3D sky pixel shader and fog grading; OFF preserves S164.
- No celestial disc, host, renderer, storm ownership, cloud atlas, protected VDB or weather settings modified. Native and artwork QA pending.

## S387–S389 / 8.5.7-dev.266 (2026-10-26) PRIVATE UNAPPROVED
- S387: new 8-frame source-rooted Cb 3D connected voxel atlas (128x96x24 R16F), enabled only on existing field8 StormCell mode-2 physical owner. 4 original low voxel layers preserved, source assets unmodified. No new cloud owner.
- S388: noise-warped true XYZ Cc cloudlet density within current high-ice bank, reducing fixed-grid and diagonal directional noise.
- S389: bounded 3D Cs veil support; no extra coverage or screen-space compositing.
- ALL three switches default OFF, no visual approval or public release.

## S390 / 8.5.7-dev.267 (private no art approval)
- Source-rooted glaciated Cb turret lobes and narrower 3D anvil test derived from original Field8; one physical StormCell owner. S387/S390 source switch OFF by default.
