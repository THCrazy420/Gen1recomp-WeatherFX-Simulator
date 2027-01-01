-- The install profile is defined once here. The schema, custom menu, manager
-- fallback, reset and first simulation frame share the same default values.
-- Old revisions 582,583,585-587,641 are retired. Their keys may remain in
-- a user's save for rollback but cannot override the selected material.
local V=...
local X={rows={},byKey={},keys={}}
X.rows[#X.rows+1]={key="expS584",flag="_S584ColumnFieldTrial",module="CloudVolumeGenerator414",label="ICE CELL DEPTH",help="Vary the depth of small high ice cells to keep their structure as the view changes.",needs={}}
X.rows[#X.rows+1]={key="expS588",flag="_S588AdaptiveSunTrial",module="renderer",label="ADAPTIVE CLOUD SUN RAYS",help="Use four light intervals in altocumulus when Cloud Dawn / Night Light is off. S629 takes priority while enabled.",needs={}}
X.rows[#X.rows+1]={key="expS590",flag="_S590AcVolumeTrial",module="CloudVolumeGenerator414",label="3D MID CLOUD GROWTH",help="Grow altocumulus in vertically developed groups with shared spatial anchors.",needs={}}
X.rows[#X.rows+1]={key="expS591",flag="_S591IntegralAdvectionTrial",module="AmbientPopulation559",label="ACCURATE CLOUD ADVECTION",help="Integrate wind over the elapsed interval when Regional Cloud Forecast is off. S665 includes its own integration. Does not change storm motion.",needs={},independentOfClouds=true}
X.rows[#X.rows+1]={key="expS592",flag="_S592WetShieldCenterTrial",module="renderer",label="RAIN SHIELD CENTER",help="Experimental physical rain-shield owner center. Ordinary nonconvective rain only. Unapproved. Turn OFF to return to the retained path. ",needs={}}
X.rows[#X.rows+1]={key="expS593",flag="_S593WetShieldBoundsTrial",module="renderer",label="RAIN SHIELD FOOTPRINT",help="Experimental horizontal dimensions derived from the rain owner. Unapproved. Turn OFF to return to the retained path. Needs S592.",needs={"expS592"}}
X.rows[#X.rows+1]={key="expS595",flag="_S595WetWorldColumnTrial",module="renderer",label="RAIN CLOUD WORLD COLUMN",help="Experimental world-length optical integration. Ordinary admitted rain shields only. Unapproved. Turn OFF to return to the retained path. Needs S592.",needs={"expS592"}}
X.rows[#X.rows+1]={key="expS596",flag="_S596WetVerticalBoundsTrial",module="renderer",label="RAIN CLOUD VERTICAL DEPTH",help="Experimental full authored rain layer support rather than clipped height. Unapproved. Turn OFF to return to the retained path. Needs S592.",needs={"expS592"}}
X.rows[#X.rows+1]={key="expS597",flag="_S597WetMaterialExtinctionTrial",module="renderer",label="RAIN MATERIAL EXTINCTION",help="Experimental world-unit extinction independent of morphology noise scale. Unapproved. Turn OFF to return to the retained path. Needs S592, S595, S596.",needs={"expS592","expS595","expS596"}}
X.rows[#X.rows+1]={key="expS598",flag="_S598WetIncidentTrial",module="renderer",label="RAIN CLOUD LIGHT TRANSPORT",help="Experimental direct celestial and zenith light integration. Hardware testing pending. Unapproved. Turn OFF to return to the retained path. Needs S597.",needs={"expS597"}}
X.rows[#X.rows+1]={key="expS599",flag="_S599WetStrataTrial",module="renderer",label="LAYERED RAIN CLOUDS",help="Experimental overlapping volumetric rain strata. With S598 active, requires S600 for the combined light path. Unapproved. Turn OFF to return to the retained path. Needs S597.",needs={"expS597"}}
X.rows[#X.rows+1]={key="expS600",flag="_S600WetPhaseTrial",module="renderer",label="RAIN SCATTERING PHASE",help="Experimental angular-mean normalized scattering. Requires incident transport. Unapproved. Turn OFF to return to the retained path. Needs S598.",needs={"expS598"}}
X.rows[#X.rows+1]={key="expS601",flag="_S601WetRayProxyTrial",module="renderer",label="RAIN CLOUD RAY COVERAGE",help="Experimental conservative carrier for ordinary rain clouds. Requires S597; with S598 active also requires S599/S600. Unapproved. Turn OFF to return to the retained path. Needs S597.",needs={"expS597"}}
X.rows[#X.rows+1]={key="expS602",flag="_S602WetDepthTrial",module="renderer",label="RAIN CLOUD SCENE DEPTH",help="Experimental readable opaque scene-depth clipping. Fails closed to carrier if attachment unavailable. Unapproved. Turn OFF to return to the retained path. Needs S601.",needs={"expS601"}}
X.rows[#X.rows+1]={key="expS603",flag="_S603WetIncidentIntervalTrial",module="renderer",label="RAIN LIGHT RAY BOUNDS",help="Experimental oriented footprint and incident quadrature. Unapproved. Turn OFF to return to the retained path. Needs S598, S599, S600, S601.",needs={"expS598","expS599","expS600","expS601"}}
X.rows[#X.rows+1]={key="expS604",flag="_S604WetMaterialTransportTrial",module="renderer",label="RAIN CLOUD INTERNAL RELIEF",help="Experimental column-conservative vertical redistribution; final clamping can change budget. Unapproved. Turn OFF to return to the retained path. Needs S603.",needs={"expS603"}}
X.rows[#X.rows+1]={key="expS605",flag="_S605WetBeerCompositeTrial",module="renderer",label="RAIN CLOUD OPTICAL COMPOSITE",help="Experimental uncapped integrated transmittance for eligible rain-shield transport. Unapproved. Turn OFF to return to the retained path. Needs S603.",needs={"expS603"}}
X.rows[#X.rows+1]={key="expS607",flag="_S607AmbientCarrierTrial",module="renderer",label="CLOUD TURN COVERAGE",help="Use readable scene depth to clip generated ambient clouds against terrain on supported renderers. Ordinary clouds retain turn coverage even with this trial off.",needs={}}
X.rows[#X.rows+1]={key="expS608Front",flag="_S608FrontErosionTrial",module="CloudDecay608",label="STORM EROSION",help="Keeps mature cloud footprint during dissipation while rain retains its own physical radius. Removes terminal optical floor. OFF restores S607.",needs={}}
X.rows[#X.rows+1]={key="expS608Ambient",flag="_S608AmbientErosionTrial",module="CloudDecay608",label="CLOUD BREAKUP / EROSION",help="Longer seed-owned material evaporation; weaker regions dissolve earlier while dense remnants persist. Experimental specialized generated-volume path. OFF restores S607.",needs={}}
X.rows[#X.rows+1]={key="expS609",flag="_S609TerminalCondensateTrial",module="CloudRetirement609",label="RAIN CLOUD LOCAL DISSOLUTION",help="Experimental source-local rain shield evaporation and terminal optical ceiling. Ordinary regional rain on the specialized renderer. Requires Storm Erosion. Does not change rain or wind. OFF restores S608.",needs={"expS608Front"}}
X.rows[#X.rows+1]={key="expS610",flag="_S610DescendantDissolutionTrial",module="CloudRetirement609",label="STORM LAYER DISSOLUTION",help="Applies the same material retirement to verified front-attached cloud layers routed through the ambient family renderer. Independent clouds and severe storms unchanged. Requires Rain Cloud Local Dissolution.",needs={"expS609"}}
X.rows[#X.rows+1]={key="expS612",flag="_S612FilamentDissolutionTrial",module="CloudRetirement609",label="STORM FRAGMENT EROSION",help="Experimental spatially irregular late cloud breakup with elongated low-density remnants. Ordinary regional rain and its verified layers only. Requires Storm Layer Dissolution. OFF retains S611. Not a detached fragment or fluid transport solver.",needs={"expS610"}}
X.rows[#X.rows+1]={key="expS613",flag="_S613SingleErosionAuthorityTrial",module="CloudRetirement609",label="RAIN FRAGMENT MATERIAL AUTHORITY",help="Removes duplicate chronological opacity reduction for the exact verified main rain shield after the fragment shader binds. The terminal material ceiling remains. Independent layers and fallback paths unchanged. Requires Storm Fragment Erosion.",needs={"expS612"}}
X.rows[#X.rows+1]={key="expS614",flag="_S614LocalFlowTrial",module="AmbientPopulation559",label="LOCAL CLOUD WIND FLOW",help="Experimental continuous local wind variation within each altitude layer. Allows nearby clouds to move relative to one another. OFF stops local drift, retaining earned displacement to avoid teleportation. Saved independently. Continues while cloud drawing is hidden.",needs={},independentOfClouds=true}
X.rows[#X.rows+1]={key="expS615",flag="_S615ContactTransportTrial",module="AmbientPopulation559",label="CLOUD CONTACT RESEARCH",help="Track condensate exchange between mature cumulus pairs. This pauses extra shader detail from Seeded Edges to match the shared volume. Requires Local Cloud Wind Flow. OFF discards this temporary field.",needs={"expS614"}}
X.rows[#X.rows+1]={key="expS617Source",flag="_S617ResidentContactTrial",module="AmbientPopulation559",label="PACKED CLOUD CONTACT",help="Uses existing uploaded compact cloud density bytes for contact detection; searches current world positions, not birth cells. Requires Cloud Contact Research. Defers unready sources without creating new density. No visible merge yet.",needs={"expS615"}}
X.rows[#X.rows+1]={key="expS617Upload",flag="_S617SharedMaterialUploadTrial",module="AmbientPopulation559",label="SHARED CLOUD MATERIAL RESEARCH",help="Uploads one bounded shared condensate texture for a mature contact pair, with no replacement of the existing visual owners. Requires Packed Cloud Contact. Research-only; OFF releases the test texture.",needs={"expS617Source"}}
X.rows[#X.rows+1]={key="expS618",flag="_S618SharedContactDrawTrial",module="renderer",label="SHARED CLOUD VOLUME",help="Experimental compact shared volume and coherent light transport for an isolated mature cumulus pair. Requires Shared Cloud Material Research. Mixed skies retain previous renderer; lifecycle takeover and art approval pending.",needs={"expS617Upload"}}
X.rows[#X.rows+1]={key="expS619Fine",flag="_S619FineContactTrial",module="AmbientPopulation559",label="FINE CLOUD CONTACT FIELD",help="Experimental native-resolution source sampling and smaller world-space transport cells. Increased bounded CPU and GPU material budget. Independent of visible rendering. Requires Packed Cloud Contact.",needs={"expS617Source"}}
X.rows[#X.rows+1]={key="expS619Optics",flag="_S619ContactOpticsTrial",module="renderer",label="CONTACT MATERIAL OPTICS",help="Experimental separate condensate optical coefficients from each cloud owner, integrated as shared extinction. Requires Shared Cloud Volume.",needs={"expS618"}}
X.rows[#X.rows+1]={key="expS620",flag="_S620ContactContinuityTrial",module="renderer",label="SMOOTH CLOUD CONTACT TRANSPORT",help="Experimental comoving interpolation between successive world-space contact snapshots. One material ray, never two alpha layers. Requires Shared Cloud Volume. Does not yet solve contact entry/retirement continuity.",needs={"expS618"}}
X.rows[#X.rows+1]={key="expS621",flag="_S621ConvectiveReliefTrial",module="CloudVolumeGenerator414",label="CUMULUS SURFACE RELIEF",help="Experimental connected 3D cumulus anatomy: irregular crests, defined condensation boundaries, and species-dependent roughness. Changes actual source density. OFF retains previous source revision.",needs={}}
X.rows[#X.rows+1]={key="expS622",flag="_S622DetailAdvectionTrial",module="AmbientPopulation559",label="CLOUD DETAIL TRANSPORT",help="Experimental conservative monotone material transport reduces repeated numerical smearing. Requires Fine Cloud Contact Field.",needs={"expS619Fine"}}
X.rows[#X.rows+1]={key="expS623",flag="_S623LocalMixTrial",module="AmbientPopulation559",label="LOCAL CLOUD MATERIAL MIXING",help="Experimental contact-only exchange preserves outer cloud anatomy rather than diffusing material into empty air. Requires Fine Cloud Contact Field.",needs={"expS619Fine"}}
X.rows[#X.rows+1]={key="expS624",flag="_S624HighDetailTrial",module="CloudVolumeGenerator414",label="HIGH DETAIL CUMULUS MATERIAL",help="Experimental 64x48x32 R16F cumulus source with matching finer shared contact cells when Fine Cloud Contact Field is enabled. Uses the original raw cache byte ceilings. Higher cold generation cost; requires Cumulus Surface Relief.",needs={"expS621"}}
X.rows[#X.rows+1]={key="expS625",flag="_S625FoldedCondensateTrial",module="CloudVolumeGenerator414",label="FOLDED CUMULUS BOUNDARIES",help="Experimental coherent three-dimensional folds and interface erosion in actual cumulus material. Species-sensitive, rooted at the condensation base. Requires High Detail Cumulus Material. Not yet approved.",needs={"expS624"}}
X.rows[#X.rows+1]={key="expS626",flag="_S626ResolvedIncidentTrial",module="renderer",label="RESOLVED CLOUD INCIDENT LIGHT",help="Experimental voxel-scale direct and sky optical integration in isolated shared cumulus volumes. No brightness boost; higher ray cost. Requires Shared Cloud Volume.",needs={"expS618"}}
X.rows[#X.rows+1]={key="expS627",flag="_S627OccupiedContactGridTrial",module="AmbientPopulation559",label="OCCUPIED CLOUD CONTACT GRID",help="Experimental fine contact grid around every nonzero source cell, including faint fringes. Refines transport within existing grid-cell cap, with growth headroom. Requires High Detail Cumulus Material and Fine Cloud Contact Field.",needs={"expS624","expS619Fine"}}
X.rows[#X.rows+1]={key="expS628",flag="_S628IndirectScatterTrial",module="renderer",label="CLOUD INDIRECT LIGHT OCTAVE",help="Experimental one-order approximate multiple scattering in shared liquid cloud material, from the real Sun/Moon and sky incident light. Does not change density, world lighting or exposure. Requires Resolved Cloud Incident Light.",needs={"expS626"}}
X.rows[#X.rows+1]={key="expS629",flag="_S629CelestialCloudTrial",module="renderer",label="CLOUD DAWN / NIGHT LIGHT",help="Experimental cloud-facing Sun and Moon, altitude-dependent Earth shadow, twilight sky energy once and display transfer. Shared volumes use both directional lights; ordinary generated clouds use the dominant light. No change to density or world exposure. OFF restores S628.",needs={}}
X.rows[#X.rows+1]={key="expS630",flag="_S630WetCelestialTrial",module="renderer",label="RAIN DAWN / NIGHT LIGHT",help="Experimental cloud-facing solar, lunar and twilight light for admitted ordinary rain shields. Requires Cloud Dawn / Night Light and Rain Cloud Light Transport. No changes to rain, opacity or severe storms. OFF restores the S629 wet path.",needs={"expS629","expS598"}}
X.rows[#X.rows+1]={key="expS631",flag="_S631ExactResidentTrial",module="renderer",label="CLOUD SHADER MEMORY FIX",help="Compiles smaller cloud shaders on llvmpipe and supported desktop OpenGL 4.1+ devices. COMPACT keeps standard desktop lighting. Desktop Cloud Shaders adds optional lighting tests. FALLBACK uses the original shader. Turn this off and restart if compilation fails.",needs={}}
X.rows[#X.rows+1]={key="expS632",flag="_S632DualCelestialTrial",module="renderer",label="INDEPENDENT SUN / MOON CLOUD LIGHT",help="Experimental separate Sun, Moon and zenith sky optical rays through admitted generated clouds and ordinary rain shields. Requires Cloud Dawn / Night Light and Cloud Shader Memory Fix; wet clouds additionally require Rain Dawn / Night Light and its dependencies. OFF restores S631 lighting.",needs={"expS629","expS631"}}
X.rows[#X.rows+1]={key="expS634",flag="_S634WetExtinctionTrial",module="renderer",label="RAIN CLOUD OPTICAL THICKNESS",help="Experimental optical calibration of ordinary nimbostratus material. Attenuates the Sun/Moon on the real cloud ray without hiding the disc globally. Uses the same density and extinction for view and both incident lights. Requires the Rain Cloud Beer Composite, material transport, and dual celestial light. OFF preserves S633.",needs={"expS605","expS604","expS630","expS632"}}
X.rows[#X.rows+1]={key="expS635",flag="_S635WetDiffuseTrial",module="renderer",label="RAIN CLOUD DIFFUSE SCATTERING",help="Experimental reciprocal diffuse light transport through optically thick rain material. Preserves extinction of the visible solar and lunar discs. Requires Rain Cloud Optical Thickness. No emissive floor.",needs={"expS634"}}
X.rows[#X.rows+1]={key="expS636",flag="_S636WetReliefTrial",module="renderer",label="RAIN CLOUD LOWER RELIEF",help="Experimental owner-space lower condensate redistribution with a positive Jacobian and a shorter lower transition. No opacity boost, new cloud owner or camera-dependent noise. Requires Rain Cloud Diffuse Scattering.",needs={"expS635"}}
X.rows[#X.rows+1]={key="expS637",flag="_S637WetPocketsTrial",module="renderer",label="RAIN CLOUD RAGGED LOWER STRATA",help="Experimental redistribution of existing lower condensate into irregular pockets within the source layer. Preserves normalized pre-clamp column mass. Pannus-inspired, not an independent cloud lifecycle. Requires Rain Cloud Lower Relief.",needs={"expS636"}}
X.rows[#X.rows+1]={key="expS638",flag="_S638WetMarchTrial",module="renderer",label="RAIN CLOUD OCCUPIED RAY SAMPLING",help="Experimental view-ray integration over the actual clipped rain layer, using a bounded 24-48 step budget. Same material and optics; may increase GPU cost. Requires Rain Cloud Ragged Lower Strata.",needs={"expS637"}}
X.rows[#X.rows+1]={key="expS640",flag="_S640ScOwnerTrial",module="CloudVolumeGenerator414",label="PERSISTENT STRATOCUMULUS MATERIAL",help="Experimental compact finite 3D density for independent persistent stratocumulus owners, with their own birth seed, shared condensate roll structure and original world lifecycle. Reuses the bounded source cache. Historical regional tiles and storm owners are unchanged. OFF retains S638.",needs={}}
X.rows[#X.rows+1]={key="expS642",flag="_S642ScIncidentTrial",module="renderer",label="STRATOCUMULUS RESOLVED LIGHT",help="Trace Sun, Moon and sky shadows inside each bank. Requires Natural Variation and Independent Sun / Moon Light. See Half-Resolution Cloud Light for an optional lower resolution lighting pass.",needs={"expS643","expS632"}}
X.rows[#X.rows+1]={key="expS643",flag="_S643ScMorphTrial",module="CloudVolumeGenerator414",label="STRATOCUMULUS NATURAL VARIATION",help="Experimental nonperiodic filled open rolls, broken patches and varied translucent or thick banks, derived from immutable birth conditions. Requires Persistent Stratocumulus Material. OFF restores the base S640 field.",needs={"expS640"}}
X.rows[#X.rows+1]={key="expS644",flag="_S644AmbientRemnantTrial",module="CloudRemnant644",label="CLOUD EVAPORATING WISPS",help="Experimental local erosion retains faint owner-registered material in selected pockets during breakup. Does not create independent particles or detached owners. Requires Cloud Breakup / Erosion and Cloud Shader Memory Fix.",needs={"expS608Ambient","expS631"}}
X.rows[#X.rows+1]={key="expS645",flag="_S645ScMoistureTrial",module="CloudVolumeGenerator414",label="STRATOCUMULUS MOIST CORE LOADING",help="Separates birth moisture from horizontal coverage in the existing natural variation source. Retains thin dry clouds, clear gaps and finite volume boundaries. Experimental material density and depth only; no global exposure or extinction boost. Requires Stratocumulus Natural Variation. OFF retains S644.",needs={"expS643"}}
X.rows[#X.rows+1]={key="expS646",flag="_S646FragmentRegistryTrial",module="CloudFragment646",label="INDEPENDENT CLOUD FRAGMENT RESEARCH",help="Tracks detached stratocumulus in world space. Turning OFF pauses saved groups and clears unsaved fragments. Requires Evaporating Wisps, Natural Variation and Local Cloud Wind Flow. Enable S647 and S648 for visible fragments.",needs={"expS644","expS643","expS614"}}
X.rows[#X.rows+1]={key="expS647",flag="_S647FragmentMaterialTrial",module="CloudFragmentMaterial647",label="INDEPENDENT FRAGMENT VOLUME STAGING",help="Uploads cropped 3D fragment textures in small batches. A group becomes available for rendering only after all its textures are ready. Requires Independent Cloud Fragment Research.",needs={"expS646"}}
X.rows[#X.rows+1]={key="expS648",flag="_S648FragmentDrawTrial",module="renderer",label="ISOLATED CLOUD FRAGMENT RENDERING",help="Renders up to four detached parts of an isolated stratocumulus cloud together with terrain depth. Requires fragment staging and cloud celestial lighting. Enable S649 for mixed ordinary skies.",needs={"expS647","expS629"}}
X.rows[#X.rows+1]={key="expS649",flag="_S649FragmentMixedQueueTrial",module="renderer",label="MIXED ORDINARY CLOUD FRAGMENTS",help="Lets a stratocumulus group drift among other ordinary clouds after its parent retires. Enable S650 for multiple groups. Overlap order is approximate. Excludes storms and early culling. Requires Isolated Cloud Fragment Rendering.",needs={"expS648"}}
X.rows[#X.rows+1]={key="expS650",flag="_S650MultiFragmentQueueTrial",module="renderer",label="MULTIPLE AMBIENT FRAGMENT GROUPS",help="Draws independently qualified stratocumulus groups, including detached groups with no ordinary clouds. Each group shares 3D transport. Overlap order is approximate. Requires Mixed Ordinary Cloud Fragments and Early Cloud Culling OFF. OFF restores S649.",needs={"expS649"}}
X.rows[#X.rows+1]={key="expS651",flag="_S651NaturalFragmentHandoffTrial",module="CloudFragment646",label="NATURAL FRAGMENT HANDOFF LEASE",help="Rejects stale or oversized splits and retries unpresented candidates without permanently stealing the parent. Successful fragment draws commit independent world material. Requires Multiple Ambient Fragment Groups and remnant erosion. Experimental; not a seamless optical crossfade.",needs={"expS650","expS644","expS608Ambient"}}
X.rows[#X.rows+1]={key="expS652",flag="_S652CoherentPendingTrial",module="CloudFragment646",label="COHERENT FRAGMENT HANDOFF",help="Pending fragments use the acknowledged source lifecycle controls and follow the original parent without separate decay until committed. Stale source geometry cancels the handoff and allows retry. Requires Natural Fragment Handoff Lease. Experimental.",needs={"expS651"}}
X.rows[#X.rows+1]={key="expS653",flag="_S653SelectiveFragmentErosionTrial",module="CloudFragment646",label="SELECTIVE FRAGMENT EVAPORATION",help="Thin material gradually evaporates faster than dense pockets after a successful split. Existing fragments retain irreversible erosion; toggling OFF prevents new groups adopting this trial. Requires Coherent Fragment Handoff. Experimental.",needs={"expS652"}}
X.rows[#X.rows+1]={key="expS654",flag="_S654OpticalTransferTrial",module="CloudFragmentRender648",label="CLOUD BREAKUP LIGHTING",help="Uses the parent cloud's optics as ordinary stratocumulus splits to reduce sudden changes in brightness and opacity. Turning OFF affects future splits. Requires Coherent Fragment Handoff, Stratocumulus Resolved Light and Cloud Turn Coverage.",needs={"expS652","expS642","expS607"}}
X.rows[#X.rows+1]={key="expS655",flag="_S655PersistentTopologyTrial",module="CloudFragment646",label="PERSISTENT CLOUD BREAKUP",help="Allows mature stratocumulus to split when separate dense regions persist across source samples. Wisps stay with nearby fragments. Turning OFF stops this rule for new splits. Requires Cloud Breakup Lighting and fresh cloud measurements.",needs={"expS654"}}
X.rows[#X.rows+1]={key="expS656",flag="_S656FragmentSaveTrial",module="AmbientPopulation559",label="REMEMBER SPLIT CLOUDS",help="Saves detached stratocumulus and their erosion per slot after a successful split. Pending splits stay with the parent. OFF skips new splits and pauses stored groups on load. Requires Cloud Breakup Lighting. Use a copy of your save.",needs={"expS654"}}
X.rows[#X.rows+1]={key="expS657",flag="_S657WorldSeedTrial",module="AmbientPopulation559",label="WORLD-SEEDED CLOUD BIRTHS",help="World coordinates, altitude and the regional clock seed new cloud material. New births follow the moving air mass. Existing clouds keep their identities. Continues with cloud drawing OFF. Turn OFF to restore the earlier supply model for new births.",needs={},independentOfClouds=true}
X.rows[#X.rows+1]={key="expS658",flag="_S658SeededCondensateTrial",module="CloudVolumeGenerator414",label="SEEDED CLOUD STRUCTURE",help="Forms ordinary cumulus, stratocumulus and altocumulus from individual 3D plumes, layers and eroded edges. Uses birth seed, moisture and wind. Stratocumulus requires S640. Can increase generation time. OFF restores the previous cloud shapes.",needs={}}
X.rows[#X.rows+1]={key="expS659",flag="_S659ConservativeGridTrial",module="CloudContact615",label="RETAIN MIXED CUMULUS",help="Retain up to two mixed cumulus pairs with Cloud Detail Transport. World Seeds and Seeded Structure can prepare packed sources on the CPU. Saves mixed fields. Shared drawing needs an isolated visible pair. Use a test save.",needs={"expS622"}}
X.rows[#X.rows+1]={key="expS660",flag="_S660WorldStormTrial",module="StormCells",label="REGIONAL STORM TRACKS",help="Anchor new storm tracks to mapped source regions. Keep regional schedules and storm motion across saves. Continues with cloud drawing OFF.",needs={},independentOfClouds=true}
X.rows[#X.rows+1]={key="expS661",flag="_S661ContactTrial",module="FrontPrecipContact661",label="FRONT PRECIPITATION CONTACT",help="Check falling rain, snow and hail against storm coverage, local phase and terrain. Clip procedural particles to sampled surfaces. Only affects Dynamic Fronts. Works with cloud drawing OFF.",needs={},independentOfClouds=true}
X.rows[#X.rows+1]={key="expS662",flag="_S662DirectionalDeckTrial",module="WeatherLightingState",label="CLOUD LAYER LIGHT PATHS",help="Uses separate Sun and Moon elevations through higher cloud layers. Reduces false night darkening by separating air and cloud attenuation. Requires Cloud Dawn / Night Light. OFF restores previous lighting.",needs={"expS629"}}
X.rows[#X.rows+1]={key="expS664",flag="_S664MatureBreakupTrial",module="CloudFragment646",label="MATURE CLOUD BREAKUP",help="Look for persistent separation of formerly joined stratocumulus cores before late evaporation. Existing splits keep their material when switched off. Requires Persistent Cloud Breakup.",needs={"expS655"}}
X.rows[#X.rows+1]={key="expS665",flag="_S665RegionalForecastTrial",module="AmbientPopulation559",label="REGIONAL CLOUD FORECAST",help="Use the saved weather seed and simulation clock to steer cloud layers and humidity. Local gusts no longer steer distant banks. Storms still control rain. Requires World-seeded Cloud Births.",needs={"expS657"},independentOfClouds=true}
X.rows[#X.rows+1]={key="expS666",flag="_S666ProjectedCloudLightTrial",module="WeatherLightingState",label="MOVING CLOUD SHADOWS",help="Track Sun and Moon shadows cast by moving upper clouds across lower volumes. Requires Cloud Layer Light Paths and Independent Sun / Moon Cloud Light. OFF uses one light value per cloud.",needs={"expS662","expS632"}}
X.rows[#X.rows+1]={key="expS667",flag="_S667RainbandTrial",module="StormCells",label="EVOLVING STORM RAINBANDS",help="Regional thunderstorms and thundersnow develop moving showers beneath their shield. Precipitation and lightning follow the same growing towers. Requires Regional Storm Tracks. Continues with cloud drawing off.",needs={"expS660"},independentOfClouds=true}
X.rows[#X.rows+1]={key="expS668",flag="_S668CloudAnatomyTrial",module="CloudVolumeGenerator414",label="CLOUD CROWNS AND LAYERS",help="Shape cumulus crowns, break up regular altocumulus rows and soften stratocumulus shoulders with birth moisture and wind. Requires Seeded Cloud Structure. Stratocumulus also needs S640.",needs={"expS658"}}
X.rows[#X.rows+1]={key="expS669",flag="_S669BackgroundVolumesTrial",module="CloudVolumeGenerator414",label="BACKGROUND CLOUD GENERATION",help="Prepare approaching cloud volumes on a separate CPU thread where supported. Keeps full detail. Uses extra memory. Unexpected travel can still stall. OFF restores the original scheduler.",needs={}}
X.rows[#X.rows+1]={key="expS669B",flag="_S669BContinuousRaysTrial",module="CloudDualCelestial632",label="SMOOTH CLOUD SAMPLING",help="Reduce curved bands on nearby clouds by moving the samples continuously along each viewing ray. No extra steps. Requires independent Sun / Moon cloud light on the supported cloud shader.",needs={"expS632"}}
X.rows[#X.rows+1]={key="expS671",flag="_S671BoundaryTrial",module="CloudVolumeGenerator414",label="SEEDED CLOUD EDGES",help="Folds the moist edges of cumulus, altocumulus and low banks. View and light rays share fine detail. Low banks need Stratocumulus Resolved Light for fine detail. Fragment research pauses it for banks. Find Contacts pauses it for all. Changes rebuild affected volumes.",needs={"expS668"}}
X.rows[#X.rows+1]={key="expS672Layers",flag="_S672LayerAnatomyTrial",module="CloudVolumeGenerator414",label="SHEARED CLOUD LAYERS",help="Shape high ice clouds and stratus layers using each seed, species and wind shear. Rebuilds affected source volumes.",needs={}}
X.rows[#X.rows+1]={key="expS671GPU",flag="_S671DesktopGPUTrial",module="ResidentCloudProgram555",label="DESKTOP CLOUD SHADERS",help="Optional desktop OpenGL 4.1+ test. Enables checked cloud lighting, moving shadows and rain optics on eligible graphics cards. May stall on first use. Disable if unstable. Software rendering uses its own path.",needs={"expS631"}}
X.rows[#X.rows+1]={key="expS695",flag="_S695HalfLightTrial",module="renderer",label="HALF-RESOLUTION CLOUD LIGHT",help="Shade broad nearby stratocumulus at half size below 32 steps. Full-size edges. Extra pass can slow turns or first use. Requires Cloud Turn Coverage and Stratocumulus Resolved Light. OFF keeps normal lighting.",needs={"expS607","expS642"}}
-- Never enable a research feature just because it appears on a page.
X.rows[#X.rows+1]={key="expS696",flag="_S696LightStrideTrial",module="CloudDualCelestial632",label="ADAPTIVE CLOUD LIGHT SAMPLING",help="At 48 to 128 steps, nearby cloud samples can share light rays. Keeps full density sampling. Fine shadows may soften. Requires independent Sun / Moon light. First use can pause. OFF traces light at every sample.",needs={"expS632"}}
-- All selected dependencies are explicit, including the wet-light chain.
local install={}
for _,id in ipairs({
  584,590,592,593,595,596,597,598,599,600,601,602,603,604,605,
  607,"608Ambient",614,621,629,630,631,632,634,635,636,637,638,
  640,642,643,644,645,657,658,660,661,662,665,666,667,668,669,"669B",671,"672Layers"
}) do install["expS"..id]=true end

-- Ordinary cloud draws using these extensions need the verified cloud
-- specialization. The menu describes fallback without changing the saved
-- selection or disabling independent fragment and simulation paths.
local specialized={}
for _,id in ipairs({595,597,598,599,600,601,602,603,604,605,607,630,631,
                    632,634,635,636,637,638,642,644,666,"669B",695,696}) do
  specialized["expS"..id]=true
end
local modules={}
for _,r in ipairs(X.rows) do
  if specialized[r.key] then
    r.specialized=true
    if r.key~='expS631' then
      r.help="Requires a verified shader on llvmpipe or the optional Desktop Cloud Shaders test. FALLBACK keeps this choice with standard rendering. "..r.help
    end
  end
  X.byKey[r.key]=r
  X.keys[#X.keys+1]=r.key
  r.default=install[r.key] and "on" or "off"
  if r.module~='renderer' then modules[#modules+1]=r end
end

-- Flatten once. Deep wet and fragment dependency diamonds used to recurse
-- through the same settings hundreds of times on every draw. The conditional
-- branches are selected anew on every edit, even if a stored flag is dormant.
local function requirements(key,withLight)
  local seen,visiting,out={},{},{}
  local function visit(k)
    if seen[k] then return end
    assert(not visiting[k],"Circular Fronts setting "..k)
    visiting[k]=true
    local row=assert(X.byKey[k],"Unknown Fronts setting "..k)
    for _,d in ipairs(row.needs) do visit(d) end
    if withLight and (k=="expS599" or k=="expS601") then
      visit("expS600")
      if k=="expS601" then visit("expS599") end
    end
    visiting[k]=nil
    seen[k]=true
    if k~=key then out[#out+1]=k end
  end
  visit(key)
  return out
end
for _,r in ipairs(X.rows) do
  r.baseNeeds=requirements(r.key,false)
  r.litNeeds=requirements(r.key,true)
  if install[r.key] then
    for _,key in ipairs(r.litNeeds) do assert(install[key],"Missing Fronts default "..key) end
  end
end
for key in pairs(install) do assert(X.byKey[key],"Unknown Fronts default "..key) end
local function selected(S,key,snapshot)
  if snapshot then return snapshot[key] end
  return S.get(key)=="on"
end
function X.blocked(S,key,snapshot)
  local r=X.byKey[key]
  if not r then return nil end
  local deps=selected(S,"expS598",snapshot) and r.litNeeds or r.baseNeeds
  for _,k in ipairs(deps) do
    if not selected(S,k,snapshot) then return k:sub(4):upper() end
  end
  return nil
end
function X.status(S,key)
  if S.get(key)~='on' then return 'OFF' end
  if key=='expEarlyCloudCull' then
    if S.weatherStyle and S.weatherStyle()~='front3d' then return 'ON / FRONTS ONLY' end
    return S.get('clouds')=='off' and 'ON / CLOUDS OFF' or 'ON'
  end
  if S.frontStyleEnabled and not S.frontStyleEnabled() then return 'ON / FRONTS ONLY' end
  local r=X.byKey[key]
  if S.get('clouds')=='off' and not (r and r.independentOfClouds) then return 'ON / CLOUDS OFF' end
  local b=X.blocked(S,key)
  if b then return 'ON / NEEDS '..b end
  -- The renderer already excludes these two queues during early culling.
  -- Keep committed fragments and their lifecycle flags intact.
  if (key=='expS649' or key=='expS650') and S.get('expEarlyCloudCull')=='on' then return 'ON / CULL BLOCKS' end
  if key=='expS588' and S.get('expS629')=='on' then return 'ON / S629 WINS' end
  if key=='expS591' and S.get('expS665')=='on' and not X.blocked(S,'expS665') then return 'ON / VIA S665' end
  local graphics=love and love.graphics
  if r and (r.specialized or key=='expS671GPU') and graphics and graphics.getRendererInfo then
    local ok,_,_,_,device=pcall(graphics.getRendererInfo)
    local software=ok and tostring(device):lower():find("llvmpipe",1,true)
    if software then
      if key=='expS671GPU' then return 'ON / SOFTWARE' end
    else
      local trial=S.get('expS671GPU')=='on' and not X.blocked(S,'expS671GPU')
      if ok and (trial or key=='expS631') and V and V.require then
        local receiver=V.require('ResidentCloudProgram555')
        if receiver and receiver.supports671 and receiver.supports671(graphics) then
          return trial and 'ON / GPU TEST' or 'ON / COMPACT'
        end
      end
      return 'ON / FALLBACK'
    end
  end
  return 'ON'
end
-- Apply selected defaults and saved choices. Untouched OFF
-- flags are left at their source defaults, allowing isolated developer QA to
-- set a raw flag deliberately without the UI overwriting the fixture.
-- Module flags belong to the root Weather FX namespace and can be used
-- before the first draw. Renderer flags belong to the live renderer only.
local moduleManaged={}
local spare677
local function apply(rows,renderer,S,resolver)
  if not S or not S.get then return end
  local fronts=S.frontStyleEnabled()
  local clouds=fronts and S.get('clouds')~='off'
  -- Take one consistent set of choices per full renderer sync. Dependencies
  -- include rows later in the list. Refill every entry even within a frame,
  -- and never lend this buffer to a nested sync during release/resume.
  -- Simulation-only lists can reference absent renderer rows, so read live.
  local snapshot
  if rows==X.rows then
    snapshot=spare677 or {}
    spare677=nil
    for _,r in ipairs(rows) do snapshot[r.key]=S.get(r.key)=='on' end
  end
  if renderer then
    renderer._s606Managed=renderer._s606Managed or {}
    -- Early culling is a separate, optional control in Fronts.
    renderer._S606EarlyCloudCull=S.get('expEarlyCloudCull')=='on' and S.get('clouds')~='off'
      and fronts
  end
  for _,r in ipairs(rows) do
    local managed=r.module=='renderer' and renderer._s606Managed or moduleManaged
    local on=selected(S,r.key,snapshot)
    local active=fronts and (clouds or r.independentOfClouds)
    if (on and active) or managed[r.key] or (S.keyRevision and S.keyRevision(r.key)>0) then
      local target=r.module=='renderer' and renderer or resolver(r.module)
      if target then
        local was=target[r.flag]==true
        target[r.flag]=active and on and not X.blocked(S,r.key,snapshot) or false
        managed[r.key]=true
        if ((r.key=='expS642' or r.key=='expS607' or r.key=='expS695') and was and not target[r.flag]) or
            (r.key=='expS646' and not was and target[r.flag]) then
          local light=V and V.peek and V.peek('CloudLight695')
          if light then light.release() end
        end
        if r.key=='expS666' and was and not target[r.flag] and target.release666 then target.release666() end
        if r.key=='expS669' and was and not target[r.flag] and target.stop669 then target.stop669() end
        if r.key=='expS617Upload' and not target[r.flag] and target._s617GPU then target._s617GPU:clear();target._s617GPU=nil end
        if r.key=='expS618' and was and not target[r.flag] and target._s618Module then target._s618Module.release() end
        if r.key=='expS646' and was and not target[r.flag] then
          local pop=resolver('AmbientPopulation559');if pop and pop.clearFragments646 then pop.clearFragments646() end
        end
        if r.key=='expS648' and was and not target[r.flag] and target._s648Module then target._s649Plan=nil;target._s648Module.reset(resolver('AmbientPopulation559')) end
        if r.key=='expS647' and was and not target[r.flag] then
          local pop=resolver('AmbientPopulation559');if pop and pop._s647GPU then pop._s647GPU:clear();pop._s647GPU=nil end
        end
        -- On load the first draw can precede the first population update.
        -- Resume only after dependency, style and clouds checks above.
        if r.key=='expS656' and target[r.flag] and target.resumeFragments656 then
          target.resumeFragments656()
        end
      end
    end
  end
  if snapshot then spare677=snapshot end
end
function X.sync(renderer,S,resolver)
  apply(X.rows,renderer,S,resolver)
end
-- EngineRuntime invokes this on settings, style and save changes before
-- the first simulation tick. No renderer or second module cache is needed.
function X.syncSimulation(S,resolver)
  apply(modules,nil,S,resolver)
end
-- A style switch can stop all future 3D draws. Apply the edge immediately
-- to existing owners only, including resource release and fragment pause.
function X.syncLoaded(S,peek)
  local bridge=peek('DramalessAtmos')
  local renderer=bridge and bridge._cin
  -- A style switch can leave the renderer idle during a clear opening.
  -- Invalidate its settings snapshot even before the next 3D draw.
  if renderer then renderer._standardRevision=nil end
  apply(renderer and X.rows or modules,renderer,S,peek)
end
return X
