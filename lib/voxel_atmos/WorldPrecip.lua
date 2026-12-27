-- ============================================================================
-- INDEPENDENT WORLD-SPACE WEATHER PARTICLES
-- ============================================================================
-- Architecture (absolute rules):
--   WORLD → WEATHER STATE / WIND → PARTICLE SIM → individual {x,y,z,vx,vy,vz,life}
--   Wind is world-space and NOT CAMERA-relative; camera rotation/orientation
--   may only change what is visible, never the direction particles physically travel.
--   Camera only *views* particles (billboard). Camera never parents or orients the sim.
--   Player position only *streams* the active volume; particles do not inherit player motion.
--   Each rain/snow/grain particle has its own position, velocity, lifetime, size, seed.
--   Respawn uses world coords around player focus — never "in front of camera".
--   Off-screen particles keep integrating until lifetime/range ends.
-- ============================================================================
--
-- WHY THIS FILE WAS REWRITTEN (4.28.69) — read before "simplifying" anything.
--
-- 1. THIS MODULE DID NOT LOAD AT ALL UNDER LUAJIT.
--    The old `hash()` helper used `~`, `>>` and `&`. Those are Lua 5.3
--    operators. LuaJIT is 5.1 and has no bitwise operators at all — it has the
--    `bit` library instead. So the file was a *compile* error, `V.require
--    ("WorldPrecip")` threw, `WorldPrecip` stayed nil forever, and
--    CinematicAtmos silently took its `else` branch: `drawRain` and, since
--    4.28.68 disabled `drawSnow3D`, no 3D snow of any kind. Every "the snow is
--    a flat overlay" report traces to this one line. `hash()` was never called
--    by anything, so nothing else hinted at it. It is gone; the float-only
--    `fhash()` below replaces it and is Lua 5.1-safe.
--
-- 2. FOUR FUNCTIONS WERE CALLED BUT NEVER DEFINED.
--    `far()`, `addGroundSnow()`, `spawnGrainAt()` were plain nil globals, and
--    `getGrainShader` was called ~16 lines above its `local function`
--    declaration (so it resolved as a nil global too). `WP.update` and
--    `WP.draw` share one `protected-call` in CinematicAtmos, so each of these aborted
--    the whole frame's precipitation with no log line. Even on a Lua 5.4 host
--    where the file compiles, rain died on its first particle. All four are
--    defined now, and every helper is declared before its first use.
--
-- 3. `ensureGSnow()` existed and was never called, so `gsnow.n` stayed 0,
--    `gsnow.active` was never assigned, and ground accumulation could not draw.
--
-- 4. THE DRAW PATH ALLOCATED ~25,000 LUA TABLES PER FRAME.
--    `verts[#verts+1] = { ... }` per vertex, plus a fresh `push` closure per
--    particle. At the snow cap that is 4200 x 6 tables + 4200 closures every
--    frame — the GC, not the GPU, was the ceiling. Vertices now go into a
--    persistent preallocated buffer that is mutated in place and uploaded as a
--    prefix (`setVertices(buf, 1, n)` + `setDrawRange`). Steady-state
--    allocation in the draw path is zero.
--
-- 5. SNOW SPENT ITS BUDGET WHERE IT COULD NOT BE SEEN.
--    720-unit radius against rain's known-good 220. Area goes as r^2, so ~90%
--    of flakes lived past the distance where a sub-unit billboard covers less
--    than a pixel — paying full sim + vertex cost to render nothing, while the
--    space you actually walk through was empty. Snow now uses a 300-unit volume
--    with radial sampling biased hard toward the focus, so the budget lands
--    within arm's reach and out to the fog line. See SNOW_RADIAL_BIAS.
--
-- 6. FLAKES EVAPORATED IN MID-AIR. `maxLife` was a flat 3.5-10.5s while the
--    spawn ceiling was up to 300 units at ~8 units/s of fall. Most flakes
--    expired well above head height and were recycled — which is precisely the
--    "screensaver" read: snow that never arrives anywhere. Lifetime is now
--    *derived* from the fall: time-to-ground plus a margin. Flakes land.
--
-- 7. `snow.rot` / `snow.spin` were simulated every frame and then never used by
--    the renderer. Every flake drew as the same axis-aligned soft blob. The
--    billboard basis is rotated now, so flakes tumble.
--
-- Rain's authored density, streak geometry, spawn field, fall speed and wind
-- response remain the known-good reference. 8.5.5 only removes the later fixed
-- 45-second residency floor so maxLife is again bounded by the real
-- cloud-to-ground trip. The cloud bank lives in CinematicAtmos.drawClouds and
-- is not touched here; snow's spawn ceiling only *reads* a deck height so
-- flakes fall out of the bank instead of out of a fixed slab.
-- ============================================================================

local V = ...
V.safeCall = V.safeCall or pcall

local floor, sqrt, abs, min, max = math.floor, math.sqrt, math.abs, math.min, math.max
local sin, cos, random = math.sin, math.cos, math.random
local PI2 = math.pi * 2

local WP = {}
do local ok,w=pcall(V.require,"ResourceWarmup");if ok then WP._warmup=w end end
function WP._warmRequest(name)local W=WP._warmup;if W and W.request then W.request(name) end end
function WP._warmFirstUse(name)local W=WP._warmup;if W and W.firstUse then W.firstUse(name) end end
function WP._warmCreated(name,ok)local W=WP._warmup;if W and W.created then W.created(name,ok) end end
local lastStreamFocus = nil  -- persistent {x,y,z}; mutated, never reallocated per frame

-- 8.1.79: procedural draw/probe option vectors are persistent. The procedural
-- backends consume them synchronously and never retain them, so this removes
-- hot-frame eye/wind/tint table churn without changing any weather counts,
-- distances, wind, tint, collision probes or rendered-world ownership.
WP._procScratch={
  zero3={0,0,0},
  rainProbe={eye={0,0,0},wind={0,0},tint={1,1,1}},
  rainDraw={eye={0,0,0},wind={0,0},tint={1,1,1}},
  snowProbe={eye={0,0,0},wind={0,0},tint={1,1,1}},
  snowDraw={eye={0,0,0},wind={0,0},tint={1,1,1}},
  grainFocus={0,0,0},
  grainProbe={eye={0,0,0},wind={0,0},tint={1,1,1}},
  grainDraw={eye={0,0,0},wind={0,0},tint={1,1,1}},
}
function WP._airModule672()
  if WP._module672==nil then
    local ok,m=pcall(function() return V.require("FrontPrecipContact661").airModule() end)
    WP._module672=ok and m or false
  end
  return WP._module672
end
function WP._shader672(src)
  local air=WP._airModule672()
  if air then return air.compile(src) end
  return love.graphics.newShader(src)
end
function WP._procVectors(o,ex,ey,ez,wx,wz,r,g,b)
  o.air672=WP._field672
  local e,w,t=o.eye,o.wind,o.tint
  e[1],e[2],e[3]=ex,ey,ez
  w[1],w[2]=wx or 0,wz or 0
  t[1],t[2],t[3]=r or 1,g or 1,b or 1
  return o
end

-- ---------------------------------------------------------------------------
-- TUNABLES
-- ---------------------------------------------------------------------------
-- Rain values are the shipped ones and are not to be retuned here.
-- RAIN, brought to parity with snow in 4.28.72.
--
-- Rain was already genuinely 3D -- world-space streaks with real depth -- and
-- was deliberately left untouched through the snow rework because it was the
-- known-good reference. Measuring it the same way snow was measured showed it
-- shared two of snow's structural problems, just less severely:
--
--   * radial density spread 1.41x inner-to-outer (snow is 1.08x). The 20-layer
--     spawn scheme sampled roughly uniformly in RADIUS, so density fell off as
--     1/r and drops bunched toward the player.
--   * a fixed 900-drop budget over a fixed 220-unit disk, so a wider render
--     distance stretched the same drops thinner instead of raining on more of
--     the world.
--
-- Both now work the way snow does: uniform per-AREA sampling, count derived
-- from rendered tiles, radius following the camera far plane.
local RAIN_MAX = 12000
-- Heavy-weather (HEAVY / PRIML) spawn & fall scale; 1 = normal rain.
local RAIN_HEAVY_SPAWN_MUL = 1.0
local RAIN_HEAVY_FALL_MUL = 1.0
-- Rain at 2.0/tile read as a light drizzle beside snow's 8.0. Rain streaks are
-- also on screen for far less time than a flake (they fall ~8x faster), so the
-- same nominal density looks thinner. 6.0 measured.
local RAIN_PER_TILE = 18.0
local STREAM_RADIUS = 220
local STREAM_R2 = STREAM_RADIUS * STREAM_RADIUS
-- Rain deck, matching snow's single-deck approach.
local RAIN_CEIL = 26 -- original pre-8.1.22 deck; menu scale selects 100%/150%
local RAIN_CEIL_SPAN = 90

-- Tripled from 600. Note the per-family multipliers below already push past
-- this cap (sand 1.8x0.7 = 1.26), so the CAP is what decides the practical
-- on-screen count for sand and hail -- raising the multipliers alone would have
-- changed nothing. Measured practical counts per 1000 square units before ->
-- after: sand 1.7 -> 5.2, dust 1.4 -> 4.2, ash 0.9 -> 2.6, debris 1.5 -> 4.5.
local GRAIN_MAX = 3600
-- Hail runs on the grain pool but needs far more of them. 600 stones spread
-- over the whole streaming volume rendered as a handful of dots drifting past
-- -- nothing like a hailstorm. Hail is also the cheapest grain to draw (no
-- tumble, tight quads), so the extra count is affordable.
-- Hail is small and sparse-looking per stone, so it needs a higher count than
-- the other grain families to read as a hailstorm rather than a drizzle of
-- pellets.
local HAIL_MAX = 45000

-- Snow. Every one of these is reachable from WP.tune() because none of them
-- can be verified without a human looking at the screen.
--
-- ONE TILE IS 16 WORLD UNITS. CinematicAtmos's puddle and snow-pack scans both
-- index map cells as `cx * 16 + 8`, so that is the conversion for anything
-- expressed in tiles below.
local TILE = 16

-- Leaves are tiny real objects, but they must finish their perspective/readability
-- ramp BEFORE they cross the player. Keep the intrinsic leaf size unchanged;
-- only the presentation scale depends on current eye distance. The previous
-- linear stream-radius curve could leave a leaf at only ~60% of its intended
-- near-field card size until it was almost on top of the camera when the active
-- stream radius expanded. Use fixed world distances instead so camera far plane /
-- performance radius cannot change how large a leaf looks at arm's length.
-- 16 world units = one tile: full authored size by 4 tiles, distant depth cue
-- reached by 10 tiles. Smoothstep avoids a visible size kink at either boundary.
-- Kept as a WP method rather than additional chunk locals: this very large LuaJIT
-- module intentionally runs close to Lua 5.1's 200-local chunk limit.
function WP._leafDistanceScale(distance)
  local d=max(0,tonumber(distance) or TILE*10.0)
  local u=1-min(1,max(0,(d-TILE*4.0)/(TILE*6.0)))
  u=u*u*(3-2*u)
  return 0.50 + 2.10*u
end

-- Hard ceiling on live flakes. This is a budget, not a target: the actual count
-- is derived from the rendered area (see SNOW_PER_TILE) and clamped here.
-- Raised with the 3× stream radius so density holds over the larger disc
-- (area scales with r²; without this the field thins and the edge is still
-- walkable).
local SNOW_MAX = 100000

-- FLAKES PER TILE OF RENDERED GROUND, at full intensity.
--
-- This is the number that makes snow cover the world instead of following the
-- player. Deriving the count from area means a wider render distance gets
-- proportionally more flakes rather than stretching the same handful thinner --
-- "if the game is rendering more than normal, it should be snowing everywhere
-- there are rendered tiles". It is also how the rest of CinematicAtmos already
-- works: eachWeatherCell holds density per WORLD CELL constant and lets a
-- landscape viewport cover more cells.
-- 8.0 measured: at the default 300-unit radius that is ~8800 live flakes, just
-- inside SNOW_MAX. Raising it from 3.8 was not cosmetic -- at 3.8 a flake
-- reached the eye roughly once every several minutes, because spreading flakes
-- evenly over the whole rendered disk (correctly) puts far fewer of them within
-- arm's reach than the old near-biased spawn did. Density is the honest dial
-- for that, not a distribution that empties the map.
-- Slight trim vs old 32: 3× radius ≈ 9× area; 22/tile keeps a full sheet
-- under SNOW_MAX without the player walking into empty sky.
local SNOW_PER_TILE = 22.0

-- Radius of the simulated disk. Follows the camera far plane when the host
-- publishes one (same source NightSky and CelestialBodies use), so the snow
-- volume tracks whatever the host is actually rendering.
-- 3× previous defaults so the player cannot out-walk the snow volume.
-- Flakes are already active across the disc (pre-filled), not only at the
-- focus, so the next band is snowing before you reach it.
local SNOW_STREAM_RADIUS = 600
local SNOW_RADIUS_MIN = 320
-- DENSITY, NOT REACH, IS THE CONSTRAINT.
--
-- Particle counts are capped, so widening the disk does not add precipitation
-- -- it spreads the same amount thinner. At a 600-unit far plane a 900 cap
-- gives a 510-unit disk: snow drops to 2.82 flakes/tile and hail to 0.94, both
-- of which read as a thin scatter rather than weather.
--
-- 340 holds the density up while still covering the whole visible field. Past
-- roughly this range a particle is sub-pixel and the fog bed is what reads as
-- distance anyway, so the reach costs nothing and the density is what is seen.
-- Legacy regional precipitation ceiling. 8.1.92 deliberately does NOT use
-- this to clamp the player-local snow field; it remains for regional rain/hail
-- budgeting and the tuning/diagnostic surface.
local SNOW_RADIUS_MAX = 750
local SNOW_FAR_FRACTION = 1.15   -- inherited regional precipitation overlap factor

-- RADIAL SAMPLING EXPONENT.  rad = R * u^BIAS.
--
-- 0.5 is uniform density per unit AREA, which is what real snowfall is and what
-- "snowing all over the rendered world" means. Anything above 0.5 concentrates
-- flakes toward the focus.
--
-- 4.28.69 shipped 4.0 here, chasing near-field density for first person. That
-- was a mistake and it is worth writing down why, because the reasoning looked
-- sound: at 4.0 roughly 38% of live flakes sit within 25 units of you, which
-- reads on screen as a snow globe travelling with the player over an otherwise
-- clear world. Density near the camera is not something the spawn distribution
-- should manufacture -- perspective already delivers it, because near flakes
-- subtend far more screen area than far ones. Distribute uniformly and let the
-- projection do its job; if the near field still looks thin, the fix is more
-- flakes per tile, not a bias that empties the rest of the map.
local SNOW_RADIAL_BIAS = 0.5
local SNOW_MIN_R = 0.6      -- flakes may spawn essentially on top of the focus

-- Culling distance for the vertex build. The sim keeps running past this
-- (architecture rule: off-screen particles keep integrating); we only stop
-- emitting geometry for flakes that cannot cover a pixel.
local SNOW_DRAW_RADIUS = 750

-- Height of the falling column above the focus. ONE deck for the whole field,
-- not a per-flake value that scaled with spawn radius.
--
-- The old version gave near flakes a low ceiling and far flakes a tall one. That
-- silently skewed the standing population: a flake with a short column recycles
-- in a couple of seconds while one with a tall column lives ten times as long,
-- so even a uniform spawn ended up with far more live flakes far away. A single
-- deck height makes standing density match spawn density, which is the only way
-- uniform coverage actually stays uniform.
local SNOW_CEIL = 96 -- original pre-8.1.22 deck; menu scale selects 100%/150%
local SNOW_CEIL_SPAN = 64
local SNOW_LIFE_MARGIN = 1.15   -- safety margin over measured cloud-to-ground travel

-- 8.5.5 WIP: WORLD PARTICLE RESIDENCY.
-- Rain and snow are cloud-to-ground travellers, not persistent world objects.
-- Their maxLife is derived from the actual spawn height and fall speed and is
-- only a safety fuse; ground contact/range normally recycles them first.  Long
-- fixed minimums waste CPU work after a particle has already completed its
-- visible trip and duplicate the persistent puddle/SnowPack accumulation that
-- owns the ground state.  Sand/debris/ash retain their independent residency
-- policy because they can legitimately stay airborne/entrained much longer.
WP._worldParticleLifeMin = {
  rain = 0.0, snow = 0.0, hail = 45.0,
  sand = 60.0, debris = 120.0, ash = 120.0,
}
local LEAF_SETTLE_LIFE_FALLBACK = 90.0
function WP._worldParticleLife(kind, authored)
  return max(tonumber(authored) or 0, WP._worldParticleLifeMin[kind] or 0.0)
end

-- Face contact. A flake that passes within FACE_R of the eye is consumed and
-- leaves a melting speck. This is a *consequence of the simulation* — the
-- speck exists only because a real simulated flake really intersected the eye
-- sphere — not a screen-space overlay bolted on top. It is drawn as world
-- geometry in the same depth-tested pass as everything else.
-- A tile is 16 units, so a head is about 6 units across. 1.5 was a guess that
-- made contact vanishingly rare once the field became uniform; 3.0 is the
-- actual scale of the thing being hit. Measured at the default density this is
-- one flake on the face roughly every 10 seconds -- present, not constant.
local FACE_R = 3.0
local FACE_R2 = FACE_R * FACE_R
local FACE_MAX = 20
local FACE_LIFE = 1.35
local FACE_DIST = 0.55      -- how far off the eye the speck sits

-- Ground plane, measured down from the focus.
--
-- Was 1.5, which left flakes settling a tile above where the world's floor
-- reads. GROUND_EXTRA_TILES is the correction and is expressed in tiles rather
-- than raw units so it stays meaningful if the focus origin ever moves; raise
-- it to 2 if snow still stops short, drop it to 0 to restore the old plane.
local GROUND_EXTRA_TILES = 1
local GROUND_DROP = 1.5 + GROUND_EXTRA_TILES * TILE
-- Falling precipitation may cross the visual floor by only a tiny amount before
-- recycling. Persistent puddles and SnowPack, not buried particles, show buildup.
WP._precipGroundKillMargin = 0.25

-- ---------------------------------------------------------------------------
-- POOLS  (struct-of-arrays; index-parallel, never re-sorted)
-- ---------------------------------------------------------------------------
local rain = { n = 0, active=0, simActive=0, gpuActive=0, gpuFullVisual=false, simRadius=0, fieldBottomY=nil, cpuAnchorX=nil, cpuAnchorZ=nil, cpuAnchorCell=nil, clock={wall0=nil,sim0=nil,last=nil,updateWall=nil}, x={},y={},z={}, vx={},vy={},vz={}, hSpeed={}, life={}, maxLife={}, size={}, a={}, id={}, seed={}, grav={} }
local snow = { n = 0, active=0, simActive=0, gpuActive=0, gpuFullVisual=false, physicalNear=false, physicalNearRadius=0, simRadius=0, clock={wall0=nil,sim0=nil,last=nil}, x={},y={},z={}, vx={},vy={},vz={}, hSpeed={}, life={}, maxLife={}, size={}, a={}, ph={}, id={}, seed={}, rot={}, spin={}, y0={}, pathH={}, br={} }
-- kind: 1=hail, 2=sand, 3=debris/leaves, 4=ash, 5=black ash
local grain = { n = 0, active=0, x={},y={},z={}, vx={},vy={},vz={}, life={}, maxLife={}, size={}, a={}, kind={}, spin={}, id={}, seed={}, target={0,0,0,0}, simTarget={0,0,0,0}, gpuTarget={0,0,0,0}, gpuFullVisual={false,false,false,false}, physicalNear={false,false,false,false}, physicalNearRadius={0,0,0,0}, start={1,1,1,1}, simRadius={0,0,0,0}, visualRadius={0,0,0,0}, intensity={0,0,0,0}, hSpeed={}, leafSettled={},leafSettleT={},leafSettleLife={},leafNpcT={},leafWallT={},leafNeedsBirthCheck={} }
local nextId = 1
local function allocId()
  local id = nextId
  nextId = nextId + 1
  if nextId > 1e9 then nextId = 1 end
  return id
end

-- Ground snow patches (accumulate in snow, melt when not snowing).
local GSNOW_MAX = 4800
local gsnow = { n = 0, active=0, x={}, z={}, y={}, baseY={}, height={}, amount={}, size={}, kind={}, class={}, profile={},
  edgeW={}, edgeE={}, edgeN={}, edgeS={}, r1={},r2={},r3={},r4={},r5={},r6={},r7={},r8={} }
local gsnowCursor = 0
local groundSnowTarget = 0  -- 0..1 desired coverage from weather
local FOOT_MAX = 192
local foot = { active=0, x={},y={},z={}, angle={},size={},a={},side={},depression={} }

-- Ground wet marks: appear where a drop lands, dry after WET_LIFE seconds.
-- Splashes are brief. 1.0s made every impact linger as a puddle.
local WET_LIFE = 0.42
local WET_MAX = 1400
-- style: 1=soil/default, 2=vegetation, 3=hard/roof-adjacent, 4=water, 5=ice
local wet = { n = 0, active = 0, x={}, z={}, y={}, age={}, life={}, size={}, a={}, style={} }
local wetCursor = 0

-- Melting specks on the eye, seeded only by real flake/eye intersections.
local face = { n = 0, active = 0, dx={}, dy={}, dz={}, age={}, size={}, seed={} }
local faceCursor = 0
local faceHitTotal = 0

-- Fate counters. A flake that expires in mid air never arrived anywhere, and a
-- field where most flakes do that is the thing that reads as a screensaver.
-- These are on the debug line so the ratio is checkable at a glance, and the
-- test suite asserts on them -- ground-snow coverage cannot stand in for this,
-- because ambient scatter seeds drifts whether or not a single flake lands.
-- Drops that finished on the ground. Counted separately from the wet-mark pool
-- because that pool is ALSO fed by ambient scatter across the rain volume, so
-- "are there splashes alive" is true whether or not a single drop ever lands.
-- A test asserting on pool occupancy passed cleanly with ground impacts deleted
-- entirely -- exactly the way ground-snow coverage failed to witness flakes
-- landing.
local rainLanded = 0
local snowLanded = 0
local snowExpiredAir = 0
WP._hailGroundContacts=WP._hailGroundContacts or 0

-- Deepest a flake has actually descended below the focus, in world units.
-- Exists because GROUND_DROP is a constant, and a constant is exactly the kind
-- of thing a test can assert on without proving the simulation honours it --
-- removing a whole tile of fall depth changed no test result at all until this
-- was added. What matters is where flakes REACH, not what the constant says.
local snowDeepest = 0

local rainMesh, snowMesh, wetMesh, grainMesh, gsnowMesh, footMesh, faceMesh
local shaderCache = {}
local simTime = 0
WP._animationPaused=false
-- 8.1.77 rain phase clock: procedural rain must not inherit short gameplay
-- update stalls while the player presses against a map edge or rotates in place.
-- Use a monotonic wall clock when the host exposes one, with simTime fallback for
-- deterministic/headless hosts. CPU rain gets the same bounded wall-delta catch-up.
function WP._rainVisualTime()
  local c=rain.clock
  local wall=nil
  if love and love.timer and type(love.timer.getTime)=="function" then
    local ok,v=V.safeCall(love.timer.getTime)
    if ok and tonumber(v) then wall=tonumber(v) end
  end
  if wall then
    if c.wall0==nil then c.wall0=wall;c.sim0=simTime end
    if WP._animationPaused then
      if c.pauseWall==nil then c.pauseWall=wall end
      if c.last==nil then c.last=simTime end
      return c.last
    end
    if c.pauseWall~=nil then
      c.wall0=(tonumber(c.wall0) or wall)+(wall-c.pauseWall)
      c.pauseWall=nil
    end
    local t=(tonumber(c.sim0) or simTime)+(wall-(tonumber(c.wall0) or wall))
    if c.last and t<c.last then t=c.last end
    c.last=t
    return t
  end
  c.last=simTime
  return simTime
end
-- 8.1.83 snow presentation clock: the procedural snow field must advance from
-- monotonic presentation time just like rain. Raw simulation dt can arrive in
-- uneven chunks on low-power hosts, which makes an otherwise continuous shader
-- visibly step. This changes no fall-speed coefficient or wind equation.
function WP._snowVisualTime()
  local c=snow.clock
  local wall=nil
  if love and love.timer and type(love.timer.getTime)=="function" then
    local ok,v=V.safeCall(love.timer.getTime)
    if ok and tonumber(v) then wall=tonumber(v) end
  end
  if wall then
    if c.wall0==nil then c.wall0=wall;c.sim0=simTime end
    if WP._animationPaused then
      if c.pauseWall==nil then c.pauseWall=wall end
      if c.last==nil then c.last=simTime end
      return c.last
    end
    if c.pauseWall~=nil then
      c.wall0=(tonumber(c.wall0) or wall)+(wall-c.pauseWall)
      c.pauseWall=nil
    end
    local t=(tonumber(c.sim0) or simTime)+(wall-(tonumber(c.wall0) or wall))
    if c.last and t<c.last then t=c.last end
    c.last=t
    return t
  end
  c.last=simTime
  return simTime
end

function WP._rainFrameDt(inputDt)
  local c=rain.clock
  local d=tonumber(inputDt) or 0
  if d<0 then d=0 end
  if WP._animationPaused then
    if love and love.timer and type(love.timer.getTime)=="function" then
      local ok,v=V.safeCall(love.timer.getTime)
      if ok and tonumber(v) then c.updateWall=tonumber(v) end
    end
    return 0
  end
  if love and love.timer and type(love.timer.getTime)=="function" then
    local ok,v=V.safeCall(love.timer.getTime)
    if ok and tonumber(v) then
      local now=tonumber(v)
      if c.updateWall~=nil then
        local wd=now-c.updateWall
        if wd>=0 and wd<2.0 then d=math.max(d,wd) end
      end
      c.updateWall=now
    end
  end
  if d>0.25 then d=0.25 end
  return d
end
local lastEye = nil          -- filled by draw(); update() uses it for face hits
local lastLookY = nil        -- sine of the look pitch, from eye -> focus

-- CAMERA MODE. The host does not publish its voxel tilt, but it publishes eye
-- and focus, and the look pitch between them separates the settings cleanly:
--
--     tilt 15  -75 deg     tilt 75    -21 deg
--     tilt 35  -60 deg     3rd person -22 deg
--     tilt 50  -45 deg     1st person   0 deg
--
-- -32 degrees splits {15, 35, 50} from {75, 3rd, 1st}, which is the division
-- the weather should follow: the steep map-like tilts are looking DOWN at the
-- world and want the flat overhead treatment, while 75 / 3rd / 1st are looking
-- THROUGH it and want the immersive first-person one.
local IMMERSIVE_SIN = -0.5299   -- sin(-32 degrees)
local lastFar = nil          -- filled by draw(); the host's camera far plane
local drawnSnowVerts = 0
local drawnRainVerts = 0
-- A family can be healthy with zero visible vertices when the 4.33.1+ rear-camera
-- culling proves every simulated particle is outside the view. Ownership must
-- follow draw-path health, not vertex count, or the flat 2D fallback appears on
-- top of an otherwise healthy 3D storm whenever a family is fully culled.
local drawnSnowHealthy = false
local drawnRainHealthy = false
-- Per-family geometry/health on the last 3D draw.
-- kind: 1=hail, 2=sand, 3=debris/leaves, 4=ash.
local drawnGrainVerts = { [1]=0, [2]=0, [3]=0, [4]=0 }
local drawnGrainHealthy = { [1]=false, [2]=false, [3]=false, [4]=false }

-- ---------------------------------------------------------------------------
-- MATH HELPERS
-- ---------------------------------------------------------------------------

-- Float-only hash. Replaces the 5.3-bitwise version that would not compile
-- under LuaJIT. Deterministic per (i, salt), 0..1, no integer ops.
local function fhash(i, salt)
  local n = (i * 0.6180339887 + salt * 0.7548776662) * 43758.5453
  return n - floor(n)
end

-- Sine lookup. Snow turbulence is 3 trig calls per flake per frame; at the cap
-- that is ~12,600 libm calls a frame for a wobble nobody can measure to the
-- fourth decimal. A 1024-entry table is visually identical and much cheaper.
local SIN_N = 1024
local SIN_TAB = {}
for i = 0, SIN_N - 1 do SIN_TAB[i] = sin(i * PI2 / SIN_N) end
local SIN_SCALE = SIN_N / PI2
local COS_OFF = floor(SIN_N * 0.25)
local function fsin(a)
  return SIN_TAB[floor(a * SIN_SCALE) % SIN_N]
end
local function fcos(a)
  return SIN_TAB[(floor(a * SIN_SCALE) + COS_OFF) % SIN_N]
end

-- Was called on every rain and grain particle every frame and never existed.
-- Squared compare; no sqrt.
local function far(x, z, px, pz)
  local dx, dz = x - px, z - pz
  return (dx * dx + dz * dz) > STREAM_R2
end

local function steerHorizontalCached(vx, vz, dirX, dirZ, speed, amount)
  amount = math.max(0, math.min(1, tonumber(amount) or 0))
  speed = tonumber(speed) or 0
  if amount <= 0 or speed < 1e-5 then return vx, vz end
  local tx, tz = dirX * speed, dirZ * speed
  return vx + (tx-vx)*amount, vz + (tz-vz)*amount
end
local function steerHorizontal(vx, vz, dirX, dirZ, amount)
  return steerHorizontalCached(vx,vz,dirX,dirZ,math.sqrt(vx*vx+vz*vz),amount)
end


-- ---------------------------------------------------------------------------
-- POOL GROWTH
-- ---------------------------------------------------------------------------
local function ensureRain(n)
  while rain.n < n do
    local i = rain.n + 1
    rain.x[i], rain.y[i], rain.z[i] = 0, 0, 0
    rain.vx[i], rain.vy[i], rain.vz[i], rain.hSpeed[i] = 0, -1, 0, 0
    rain.life[i], rain.maxLife[i] = 0, 1
    rain.size[i], rain.a[i] = 1, 1
    rain.id[i], rain.seed[i], rain.grav[i] = 0, 0, 18
    rain.n = i
  end
end

local function ensureSnow(n)
  while snow.n < n do
    local i = snow.n + 1
    snow.x[i], snow.y[i], snow.z[i] = 0, 0, 0
    snow.vx[i], snow.vy[i], snow.vz[i], snow.hSpeed[i] = 0, -1, 0, 0
    snow.life[i], snow.maxLife[i] = 0, 1
    snow.size[i], snow.a[i], snow.ph[i] = 1, 1, 0
    snow.id[i], snow.seed[i] = 0, 0
    snow.rot[i], snow.spin[i] = 0, 0
    snow.y0[i], snow.pathH[i] = 0, 100
    snow.br[i] = 1
    snow.n = i
  end
end

local function ensureGrain(n)
  while grain.n < n do
    local i = grain.n + 1
    grain.x[i], grain.y[i], grain.z[i] = 0, 0, 0
    grain.vx[i], grain.vy[i], grain.vz[i] = 0, -1, 0
    grain.life[i], grain.maxLife[i] = 0, 1
    grain.size[i], grain.a[i] = 1, 1
    grain.kind[i], grain.spin[i] = 2, 0
    grain.id[i], grain.seed[i] = 0, 0
    grain.hSpeed[i] = 0
    grain.leafSettled[i], grain.leafSettleT[i], grain.leafSettleLife[i] = false, 0, 0
    grain.leafNpcT[i], grain.leafWallT[i] = 0, 0
    grain.leafNeedsBirthCheck[i] = false
    grain.n = i
  end
end


-- 8.1.54 residency trim. Kept on WP rather than as another main-chunk local:
-- this module is already at Lua 5.1/LuaJIT's hard 200-local chunk limit.
function WP._trimPool(pool,n,kind)
  n=max(0,floor(tonumber(n) or 0))
  if (pool.n or 0)<=n then return end
  local fields
  if kind=="rain" then
    fields={'x','y','z','vx','vy','vz','hSpeed','life','maxLife','size','a','id','seed','grav'}
  elseif kind=="snow" then
    fields={'x','y','z','vx','vy','vz','hSpeed','life','maxLife','size','a','ph','id','seed','rot','spin','y0','pathH','br'}
  else
    fields={'x','y','z','vx','vy','vz','life','maxLife','size','a','kind','spin','id','seed','hSpeed','leafSettled','leafSettleT','leafSettleLife','leafNpcT','leafWallT','leafNeedsBirthCheck'}
  end
  for fi=1,#fields do
    local k=fields[fi];local old=pool[k];local fresh={}
    for i=1,n do fresh[i]=old[i] end
    pool[k]=fresh
  end
  pool.n=n
end

local function ensureGSnow()
  while gsnow.n < GSNOW_MAX do
    local i = gsnow.n + 1
    gsnow.x[i], gsnow.z[i], gsnow.y[i], gsnow.baseY[i], gsnow.height[i] = 0, 0, 0, 0, 0
    gsnow.amount[i], gsnow.size[i], gsnow.kind[i], gsnow.class[i], gsnow.profile[i] = 0, 1, "ground", "ground", "full"
    gsnow.edgeW[i], gsnow.edgeE[i], gsnow.edgeN[i], gsnow.edgeS[i] = 0, 0, 0, 0
    gsnow.r1[i],gsnow.r2[i],gsnow.r3[i],gsnow.r4[i]=1,1,1,1
    gsnow.r5[i],gsnow.r6[i],gsnow.r7[i],gsnow.r8[i]=1,1,1,1
    gsnow.n = i
  end
end

local function ensureWet()
  while wet.n < WET_MAX do
    local i = wet.n + 1
    wet.x[i], wet.z[i], wet.y[i] = 0, 0, 0
    wet.age[i], wet.life[i], wet.size[i], wet.a[i], wet.style[i] = 99, WET_LIFE, 1, 0, 1
    wet.n = i
  end
end

local function ensureFace()
  while face.n < FACE_MAX do
    local i = face.n + 1
    face.dx[i], face.dy[i], face.dz[i] = 0, 1, 0
    face.age[i], face.size[i], face.seed[i] = 99, 1, 0
    face.n = i
  end
end

local settingsModule, qualityModule, sceneModule, windModule, leafPhysicsModule, snowPackModule, hostVoxelSceneModule, hostTileShapeModule
local environmentSurfaceModule, particleBatcherModule

local function environmentSurface()
  if environmentSurfaceModule~=nil then return environmentSurfaceModule or nil end
  local ok,m=V.safeCall(V.require,"EnvironmentSurface")
  environmentSurfaceModule=(ok and m) or false
  return environmentSurfaceModule or nil
end

local function particleBatcher()
  if particleBatcherModule~=nil then return particleBatcherModule or nil end
  local ok,m=V.safeCall(V.require,"ParticleBatcher")
  particleBatcherModule=(ok and m) or false
  return particleBatcherModule or nil
end

-- ---------------------------------------------------------------------------
-- DEPOSITS  (ring buffers — bounded, no allocation, no compaction)
-- ---------------------------------------------------------------------------
WP._worldInteractionPrecip=nil
function WP._interactionPrecip()
  if WP._worldInteractionPrecip~=nil then return WP._worldInteractionPrecip or nil end
  local ok,m=V.safeCall(V.require,"WorldInteractionPrecip")
  WP._worldInteractionPrecip=(ok and m) or false
  return WP._worldInteractionPrecip or nil
end
local function addWetMark(x, y, z, size, kind, class, art)
  local PI=WP._interactionPrecip()
  local material,style,sizeMul,life,alphaMul="soil",1,.70,.30,.78
  if PI and PI.impactProfile then material,style,sizeMul,life,alphaMul=PI.impactProfile(kind,class,art) end
  local ES=environmentSurface()
  if material~="water" and ES and ES.depositWet then
    -- Keep the probe and the rendered mark local. Persistent wetness
    -- belongs in the same canonical space EngineRuntime samples.
    local f=WP._contact661
    local ok,accepted=V.safeCall(ES.depositWet,x,z,0.035+(size or .4)*.018,material,f and f.ox,f and f.oz)
    if ok and accepted==false then return false end
  end
  ensureWet();wetCursor=wetCursor%WET_MAX+1;local i=wetCursor
  wet.x[i],wet.z[i],wet.y[i]=x,z,y;wet.age[i]=0;wet.life[i]=life or WET_LIFE;wet.style[i]=style or 1
  wet.size[i]=max(.16,(size or .4)*sizeMul*(.55+random()*.5));wet.a[i]=(.30+random()*.35)*alphaMul
  if wetCursor>wet.active then wet.active=wetCursor end;return true
end

-- SPLASHES menu row (same as 2D). Cached 1s.
local splashOn, splashAt = true, -1
local function splashesEnabled()
  if simTime - splashAt < 1.0 then return splashOn end
  splashAt = simTime
  splashOn = true
  local S = settingsModule()
  if S and S.is and S.is("splash", "off") then splashOn = false end
  return splashOn
end

-- Was a nil global. Called wherever a flake reaches the ground plane.
local function addGroundSnow(x, y, z, size)
  -- Visible 3D snow splash/spot discs remain disabled by player request, but
  -- the sparse environment engine still records snow depth for temperature,
  -- melting, future footprints and other systems without allocating a draw object.
  local ES=environmentSurface()
  if ES and ES.depositSnow then V.safeCall(ES.depositSnow,x,z,0.020+(size or .4)*.010) end
  return
end

local function addFaceHit(dx, dy, dz, size)
  ensureFace()
  local l = sqrt(dx * dx + dy * dy + dz * dz)
  if l < 1e-4 then return end
  faceCursor = faceCursor % FACE_MAX + 1
  local i = faceCursor
  face.dx[i], face.dy[i], face.dz[i] = dx / l, dy / l, dz / l
  face.age[i] = 0
  -- A speck sits FACE_DIST (0.55) units from the eye, so its apparent size is
  -- enormous for its world size -- at 0.16x a rain drop it rendered as a white
  -- blob covering a fifth of the frame. Caught by rasterizing a real
  -- VERDANT_RAIN frame and looking at it; no simulation test can see this,
  -- because the speck is exactly where the sim intends.
  --
  -- Sized so a droplet subtends a few degrees, not fifty, and hard-capped so a
  -- large drop cannot produce a large smear.
  face.size[i] = max(0.006, min(0.030, (size or 0.5) * 0.014))
  face.seed[i] = random()
  faceHitTotal = faceHitTotal + 1
  if faceCursor > face.active then face.active = faceCursor end
end

-- ---------------------------------------------------------------------------
-- SPAWNERS
-- ---------------------------------------------------------------------------

-- Absolute lower emission band of the live 3D cloud deck. Set once per update
-- by CinematicAtmos from the same deckY0/deckYSpan used to draw the clouds.
-- nil means the host/profile did not publish a deck, so legacy heights remain a
-- safe fallback instead of making precipitation disappear.
local precipDeckY = nil
local precipDeckSpan = nil
-- Exact load-bearing world support for the current precipitation frame.
-- Camera/focus Y is not floor authority in FPV/orbit modes. SnowPack/VoxelScene
-- refresh this before any rain/snow/grain spawn or recycle.
local rainGroundY = nil
-- Snow must fall through one stable world-space column for the whole active
-- snowfall episode. If a cloud bank is still morphing vertically, rebasing the
-- procedural snow field to the new deck every frame makes flakes appear to
-- fall briefly and then jump back upward. Latch the deck only after the cloud
-- handoff is nearly settled, then keep it until snow actually ends.
local snowDeckY = nil
local snowDeckSpan = nil
local snowDeckWaiting = false
local snowDeckActive = false
local snowDeckRamp = 0
local lastStreamKind = nil

-- 8.1.77 CPU fallback anchoring. Hosts that fail procedural-instancing
-- validation still need true world-space rain. Camera turns must never move/cull
-- the field, and ordinary walking must not recycle every drop around the avatar.
function WP._rainCpuAnchor(px,pz,radius,mapChanged)
  local r=math.max(4,tonumber(radius) or STREAM_RADIUS)
  local cell=math.max(8,math.min(64,r*0.08))
  local tx=math.floor((tonumber(px) or 0)/cell+0.5)*cell
  local tz=math.floor((tonumber(pz) or 0)/cell+0.5)*cell
  if mapChanged or rain.cpuAnchorX==nil then
    rain.cpuAnchorX,rain.cpuAnchorZ,rain.cpuAnchorCell=tx,tz,cell
  else
    local changedCell=math.abs((rain.cpuAnchorCell or cell)-cell)>0.001
    local dx=(tonumber(px) or 0)-(rain.cpuAnchorX or tx)
    local dz=(tonumber(pz) or 0)-(rain.cpuAnchorZ or tz)
    if changedCell or math.abs(dx)>cell*0.72 or math.abs(dz)>cell*0.72 then
      rain.cpuAnchorX,rain.cpuAnchorZ,rain.cpuAnchorCell=tx,tz,cell
    end
  end
  return rain.cpuAnchorX or tx,rain.cpuAnchorZ or tz,cell
end

-- RAIN — authored density/size/fall tuning is unchanged. 8.1.5 changes only
-- the one-shot activation age distribution so a newly selected storm already
-- occupies its physical cloud-to-ground column. Normal recycle still originates
-- in this exact cloud deck.
-- Spawn one particle in the volume around player (full 360 degrees, not view cone).
local function spawnRainAt(i, px, py, pz, intensity, windX, windZ, radiusOverride, primeColumn)
  -- Uniform per-AREA placement over a full 360-degree disk, exactly as snow
  -- does it. sqrt() of a uniform sample is what makes density constant per unit
  -- area; the old 20-layer scheme spread uniformly in radius, which concentrates
  -- as 1/r and bunched rain around the player.
  local seed = random()
  local spawnRadius=max(0.6,tonumber(radiusOverride) or STREAM_RADIUS)
  if WP._uniformPrecipField==true then
    -- CPU fallback mirrors the fronts-OFF rendered-world contract: fill the
    -- complete 2R x 2R voxel window instead of a circle. The anchor is snapped
    -- in absolute world space, so the field does not translate with every step.
    rain.x[i] = px + (random()*2-1) * spawnRadius
    rain.z[i] = pz + (random()*2-1) * spawnRadius
  else
    local ang = random() * PI2
    local u = random()
    local rad = 0.6 + sqrt(u) * (spawnRadius - 0.6)
    rain.x[i] = px + cos(ang) * rad
    rain.z[i] = pz + sin(ang) * rad
  end

  -- ONE deck height for the whole field, not a per-drop ceiling that scaled
  -- with spawn radius. A short column recycles in a fraction of the time a tall
  -- one does, so a radius-dependent ceiling silently skews the standing
  -- population outward even when the spawn itself is uniform -- the same trap
  -- that had to be fixed for snow.
  local rainBase = precipDeckY or (py + RAIN_CEIL*WP._cloudHeightScale())
  local rainSpan = precipDeckSpan or RAIN_CEIL_SPAN
  rain.y[i] = rainBase + random() * rainSpan

  local fall = (48 + random() * 42) * (0.80 + intensity * 0.28) * (RAIN_HEAVY_FALL_MUL or 1)
  local wv = 0.65 + random() * 0.7
  rain.vx[i] = windX * (10 + random() * 14) * wv + (random() - 0.5) * 3.5
  rain.vy[i] = -fall
  rain.vz[i] = windZ * (10 + random() * 14) * wv + (random() - 0.5) * 3.5
  rain.hSpeed[i] = sqrt(rain.vx[i]*rain.vx[i] + rain.vz[i]*rain.vz[i])

  -- Lifetime derived from the fall, so a drop survives long enough to reach the
  -- ground and leave a wet mark instead of expiring in mid air.
  local targetFloor = tonumber(rainGroundY) or (py - GROUND_DROP)
  local drop = rain.y[i] - targetFloor
  rain.maxLife[i] = WP._worldParticleLife("rain", (drop / max(1.5, fall)) * 1.15 + 0.30)
  rain.life[i] = 0
  rain.seed[i] = seed
  rain.grav[i] = 18 + seed * 8

  -- First activation represents a storm that is already raining throughout its
  -- physical cloud-to-ground column, not a synchronized sheet in which every
  -- drop was born at the exact same instant. Stratify the initial near-field
  -- pool over fall age so a forward-facing camera sees rain immediately while
  -- still retaining drops beside the live cloud-bank origin. This happens only
  -- on the 0 -> rain transition; every ordinary recycle below calls with false
  -- and therefore visibly starts again at the real cloud deck.
  if primeColumn and drop > 1 then
    local bands = max(2, min(16, tonumber(rain.simActive) or 16))
    local layer = ((i - 1) % bands) / (bands - 1)
    local frac = min(0.86, layer * 0.82 + random() * 0.025)
    local age = (drop / max(1.5, fall)) * frac
    rain.y[i] = rain.y[i] - drop * frac
    rain.x[i] = rain.x[i] + rain.vx[i] * age
    rain.z[i] = rain.z[i] + rain.vz[i] * age
    rain.vy[i] = rain.vy[i] - rain.grav[i] * age
    rain.life[i] = min(max(0, rain.maxLife[i] - 0.05), age)
  end

  rain.size[i] = 0.55 + random() * 1.5
  rain.a[i] = 0.30 + random() * 0.34
  rain.id[i] = allocId()
end

-- SNOW — a world field, not a system that follows you.
--
-- Placement is world XZ around the streaming focus over a full 360-degree disk,
-- Y from the cloud deck down. The camera contributes nothing to placement or
-- orientation; it is a streaming anchor and, at draw time only, a billboard
-- target. Walking moves *you* through a field that was already there.
--
-- THE DISTRIBUTION IS UNIFORM PER UNIT AREA. rad = R * sqrt(u) gives constant
-- flakes-per-tile everywhere inside the disk, which is what makes it snow over
-- the whole rendered world rather than in a dense knot around the player. See
-- SNOW_RADIAL_BIAS for why the previous near-biased version was wrong.
--
-- Two supporting properties, both of which have to hold or uniform spawning
-- still produces a non-uniform field:
--
--   * ONE DECK HEIGHT for every flake. Column height sets lifetime, lifetime
--     sets how long a flake stays counted, so a per-radius column silently
--     reweights the standing population even when spawning is even.
--   * SIZE IS INDEPENDENT OF SPAWN RADIUS. A flake's physical size has nothing
--     to do with where it happened to appear. The old code multiplied size and
--     alpha by a `near` term at spawn AND applied a depth cue again at draw
--     time, attenuating distant flakes twice and helping hollow out the far
--     field. Perspective alone is the correct and sufficient depth cue.
local function spawnSnowAt(i, px, py, pz, intensity, windX, windZ, primeColumn, radiusOverride)
  local seed = random()
  local ang = random() * PI2
  -- Uniform-by-area radial sampling (see SNOW_RADIAL_BIAS).
  local t = random() ^ SNOW_RADIAL_BIAS
  local spawnRadius=max(SNOW_MIN_R,tonumber(radiusOverride) or SNOW_STREAM_RADIUS)
  local rad = SNOW_MIN_R + t * (spawnRadius - SNOW_MIN_R)
  snow.x[i] = px + cos(ang) * rad
  snow.z[i] = pz + sin(ang) * rad

  -- Fall FROM THE ACTUAL 3D CLOUD BANK when CinematicAtmos publishes it.
  -- This is an absolute world Y shared with the cloud descriptors, not a camera
  -- or player-relative ceiling. Legacy hosts without deck metadata keep the old
  -- safe sky column instead of losing snow.
  local snowBase = snowDeckY or precipDeckY or (py + SNOW_CEIL*WP._cloudHeightScale())
  local snowSpan = snowDeckSpan or precipDeckSpan or SNOW_CEIL_SPAN
  snow.y[i] = snowBase + random() * snowSpan

  -- Soft snowfall. Real flakes settle around 1 m/s; rain here runs 48-90
  -- units/s for roughly 9 m/s, so a unit is about 6 cm and snow wants ~5-12.
  -- Intensity leans it faster (a blizzard drives flakes down, not just sideways).
  -- 40% slower than prior; real flakes settle gently, not like light rain.
  local fall = (5.0 + random() * 6.5) * (0.75 + min(2.2, intensity) * 0.30) * 0.60
  local wv = 0.55 + random() * 1.35
  -- Base drift is never pure vertical: each flake gets a personal wind lean.
  snow.vx[i] = windX * (5 + random() * 16) * wv + (random() - 0.5) * 3.5
  snow.vy[i] = -fall
  snow.vz[i] = windZ * (5 + random() * 16) * wv + (random() - 0.5) * 3.5
  snow.hSpeed[i] = sqrt(snow.vx[i]*snow.vx[i] + snow.vz[i]*snow.vz[i])

  -- Live long enough to land, plus margin for the wobble and for the wind
  -- carrying it out of range first. The old flat 3.5-10.5s expired most flakes
  -- in mid air, which is the single most "fake" thing a snow system can do.
  -- Native V66 FPV evidence exposed a stale ownership split here: the visual
  -- procedural field already terminated on the authoritative terrain floor, but
  -- CPU/fallback flakes still derived lifetime from the elevated streaming focus
  -- (`py - GROUND_DROP`). In FPV that focus may sit more than a hundred world
  -- units above the load-bearing floor, so a perfectly valid flake could exhaust
  -- its clock while still visibly high in the air. Lifetime and warm-start depth
  -- must use the SAME terrain authority as draw-time/contact termination. Keep
  -- snow's deliberately gentle terminal speed; fix the distance, not the motion.
  local floorY = WP._precipLifecycleGroundY(py)
  local drop = max(1.0, snow.y[i] - floorY)
  snow.maxLife[i] = WP._worldParticleLife("snow", (drop / max(1.5, fall)) * SNOW_LIFE_MARGIN + 0.50)
  snow.life[i] = 0

  snow.size[i] = 0.17 + random() * 0.31
  snow.a[i] = 0.40 + random() * 0.38
  snow.br[i] = 0.82 + random() * 0.18      -- per-flake brightness; breaks up the sheet
  snow.ph[i] = random() * PI2
  snow.rot[i] = random() * PI2
  snow.spin[i] = (random() - 0.5) * 2.4
  snow.seed[i] = seed
  -- Seed-derived coefficients are invariant for this flake lifetime.
  snow.id[i] = allocId()
  snow.y0[i] = snow.y[i]
  snow.pathH[i] = drop

  -- V68 physical near shell is a LOCAL CONTACT SAMPLE, not a tiny emitter at
  -- the player's head. Choose a deterministic-in-lifetime landing footprint
  -- inside the owned near radius, then backtrack the cloud-deck birth position
  -- by the flake's real horizontal velocity. The flake therefore drifts INTO
  -- the local contact volume as it descends instead of being recycled sideways
  -- long before reaching terrain. Procedural snow owns the overhead/mid/far
  -- volume; these CPU trajectories own only the final local approach/contact.
  if snow.physicalNear==true and (snow.physicalNearRadius or 0)>1 then
    local contactR=max(2,(snow.physicalNearRadius or 28)*0.82)
    local landAng=random()*PI2
    local landRad=sqrt(random())*contactR
    local landX=px+cos(landAng)*landRad
    local landZ=pz+sin(landAng)*landRad
    local fallSeconds=drop/max(1.5,fall)
    snow.x[i]=landX-(snow.vx[i] or 0)*fallSeconds
    snow.z[i]=landZ-(snow.vz[i] or 0)*fallSeconds
  end

  -- Warm-start a newly activated snow field through the whole physical fall
  -- column. Without this, switching to snow creates every flake at the cloud
  -- ceiling simultaneously; at the deliberately gentle snow fall speed the
  -- lower world can look completely empty for tens of seconds. The flake still
  -- has a cloud-deck origin; we simply initialize it partway along that already-
  -- elapsed trajectory so a selected snow weather looks like an ongoing storm.
  if primeColumn then
    local frac = random() * 0.88
    local fallSpeed = max(1.5, -snow.vy[i])
    local age = (drop / fallSpeed) * frac
    snow.life[i] = min((snow.maxLife[i] or age) * 0.88, age)
    snow.y[i] = snow.y0[i] - drop * frac
    local warmDrift=(snow.physicalNear==true) and 1.0 or 0.55
    snow.x[i] = snow.x[i] + snow.vx[i] * age * warmDrift
    snow.z[i] = snow.z[i] + snow.vz[i] * age * warmDrift
  end
end

-- GRAIN — was a nil global; the sand/ash/debris path could never run.
-- kind: 1=hail, 2=sand, 3=debris/leaves, 4=ash, 5=black ash
-- Windblown grains originate near the local surface. The host's FPV focus
-- can be far above the player's feet; retain it only as a legacy fallback.
function WP._windParticleBaseY(focusY)
  if WP._resolvedGroundAuthoritative then return WP._resolvedGroundY end
  return focusY
end

local function spawnGrainAt(i, px, py, pz, kind, windX, windZ, primeColumn, radiusOverride)
  if kind==2 or kind==3 then py=WP._windParticleBaseY(py) end
  local seed = random()
  local ang = random() * PI2
  -- UNIFORM PER AREA. This was random()^1.6, and an exponent above 1 pulls
  -- mass toward the centre -- so every grain family (hail, sand, ash, debris)
  -- bunched into a lump directly over the player instead of covering the
  -- rendered map. Reported for hail; sand, ash and debris had it too.
  --
  -- sqrt of a uniform sample is what makes density constant per unit AREA. The
  -- same mistake, with the same fix, as snow (4.29.2) and lightning (4.30.0) --
  -- it simply had not been applied to grains.
  local t = sqrt(random())
  local spawnRadius=max(4,tonumber(radiusOverride) or STREAM_RADIUS)
  local rad = 4 + t * (spawnRadius - 4)
  local near = 1.0 - t
  grain.x[i] = px + cos(ang) * rad
  grain.z[i] = pz + sin(ang) * rad
  grain.kind[i] = kind
  grain.seed[i] = seed
  grain.life[i] = 0
  grain.id[i] = allocId()
  grain.spin[i] = random()
  -- Collision/pile state never survives a recycle or family reassignment.
  grain.leafSettled[i], grain.leafSettleT[i], grain.leafSettleLife[i] = false, 0, 0
  grain.leafNpcT[i], grain.leafWallT[i] = 0, 0
  -- Starting-penetration recovery is necessary once PER actual leaf birth,
  -- not once every frame for thousands of already swept/resolved leaves.
  -- A re-spawn, family reassignment or map anchor shift always resets it.
  grain.leafNeedsBirthCheck[i] = kind == 3

  if kind == 2 then
    -- Real desert sandstorm (kind 2): wall of grit that fills the air.
    -- Four layers so near ground, mid, high, and far haze all obscure vision.
    local layer = random()
    local seed = grain.seed[i] or random()
    -- Stronger base wind so the storm drives hard past the player
    local windBoost = 1.35
    if layer < 0.30 then
      -- Ground blizzard / saltation — dense, opaque, blinds near view
      grain.y[i] = py - 0.8 + random() * 9.0
      local drive = (40 + random() * 50) * windBoost
      grain.vx[i] = windX * drive + (random() - 0.5) * 18
      grain.vy[i] = (random() - 0.30) * 7.5
      grain.vz[i] = windZ * drive + (random() - 0.5) * 18
      grain.maxLife[i] = WP._worldParticleLife("sand", 1.0 + random() * 1.6)
      -- Base size *0.22 (was 0.125): readable from overhead without draw-time
      -- size bombs that turned FPV grit into giant yellow discs.
      grain.size[i] = (0.38 + seed * 0.55) * (0.55 + near * 0.70) * 0.22
      grain.a[i] = 0.48 + random() * 0.32 + near * 0.22
    elseif layer < 0.58 then
      -- Mid storm body — main obscuring wall
      grain.y[i] = py + 3 + random() * 22
      local drive = (32 + random() * 44) * windBoost
      grain.vx[i] = windX * drive + (random() - 0.5) * 16
      grain.vy[i] = -(0.3 + random() * 2.8) + (random() - 0.5) * 2.4
      grain.vz[i] = windZ * drive + (random() - 0.5) * 16
      grain.maxLife[i] = WP._worldParticleLife("sand", 1.6 + random() * 2.4)
      grain.size[i] = (0.22 + seed * 0.42) * (0.50 + near * 0.75) * 0.22
      grain.a[i] = 0.40 + random() * 0.28 + near * 0.24
    elseif layer < 0.82 then
      -- High suspension — washes out the sky / horizon
      grain.y[i] = py + 14 + random() * 38
      local drive = (22 + random() * 34) * windBoost
      grain.vx[i] = windX * drive + (random() - 0.5) * 20
      grain.vy[i] = -(0.1 + random() * 1.4) + (random() - 0.5) * 1.6
      grain.vz[i] = windZ * drive + (random() - 0.5) * 20
      grain.maxLife[i] = WP._worldParticleLife("sand", 2.6 + random() * 3.8)
      grain.size[i] = (0.12 + seed * 0.28) * (0.45 + near * 0.80) * 0.22
      grain.a[i] = 0.28 + random() * 0.22 + near * 0.20
    else
      -- Far haze grit — distant curtain, longer life, fills depth
      grain.y[i] = py + 6 + random() * 30
      local drive = (16 + random() * 26) * windBoost
      grain.vx[i] = windX * drive + (random() - 0.5) * 22
      grain.vy[i] = -(0.05 + random() * 1.0) + (random() - 0.5) * 1.2
      grain.vz[i] = windZ * drive + (random() - 0.5) * 22
      grain.maxLife[i] = WP._worldParticleLife("sand", 3.4 + random() * 4.2)
      grain.size[i] = (0.10 + seed * 0.22) * (0.40 + near * 0.85) * 0.22
      grain.a[i] = 0.22 + random() * 0.18 + near * 0.14
    end
  elseif kind == 4 then
    -- Ashfall from the cinematic cloud bank (same deck height as 3D snow).
    -- Half grey ash, half black ash (spin >= 0.5 → black in drawGrainPass).
    local ashBase = precipDeckY or (py + SNOW_CEIL*WP._cloudHeightScale())
    local ashSpan = precipDeckSpan or SNOW_CEIL_SPAN
    grain.y[i] = ashBase + random() * ashSpan
    -- Drift while falling so flakes read as ash, not rain
    grain.vx[i] = windX * (4 + random() * 9) + (random() - 0.5) * 5
    -- Fall speed: reach ground from cloud deck within lifetime
    grain.vy[i] = -(5.5 + random() * 7.5)
    grain.vz[i] = windZ * (4 + random() * 9) + (random() - 0.5) * 5
    local dist = max(1.0, grain.y[i] - WP._precipLifecycleGroundY(py))
    local speed = max(1.0, -grain.vy[i])
    grain.maxLife[i] = WP._worldParticleLife("ash", (dist / speed) * 1.25 + random() * 4.0)
    grain.size[i] = (0.28 + random() * 0.50) * (0.55 + near * 0.75)
    grain.a[i] = 0.28 + random() * 0.32 + near * 0.22
    -- Explicit 50/50 grey vs black ash
    grain.spin[i] = (random() < 0.5) and (0.15 + random() * 0.30) or (0.55 + random() * 0.40)
  elseif kind == 3 then
    -- Real wind-blown leaves: flutter, tumble, drift past at mixed heights.
    local seed = grain.seed[i] or random()
    local layer = random()
    -- Size mix: small flakes to full leaves.
    --
    -- Halved from 0.45 + seed*1.15 (range 0.45-1.60) at request -- leaves were
    -- reading too large in the world. Scaled at the SOURCE rather than in the
    -- draw path so the quad's aspect ratio is untouched: the shader carves the
    -- ovate silhouette from the quad's UV, so changing width and length
    -- separately would distort the leaf shape rather than just shrink it.
    -- Halved again at request: leaves were still reading as large fans. Total
    -- reduction from the original 0.45-1.60 range is 4x, to 0.1125-0.40.
    local leafScale = (0.45 + seed * 1.15) * 0.30
    if layer < 0.35 then
      -- Low skip — leaves skimming near the ground
      grain.y[i] = py + random() * 10
      local drive = 18 + random() * 28
      grain.vx[i] = windX * drive + (random() - 0.5) * 14
      grain.vy[i] = (random() - 0.25) * 5.0
      grain.vz[i] = windZ * drive + (random() - 0.5) * 14
      grain.maxLife[i] = WP._worldParticleLife("debris", (2.0 + random() * 2.8) * 5.0)
    elseif layer < 0.70 then
      -- Main drift — classic leaves blowing past at eye level
      grain.y[i] = py + 6 + random() * 22
      local drive = 14 + random() * 32
      grain.vx[i] = windX * drive + (random() - 0.5) * 18
      -- Flutter lift: some rise, some sink
      grain.vy[i] = -(0.2 + random() * 2.5) + random() * 4.5
      grain.vz[i] = windZ * drive + (random() - 0.5) * 18
      grain.maxLife[i] = WP._worldParticleLife("debris", (2.8 + random() * 3.6) * 5.0)
    else
      -- High loft — leaves spinning high in the wind
      grain.y[i] = py + 16 + random() * 36
      local drive = 10 + random() * 26
      grain.vx[i] = windX * drive + (random() - 0.5) * 20
      grain.vy[i] = -(0.1 + random() * 1.8) + random() * 3.5
      grain.vz[i] = windZ * drive + (random() - 0.5) * 20
      grain.maxLife[i] = WP._worldParticleLife("debris", (3.2 + random() * 4.2) * 5.0)
    end
    -- 8.2.10: leaf size is an intrinsic physical property for the full leaf
    -- lifetime. Do NOT bake spawn distance into grain.size. The draw path below
    -- already derives presentation scale from the leaf's CURRENT eye distance,
    -- so a leaf born far away must grow normally as it blows toward the player
    -- (and shrink normally as it moves away). The old spawnNear multiplier made
    -- far-born leaves permanently 2.45x smaller than equally seeded near-born
    -- leaves even after both reached the same current position.
    grain.size[i] = leafScale
    -- Opacity is intrinsic too. Current-distance fading is applied in the draw
    -- path, so spawn radius must not permanently mark a far-born leaf as dim.
    grain.a[i] = 0.51 + random() * 0.35
    -- spin used as tumble rate seed (draw path)
    grain.spin[i] = 0.35 + random() * 0.65
  else
    -- Hail (kind 1) and anything unmapped: hard, fast, straight down.
    local hailBase = precipDeckY or (py + 24*WP._cloudHeightScale())
    local hailSpan = precipDeckSpan or 110
    grain.y[i] = hailBase + random() * hailSpan
    grain.vx[i] = windX * (6 + random() * 10)
    grain.vy[i] = -(34 + random() * 26)
    grain.vz[i] = windZ * (6 + random() * 10)
    -- Match hail's CPU lifetime to the same authoritative floor already used by
    -- ProceduralPrecipField. This matters most in FPV, where `py` can be a
    -- high presentation anchor rather than terrain height.
    local hailDrop = max(1.0, grain.y[i] - WP._precipLifecycleGroundY(py))
    grain.maxLife[i] = WP._worldParticleLife("hail", (hailDrop / max(1.0, -grain.vy[i])) * 1.15 + 0.25)
    -- Smaller than a snowflake and much more opaque: a hailstone is a small
    -- dense pellet, not a big soft smudge. The size gap is deliberate -- it is
    -- half of what makes hail readable as hail next to snow, the other half
    -- being the hard edge (see the UV inset in drawGrains).
    grain.size[i] = (0.16 + random() * 0.20) * (0.6 + near * 0.7)
    grain.a[i] = 0.70 + random() * 0.30
  end

  -- 8.0.1 RAM pass: every tumble/wobble coefficient below is a pure
  -- function of the already-stored seed/spin. Do not store eight duplicate
  -- per-particle arrays; derive the identical numbers in the hot path.
  local hvx, hvz = grain.vx[i] or 0, grain.vz[i] or 0
  grain.hSpeed[i] = sqrt(hvx * hvx + hvz * hvz)

  -- Hail and ash also originate at the cloud bank. Prime only the first
  -- activation/reassignment of a slot so the storm is immediately populated
  -- from cloud to ground; normal recycling always restarts visibly at the bank.
  if primeColumn and (kind == 1 or kind == 4) then
    -- Prime through the real cloud-to-terrain column. Camera-relative priming
    -- made hail/ash appear suspended above the floor in immersive views and
    -- could make a streamed field look freshly reloaded after movement.
    local floorY = WP._precipLifecycleGroundY(py)
    local drop = max(1.0, grain.y[i] - floorY)
    local frac = random() * 0.88
    local fallSpeed = max(1.0, -(grain.vy[i] or -1))
    local age = (drop / fallSpeed) * frac
    grain.life[i] = min((grain.maxLife[i] or age) * 0.88, age)
    grain.y[i] = grain.y[i] - drop * frac
    grain.x[i] = grain.x[i] + (grain.vx[i] or 0) * age * 0.55
    grain.z[i] = grain.z[i] + (grain.vz[i] or 0) * age * 0.55
  end
end

-- ---------------------------------------------------------------------------
-- WEATHER CLASSIFICATION
-- ---------------------------------------------------------------------------
-- The old inline check missed every FROST* variant, ICEBOUND and WHITEOUT —
-- those weathers produced literally zero 3D snow even once the module loaded.
-- Exact ids first, then prefixes, so a new FROSTWHATEVER is snowy by default.
local SNOW_TARGET = {
  BLIZZARD = 2.2, WHITEOUT = 2.4, THUNDERSNOW = 3.0, DRAGONSTORM = 1.8,
  SNOW = 1.9, SNOW_LIGHT = 1.9, SNOWY = 1.9, TSNOW = 2.0,
  -- HAIL removed from this table. It used to request a snow target of 0.6, so
  -- hail weather rained snowflakes AND hailstones at once -- which muddies
  -- exactly the distinction being asked for. Hail is ice pellets; it is not
  -- snowfall. SLEET keeps its snow because sleet genuinely is part snow.
  ICEBOUND = 1.6, SLEET = 0.5,
}

local function snowyTarget(wxId)
  if not wxId or wxId == "" then return 0 end
  local t = SNOW_TARGET[wxId]
  if t then return t end
  if wxId:find("SNOW", 1, true) then return 1.4 end
  if wxId:sub(1, 5) == "FROST" then return 1.2 end
  if wxId:sub(1, 3) == "ICE" then return 1.2 end
  return 0
end

-- Shared classifiers. 4.33.0 rebuilt these closures in both update() and draw()
-- every frame. Their answers depend only on the weather id, so keep one copy.
local function isSnowyWx(id)
  if not id or id == "" then return false end
  -- Keep the classifier and authored target table in one authority. This also
  -- covers ICEBOUND and every FROST* family, which previously had a positive
  -- snow target but were rejected by the boolean gate later in update/draw.
  return snowyTarget(tostring(id):upper()) > 0
end

local function isRainOnlyWx(id)
  if not id or id == "" then return false end
  if id:find("RAIN", 1, true) then return true end
  return id == "STORM" or id == "THUNDERSTORM" or id == "GALE"
      or id == "DRIZZLE" or id == "PRIMAL" or id == "PRIMAL_RAIN"
      or id == "HEAVY" or id == "HEAVY_RAIN" or id == "PSYSTORM"
end

-- The id announces the destination before a staged front handoff ends.
-- Its live snow channel can still represent flakes falling from the old deck.
function WP._snowDemand(weather,id,intensity)
  if weather._snowExplicitOff then return 0 end
  if weather._wxChannelsResolved and weather._transitionActive then return intensity end
  if isRainOnlyWx(id) or id=="HAIL" then return 0 end
  if intensity<=.02 and not weather._wxChannelsResolved then return snowyTarget(id) end
  return intensity
end

-- Weather FX id/channel recovery. Rain can survive a stale bridge because the
-- embedded 3D rain profile already carries rainIntensity. The other families
-- historically relied much more heavily on CinematicAtmos's notify/channel
-- handoff, so one stale callback could leave snow/hail/sand/ash/leaves with a
-- zero target even though Weather FX itself was correctly set to that weather.
-- Read the shared namespace id directly and independently rebuild missing
-- channels from Types before particle counts are calculated.
local _Types = nil
local function typesModule()
  if _Types then return _Types end
  local ok, m = V.safeCall(V.require, "Types")
  if ok and m then _Types = m end
  return _Types
end

local function authoritativeWeatherId(weather)
  local id = tostring((weather and (weather.wxId or weather.id)) or ""):upper()
  if id == "" or id == "NIL" or id == "NONE" then
    id = tostring((V and V.weatherFxId) or ""):upper()
  end
  if id == "NIL" or id == "NONE" or id == "NONE_WEATHER" then id = "" end
  return id
end

local function resolveFamilyIntensities(weather, wxId)
  weather = weather or {}
  wxId = tostring(wxId or authoritativeWeatherId(weather)):upper()
  local rainI = tonumber(weather.rainIntensity) or 0
  local snowI = tonumber(weather.snowIntensity) or 0
  local hailI = tonumber(weather.hailIntensity) or 0
  local sandI = tonumber(weather.sandIntensity) or 0
  local ashI = tonumber(weather.ashIntensity) or 0
  local debrisI = tonumber(weather.debrisIntensity) or 0
  -- CinematicAtmos marks a bag after it has already rebuilt the catalogue
  -- channels AND applied the user's INTENSITY/SAND/DUST controls. Compatibility
  -- floors must not overwrite those scaled values or SOFT becomes NORMAL again.
  local resolvedByAtmos = weather._wxChannelsResolved == true
  -- A resolved bag is normally authoritative, including intentional zeroes
  -- during a staged handoff. After the handoff is finished, however, a cold
  -- boot/front reacquisition can produce a resolved all-zero snapshot before
  -- the per-family channels have been republished. Recover only when the
  -- actual WeatherState says a front owns this settled precipitation weather;
  -- this cannot fire during transitions or manual/off states.
  local settledFrontRecovery = false
  if resolvedByAtmos and weather._transitionActive~=true
      and max(rainI,snowI,hailI,sandI,ashI,debrisI)<=0 then
    local okW,W=V.safeCall(V.require,"WeatherState")
    -- Front ownership alone is NOT evidence that rain is physically overhead.
    -- A spatial regional forecast can be RAIN/STORM while its persistent cell is
    -- still several maps away. The old recovery path rebuilt a resolved zero rain
    -- channel from the full-strength catalogue merely because pinnedBy==front,
    -- effectively simulating invisible local rain before the moving core arrived.
    -- Recover only from a genuine on-player precipitation cell with nontrivial
    -- spatial strength; cloud-only/region-gap states must preserve the exact zero.
    settledFrontRecovery = okW and W and W.pinnedBy=="front_physical"
      and W._cellWeather~=nil and (tonumber(W._spatialStrength) or 0)>.02
      -- A fully resolved section can legitimately contain zero rain, snow
      -- or grit even at peak storm strength. Keep those local phase choices.
      and not (wxId=="DRAGONSTORM" and W.passage551 and W.passage551())
      and not (wxId=="STORM" and W.passage552 and W.passage552())
  end

  local T = typesModule()
  local def = T and T.byId and T.byId[wxId] or nil
  -- A CinematicAtmos-resolved bag contains the exact live WeatherState channel
  -- values, including intentional zeros early/late in a natural handoff. Do not
  -- "repair" those zeros from the full-strength catalogue or the strict-3D path
  -- will pop precipitation on before the synoptic planner requests it.
  if (not resolvedByAtmos or settledFrontRecovery) and def and T.channel then
    local function fill(cur, key)
      if cur > 0.02 then return cur end
      local ok, v = V.safeCall(T.channel, def, key)
      v = ok and tonumber(v) or 0
      return (v and v > 0) and v or cur
    end
    if not weather._rainExplicitOff then rainI = fill(rainI, "rain") end
    if not weather._snowExplicitOff then snowI = fill(snowI, "snow") end
    hailI = fill(hailI, "hail")
    if not weather._sandExplicitOff then sandI = fill(sandI, "sand") end
    ashI = fill(ashI, "ash")
    debrisI = fill(debrisI, "debris")
  end

  -- Hard authored floors guarantee the named core families spawn even if a
  -- compatibility host temporarily cannot resolve Types. These match the 3D
  -- tuning in CinematicAtmos rather than inventing a second visual recipe.
  if (not resolvedByAtmos or settledFrontRecovery) then
    if (not weather._snowExplicitOff) and isSnowyWx(wxId) and wxId ~= "HAIL" then
      snowI = max(snowI, snowyTarget(wxId))
    end
    if wxId == "HAIL" then
      hailI = max(hailI, 1.25)
    elseif wxId == "SLEET" then
      hailI = max(hailI, 0.45)
    end
    if not weather._sandExplicitOff then
      if wxId == "SANDSTORM" then sandI = max(sandI, 2.35)
      elseif wxId == "DUSTSTORM" then sandI = max(sandI, 1.20)
      elseif wxId == "DRAGONSTORM" then sandI = max(sandI, 0.55) end
    end
    if wxId == "ASHFALL" then ashI = max(ashI, 1.45) end
    if wxId == "GALE" or wxId == "STRONG_WINDS" or wxId == "BRAWL_WIND"
        or wxId == "FLOCKSTORM" then
      debrisI = max(debrisI, 1.15)
    elseif wxId == "DRAGONSTORM" then
      debrisI = max(debrisI, 0.45)
    end
  end
  -- Compatibility-only id cleanups. Exact live bags are already authoritative
  -- and may intentionally carry outgoing precipitation while the target id is
  -- CLEAR/SUNNY, or mixed families during a phase-change handoff.
  if (not resolvedByAtmos or settledFrontRecovery) and wxId == "HAIL" then snowI, rainI = 0, 0 end
  if weather._sandExplicitOff then sandI = 0 end
  if weather._snowExplicitOff then snowI = 0 end
  if weather._rainExplicitOff then rainI = 0 end

  if (not resolvedByAtmos or settledFrontRecovery) and (wxId == "" or wxId == "CLEAR" or wxId == "SUNNY" or wxId == "OFF"
      or wxId == "HEATWAVE" or wxId == "HARSH_SUN") then
    rainI, snowI, hailI, sandI, ashI, debrisI = 0, 0, 0, 0, 0, 0
  end

  -- Mutate the per-frame weather bag so update() and draw() cannot disagree.
  weather.wxId = wxId
  weather.rainIntensity = rainI
  weather.snowIntensity = snowI
  weather.hailIntensity = hailI
  weather.sandIntensity = sandI
  weather.ashIntensity = ashI
  weather.debrisIntensity = debrisI
  weather._wpChannelsResolved = true
  return rainI, snowI, hailI, sandI, ashI, debrisI, wxId
end

-- ---------------------------------------------------------------------------
-- CACHED HOST QUERIES
-- ---------------------------------------------------------------------------
-- Module objects are stable for the lifetime of a loaded mod. Cache successful
-- private-loader resolves so menu/state polling does not allocate protected-call closures
-- or traverse the loader repeatedly. Failed early resolves are retried later.
local _Settings, _Quality, _Scene, _Wind, _LeafPhysics, _SnowPack, _SnowSurfacePaint, _HostVoxelScene, _HostTileShape = nil, nil, nil, nil, nil, nil, nil, nil, nil
settingsModule = function()
  if _Settings then return _Settings end
  local ok, m = V.safeCall(V.require, "Settings")
  if ok and m then _Settings = m end
  return _Settings
end

function WP._selectedSnowShape()
  local S=settingsModule()
  if S and type(S.snowShape)=="function" then
    local ok,v=V.safeCall(S.snowShape)
    if ok and tostring(v or ""):lower()=="ball" then return "ball" end
  end
  return "flake"
end

function WP._selectedSnowRealism()
  local S=settingsModule()
  if S and type(S.particleRealism)=="function" then
    local ok,v=V.safeCall(S.particleRealism,"snow")
    if ok and tonumber(v) then return max(1,min(5,tonumber(v))) end
  end
  return 3
end

-- 8.2.9: fixed WEATHER STRENGTH scales the actual logical particle budget.
-- NORMAL is the established quality-tier budget; SOFT uses 45% of it and
-- HEAVY may use 150%. AUTO remains driven by the eased per-family channels.
function WP._fixedPopulationStrength()
  local S=settingsModule()
  if not (S and S.get) then return 1,false end
  local ok,k=V.safeCall(S.get,"intensity")
  if not ok then return 1,false end
  k=tostring(k or ""):lower()
  if k=="soft" then return .45,true end
  if k=="normal" then return 1.0,true end
  if k=="heavy" then return 1.50,true end
  if k=="extreme" then return 2.25,true end
  return 1,false
end
function WP._cloudHeightScale()
  local S=settingsModule()
  local v=S and S.cloudHeightScale and S.cloudHeightScale() or 1.5
  return max(.72,min(1.82,tonumber(v) or 1.5))
end
function WP._frontsEnabled()
  local S=settingsModule()
  if S and S.frontStyleEnabled then
    local ok,v=V.safeCall(S.frontStyleEnabled)
    if ok then return v==true end
  end
  if S and S.weatherStyle then
    local ok,v=V.safeCall(S.weatherStyle)
    if ok and v~=nil then return v=='front3d' end
  end
  local okC,C=V.safeCall(V.require,"Config")
  if not okC then C=nil end
  if C and C.get then
    local ok,cfg=V.safeCall(C.get)
    if ok and type(cfg)=='table' and type(cfg.fronts)=='table' and cfg.fronts.enabled~=nil then return cfg.fronts.enabled~=false end
  end
  if S and S.get then
    local ok,v=V.safeCall(S.get,'fronts')
    if ok then
      if v=='off' then return false end
      if v=='on' then return true end
    end
  end
  return true
end
function WP._voxelRenderDistance(meta)
  local vox=meta and meta.Voxel3D
  if not vox then return nil end
  local f=tonumber(vox.far or (vox.camera and vox.camera.far))
  if f and f>80 then return f end
  return nil
end
qualityModule = function()
  if _Quality then return _Quality end
  local ok, m = V.safeCall(V.require, "Quality")
  if ok and m then _Quality = m end
  return _Quality
end
sceneModule = function()
  if _Scene then return _Scene end
  local ok, m = V.safeCall(V.require, "Scene")
  if ok and m then _Scene = m end
  return _Scene
end
function WP._battleModule()
  if WP._battleCache then return WP._battleCache end
  local ok,m=V.safeCall(V.require,"Battle")
  if ok and m then WP._battleCache=m end
  return WP._battleCache
end
windModule = function()
  if _Wind then return _Wind end
  local ok, m = V.safeCall(V.require, "WindEngine")
  if ok and m then _Wind = m end
  return _Wind
end
leafPhysicsModule = function()
  if _LeafPhysics then return _LeafPhysics end
  local ok, m = V.safeCall(V.require, "LeafPhysics")
  if ok and m then _LeafPhysics = m end
  return _LeafPhysics
end
snowPackModule = function()
  if _SnowPack then return _SnowPack end
  local ok,m=V.safeCall(V.require,"SnowPack")
  if ok and m then _SnowPack=m end
  return _SnowPack
end
WP._snowSurfacePaintModule = function()
  if _SnowSurfacePaint then return _SnowSurfacePaint end
  local ok,m=V.safeCall(V.require,"SnowSurfacePaint")
  if ok and m then _SnowSurfacePaint=m end
  return _SnowSurfacePaint
end
hostVoxelSceneModule = function()
  if _HostVoxelScene then return _HostVoxelScene end
  -- `V` here is the private VOXEL namespace, whose loader resolves genuine
  -- host extensions before Weather FX root modules. LeafPhysics itself lives
  -- in the root namespace, so it cannot safely discover VoxelScene on its own.
  local ok, m = V.safeCall(V.require, "VoxelScene")
  if ok and m and type(m.groundAt)=="function" then _HostVoxelScene = m end
  return _HostVoxelScene
end
hostTileShapeModule = function()
  if _HostTileShape then return _HostTileShape end
  local ok,m=V.safeCall(V.require,"TileShape")
  if ok and m and type(m.forMap)=="function" then _HostTileShape=m end
  return _HostTileShape
end
WP._hostStructuresModule = function()
  if WP._hostStructuresCache then return WP._hostStructuresCache end
  -- Exact visible round-tree/canopy/planter hulls.  SnowPack reads only the
  -- cached stamp quads produced by the host; Weather FX never mutates them.
  local ok,m=V.safeCall(V.require,"Structures")
  if ok and m and type(m.forMap)=="function" then WP._hostStructuresCache=m end
  return WP._hostStructuresCache
end

function WP._mesoscaleModule()
  if WP._mesoscaleCache then return WP._mesoscaleCache end
  local ok,m=V.safeCall(V.require,"MesoscaleField")
  if ok and m then WP._mesoscaleCache=m end
  return WP._mesoscaleCache
end
function WP._proceduralSnowModule()
  -- Private Weather FX module: cache only successful resolves. A failed early
  -- resolve is retried later, matching the other runtime-safe module helpers.
  if snow.proceduralModule then return snow.proceduralModule end
  local ok,m=V.safeCall(V.require,"ProceduralSnowField")
  if ok and m then snow.proceduralModule=m end
  return snow.proceduralModule
end
function WP._proceduralPrecipModule()
  if grain.proceduralModule then return grain.proceduralModule end
  local ok,m=V.safeCall(V.require,"ProceduralPrecipField")
  if ok and m then grain.proceduralModule=m end
  return grain.proceduralModule
end
-- A mixed storm can request rain and a second family on its first frame.
-- Choose one complete program before the first proof in that case. The
-- other family still gets its own physical allocation and visual settings.
function WP._mixed680(wx,sand,ash)
  return sand>.02 or ash>.02 or wx=="SLEET" or wx=="ASHFALL"
end
function WP.preflight(Voxel3D,focus,weather,meta)
  if not (Voxel3D and Voxel3D.vp and focus) then return false end
  weather=weather or {};meta=meta or {}
  do
    local m=meta.map or (meta.state and meta.state.map)
    local id=m and tostring(m.id or (m.def and (m.def.id or m.def.name)) or m) or nil
    meta._mapChanged=(id~=nil and WP._lastMapId~=nil and id~=WP._lastMapId) and true or false
  end
  -- X/Z use the live gameplay player immediately after a map transfer. This
  -- prevents one stale voxel snapshot from delaying the weather field until the
  -- player takes a step.
  local x,y,z=tonumber(focus[1]) or 0,tonumber(focus[2]) or 0,tonumber(focus[3]) or 0
  local lp=meta.player
  if lp and tonumber(lp.px) and tonumber(lp.py) then x,z=tonumber(lp.px)+8,tonumber(lp.py)+8 end
  local a=WP._preflightAnchor or {0,0,0};WP._preflightAnchor=a;a[1],a[2],a[3]=x,y,z
  local wx=authoritativeWeatherId(weather)
  local rainI,snowI,hailI,sandI,ashI,debrisI
  rainI,snowI,hailI,sandI,ashI,debrisI,wx=resolveFamilyIntensities(weather,wx)
  local eye=Voxel3D.eye or Voxel3D.player or a
  local voxelFar=WP._voxelRenderDistance(meta) or tonumber(Voxel3D.far) or 600
  local fronts=WP._frontsEnabled()
  local scale=1
  do
    local S=settingsModule()
    if S and S.weatherRenderDistanceScale then
      local ok,v=V.safeCall(S.weatherRenderDistanceScale)
      if ok and tonumber(v) then scale=max(.01,min(1,tonumber(v))) end
    end
  end
  -- 8.1.92: snow coverage follows the live voxel far plane even while
  -- WEATHER FRONTS is ON. Regional/front logic may vary density/patchiness,
  -- but it may not shrink the physical snow volume into an outrunnable disk.
  -- The player-facing 3D WEATHER DISTANCE remains an intentional weather-only
  -- reduction; its default 100% is exactly the host render distance.
  local snowFar=max(SNOW_MIN_R,voxelFar*scale)
  local precipFar=fronts and voxelFar or max(4,voxelFar*scale)
  local deckY=tonumber(meta.deckY) or (y+SNOW_CEIL*WP._cloudHeightScale())
  local deckSpan=max(1,tonumber(meta.deckSpan) or SNOW_CEIL_SPAN)
  local bottom,bottomAuthoritative=WP._resolvePlayerGroundY(meta,y-GROUND_DROP)
  WP._resolvedGroundY=bottom
  WP._resolvedGroundAuthoritative=bottomAuthoritative==true
  local hardReanchor=WP._streamDiscontinuity(x,y,z,tostring(meta.anchorKind or "legacy"))
  local any=false
  if snowI>.02 then
    local PS=WP._proceduralSnowModule();local st=PS and PS.stats and PS.stats() or nil
    if PS and PS.reanchor and hardReanchor then V.safeCall(PS.reanchor,a,snowFar) end
    if PS and PS.probe and (not st or (not st.proven and not st.failed)) then
      local shape=WP._selectedSnowShape()
      local ok,v=V.safeCall(PS.probe,Voxel3D,{eye=eye,focus=a,wind={snow.lastWindX or 0,snow.lastWindZ or 0},nearRadius=1.5,farRadius=snowFar,topY=deckY,bottomY=bottom,span=deckSpan,time=simTime,intensity=snowI,tint={1,1,1},shape=shape,ball=(shape=="ball"),realism=WP._selectedSnowRealism(),uniformField=(not fronts)})
      any=any or (ok and v==true)
    end
  end
  if rainI>.02 or hailI>.02 or sandI>.02 or ashI>.02 then
    local PP=WP._proceduralPrecipModule();local st=PP and PP.stats and PP.stats() or nil
    if PP and PP.reanchor and hardReanchor then V.safeCall(PP.reanchor,a,max(4,precipFar)) end
    if PP and PP.probe and (not st or (not st.proven and not st.failed)) then
      local kind=(hailI>.02 and "hail") or (sandI>.02 and "sand") or (ashI>.02 and "ash") or "rain"
      local ok,v=V.safeCall(PP.probe,Voxel3D,{kind=kind,mixed680=WP._mixed680(wx,sandI,ashI),realism=((settingsModule().particleRealism and select(1,settingsModule().particleRealism(kind))) or 3),eye=eye,focus=a,wind={grain.lastWindX or 0,grain.lastWindZ or 0},nearRadius=1.5,farRadius=max(4,precipFar),topY=deckY,bottomY=(rain.fieldBottomY or (bottom-WP._precipGroundKillMargin)),span=deckSpan,time=simTime,intensity=max(rainI,hailI,sandI,ashI),tint={1,1,1},uniformField=(not fronts),worldGrid=((not fronts) and kind=='rain')})
      any=any or (ok and v==true)
    end
  end
  return any
end
-- These used to be a `V.safeCall(function() ... end)` per frame: a fresh closure
-- every update just to read a number that changes on a menu press.
local qBudget, qAt = { worldPrecip=1.0, worldRadiusCap=750, _qualityRev=-1, _capRev=-1 }, -1
local function qualityBudget()
  -- Quality can change from the options page while weather is live. Ordinary
  -- frames keep the cheap 0.25s cache, but an actual QUALITY/PARTICLE CAP edit
  -- invalidates it synchronously so the next precipitation update uses the new
  -- budget instead of looking stuck on the previous tier.
  local S=settingsModule()
  local qr=(S and S.keyRevision and S.keyRevision("quality")) or qBudget._qualityRev
  local cr=(S and S.keyRevision and S.keyRevision("particleCap")) or qBudget._capRev
  if qr==qBudget._qualityRev and cr==qBudget._capRev and simTime - qAt < 0.25 then return qBudget end
  qBudget._qualityRev,qBudget._capRev=qr,cr
  qAt = simTime
  local Q = qualityModule()
  if Q and Q.budget then
    local b = Q.budget(1)
    if b then b._qualityRev=qr;b._capRev=cr;qBudget = b end
  end
  return qBudget
end

-- Battle ownership must be frame-live. A former 1-second cache let the
-- overworld precipitation volume survive into the battle transition long enough
-- for the battle camera/focus jump to re-anchor the whole snow pool. The player
-- saw that as a sudden snow dump, then a stop when the cache finally noticed
-- the battle, then a second start from BattleDraw.
--
-- Battle.current() flips on the battle.started event before the battle canvas is
-- necessarily the visible Scene state, so it is the earliest authoritative
-- signal. Scene remains a fallback for host variants that expose only the state
-- stack. Both reads are cached module/table accesses; there is no expensive
-- loader traversal per frame.
local inBattle=false
local function battleActive()
  local B=WP._battleModule()
  if B and B.current and B.current() then inBattle=true; return true end
  local Sc=sceneModule()
  inBattle=(Sc and Sc.now and Sc.now.visible=="battle") and true or false
  return inBattle
end

local fpv, fpvAt = false, -1
local function firstPerson()
  if simTime - fpvAt < 1.0 then return fpv end
  fpvAt = simTime
  local S = settingsModule()
  if S and S.isFirstPerson then fpv = S.isFirstPerson() and true or false end
  return fpv
end

-- ---------------------------------------------------------------------------
-- UPDATE
-- ---------------------------------------------------------------------------
-- World Y for rain/snow ground marks.
-- When focus sits clearly below the eye, treat it as feet and place marks
-- just above it. When focus IS the eye (no player), drop by GROUND_DROP so
-- marks land on the floor instead of floating at head/ceiling height.
local function depositGroundY(focusY, eyeY)
  focusY = tonumber(focusY) or 0
  eyeY = tonumber(eyeY)
  if eyeY and (eyeY - focusY) > 4.0 then
    return focusY + 0.3
  end
  return focusY - GROUND_DROP + 0.3
end

-- 8.5.6 V65: procedural precipitation must terminate on the same load-bearing
-- terrain plane as the CPU/contact simulation. Camera/player focus Y is not a
-- terrain authority in FPV/third-person, so resolve the live host ground when
-- the map/player cell is available and keep the result for draw-time fields.
function WP._resolvePlayerGroundY(meta, fallbackGroundY)
  meta=type(meta)=="table" and meta or {}
  local fallback=tonumber(fallbackGroundY) or 0
  local VS=hostVoxelSceneModule()
  local map=meta.map or (meta.state and meta.state.map)
  local pl=meta.player or (meta.state and meta.state.player)
  if VS and type(VS.groundAt)=="function" and map and pl then
    local cx=tonumber(pl.cellX)
    local cz=tonumber(pl.cellY or pl.cellZ)
    if cx and cz then
      local ok,gy=V.safeCall(VS.groundAt,map,math.floor(cx),math.floor(cz))
      if ok and type(gy)=="number" and gy==gy then return gy,true end
    end
  end
  return fallback,false
end

function WP._precipVisualGroundY(focusY)
  local gy=tonumber(WP._resolvedGroundY)
  if gy and gy==gy then return gy end
  return (tonumber(focusY) or 0)-GROUND_DROP
end

-- Spawn/lifetime initialization needs to know whether the current floor came
-- from actual host terrain or only from a presentation/focus fallback. When the
-- host has authoritative terrain, use it. On legacy/unsupported paths preserve
-- the historical one-tile-below focus fallback instead of promoting an eye/feet
-- heuristic to terrain truth. This keeps the V67 FPV fix without regressing the
-- low-end CPU compatibility path.
function WP._precipLifecycleGroundY(focusY)
  if WP._resolvedGroundAuthoritative==true then
    local gy=tonumber(WP._resolvedGroundY)
    if gy and gy==gy then return gy end
  end
  return (tonumber(focusY) or 0)-GROUND_DROP
end

-- A connected-map id handoff is not a weather-field teleport. Only a real
-- coordinate discontinuity (or anchor-source change handled by normal reset)
-- may instant-reanchor/shift the persistent precipitation presentation.
function WP._streamDiscontinuity(x,y,z,kind)
  if not lastStreamFocus then return false end
  if lastStreamKind~=nil and tostring(kind or "legacy")~=tostring(lastStreamKind) then return false end
  local dx=(tonumber(x) or 0)-(tonumber(lastStreamFocus[1]) or tonumber(x) or 0)
  local dy=(tonumber(y) or 0)-(tonumber(lastStreamFocus[2]) or tonumber(y) or 0)
  local dz=(tonumber(z) or 0)-(tonumber(lastStreamFocus[3]) or tonumber(z) or 0)
  local jumpThresh=(STREAM_RADIUS*.45)*(STREAM_RADIUS*.45)
  return (dx*dx+dz*dz)>jumpThresh or math.abs(dy)>40
end

-- LuaJIT 2.1 permits at most 60 upvalues per Lua function. WP.update used to
-- capture more than that directly from this module, which made WorldPrecip fail
-- to compile on the real LÖVE/LuaJIT host while headless Lua 5.3 tests still
-- looked healthy. Group immutable update dependencies behind one table, then
-- shadow them as ordinary function locals. This changes no simulation values;
-- it only keeps the closure below the VM's hard compiler limit.
local UPDATE_CONST = {
  floor=floor, abs=abs, min=min, max=max, sin=sin, cos=cos, random=random, PI2=PI2,
  RAIN_MAX=RAIN_MAX, RAIN_PER_TILE=RAIN_PER_TILE, GRAIN_MAX=GRAIN_MAX, HAIL_MAX=HAIL_MAX, TILE=TILE,
  SNOW_MAX=SNOW_MAX, SNOW_PER_TILE=SNOW_PER_TILE, SNOW_RADIUS_MIN=SNOW_RADIUS_MIN,
  SNOW_RADIUS_MAX=SNOW_RADIUS_MAX, SNOW_FAR_FRACTION=SNOW_FAR_FRACTION,
  FACE_R2=FACE_R2, FACE_LIFE=FACE_LIFE, WET_LIFE=WET_LIFE,
  -- Keep snow/leaf integration dependencies behind one table upvalue.
  -- WorldPrecip.update is already a very large hot-path function and LuaJIT
  -- has a hard 60-upvalue compiler limit. Adding SnowPack must not make the
  -- actual host unable to compile the function.
  snowPackModule=snowPackModule,
  hostVoxelSceneModule=hostVoxelSceneModule,
  hostTileShapeModule=hostTileShapeModule,
  settingsModule=settingsModule, qualityBudget=qualityBudget, firstPerson=firstPerson,
  depositGroundY=depositGroundY, spawnRainAt=spawnRainAt, spawnSnowAt=spawnSnowAt, spawnGrainAt=spawnGrainAt,
  ensureGSnow=ensureGSnow, interactionLoader=WP._interactionPrecip,
  gsnow=gsnow, foot=foot,
  GSNOW_MAX=GSNOW_MAX, FOOT_MAX=FOOT_MAX,
}


-- The GPU field uses instantaneous wind * particle age to reconstruct world
-- position. A menu weather switch changes wind faster than old flakes can
-- physically accelerate, multiplying the jump by their full lifetime. Keep
-- gameplay wind and CPU velocities authoritative; rate-limit only the GPU
-- presentation vector, once per SIMULATION update (never once per eye/draw).
WP._visualWind = WP._visualWind or {snow={},rain={},grain={}}
function WP._presentationWindStep(key,wx,wz,dt)
  local q=WP._visualWind[key]
  if not q then return wx,wz end
  wx,wz=tonumber(wx) or 0,tonumber(wz) or 0
  if wx~=wx or wz~=wz or wx==math.huge or wx==-math.huge or wz==math.huge or wz==-math.huge then wx,wz=0,0 end
  if not q.ready then q.x,q.z,q.ready=wx,wz,true;return wx,wz end
  local dx,dz=wx-q.x,wz-q.z
  local mag=math.sqrt(dx*dx+dz*dz)
  local maxDelta=0.14*math.max(0,math.min(.1,tonumber(dt) or 0))
  if mag>maxDelta and mag>0 then local ratio=maxDelta/mag;dx,dz=dx*ratio,dz*ratio end
  q.x,q.z=q.x+dx,q.z+dz
  return q.x,q.z
end

function WP.update(dt, focus, weather, streamMeta)
  local C = UPDATE_CONST
  -- Shadow grouped dependencies as function locals so the real LuaJIT closure
  -- captures only UPDATE_CONST, not each helper individually.
  local settingsModule,qualityBudget,firstPerson,depositGroundY = C.settingsModule,C.qualityBudget,C.firstPerson,C.depositGroundY
  local spawnRainAt,spawnSnowAt,spawnGrainAt = C.spawnRainAt,C.spawnSnowAt,C.spawnGrainAt
  local floor, abs, min, max, sin, cos, random, PI2 =
    C.floor, C.abs, C.min, C.max, C.sin, C.cos, C.random, C.PI2
  local RAIN_MAX, RAIN_PER_TILE, GRAIN_MAX, HAIL_MAX, TILE =
    C.RAIN_MAX, C.RAIN_PER_TILE, C.GRAIN_MAX, C.HAIL_MAX, C.TILE
  local SNOW_MAX, SNOW_PER_TILE, SNOW_RADIUS_MIN, SNOW_RADIUS_MAX, SNOW_FAR_FRACTION =
    C.SNOW_MAX, C.SNOW_PER_TILE, C.SNOW_RADIUS_MIN, C.SNOW_RADIUS_MAX, C.SNOW_FAR_FRACTION
  local FACE_R2, FACE_LIFE, WET_LIFE = C.FACE_R2, C.FACE_LIFE, C.WET_LIFE
  local snowPackModule, hostVoxelSceneModule, hostTileShapeModule, ensureGSnow =
    C.snowPackModule, C.hostVoxelSceneModule, C.hostTileShapeModule, C.ensureGSnow
  local WorldInteractionPrecip = C.interactionLoader()
  local gsnow, foot, GSNOW_MAX, FOOT_MAX =
    C.gsnow, C.foot, C.GSNOW_MAX, C.FOOT_MAX
  if not focus then return end
  local inputDt = tonumber(dt) or 0
  if inputDt < 0 then inputDt = 0 end
  WP._animationPaused = (inputDt <= 0)
  local rainDt = WP._rainFrameDt(inputDt)
  dt = inputDt
  if dt > 0.1 then dt = 0.1 end
  simTime = simTime + dt

  -- Stand the overworld precipitation field down BEFORE reading the battle
  -- camera/focus. Keep the existing world pools and lastStreamFocus untouched
  -- so battle entry cannot shift/recycle them and battle exit resumes from the
  -- same world-space field instead of spawning a second burst.
  if battleActive() then return end
  WP._field672,WP._visualCtx672=nil,nil
  if WP._module672 then WP._module672.current=nil end

  local px = focus[1] or 0
  local py = focus[2] or 0
  local pz = focus[3] or 0
  streamMeta = streamMeta or {}
  -- Gameplay player position is authoritative for world X/Z, especially on the
  -- first frame after a map transition when Voxel3D.player can still contain
  -- the previous map snapshot. World Y remains the host voxel value.
  do
    local lp=streamMeta.player
    if lp and tonumber(lp.px) and tonumber(lp.py) then px,pz=tonumber(lp.px)+8,tonumber(lp.py)+8 end
  end
  do
    local m=streamMeta.map or (streamMeta.state and streamMeta.state.map)
    local id=m and tostring(m.id or (m.def and (m.def.id or m.def.name)) or m) or nil
    WP._mapJustChanged=(id~=nil and WP._lastMapId~=nil and id~=WP._lastMapId) and true or false
    if id~=nil then WP._lastMapId=id end
    streamMeta._mapChanged=WP._mapJustChanged
    if WP._mapJustChanged then
      -- Connected maps share one atmospheric particle field, so do NOT respawn,
      -- reseed, or shift leaves here. The destination terrain authority changed,
      -- however, so invalidate only the one-shot penetration lease. Existing
      -- world particles keep identity/position and are revalidated next frame.
      for gi=1,(grain.active or 0) do
        if grain.kind[gi]==3 and not grain.leafSettled[gi] then grain.leafNeedsBirthCheck[gi]=true end
      end
    end
  end
  precipDeckY = tonumber(streamMeta.deckY)
  precipDeckSpan = tonumber(streamMeta.deckSpan)
  if precipDeckSpan and precipDeckSpan < 1 then precipDeckSpan = 1 end
  local streamKind = tostring(streamMeta.anchorKind or "legacy")
  local eyeY = lastEye and lastEye[2] or nil
  local groundMarkY = depositGroundY(py, eyeY)
  -- Map / warp jump: carry the weather field with the player so precipitation
  -- does not all recycle in one frame and leave a blank sky for a beat.
  WP._hardStreamJump=false
  streamMeta._hardStreamJump=false
  if lastStreamFocus then
    local jx = px - (lastStreamFocus[1] or px)
    local jy = py - (lastStreamFocus[2] or py)
    local jz = pz - (lastStreamFocus[3] or pz)
    local jump2 = jx * jx + jz * jz
    local jumpThresh = (STREAM_RADIUS * 0.45) * (STREAM_RADIUS * 0.45)
    -- Map identity may change during an ordinary connected-world walk. That is
    -- NOT a discontinuity: shifting/reseeding the field here was the source of
    -- visible ash/black-ash teleports at seams. Only real coordinate jumps move
    -- the persistent pools instantly.
    local sameAnchorKind = (lastStreamKind == nil or lastStreamKind == streamKind)
    local hardStreamJump = sameAnchorKind and (jump2 > jumpThresh or math.abs(jy) > 40)
    WP._hardStreamJump=hardStreamJump and true or false
    streamMeta._hardStreamJump=WP._hardStreamJump
    if hardStreamJump then
      local function shiftPool(pool, n, shiftY)
        if not pool or not pool.x then return end
        n = n or pool.active or pool.n or 0
        for i = 1, n do
          if pool.x[i] then pool.x[i] = pool.x[i] + jx end
          if shiftY and pool.y[i] then pool.y[i] = pool.y[i] + jy end
          if pool.z[i] then pool.z[i] = pool.z[i] + jz end
          if shiftY and pool.y0 and pool.y0[i] then pool.y0[i] = pool.y0[i] + jy end
          if shiftY and pool.baseY and pool.baseY[i] then pool.baseY[i] = pool.baseY[i] + jy end
          if shiftY and pool.edgeW and pool.edgeW[i] then pool.edgeW[i] = pool.edgeW[i] + jy end
          if shiftY and pool.edgeE and pool.edgeE[i] then pool.edgeE[i] = pool.edgeE[i] + jy end
          if shiftY and pool.edgeN and pool.edgeN[i] then pool.edgeN[i] = pool.edgeN[i] + jy end
          if shiftY and pool.edgeS and pool.edgeS[i] then pool.edgeS[i] = pool.edgeS[i] + jy end
        end
      end
      -- Falling particles move with the player in full 3D.
      shiftPool(rain, rain.simActive or rain.active, true)
      shiftPool(snow, snow.simActive or snow.active, true)
      shiftPool(grain, grain.active, true)
      -- Ground marks stay on the floor: only slide in XZ on a real horizontal
      -- warp. Shifting their Y with the camera/eye made snow "splash" ride up
      -- to ceiling height and follow the view.
      local shiftGroundY = (jump2 > jumpThresh) and (math.abs(jy) > 40)
      shiftPool(wet, wet.active, shiftGroundY)
      shiftPool(gsnow, gsnow.active, shiftGroundY)
    end
  end
  if lastStreamFocus then
    lastStreamFocus[1], lastStreamFocus[2], lastStreamFocus[3] = px, py, pz
  else
    lastStreamFocus = { px, py, pz }
  end
  lastStreamKind = streamKind
  if WP._hardStreamJump then
    local a=WP._mapAnchorScratch or {0,0,0};WP._mapAnchorScratch=a;a[1],a[2],a[3]=px,py,pz
    local PS=WP._proceduralSnowModule();if PS and PS.reanchor then V.safeCall(PS.reanchor,a,SNOW_STREAM_RADIUS) end
    local PP=WP._proceduralPrecipModule();if PP and PP.reanchor then V.safeCall(PP.reanchor,a,STREAM_RADIUS) end
  end
  weather = weather or {}
  local wxId = authoritativeWeatherId(weather)
  local rainI, snowI, hailI, sandI, ashI, debrisI
  rainI, snowI, hailI, sandI, ashI, debrisI, wxId = resolveFamilyIntensities(weather, wxId)
  -- An actually active on-map 3D vortex entrains the physical WorldPrecip leaf
  -- family even during a synoptic Gale profile that omits its debris channel.
  -- Honor quality's existing leaf cap and never create a second cosmetic pool.
  local tornadoForLeaves=nil
  if weather._debrisExplicitOff~=true then
    local ok,T=V.safeCall(V.require,"Tornado")
    if ok and T and type(T.renderState)=="function" then
      local valid,live=V.safeCall(T.renderState)
      if valid and type(live)=="table" then
        for j=1,math.min(#live,4) do
          local f=live[j]
          if f and not f.offscreen and f.stage~="rope"
             and tonumber(f.x) and tonumber(f.z)
             and (f.x-px)*(f.x-px)+(f.z-pz)*(f.z-pz)<260*260 then
            tornadoForLeaves=live
            debrisI=max(debrisI,.85)
            weather.debrisIntensity=debrisI
            break
          end
        end
      end
    end
  end
  weather._populationStrength,weather._populationStrengthFixed=WP._fixedPopulationStrength()
  local frontsOn = WP._frontsEnabled()
  WP._uniformPrecipField = not frontsOn
  if frontsOn and WP._contactModule661==nil then
    local ok,module=V.safeCall(V.require,"FrontPrecipContact661")
    WP._contactModule661=ok and module or false
  end
  WP._contact661=frontsOn and WP._contactModule661 and WP._contactModule661.beginFrame(WP._lastMapId) or nil
  if WP._contact661 then
    -- S671. Supply both the particle spawner and the live procedural draw.
    -- Existing CPU trajectories remain in flight. A cloud-height change
    -- applies to new flakes too, even if snow has already finished ramping.
    local base,span=WP._contact661.band()
    if base then
      precipDeckY,precipDeckSpan=base,span
      if snowDeckActive and (WP._contact661.channels.snow or 0)>0 then
        snowDeckY,snowDeckSpan=base,span
      end
    end
  end

  -- 8.1.76 fronts-OFF weather identity authority. The frame-local cinematic
  -- weather bag can briefly publish CLEAR/zero while the host changes player
  -- pose/elevation (most visibly while hopping a ledge). That is presentation
  -- state, not a new weather decision. When fronts are OFF, prefer the player's
  -- explicit WEATHER selection; otherwise prefer the root Weather FX id while
  -- no authored transition is active. This prevents a ledge step or pose frame
  -- from reclassifying an active rainstorm as clear and tearing down the stream.
  if not frontsOn and weather._rainExplicitOff~=true and weather._transitionActive~=true then
    local owner=nil
    local S=settingsModule()
    if S and S.manualWeatherSelected then
      local ok,v=V.safeCall(S.manualWeatherSelected)
      if ok and v then owner=tostring(v):upper() end
    end
    if not owner then
      local root=tostring((V and V.weatherFxId) or ''):upper()
      if root~='' and root~='NIL' and root~='NONE' and root~='NONE_WEATHER' then owner=root end
    end
    if owner and isRainOnlyWx(owner) and not isRainOnlyWx(wxId) then
      wxId=owner
      weather.wxId=owner
    end
  end

  -- 8.1.75/8.1.76 fronts-OFF continuity latch. A manually/authored active rain weather
  -- must not be deallocated because one live channel snapshot briefly reports
  -- zero while the player walks. Preserve the last real nonzero rain amount for
  -- the same rain-family weather id; explicit RAIN AMOUNT=OFF, a real weather-id
  -- change, or an authored transition still owns shutdown. This is deliberately
  -- fronts-OFF only: fronts ON retains physical regional onset/decay.
  if not frontsOn then
    local rainFamily=isRainOnlyWx(wxId)
    local explicitOff=weather._rainExplicitOff==true
    local transitioning=weather._transitionActive==true
    if explicitOff or not rainFamily then
      rain.stableIntensity=nil;rain.stableWx=nil
    elseif rainI>.02 then
      rain.stableIntensity=rainI;rain.stableWx=wxId
    elseif not transitioning and rain.stableWx==wxId and (tonumber(rain.stableIntensity) or 0)>.02 then
      rainI=tonumber(rain.stableIntensity) or rainI
      weather.rainIntensity=rainI
    elseif not transitioning then
      -- First frame of an already-selected rain id before the live channel bag
      -- has caught up. Keep allocation alive at the smallest visible amount; as
      -- soon as the real channel arrives it replaces this floor and is latched.
      rainI=.021
      weather.rainIntensity=rainI
    end
  else
    rain.stableIntensity=nil;rain.stableWx=nil
  end

  -- Mesoscale precipitation makes the physical near shell represent the band
  -- the player is actually standing under. Far-field shaders reconstruct the
  -- broader rain/snow pattern independently, so this does not add particles or
  -- per-drop climate queries.
  do
    -- WEATHER FRONTS OFF is a uniform-weather ownership mode. Do not let the
    -- mesoscale shower-band sampler turn rain/snow/hail down as the player
    -- walks through world-space noise cells; that made precipitation visibly
    -- start and stop with movement even though the weather itself was steady.
    -- Fronts ON keeps the authored regional/banded modulation unchanged.
    if frontsOn then
      local M=WP._mesoscaleModule()
      local ms=M and (not M.ready or M.ready()) and M.peek and M.peek() or nil
      local localScale=ms and tonumber(ms.precipScale) or 1
      if localScale then
        localScale=max(.02,min(1.15,localScale))
        local baseRainI,baseSnowI,baseHailI=rainI,snowI,hailI
        rainI,snowI,hailI=rainI*localScale,snowI*localScale,hailI*localScale
        -- A mesoscale trough may thin an active front, but must not toggle the
        -- precipitation engine off merely by crossing the 0.02 allocation
        -- threshold while the authored weather channel itself remains active.
        if baseRainI>.02 and rainI<=.02 then rainI=.021 end
        if baseSnowI>.02 and snowI<=.02 then snowI=.021 end
        if baseHailI>.02 and hailI<=.02 then hailI=.021 end
      end
    end
  end
  snowI=WP._snowDemand(weather,wxId,snowI)
  if WP._contact661 and (WP._mapJustChanged or WP._contact661.indoors) then
    if WorldInteractionPrecip and WorldInteractionPrecip.clear then WorldInteractionPrecip.clear() end
  end
  if WP._contact661 and WP._contact661.indoors then
    rainI,snowI,hailI=0,0,0
  end

  -- Cloud-to-ground snow continuity. On a new snowfall, do not emit into a
  -- cloud deck that is still moving into place. Once the shared cloud handoff
  -- is >=92% complete, latch that world-space emission band and ease the snow
  -- population in over ~1.2 seconds. Existing flakes/procedural cycles keep
  -- the latched band even if cloud geometry continues a small settling motion.
  local requestedSnow=snowI
  if requestedSnow<=.02 then
    if weather._transitionActive~=true then
      snowDeckY,snowDeckSpan=nil,nil
      snowDeckWaiting,snowDeckActive=false,false
      snowDeckRamp=0
    end
    snowI=0
  else
    local transitionActive=weather._transitionActive==true
    local cloudU=tonumber(weather._cloudTransitionU) or (transitionActive and 0 or 1)
    if not snowDeckActive then
      if transitionActive and cloudU<.92 then
        -- Wait only for a real cloud handoff. Ordinary fresh snowfall should
        -- begin immediately; delaying every start made stable snow look broken.
        snowDeckWaiting=true
        snowI=0
      else
        snowDeckY=precipDeckY or (py+SNOW_CEIL*WP._cloudHeightScale())
        snowDeckSpan=precipDeckSpan or SNOW_CEIL_SPAN
        snowDeckWaiting=false;snowDeckActive=true
        -- If we actually waited for a moving cloud bank, ease the population
        -- in once that bank settles. Otherwise use the requested intensity now.
        snowDeckRamp=transitionActive and 0 or 1
      end
    end
    if snowDeckActive then
      if snowDeckRamp<1 then
        snowDeckRamp=min(1,snowDeckRamp+dt/1.20)
        local u=snowDeckRamp*snowDeckRamp*(3-2*snowDeckRamp)
        snowI=requestedSnow*u
      else
        snowI=requestedSnow
      end
      weather.snowIntensity=snowI
    end
  end
  -- precipDeckY/precipDeckSpan were supplied by CinematicAtmos from the same
  -- deck geometry used for visible 3D clouds. Do not derive a second camera-
  -- relative ceiling here; all vertical precipitation families share that bank.

  local windS = tonumber(weather and weather.rainWind) or 1
  if snowI > 0 then
    windS = tonumber(weather and weather.snowWind) or windS
  end
  -- World wind along XZ. Weather FX 4.35.18 replaces the historical fixed
  -- {0.55,0.25} lane with the shared WindEngine. This remains camera-
  -- independent, but can now veer, lull and gust continuously with weather.
  local windX, windZ = 0.55 * windS, 0.25 * windS
  local WE = windModule()
  if WE and WE.vector then
    local ok, x, z = V.safeCall(WE.vector, windS)
    if ok and tonumber(x) and tonumber(z) then windX, windZ = x, z end
  end
  -- Weather FX 7 local flow field bends/shelters the authoritative global wind
  -- around biome/city context while remaining fully world-space.
  do
    local okF,F=V.safeCall(V.require,"WindFlow")
    if okF and F and F.vector then local ok,x,z=V.safeCall(F.voxelVector or F.vector,px,pz,windS); if ok and tonumber(x) and tonumber(z) then windX,windZ=x,z end end
  end
  -- Only procedural GPU optics consume this bounded presentation wind.
  -- Never alter physical wind, weather logic, collisions, CPU snow or audio.
  WP._presentationWindStep("snow",windX,windZ,dt)
  WP._presentationWindStep("rain",windX,windZ,dt)
  WP._presentationWindStep("grain",windX,windZ,dt)
  local windMag = math.sqrt(windX*windX + windZ*windZ)
  local windDirX, windDirZ = 0, 0
  if windMag > 1e-5 then windDirX, windDirZ = windX/windMag, windZ/windMag end

  local qb = qualityBudget()
  local q = tonumber(qb.worldPrecip) or 1.0
  local weatherDistanceScale = 1.0
  do
    local S=settingsModule()
    if S and S.weatherRenderDistanceScale then
      local ok,v=V.safeCall(S.weatherRenderDistanceScale)
      if ok and tonumber(v) then weatherDistanceScale=max(0.01,min(1.0,tonumber(v))) end
    end
  end
  -- QUALITY OWNS DENSITY AND HARD PARTICLE BUDGETS. Regional rain/hail may
  -- additionally use the quality radius cap, but 8.1.92 makes snow reach a
  -- render-distance contract: low tiers may draw fewer flakes, never a smaller
  -- 100% snow world.
  local radiusCap = max(96, tonumber(qb.worldRadiusCap) or SNOW_RADIUS_MAX)
  lastFar = WP._voxelRenderDistance(streamMeta) or lastFar
  local desiredSnowR = 600
  local desiredRainR = 220
  local volumeScale=1
  if streamMeta and type(streamMeta.volume)=="table" then volumeScale=max(.72,min(1.25,tonumber(streamMeta.volume.farPrecipScale) or 1)) end
  if lastFar and lastFar > 0 then
    -- 8.1.92: snow reach is a camera/render-distance contract in BOTH front
    -- modes. The previous fronts-ON branch clamped this to 750 world units, so
    -- a host rendering farther than that exposed the edge of the snow disk and
    -- made snowfall disappear/reappear as the player crossed streaming cells.
    -- At the default 100% setting, snow now reaches the exact live voxel far
    -- distance. Lower 3D WEATHER DISTANCE values remain explicit user choices.
    desiredSnowR = max(SNOW_MIN_R, lastFar * weatherDistanceScale)
    desiredRainR = min(SNOW_RADIUS_MAX, max(96, lastFar * SNOW_FAR_FRACTION * volumeScale))
  end
  if not frontsOn and lastFar and lastFar > 0 then
    -- Fronts OFF means one uniform local weather state owns the rendered world.
    -- Rain/hail retain the same player-selected weather-only distance rule.
    desiredRainR = max(4, lastFar * weatherDistanceScale)
  end
  -- Snow coverage is a world-coverage contract, not a quality/front-radius knob.
  -- Quality may reduce particle density/count, and fronts may vary patchiness,
  -- but neither is allowed to shorten the live 3D snow volume. This guarantees
  -- that a 100% snow field cannot be out-walked before the voxel far plane.
  SNOW_STREAM_RADIUS = max(SNOW_MIN_R, desiredSnowR)
  SNOW_DRAW_RADIUS = SNOW_STREAM_RADIUS
  STREAM_RADIUS = frontsOn and min(radiusCap, desiredRainR) or max(4, desiredRainR)
  STREAM_R2 = STREAM_RADIUS * STREAM_RADIUS
  local rainCoverX,rainCoverZ=px,pz
  if not frontsOn and streamMeta and streamMeta.Voxel3D and streamMeta.Voxel3D.eye then
    rainCoverX=tonumber(streamMeta.Voxel3D.eye[1]) or rainCoverX
    rainCoverZ=tonumber(streamMeta.Voxel3D.eye[3]) or rainCoverZ
  end
  local rainSpawnX,rainSpawnZ=WP._rainCpuAnchor(rainCoverX,rainCoverZ,STREAM_RADIUS,WP._hardStreamJump)

  -- Heavy: +50%. Primal + Storm: +100% 3D rain spawn density and fall speed.
  if wxId == "HEAVY_RAIN" or wxId == "PRIMAL_RAIN" or wxId == "STORM" then
    RAIN_HEAVY_SPAWN_MUL = 2.0
    RAIN_HEAVY_FALL_MUL = 2.0
  elseif wxId == "RAIN_HEAVY" then
    RAIN_HEAVY_SPAWN_MUL = 1.5
    RAIN_HEAVY_FALL_MUL = 1.5
  else
    RAIN_HEAVY_SPAWN_MUL = 1.0
    RAIN_HEAVY_FALL_MUL = 1.0
  end

  local wantRain = 0
  if rainI > 0.02 then
    -- drops = per-tile density x rendered tiles x intensity x quality
    -- Fronts-OFF rain covers the complete rendered X/Z window, not a radial
    -- disk around the player. Use square-window area so density is preserved all
    -- the way to the voxel render edges/corners; the host far plane/frustum owns
    -- final visibility. Fronts ON keeps the inherited regional circular budget.
    local rtiles = frontsOn
      and ((math.pi * STREAM_RADIUS * STREAM_RADIUS) / (TILE * TILE))
      or (((2*STREAM_RADIUS) * (2*STREAM_RADIUS)) / (TILE * TILE))
    local rainCap = min(RAIN_MAX, max(0, floor(tonumber(qb.worldRainCap) or RAIN_MAX)))
    if weather._populationStrengthFixed then
      rainCap=max(0,floor(rainCap*weather._populationStrength+0.5))
      wantRain=min(rainCap,floor(RAIN_PER_TILE*rtiles*min(1.5,rainI/weather._populationStrength)*q*RAIN_HEAVY_SPAWN_MUL*weather._populationStrength+0.5))
    else
      wantRain=min(rainCap,floor(RAIN_PER_TILE*rtiles*min(1.5,rainI)*q*RAIN_HEAVY_SPAWN_MUL+0.5))
    end
  end

  -- SNOW VOLUME TRACKS WHAT THE HOST RENDERS.
  -- If the camera's far plane says more world is on screen, the disk grows to
  -- match and the flake count grows with its AREA -- so density per tile holds
  -- instead of the same handful of flakes being smeared over more ground. A
  -- host that publishes no far plane keeps the default radius.
  -- SANDSTORM / DUSTSTORM: widen the grain field across the rendered world
  -- so the storm surrounds the player (not a tight disk / overlay).
  if frontsOn and (wxId == "SANDSTORM" or wxId == "DUSTSTORM") then
    local stormR = max(STREAM_RADIUS * 2.45, 520)
    STREAM_RADIUS = min(radiusCap, 620, stormR)
    STREAM_R2 = STREAM_RADIUS * STREAM_RADIUS
  end
  -- ASHFALL: cover the full rendered world (same idea as dust).
  if frontsOn and (wxId == "ASHFALL" or (tonumber(weather and weather.ashIntensity) or 0) > 0.02) then
    local ashR = max(STREAM_RADIUS * 2.25, 480)
    STREAM_RADIUS = min(radiusCap, 560, ashR)
    STREAM_R2 = STREAM_RADIUS * STREAM_RADIUS
  end

  local wantSnow = 0
  if snowI > 0.02 then
    -- flakes = per-tile density x rendered tiles x intensity x quality
    local tiles = (math.pi * SNOW_STREAM_RADIUS * SNOW_STREAM_RADIUS) / (TILE * TILE)
    -- Preserve the established 1.9 visual reference, but do not clamp every
    -- stronger snow weather back to the same density. Authored Snow/Blizzard
    -- and the dedicated SNOW INTENSITY setting may scale upward until the
    -- normal quality/hard-cap ceilings stop them.
    local want = SNOW_PER_TILE * tiles * min(5.0, (weather._populationStrengthFixed and (snowI/weather._populationStrength) or snowI) / 1.9) * q
    -- BLIZZARD only: +100% 3D snow spawn
    local snowCap = min(SNOW_MAX, max(0, floor(tonumber(qb.worldSnowCap) or SNOW_MAX)))
    if wxId == "BLIZZARD" then
      want = want * 2.0
      snowCap = max(0, floor(tonumber(qb.worldBlizzardCap) or (SNOW_MAX * 2)))
    end
    if weather._populationStrengthFixed then
      want=want*weather._populationStrength
      snowCap=max(0,floor(snowCap*weather._populationStrength+0.5))
    end
    -- 8.2.5 requested visible-density multipliers. Apply them AFTER the
    -- established 8.2.4 weather/quality cap calculation so each named weather
    -- is an exact multiplier of its previous logical 3D snow population while
    -- leaving every other snow weather and every CPU fallback budget unchanged.
    local previousWantSnow = min(snowCap, floor(want + 0.5))
    local visibleMul = 1
    if wxId == "SNOW_LIGHT" or wxId == "SNOW" or wxId == "THUNDERSNOW" or wxId == "TSNOW" or wxId == "DRAGONSTORM" then
      visibleMul = 2
    elseif wxId == "BLIZZARD" then
      visibleMul = 4
    end
    wantSnow = previousWantSnow * visibleMul
  end

  -- 8.1.54: once the real procedural backend has completed an in-host draw
  -- probe, it owns the ENTIRE visible snow population, including the near
  -- field. Lua retains only a tiny interaction sample for first-person face
  -- specks. Ground collision/settling is intentionally disabled in 8.1.54
  -- while the SnowPack surface resolver is being repaired. This preserves the
  -- exact logical 100k/200k visual population without per-flake CPU integration
  -- or near-field instance uploads on supported hosts.
  -- 8.2.4 full-path performance authority.
  --
  -- There are TWO fundamentally different snow costs:
  --   1) a proven procedural GPU field, where Lua needs only a tiny face-contact
  --      sample; and
  --   2) the compatibility CPU renderer, where every simulated flake is also
  --      integrated and rebuilt into a dynamic visible mesh every frame.
  --
  -- 8.2.3 still initialized wantSnowSim to the complete logical storm. If a
  -- phone rejected the procedural shader/point path, the fallback therefore
  -- became 2,400 CPU flakes even on POTATO and up to 200,000 on MAX BLIZZARD.
  -- That is catastrophic and also bypasses the long-standing per-quality
  -- `qb.snow` CPU budget. The fallback now obeys that CPU budget immediately,
  -- including the first frame before a procedural draw has been proven.
  local cpuSnowCap=max(24,floor(tonumber(qb.snow) or 720))
  local wantSnowSim=min(wantSnow,cpuSnowCap)
  local gpuSnow=0
  local snowFullGPU=false
  local simRadius=SNOW_STREAM_RADIUS
  snow.physicalNear=false
  snow.physicalNearRadius=0
  local function gpuSnowCpuTarget()
    -- V68 hybrid ownership: in FPV a bounded PHYSICAL near shell owns the
    -- flakes the player can actually watch reach local terrain. The procedural
    -- field still owns the huge mid/far population, but its shader cuts a
    -- matching soft hole around this shell so density is never doubled.
    -- Quality scales precision before identity: POTATO keeps 64 physical
    -- flakes, BALANCED roughly 288 and ULTRA/MAX caps at 384.
    local face=firstPerson()
    if not face then return min(wantSnow,1),false end
    local qcap=max(8,floor(tonumber(qb.snowProbeCap) or 96))
    local physical=min(384,max(32,floor(qcap*4+0.5)))
    return min(wantSnow,physical),true
  end
  if wantSnow>0 then
    local PS=WP._proceduralSnowModule()
    local gpuOK=false
    if PS and PS.canVirtualize then local ok,v=V.safeCall(PS.canVirtualize);gpuOK=ok and v==true end
    if gpuOK then
      snowFullGPU=true
      local target,physical=gpuSnowCpuTarget()
      snow.physicalNear=physical
      snow.physicalNearRadius=physical and min(SNOW_STREAM_RADIUS,28) or 0
      simRadius=physical and snow.physicalNearRadius or min(SNOW_STREAM_RADIUS,48)
      wantSnowSim=target
      gpuSnow=wantSnow
    end
  end

  -- 8.1.54: once ProceduralPrecipField is driver-proven, it owns the complete
  -- visible rain field. The CPU keeps only 96 interaction probes for lens hits,
  -- roof/canopy interception and wet/splash events. Unsupported hosts retain
  -- the complete legacy CPU simulation/draw path.
  -- Capture the 0 -> raining edge before rain.active is overwritten below.
  -- On that one frame every physical slot is refreshed and stratified through
  -- the fall column, including stale pooled slots left from an earlier storm.
  local primeRain = wantRain > 0 and (rain.active or 0) <= 0
  if wantRain > 0 and WP._hardStreamJump then primeRain=true end
  -- 8.2.6 all-weather performance qualification: visible rain must never route
  -- a world-scale logical population through the legacy CPU recycler. Start from
  -- the quality-tier CPU safety cap, then hand the complete authored population
  -- to the procedural GPU backend whenever that backend has been proven. This
  -- applies at EVERY nonzero density; the old fronts/1200 threshold made low-tier
  -- rain paradoxically more CPU-heavy than dense rain on phones.
  local cpuRainCap=max(24,floor(tonumber(qb.rain) or 720))
  rain.simActive=min(wantRain,cpuRainCap);rain.gpuActive=0;rain.gpuFullVisual=false;rain.simRadius=STREAM_RADIUS
  if wantRain>0 then
    local PP=WP._proceduralPrecipModule();local gpuOK=false
    if PP and PP.canVirtualize then local ok,v=V.safeCall(PP.canVirtualize,'rain',WP._mixed680(wxId,sandI,ashI),not frontsOn);gpuOK=ok and v==true end
    if gpuOK then
      -- 8.5.5 FPV ground-contact continuity: keep a bounded PHYSICAL near
      -- rain shell even after the procedural backend proves itself. The old
      -- full-GPU handoff hid the CPU drops completely, so top-down still read
      -- as rain while FPV lost the only drops that actually collide with the
      -- local terrain/roofs and visibly descend into the floor. The procedural
      -- field now begins outside this exact shell, preventing double density.
      rain.gpuFullVisual=true
      local fpvRain=firstPerson()
      -- A 96-drop / 48-unit shell can prove impacts statistically yet still be
      -- visually empty in a horizontal FPV view. Keep the full procedural world
      -- field, but reserve a denser bounded physical shell near the camera so
      -- streaks visibly traverse eye height and the final metres to terrain.
      local nearRadius=fpvRain and 40 or 48
      local nearCap=fpvRain and 384 or 96
      rain.simRadius=min(STREAM_RADIUS,nearRadius)
      rain.simActive=min(wantRain,min(cpuRainCap,nearCap))
      rain.gpuActive=wantRain
    end
  end
  do local recycleMul=(WP._uniformPrecipField==true) and 1.55 or 1.25;rain.recycleR2=(rain.simRadius*recycleMul)*(rain.simRadius*recycleMul) end
  rain.lastIntensity,rain.lastWindX,rain.lastWindZ=rainI,windX,windZ

  -- 8.1.64: the corrected bounded SnowPack support resolver is live again.
  -- Build one shared support context for rain interception, snow settling,
  -- persistent banks and footprints. This does NOT restore the retired full
  -- CPU snow population: on procedural hosts only the <=96 interaction probes
  -- below touch SnowPack, while the GPU field still owns the visual storm.
  -- Camera/focus Y is only a provisional fallback. The real flat-world floor
  -- comes from VoxelScene through SnowPack below; this distinction is critical
  -- in FPV, where Battle Art can expose an orbit/player anchor far above the
  -- load-bearing terrain plane.
  local groundY,groundAuthoritative = WP._resolvePlayerGroundY(streamMeta,groundMarkY - 0.3)
  rainGroundY = groundY
  WP._resolvedGroundY=groundY
  WP._resolvedGroundAuthoritative=groundAuthoritative==true
  local SP=snowPackModule()
  -- 8.1.69: SNOW ACCUMULATION is independent from falling-snow intensity.
  -- Keep SnowPack's exact support resolver live even while accumulation is OFF
  -- so bounded CPU snow probes still collide/recycle at the real terrain floor.
  local accumulationOn=true
  local S=settingsModule()
  if S and S.snowAccumulationEnabled then
    local ok,v=V.safeCall(S.snowAccumulationEnabled)
    if ok then accumulationOn=(v~=false) end
  end
  if SP and SP.setEnabled then V.safeCall(SP.setEnabled,accumulationOn) end
  if not accumulationOn then
    WP._snowPackDepositAcc=0
    WP._snowPackStormAge=0
  end
  local snowCtx=nil
  -- 8.2.4: SNOW ACCUMULATION OFF must really turn the SnowPack/support hot path
  -- off for pure snowfall. 8.2.3 still rebuilt the full support context every
  -- frame and ran exact surface sweeps for invisible snow probes even though no
  -- bank could be deposited. Rain still needs the shared support context for
  -- roof/canopy/material impacts.
  local supportCtxNeeded=(accumulationOn and wantSnow>0) or rainI>0.02 or (WP._contact661 and hailI>.02)
  if supportCtxNeeded and SP and SP.ACCUMULATION_ENABLED and SP.beginFrame then
    local refreshCtx=true
    if accumulationOn and wantSnow>0 and rainI<=0.02 then
      -- Pure snow accumulation is a slow ground process. Reuse the exact support
      -- context for 100 ms; map changes or meaningful movement refresh it
      -- immediately. This removes 5/6 of the region/ground-cache setup work at
      -- 60 FPS without lowering falling-snow animation cadence.
      local cx,cz=tonumber(WP._snowSupportX),tonumber(WP._snowSupportZ)
      local dx,dz=cx and (px-cx) or 1e9,cz and (pz-cz) or 1e9
      refreshCtx=(WP._snowSupportCtx==nil) or WP._mapJustChanged==true
        or (simTime-(tonumber(WP._snowSupportAt) or -1e9)>=0.10)
        or (dx*dx+dz*dz>=144)
      if not refreshCtx then snowCtx=WP._snowSupportCtx end
    end
    if refreshCtx then
      local ok,ctx=V.safeCall(SP.beginFrame,streamMeta,groundY,hostVoxelSceneModule(),hostTileShapeModule(),WP._hostStructuresModule())
      if ok then
        snowCtx=ctx
        if accumulationOn and wantSnow>0 and rainI<=0.02 then
          WP._snowSupportCtx,WP._snowSupportAt,WP._snowSupportX,WP._snowSupportZ=ctx,simTime,px,pz
        end
      end
    end
  else
    WP._snowSupportCtx,WP._snowSupportAt,WP._snowSupportX,WP._snowSupportZ=nil,nil,nil,nil
  end

  -- Resolve the real floor only AFTER the shared voxel support context exists.
  -- SnowPack.beginFrame replaces the provisional camera/player Y with the host's
  -- exact VoxelScene.groundAt(player cell) result. This fixes the native FPV
  -- failure where rain latched a lower boundary tens of units above terrain and
  -- therefore expired before any visible ground contact.
  if snowCtx and tonumber(snowCtx.fallbackGroundY) then
    groundY=tonumber(snowCtx.fallbackGroundY)
    rainGroundY=groundY
    groundMarkY=groundY+0.3
    WP._resolvedGroundY=groundY
    if snowCtx.collisionEnabled==true then WP._resolvedGroundAuthoritative=true end
  end
  if WP._contact661 and WP._contact661.cell and (wantRain>0 or wantSnow>0 or hailI>.02) and love and love.graphics then
    local air=WP._airModule672()
    if air then
      -- Accumulation OFF still needs a visual support plane. Do not start
      -- snow deposition, ground pools or per-flake sweeps in this case.
      local ctx=snowCtx
      if not ctx and SP and SP.beginFrame then
        local ok,v=V.safeCall(SP.beginFrame,streamMeta,groundY,hostVoxelSceneModule(),hostTileShapeModule(),WP._hostStructuresModule())
        if ok then ctx=v end
      end
      local radius=max(wantSnow>0 and SNOW_STREAM_RADIUS or 0,wantRain>0 and STREAM_RADIUS or 0,hailI>.02 and desiredRainR or 0)
      local top=(precipDeckY or py+RAIN_CEIL*WP._cloudHeightScale())+(precipDeckSpan or RAIN_CEIL_SPAN)
      WP._visualCtx672=ctx
      WP._field672=air.update(WP._contact661,SP,ctx,px,pz,radius,groundY,top,simTime,WP._mapJustChanged)
    end
  end
  local rainFloorBottom=groundY-WP._precipGroundKillMargin
  if wantRain>0 and (primeRain or WP._mapJustChanged or rain.fieldBottomY==nil) then
    rain.fieldBottomY=rainFloorBottom
  elseif wantRain>0 and abs((tonumber(rain.fieldBottomY) or rainFloorBottom)-rainFloorBottom) > TILE*2 then
    -- A large discrepancy is a host bootstrap/camera-authority correction, not
    -- an ordinary ledge. Rephase only in this catastrophic case.
    rain.fieldBottomY=rainFloorBottom
  elseif wantRain<=0 then
    rain.fieldBottomY=nil
  end

  -- WorldInteractionPrecip owns rain roof/canopy beads, not snowfall. Do not
  -- run its fixed 128-slot update loop on every pure-snow frame just because the
  -- module exists; only advance it while rain is active or retained beads are
  -- still alive from a preceding rain frame.
  if WorldInteractionPrecip and WorldInteractionPrecip.update then
    local interactionLive=false
    if WorldInteractionPrecip.stats then
      local ok,st=V.safeCall(WorldInteractionPrecip.stats)
      interactionLive=ok and st and (tonumber(st.active) or 0)>0
    end
    if rainI>0.02 or interactionLive then WorldInteractionPrecip.update(rainDt,snowCtx,SP,px,pz,addWetMark,WP._contact661) end
  end

  ensureRain(rain.simActive)
  ensureSnow(wantSnowSim)
  if rain.gpuFullVisual and rain.n>max(rain.simActive*2,rain.simActive+256) then WP._trimPool(rain,rain.simActive,"rain") end
  if snowFullGPU and snow.n>max(wantSnowSim*2,wantSnowSim+256) then WP._trimPool(snow,wantSnowSim,"snow") end
  -- Weather off / CLEAR: drop live particle counts immediately so 3D precip
  -- does not keep drawing the previous storm for a few frames.
  if wantRain <= 0 then rain.active,rain.simActive,rain.gpuActive,rain.gpuFullVisual=0,0,0,false end
  if wantSnow <= 0 then snow.active,snow.simActive,snow.gpuActive,snow.gpuFullVisual=0,0,0,false end

  -- ---- RAIN (world-space integration + flat-world structure interception) --
  local rx, ry, rz = rain.x, rain.y, rain.z
  local rvx, rvy, rvz, rhs = rain.vx, rain.vy, rain.vz, rain.hSpeed
  local rlife, rmax, rseed, rgrav = rain.life, rain.maxLife, rain.seed, rain.grav
  local rEye = lastEye
  local fpvNow = (rEye ~= nil) and firstPerson()
  local rainWantFace = fpvNow
  local splashEnabled = splashesEnabled() and (qb.splash == nil or (tonumber(qb.splash) or 0) > 0)
  local rex, rey, rez = 0, 0, 0
  if rainWantFace then rex, rey, rez = rEye[1] or 0, rEye[2] or 0, rEye[3] or 0 end
  local rainSteerAmt = windMag > 0.01 and math.min(1, rainDt * 0.75) or 0
  for i = 1, rain.simActive do
    if primeRain then
      spawnRainAt(i, rainSpawnX, py, rainSpawnZ, rainI, windX, windZ, rain.simRadius, true)
    elseif rx[i] == 0 and ry[i] == 0 and rz[i] == 0 and rlife[i] == 0 then
      spawnRainAt(i, rainSpawnX, py, rainSpawnZ, rainI, windX, windZ, rain.simRadius, false)
    end
    rlife[i] = rlife[i] + rainDt
    -- Live gusts gently steer already-falling drops. Newly spawned drops still
    -- get personal velocity variance, while long-lived drops curve naturally
    -- into a changing world wind instead of keeping an obsolete heading.
    if rainSteerAmt > 0 then
      rvx[i], rvz[i] = steerHorizontalCached(rvx[i], rvz[i], windDirX, windDirZ, rhs[i], rainSteerAmt)
    end
    -- Integrate independent velocity (world axes only)
    local previousY=ry[i]
    rx[i] = rx[i] + rvx[i] * rainDt
    ry[i] = ry[i] + rvy[i] * rainDt
    rz[i] = rz[i] + rvz[i] * rainDt
    -- Mild gravity reinforcement (per-drop variation already in vy)
    rvy[i] = rvy[i] - (rgrav[i] or (18 + (rseed[i] or 0) * 8)) * rainDt
    -- Was `py - 2`, a fixed couple of units, while snow settles at
    -- py - GROUND_DROP (a full tile lower). Rain stopping a tile above where
    -- snow lands is the same "falls short of the floor" bug, so both now use
    -- the one ground plane.
    -- Rain on the lens. Snow had face contact from 4.28.69 and rain had none,
    -- which is backwards: a drop hitting you is a far stronger first-person cue
    -- than a flake, because it arrives fast and bursts. Same mechanism -- the
    -- speck exists only because a simulated drop really intersected the eye
    -- sphere -- so it is a consequence of the sim, not a screen overlay.
    --
    -- Written with a flag rather than `goto`: goto is Lua 5.2+, and while
    -- LuaJIT accepts it, plain 5.1 does not. This module has already been dead
    -- on arrival once over a dialect mistake (5.3 bitwise operators) and is not
    -- going there twice.
    local rHit = false
    if rainWantFace then
      local fx, fy, fz = rx[i] - rex, ry[i] - rey, rz[i] - rez
      if (fx * fx + fy * fy + fz * fz) < FACE_R2 then
        if not WP._contact661 or WP._contact661.exposed("rain",rx[i],ry[i],rz[i],SP,snowCtx or WP._visualCtx672) then
          addFaceHit(fx, fy, fz, rain.size[i] * 1.6)
        end
        spawnRainAt(i, rainSpawnX, py, rainSpawnZ, rainI, windX, windZ, rain.simRadius, false)
        rHit = true
      end
    end
    if rHit then
      -- consumed on the lens
    else
      -- Flat-world structure/material interception. The same exact support
      -- resolver used by snow now classifies liquid impacts so grass, water, ice,
      -- canopy and hard raised surfaces do not all produce the same splash.
      local structureHit=false
      local surfaceY,kind,class,art,profile=nil,nil,nil,nil,nil
      if snowCtx and snowCtx.collisionEnabled and SP and SP.surfaceAt
          and ry[i] < groundMarkY + 96 then
        surfaceY,kind,class,art,profile=SP.surfaceAt(snowCtx,rx[i],rz[i])
        local sy=tonumber(surfaceY) or groundMarkY
        local raised=(kind=="raised");local canopy=(kind=="tree")
        local surfaceContact=(raised or canopy or kind=="water" or kind=="ice" or kind=="grass") and ry[i] <= sy+0.35
        if surfaceContact then
          local canopyPass=canopy and (((tonumber(rseed[i]) or 0)*997.0)%1.0)>0.58
          if canopyPass then
            -- A permeable canopy pass must continue toward the real ground. Do
            -- not let the generic ground branch immediately reinterpret the
            -- crown height as the landing plane.
            surfaceY,kind,class,art,profile=nil,nil,nil,nil,nil
          end
          if not canopyPass then
            -- A primed or streamed drop can already be under a roof.
            -- Recycle it quietly. Only an approach from above can hit it.
            if not WP._contact661 or ((not raised or previousY>sy+.35) and WP._contact661.accept("rain",rx[i],rz[i])) then
              rainLanded=rainLanded+1
              if raised then
                if WorldInteractionPrecip and WorldInteractionPrecip.spawnRoof then WorldInteractionPrecip.spawnRoof(snowCtx,SP,rx[i],sy,rz[i],rseed[i],false,WP._contact661) end
              elseif canopy then
                if WorldInteractionPrecip and WorldInteractionPrecip.spawnCanopy then WorldInteractionPrecip.spawnCanopy(snowCtx,rx[i],sy,rz[i],false,WP._contact661 and SP) end
              elseif splashEnabled then
                addWetMark(rx[i],sy,rz[i],0.30+random()*0.42,kind,class,art)
              end
            end
            spawnRainAt(i,rainSpawnX,py,rainSpawnZ,rainI,windX,windZ,rain.simRadius,false)
            structureHit=true
          end
        end
      end
      if structureHit then
        -- consumed on roof/prop/canopy/material surface
      else
        local impactY=tonumber(surfaceY) or groundMarkY
        if ry[i] < impactY then
          if not WP._contact661 or WP._contact661.accept("rain",rx[i],rz[i]) then
            rainLanded = rainLanded + 1
            if splashEnabled then
              addWetMark(rx[i], impactY, rz[i], 0.35 + random() * 0.45, kind, class, art)
            end
          end
          spawnRainAt(i, rainSpawnX, py, rainSpawnZ, rainI, windX, windZ, rain.simRadius, false)
      elseif rlife[i] >= rmax[i] or ((rx[i]-rainSpawnX)*(rx[i]-rainSpawnX)+(rz[i]-rainSpawnZ)*(rz[i]-rainSpawnZ)) > (rain.recycleR2 or STREAM_R2) then
        spawnRainAt(i, rainSpawnX, py, rainSpawnZ, rainI, windX, windZ, rain.simRadius, false)
      end
      end
    end
  end
  rain.active = wantRain

  -- Age wet marks (dry-up).
  local wActive = wet.active or 0
  local wage = wet.age
  for i = 1, wActive do
    local life=wet.life[i] or WET_LIFE
    if wage[i] < life then wage[i] = wage[i] + dt end
  end

  -- Random small wet flecks across the whole rain volume (not only under the player).
  if rainI > 0.05 and splashEnabled then
    local rate = 28 * min(1.6, rainI) * rainDt
    local nSpawn = floor(rate)
    if random() < (rate - nSpawn) then nSpawn = nSpawn + 1 end
    for _ = 1, nSpawn do
      local ang = random() * PI2
      local rad = (random() ^ 0.4) * STREAM_RADIUS
      if WP._contact661 then
        WP._contact661.splash(SP,snowCtx,rainSpawnX+cos(ang)*rad,rainSpawnZ+sin(ang)*rad,0.22+random()*.38,addWetMark)
      else
        addWetMark(rainSpawnX + cos(ang) * rad, groundMarkY, rainSpawnZ + sin(ang) * rad, 0.22 + random() * 0.38)
      end
    end
  end

  -- ---- SNOW ----------------------------------------------------------------
  local sx, sy, sz = snow.x, snow.y, snow.z
  local svx, svy, svz, shs = snow.vx, snow.vy, snow.vz, snow.hSpeed
  local slife, smax, sseed = snow.life, snow.maxLife, snow.seed
  local sph, srot, sspin = snow.ph, snow.rot, snow.spin
  -- `groundY` remains the lifecycle floor. SnowPack is intentionally absent
  -- from the falling-snow integration path in 8.1.54.
  local recycleR2 = (simRadius * 1.25) * (simRadius * 1.25)
  -- Face contact only in true first person. Third-person / tilted 3D must not
  -- leave camera-locked "ceiling" snow splashes.
  local eye = lastEye
  local wantFace = (eye ~= nil) and fpvNow
  local ex, ey, ez = 0, 0, 0
  if wantFace then ex, ey, ez = eye[1] or 0, eye[2] or 0, eye[3] or 0 end

  local snowSteerAmt = windMag > 0.01 and math.min(1, dt * 0.48) or 0
  for i = 1, wantSnowSim do
    if WP._hardStreamJump or (slife[i] <= 0 and smax[i] <= 0)
        or (sx[i] == 0 and sy[i] == 0 and sz[i] == 0 and slife[i] == 0) then
      spawnSnowAt(i, px, py, pz, snowI, windX, windZ, true, simRadius)
    end
    slife[i] = slife[i] + dt
    local seed = sseed[i] or 0.5
    local ph = (sph[i] or 0) + dt * (0.7 + seed * 1.4)
    sph[i] = ph
    srot[i] = (srot[i] or 0) + (sspin[i] or 0) * dt
    if snowSteerAmt > 0 then
      svx[i], svz[i] = steerHorizontalCached(svx[i], svz[i], windDirX, windDirZ, shs[i], snowSteerAmt)
    end
    local oldSX,oldSY,oldSZ=sx[i],sy[i],sz[i]

    -- Same motion equations, deriving invariant coefficients from the already
    -- stored seed. Seven redundant 200k-entry arrays used to hold these exact
    -- affine expressions and increased both RAM footprint and cache misses.
    local turb = 1.1 + seed * 2.4
    local swayX = fsin(ph) * turb + fsin(ph * 0.41 + seed * 5.2) * turb * 0.75
    local swayZ = fcos(ph * 0.88 + seed) * turb * 0.95 + fcos(ph * 0.33 + seed * 3.7) * turb * 0.55
    local bob = fsin(ph * 1.15 + seed * 2.8) * (0.55 + seed * 0.7)
    sx[i] = sx[i] + (svx[i] + swayX) * dt
    sy[i] = sy[i] + (svy[i] + bob) * dt
    sz[i] = sz[i] + (svz[i] + swayZ) * dt

    -- Soft gravity toward a lower terminal speed (matches the 40% slower fall).
    if svy[i] > -14 then
      svy[i] = svy[i] - (0.7 + seed * 1.2) * dt
    end

    -- NO player wrap. Flakes keep world positions. Only recycle when:
    --   hit the eye, hit ground, lifetime ends, or drifted out of the volume.
    local recycle = false

    if wantFace then
      local fx, fy, fz = sx[i] - ex, sy[i] - ey, sz[i] - ez
      if (fx * fx + fy * fy + fz * fz) < FACE_R2 then
        -- A real flake really reached the eye. Consume it and leave a speck.
        if not WP._contact661 or WP._contact661.exposed("snow",sx[i],sy[i],sz[i],SP,snowCtx or WP._visualCtx672) then
          addFaceHit(fx, fy, fz, snow.size[i])
        end
        recycle = true
      end
    end

    if not recycle then
      local dx = sx[i] - px
      local dz = sz[i] - pz
      local depth = py - sy[i]
      if depth > snowDeepest then snowDeepest = depth end
      -- 8.1.64: resolve only the bounded interaction probes against exact
      -- point support. A hit deposits SnowPack state and recycles the probe;
      -- the procedural/GPU field remains the visual owner of dense snowfall.
      -- The procedural visual field does not need per-probe terrain sweeps.
      -- Aggregate SnowPack deposition handles accumulated ground coverage, and
      -- the tiny CPU sample exists only for face contact/telemetry. Keep exact
      -- flake-vs-terrain resolution solely for the capped legacy CPU-visible
      -- fallback, where those simulated flakes are the actual visible field.
      local physicalContactBand=snow.physicalNear==true and sy[i] <= groundY+48
      if ((not snowFullGPU) or physicalContactBand)
          and i<=max(8,floor(tonumber(qb.snowProbeCap) or 96))
          and snowCtx and snowCtx.collisionEnabled and SP and SP.resolveFlake then
        local hit=SP.resolveFlake(snowCtx,oldSX,oldSY,oldSZ,sx[i],sy[i],sz[i],snow.size[i],WP._contact661)
        if hit then
          if not hit.rejected661 then snowLanded=snowLanded+1 end
          recycle=true
        end
      end
      if not recycle and sy[i] < groundY - WP._precipGroundKillMargin then
        if not WP._contact661 or WP._contact661.accept("snow",sx[i],sz[i]) then snowLanded=snowLanded+1 end
        recycle = true
      elseif not recycle and slife[i] >= (smax[i] or 8) then
        snowExpiredAir = snowExpiredAir + 1
        recycle = true
      elseif snow.physicalNear~=true and (dx * dx + dz * dz) > recycleR2 then
        recycle = true
      end
    end

    if recycle then
      spawnSnowAt(i, px, py, pz, snowI, windX, windZ, false, simRadius)
    end
  end
  snow.active,snow.simActive,snow.gpuActive,snow.simRadius,snow.gpuFullVisual=wantSnow,wantSnowSim,gpuSnow,simRadius,snowFullGPU
  snow.lastIntensity,snow.lastWindX,snow.lastWindZ=snowI,windX,windZ

  -- 8.1.64: advance persistent SnowPack state for snow, post-snow melting and
  -- player tracks, then stage only the quality-bounded visible prefixes.
  if accumulationOn and SP and SP.update then V.safeCall(SP.update,dt,snowCtx,wantSnow>0,wxId) end
  if accumulationOn and snowCtx and snowCtx.collisionEnabled and SP and SP.fillGroundPool and SP.fillFootPool then
    -- Dense procedural snow has only <=96 CPU interaction probes, so literal
    -- probe impacts alone would leave a visually empty ground field. Convert
    -- the logical GPU snowfall into a tiny bounded aggregate deposition stream.
    -- The inherited safety ceiling remains at most 24 exact-support samples/second;
    -- 8.1.68 deliberately runs lower, topping out at 18 after its startup ramp.
    -- 8.1.68 removes the old 4px 9x9 player lattice entirely: that deterministic
    -- grid was visible as straight accumulation lines and repeatedly hammered
    -- the same nearby points at storm startup. A golden-angle field distributes
    -- support samples over the full local snowfall footprint instead.
    if accumulationOn and wantSnow>0 and SP.deposit then
      WP._snowPackStormAge=min(180,(tonumber(WP._snowPackStormAge) or 0)+dt)
      local ramp=min(1,WP._snowPackStormAge/45)
      local sampleRate=min(18,max(2.0,snowI*3.6))*(0.16+0.84*ramp)
      WP._snowPackDepositAcc=(tonumber(WP._snowPackDepositAcc) or 0)+dt*sampleRate
      local dn=floor(WP._snowPackDepositAcc)
      WP._snowPackDepositAcc=WP._snowPackDepositAcc-dn
      for j=1,dn do
        WP._snowPackDepositSerial=(tonumber(WP._snowPackDepositSerial) or 0)+1
        local serial=WP._snowPackDepositSerial
        local u=fhash(serial,0.173+simTime*0.011)
        local v=fhash(serial,0.619+simTime*0.017)
        local a=serial*2.399963229728653+(u-0.5)*0.48
        -- Accumulation covers the same effective field as visible 3D snow.
        -- 8.1.72 made precipitation distance player-adjustable, but the bank
        -- sampler was still hard-coded to 112 units and therefore formed a
        -- small white circle around the player. Sample the full live snow field.
        local radius=4+sqrt(v)*max(0,SNOW_STREAM_RADIUS-4)
        local dx,dz=cos(a)*radius,sin(a)*radius
        local snowPX,snowPZ=px,pz
        local liveP=streamMeta and streamMeta.player
        if liveP and tonumber(liveP.px) and tonumber(liveP.py) then
          -- Anchor the broad distributed field to the gameplay player's actual
          -- sprite centre, not a camera/voxel focus with a different origin.
          snowPX,snowPZ=tonumber(liveP.px)+8,tonumber(liveP.py)+8
        end
        local depositFn=SP.depositAggregate or SP.deposit
        if not WP._contact661 or WP._contact661.accept("snow",snowPX+dx,snowPZ+dz) then
          depositFn(snowCtx,snowPX+dx,snowPZ+dz,0.72+0.48*fhash(serial,0.911))
        end
      end
    else
      WP._snowPackDepositAcc=0
      WP._snowPackStormAge=0
    end
    ensureGSnow()
    -- 8.2.3: accumulated banks are a slow-changing physical field, not a
    -- falling-particle animation. The old path rescanned up to 2048 SnowPack
    -- cells, restaged up to thousands of patches, rerasterized coverage, and
    -- rebuilt/uploaded the complete bank mesh on EVERY frame. Refresh the
    -- staged world bank at 10 Hz (or immediately after meaningful movement/map
    -- change), then reuse the exact immutable staged geometry between refreshes.
    -- Falling snow remains full per-render-frame animation; this cadence applies
    -- only to ground accumulation whose depth evolves far more slowly.
    local gx,gz=tonumber(WP._gsnowStageX),tonumber(WP._gsnowStageZ)
    local gdx,gdz=gx and (px-gx) or 1e9,gz and (pz-gz) or 1e9
    local stageDue=(WP._mapJustChanged==true) or (WP._gsnowStageAt==nil)
      or (simTime-(tonumber(WP._gsnowStageAt) or -1e9)>=0.10)
      or (gdx*gdx+gdz*gdz>=144)
    if stageDue then
      V.safeCall(SP.fillGroundPool,gsnow,max(0,floor(tonumber(qb.snowPackDrawCap) or GSNOW_MAX)),snowCtx,px,pz,SNOW_STREAM_RADIUS)
      V.safeCall(SP.fillFootPool,foot,max(0,floor(tonumber(qb.footDrawCap) or FOOT_MAX)),snowCtx)
      WP._gsnowStageAt,WP._gsnowStageX,WP._gsnowStageZ=simTime,px,pz
      WP._gsnowPoolRevision=(tonumber(WP._gsnowPoolRevision) or 0)+1
      local SSP=WP._snowSurfacePaintModule()
      if SSP and SSP.capture then V.safeCall(SSP.capture,snowCtx,gsnow,px,pz,SNOW_STREAM_RADIUS) end
    end
  else
    gsnow.active=0; foot.active=0
    WP._gsnowStageAt,WP._gsnowStageX,WP._gsnowStageZ=nil,nil,nil
    WP._gsnowPoolRevision=(tonumber(WP._gsnowPoolRevision) or 0)+1
    local SSP=WP._snowSurfacePaintModule()
    if SSP and SSP.clearCapture then V.safeCall(SSP.clearCapture) end
  end

  -- Age face specks.
  local fActive = face.active or 0
  for i = 1, fActive do
    if face.age[i] < FACE_LIFE then face.age[i] = face.age[i] + dt end
  end

  -- ---- GRAINS: hail / sand / ash / debris-leaves ---------------------------
  -- A weather may legitimately request MORE THAN ONE grain family. Sandstorm
  -- carries blowing debris, and DRAGONSTORM carries sand + debris at the same
  -- time. The old implementation picked exactly one family by priority, so a
  -- valid sand channel silently stole the only grain slot and 3D leaves never
  -- spawned. Keep one allocation pool, but partition its active prefix into a
  -- segment per family so every requested animation can coexist.
  local wxGrain = tostring((weather and weather.wxId) or wxId or ""):upper()
  -- ASHFALL historically had an explicit floor; retain it without zeroing any
  -- other family. CinematicAtmos now hard-resets and re-derives every driver on
  -- every frame, so stale channels no longer need an exclusive-family hack.
  if wxGrain == "ASHFALL" and ashI < 0.02 then ashI = 1.45 end

  local grainWant = grain.target
  local grainDistanceAreaScale = (not frontsOn) and (weatherDistanceScale * weatherDistanceScale) or 1.0
  grainWant[1], grainWant[2], grainWant[3], grainWant[4] = 0, 0, 0, 0
  if hailI > 0.02 then
    local hailCap=min(HAIL_MAX,max(0,floor(tonumber(qb.worldHailCap) or HAIL_MAX)))
    if weather._populationStrengthFixed then hailCap=max(0,floor(hailCap*weather._populationStrength+0.5)) end
    grainWant[1] = min(hailCap, floor(HAIL_MAX * min(1.6, weather._populationStrengthFixed and (hailI/weather._populationStrength) or hailI) * 0.8 * q * grainDistanceAreaScale * (weather._populationStrengthFixed and weather._populationStrength or 1) + 0.5))
  end
  if sandI > 0.02 then
    local sandMax = min(GRAIN_MAX * 12,max(0,floor(tonumber(qb.worldSandCap) or (GRAIN_MAX*12))))
    if weather._populationStrengthFixed then sandMax=max(0,floor(sandMax*weather._populationStrength+0.5)) end
    grainWant[2] = min(sandMax, floor(GRAIN_MAX * min(2.4, weather._populationStrengthFixed and (sandI/weather._populationStrength) or sandI) * 0.85 * q * 12 * grainDistanceAreaScale * (weather._populationStrengthFixed and weather._populationStrength or 1) + 0.5))
  end
  if debrisI > 0.02 then
    local debrisCap=min(GRAIN_MAX,max(0,floor(tonumber(qb.worldDebrisCap) or GRAIN_MAX)))
    if weather._populationStrengthFixed then debrisCap=max(0,floor(debrisCap*weather._populationStrength+0.5)) end
    grainWant[3] = min(debrisCap, floor(GRAIN_MAX * min(1.8, weather._populationStrengthFixed and (debrisI/weather._populationStrength) or debrisI) * 0.85 * q * grainDistanceAreaScale * (weather._populationStrengthFixed and weather._populationStrength or 1) + 0.5))
  end
  if ashI > 0.02 then
    -- Dense ash from the cloud bank (grey + black). Spawn count ×3.
    local ashMax = min(GRAIN_MAX * 3,max(0,floor(tonumber(qb.worldAshCap) or (GRAIN_MAX*3))))
    if weather._populationStrengthFixed then ashMax=max(0,floor(ashMax*weather._populationStrength+0.5)) end
    grainWant[4] = min(ashMax, floor(GRAIN_MAX * min(2.0, weather._populationStrengthFixed and (ashI/weather._populationStrength) or ashI) * 0.90 * q * 3 * grainDistanceAreaScale * (weather._populationStrengthFixed and weather._populationStrength or 1) + 0.5))
  end

  grain.intensity[1],grain.intensity[2],grain.intensity[3],grain.intensity[4]=hailI,sandI,debrisI,ashI
  grain.lastWindX,grain.lastWindZ=windX,windZ
  -- S679. The first support probe compiles the particle program and reads
  -- back a test canvas. Only hail, sand and ash can use it here. Rain
  -- checks capability separately before assigning its interaction shell.
  grain.proceduralOK=false
  if grainWant[1]>0 or grainWant[2]>0 or grainWant[4]>0 then
    grain.procedural=WP._proceduralPrecipModule()
    -- S680. Resolve the mixed program before assigning any GPU grains.
    -- If it cannot be created, this update keeps its CPU safety population.
    if grain.procedural and grain.procedural.supported then
      local family=(grainWant[2]>0 or grainWant[4]>0 or wxGrain=="SLEET" or wxId=="SLEET") and "mixed" or "hail"
      local ok,v=V.safeCall(grain.procedural.supported,family,not frontsOn)
      grain.proceduralOK=ok and v==true
    end
  end
  local cpuGrainCap=max(12,floor(tonumber(qb.grain) or 260))
  for kind=1,4 do
    local logical=grainWant[kind] or 0
    -- Leaves/debris stay fully physical because settling/NPC/building collision
    -- is authored behavior. Noninteractive hail/sand/ash default to a bounded
    -- CPU compatibility population, never the world logical population.
    grain.simTarget[kind]=(kind==3) and logical or min(logical,cpuGrainCap)
    grain.gpuTarget[kind]=0;grain.gpuFullVisual[kind]=false
    grain.physicalNear[kind]=false;grain.physicalNearRadius[kind]=0
    grain.simRadius[kind]=(kind==3) and STREAM_RADIUS or desiredRainR
    -- Simulation/interactions may collapse to a tiny probe radius after GPU
    -- virtualization, but visible weather never may. Hail/sand/ash keep the
    -- full live voxel render-distance contract when fronts are OFF.
    grain.visualRadius[kind]=(kind==3) and STREAM_RADIUS or desiredRainR
    -- 8.2.6: if the procedural backend is proven, it owns every nonzero visual
    -- hail/sand/ash population, including POTATO/LOW counts below the old 1200
    -- threshold. This removes the low-tier CPU inversion while preserving all
    -- logical GPU counts and keeping leaves physical.
    if kind~=3 and logical>0 and grain.proceduralOK then
      local can=false
      if grain.procedural.canVirtualize then local ok,v=V.safeCall(grain.procedural.canVirtualize);can=ok and v==true end
      if can then
        grain.gpuFullVisual[kind]=true
        -- Hail needs a real local contact layer in FPV. Reserve a bounded CPU
        -- shell and make ProceduralPrecipField begin outside the same radius.
        -- Sand/dust/ash remain fully procedural because they do not require a
        -- hard local impact event and their world-space continuity is already
        -- proven by the procedural grid/anchor handoff.
        local physicalHail=(kind==1) and firstPerson()
        if physicalHail then
          local hailCap=min(cpuGrainCap,192)
          grain.physicalNear[kind]=true
          grain.physicalNearRadius[kind]=min(desiredRainR,18)
          grain.simRadius[kind]=grain.physicalNearRadius[kind]
          grain.simTarget[kind]=min(logical,hailCap)
        else
          grain.simRadius[kind]=4
          grain.simTarget[kind]=0
        end
        grain.gpuTarget[kind]=logical
      end
    end
  end
  local wantGrain = grain.simTarget[1] + grain.simTarget[2] + grain.simTarget[3] + grain.simTarget[4]
  ensureGrain(wantGrain)
  -- Once any noninteractive grain family has real GPU ownership, release the
  -- retired CPU visual pool immediately instead of retaining its old high-water
  -- mark. This is transition-only work because pool.n==wantGrain afterward.
  local grainHasGPUVisual = grain.gpuFullVisual[1] or grain.gpuFullVisual[2] or grain.gpuFullVisual[4]
  if grain.n>wantGrain and (grainHasGPUVisual or grain.n>max(wantGrain*2,wantGrain+512)) then
    WP._trimPool(grain,wantGrain,"grain")
  end
  local gx, gy, gz = grain.x, grain.y, grain.z
  local gvx, gvy, gvz = grain.vx, grain.vy, grain.vz
  -- No second tornado snapshot or second source of weather authority.
  local leafVortex,leafFunnels=nil,tornadoForLeaves
  if leafFunnels and (grain.simTarget[3] or 0)>0 then
    local ok,L=V.safeCall(V.require,"TornadoLeafVortex")
    if ok and L and type(L.steer)=="function" then leafVortex=L end
  end
  WP._leafVortexHits=0
  local LP = leafPhysicsModule()
  local leafCtx = nil
  if LP and LP.beginFrame and (grain.simTarget[3] or 0) > 0 then
    local ok, ctx = V.safeCall(LP.beginFrame, streamMeta, groundY, hostVoxelSceneModule())
    if ok then leafCtx = ctx end
  end
  local leafSettleCap = floor((grain.simTarget[3] or 0) * ((LP and LP.MAX_SETTLED_FRACTION) or 0.28) + 0.5)
  local leafSettled = 0
  if (grain.simTarget[3] or 0) > 0 then
    local leafFirst = (grain.simTarget[1] or 0) + (grain.simTarget[2] or 0) + 1
    local leafLast = leafFirst + (grain.simTarget[3] or 0) - 1
    for li = leafFirst, leafLast do
      if grain.kind[li] == 3 and grain.leafSettled[li] then leafSettled = leafSettled + 1 end
    end
  end
  local sandFloorY=WP._windParticleBaseY(py)-3
  local slot = 0
  for grainKind = 1, 4 do
    local familyCount = grain.simTarget[grainKind] or 0
    grain.start[grainKind] = slot + 1
    local steerRate = (grainKind == 2 and 1.10) or (grainKind == 3 and 1.35) or (grainKind == 4 and 0.42) or 0.30
    local grainSteerAmt = windMag > 0.01 and math.min(1, dt * steerRate) or 0
    for _ = 1, familyCount do
      slot = slot + 1
      local i = slot
      -- Fresh slots start at origin with maxLife=1 — force a real spawn. A
      -- weather transition may also repurpose this slot for another family.
      if WP._hardStreamJump or (gx[i] == 0 and gy[i] == 0 and gz[i] == 0 and grain.life[i] == 0)
          or grain.kind[i] ~= grainKind then
        spawnGrainAt(i, px, py, pz, grainKind, windX, windZ, true, grain.simRadius[grainKind])
      end
      grain.life[i] = grain.life[i] + dt
      if grainSteerAmt > 0 then
        gvx[i], gvz[i] = steerHorizontalCached(gvx[i], gvz[i], windDirX, windDirZ, grain.hSpeed[i], grainSteerAmt)
      end
      -- Sand turbulence: small eddy noise so grit does not lock into parallel lines
      if grainKind == 2 then
        local seed=grain.seed[i] or .5
        local wob = fsin(simTime * (3.2 + seed * 6.5) + seed * 14.0) * 8.5
        local wob2 = fcos(simTime * (2.4 + seed * 4.0) + seed * 9.0) * 6.0
        gx[i] = gx[i] + (gvx[i] + wob) * dt
        gy[i] = gy[i] + (gvy[i] + wob2 * 0.35) * dt
        gz[i] = gz[i] + (gvz[i] + wob2) * dt
      elseif grainKind == 3 then
        -- Leaf flutter plus real voxel/NPC contact. Leaves remain ordinary
        -- world particles while airborne; collision only changes their world
        -- trajectory/state and never parents them to a camera or actor.
        -- Repair initial/legacy penetration before integrating. A swept test
        -- assumes its starting point is free; without this guard a leaf born
        -- inside a building could legitimately see only decreasing heights and
        -- escape through the outer wall. Retry several normal spawns, then lift
        -- above the sampled solid surface as a fail-safe.
        if LP and leafCtx and leafCtx.collisionEnabled and LP.isPenetrating
            and not grain.leafSettled[i] and grain.leafNeedsBirthCheck[i] then
          local penetrating, top = LP.isPenetrating(leafCtx, gx[i], gy[i], gz[i])
          local tries = 0
          while penetrating and tries < 5 do
            spawnGrainAt(i, px, py, pz, grainKind, windX, windZ, false, grain.simRadius[grainKind])
            tries = tries + 1
            penetrating, top = LP.isPenetrating(leafCtx, gx[i], gy[i], gz[i])
          end
          if penetrating then
            gy[i] = max(gy[i], (tonumber(top) or groundY) + (LP.LEAF_RADIUS or 1.25) + 0.35)
          end
          -- Subsequent frames use LP.resolve's exact swept-wall/ground/NPC
          -- collision, including its starting-footprint penetration test.
          -- If collision is not yet available during map streaming, retain
          -- this bit until the host has authoritative terrain to test against.
          grain.leafNeedsBirthCheck[i] = false
        end
        local oldX, oldY, oldZ = gx[i], gy[i], gz[i]
        local wasSettle=grain.leafSettled[i]==true
        if leafVortex and leafVortex.steer(grain,i,leafFunnels,dt) then
          WP._leafVortexHits=WP._leafVortexHits+1
          if wasSettle and not grain.leafSettled[i] then
            leafSettled=max(0,leafSettled-1)
          end
        end
        if not grain.leafSettled[i] then
          local seed=grain.seed[i] or .5
          local flutter = fsin(simTime * (3.6 + seed * 5.0) + seed * 11.0) * 7.0
          local bob = fcos(simTime * (2.2 + seed * 3.5) + seed * 6.0) * 4.5
          gx[i] = gx[i] + (gvx[i] + flutter) * dt
          gy[i] = gy[i] + (gvy[i] + bob) * dt
          gz[i] = gz[i] + (gvz[i] + flutter * 0.7) * dt
          -- A little gravity keeps wall-hit leaves sliding toward the base
          -- instead of hovering indefinitely after their horizontal bounce.
          if gvy[i] > -8.0 then gvy[i] = gvy[i] - 2.2 * dt end
        end
        if LP and LP.resolve and leafCtx then
          local allowSettle = leafSettled < leafSettleCap
          local wasSettled = grain.leafSettled[i] == true
          local result = LP.resolve(grain, i, dt, oldX, oldY, oldZ, leafCtx, windX, windZ, allowSettle)
          if result == "settled" and not wasSettled and grain.leafSettled[i] then
            leafSettled = leafSettled + 1
          elseif wasSettled and not grain.leafSettled[i] then
            leafSettled = max(0,leafSettled-1)
          elseif result == "expired-settle" then
            if wasSettled and leafSettled > 0 then leafSettled = leafSettled - 1 end
            spawnGrainAt(i, px, py, pz, grainKind, windX, windZ, false, grain.simRadius[grainKind])
          end
        end
      else
        gx[i] = gx[i] + gvx[i] * dt
        gy[i] = gy[i] + gvy[i] * dt
        gz[i] = gz[i] + gvz[i] * dt
      end
      -- Sand recycles below the same surface used by its four spawn bands.
      -- Hail / ash / leaves reach the same floor plane as rain/snow deposits.
      local floorY = (grainKind == 2) and sandFloorY or groundY
      if WP._contact661 and grainKind==1 and gy[i]<groundY+96 and snowCtx and snowCtx.collisionEnabled and SP.surfaceAt then
        floorY=SP.surfaceAt(snowCtx,gx[i],gz[i]) or groundY
      end
      local settledLeaf = grainKind == 3 and grain.leafSettled[i] == true
      local hitFloor=(not settledLeaf and gy[i] < floorY)
      if hitFloor and grainKind==1 and (not WP._contact661 or (gy[i]-gvy[i]*dt>=floorY and WP._contact661.accept("hail",gx[i],gz[i]))) then
        WP._hailGroundContacts=(WP._hailGroundContacts or 0)+1
      end
      if (not settledLeaf and grain.life[i] >= grain.maxLife[i])
          or hitFloor
          or ((gx[i]-px)*(gx[i]-px)+(gz[i]-pz)*(gz[i]-pz)) > ((grain.simRadius[grainKind] or STREAM_RADIUS)*1.25)^2 then
        spawnGrainAt(i, px, py, pz, grainKind, windX, windZ, false, grain.simRadius[grainKind])
      end
    end
  end
  grain.active = wantGrain
  -- grain.target stays the authored logical count; simTarget is the actual Lua
  -- population and gpuTarget is the zero-upload procedural remainder.
  -- No copy/allocation is performed for these persistent tables.

end

-- ---------------------------------------------------------------------------
-- VERTEX BUFFER
-- ---------------------------------------------------------------------------
-- One persistent table-of-tables per stream, mutated in place. The previous
-- code built a fresh `verts` table and a fresh 7-field table per vertex every
-- frame — at the snow cap that is 25,200 allocations per frame before the GPU
-- sees anything. Nothing here allocates once the buffer has reached its high
-- water mark.
local RAIN_FMT = {
  { "VertexPosition", "float", 3 },
  { "RainTint", "float", 4 },
}
local SNOW_FMT = RAIN_FMT  -- one proven card layout for every 3D particle family

local Buf = {}
Buf.__index = Buf

local function newBuf()
  return setmetatable({ v = {}, cap = 0, n = 0 }, Buf)
end

function Buf:reset() self.n = 0 end

-- Release high-water storage only on explicit suspension of the 3D system.
-- Ordinary weather and map changes continue to reuse these rows.
function Buf:retire696()
  if self.cap>0 then self.v,self.n,self.cap={},0,0 end
end

-- Grow the backing store to at least n entries. Needed because the mesh is
-- allocated with headroom past the current fill, and setVertices reads real
-- table entries -- without reserving, the mesh could only ever be created at
-- exactly the high water mark, so a fluctuating particle count reallocated the
-- VBO every time the count ticked up.
function Buf:reserve(n)
  local v = self.v
  for i = self.cap + 1, n do v[i] = { 0, 0, 0, 0, 0, 0, 0 } end
  if n > self.cap then self.cap = n end
end

function Buf:push(x, y, z, r, g, b, a)
  local n = self.n + 1
  self.n = n
  local t = self.v[n]
  if t then
    t[1], t[2], t[3], t[4], t[5], t[6], t[7] = x, y, z, r, g, b, a
  else
    self.v[n] = { x, y, z, r, g, b, a }
    self.cap = n
  end
  -- Entries past n from a previous, busier frame stay in the table untouched;
  -- they are never uploaded because the upload is a prefix of length n.
end

-- Only call on a dedicated six-vertex card buffer, after corners 1,2,3.
-- setVertices reads each row synchronously. Both triangles can share the
-- coordinates and tints for corners 1 and 3, with no indexed-mesh dependency.
-- The shared bank and footprint buffer must continue to own each separate row.
function Buf:repeatCorners696()
  local v,n=self.v,self.n
  v[n+1],v[n+2]=v[n-2],v[n]
  self.n=n+2
end

local rainBuf, snowBuf, wetBuf, grainBuf, gsnowBuf, faceBuf =
  newBuf(), newBuf(), newBuf(), newBuf(), newBuf(), newBuf()

-- Meshes are allocated at the buffer's high water mark and only re-created when
-- it grows, so the common case is a prefix upload into an existing VBO.
local meshCap = {}
local prefixUpload = nil   -- nil = untested, true/false = known

-- GPU/driver state cache. VP is identical for every WorldPrecip subpass in one
-- draw frame, and several passes reuse the same shader. Upload it once per
-- shader per frame. The host sends row-major matrices. Only probe the legacy
-- signature if the explicit layout failed, then retain the accepted mode.
local wpDrawSerial = 0
local vpSentSerial = setmetatable({}, { __mode = "k" })
local vpSendMode = setmetatable({}, { __mode = "k" })

local function sendVPOnce(sh, vp)
  if not sh or not vp then return false end
  if vpSentSerial[sh] == wpDrawSerial then return true end
  local mode = vpSendMode[sh]
  local ok = false
  if mode == "default" then
    ok = V.safeCall(sh.send, sh, "vp", vp)
  elseif mode == "row" then
    ok = V.safeCall(sh.send, sh, "vp", "row", vp)
  else
    ok = V.safeCall(sh.send, sh, "vp", "row", vp)
    if ok then mode="row"
    else
      ok = V.safeCall(sh.send, sh, "vp", vp)
      if ok then mode="default" end
    end
    vpSendMode[sh] = mode
  end
  if ok then vpSentSerial[sh] = wpDrawSerial end
  return ok
end

local function uploadMesh(mesh, fmt, buf)
  local n = buf.n
  if n < 3 then return nil end
  -- Central GPU batch manager owns VBO high-water allocation when available.
  -- Existing local uploader remains the fail-open compatibility path.
  local PB=particleBatcher()
  if PB and PB.upload then
    local ok,m=V.safeCall(PB.upload,mesh,fmt,buf.v,n,"stream",.35)
    if ok and m then return m end
  end
  local cap = (mesh and meshCap[mesh]) or 0
  if (not mesh) or cap < n then
    if mesh then meshCap[mesh] = nil end
    -- Grow with headroom so a slowly rising particle count does not reallocate
    -- every frame. Never past what the buffer can actually supply.
    local want = floor(n * 1.35) + 256
    buf:reserve(want)
    local ok, m = V.safeCall(love.graphics.newMesh, fmt, want, "triangles", "stream")
    if not ok or not m then return nil end
    mesh = m
    meshCap[mesh] = want
  end

  if prefixUpload ~= false then
    local ok = V.safeCall(mesh.setVertices, mesh, buf.v, 1, n)
    if ok then
      prefixUpload = true
      V.safeCall(mesh.setDrawRange, mesh, 1, n)
      return mesh
    end
    prefixUpload = false
  end

  -- Fallback host without the 3-argument setVertices: upload a slice. One table
  -- per frame instead of tens of thousands — still worth it.
  local slice = {}
  local v = buf.v
  for i = 1, n do slice[i] = v[i] end
  if not V.safeCall(mesh.setVertices, mesh, slice) then
    meshCap[mesh] = nil
    return nil
  end
  V.safeCall(mesh.setDrawRange, mesh, 1, n)
  return mesh
end

-- ---------------------------------------------------------------------------
-- SHADERS
-- ---------------------------------------------------------------------------
-- Ordinary weather never creates the Fronts terrain and storm textures.
-- Use the original unwrapped card source only when no contact is pending.
-- Keep an independent cache for Fronts so a style change cannot lose the
-- terrain test or reuse a previous frame's contact uniforms.
function WP._ordinary708()
  if WP._field672 or WP._frontsEnabled() then return false end
  local S=settingsModule()
  if not S or not S.weatherStyle then return false end
  local ok,style=V.safeCall(S.weatherStyle)
  return ok and (style=='2d' or style=='3d')
end
function WP._off708(key)
  local S=settingsModule()
  if S and type(S[key])=="function" then
    local ok,v=V.safeCall(S[key])
    return ok and v==true
  end
  return false
end
function WP._plainShader708(src)
  local ok,sh=V.safeCall(love.graphics.newShader,src)
  if ok and sh then return sh end
  return WP._shader672(src)
end

local function getRainShader()
  local plain=WP._ordinary708()
  local cacheKey=plain and "plainRain708" or "rainShader"
  if shaderCache[cacheKey] ~= nil then return shaderCache[cacheKey] or nil end
  if not (love and love.graphics and love.graphics.newShader) then shaderCache[cacheKey]=false; return nil end
  WP._warmFirstUse("precip.rain_shader")
  local ok, sh = V.safeCall(plain and WP._plainShader708 or WP._shader672, [[
#ifdef VERTEX
  extern mat4 vp;
  attribute vec4 RainTint;
  varying vec4 vCol;
  vec4 position(mat4 t, vec4 v) { vCol=RainTint; return vp*vec4(v.xyz,1.0); }
#endif
#ifdef PIXEL
  extern float particleRealism;
  varying vec4 vCol;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    float rl=clamp(floor(particleRealism+0.5),1.0,5.0);
    float along=clamp(vCol.g,0.0,1.0);
    float x=abs(vCol.b*2.0-1.0);
    float ends=smoothstep(.015,.14,along)*(1.0-smoothstep(.94,1.0,along));
    float shape=0.0;
    if(rl<1.5){
      shape=(1.0-smoothstep(.48,.88,x))*ends;
    }else if(rl<2.5){
      float taper=.24+.76*sqrt(max(0.0,along));
      shape=(1.0-smoothstep(.18,1.0,x/max(.14,taper)))*ends;
    }else if(rl<3.5){
      float taper=.16+.84*sqrt(max(0.0,along));
      float nx=x/max(.11,taper);
      float tail=(1.0-smoothstep(.12,1.0,nx))*ends;
      vec2 hp=vec2((vCol.b*2.0-1.0)*.92,(along-.82)*4.3);
      float head=1.0-smoothstep(.42,1.0,dot(hp,hp));
      shape=max(tail*.82,head);
    }else if(rl<4.5){
      float taper=.12+.88*sqrt(max(0.0,along));
      float nx=x/max(.10,taper);
      float tail=(1.0-smoothstep(.10,1.0,nx))*ends;
      vec2 hp=vec2((vCol.b*2.0-1.0)*.78,(along-.83)*4.6);
      float head=1.0-smoothstep(.38,1.0,dot(hp,hp));
      shape=max(tail*.72,head);
    }else{
      float taper=.09+.91*sqrt(max(0.0,along));
      float nx=x/max(.09,taper);
      float tail=(1.0-smoothstep(.08,.92,nx))*ends;
      vec2 hp=vec2((vCol.b*2.0-1.0)*.68,(along-.84)*5.2);
      float head=1.0-smoothstep(.34,1.0,dot(hp,hp));
      shape=max(tail*.62,head);
    }
    float core=1.0-smoothstep(.02,.28,x);
    float alpha=vCol.a*shape*.82;
    vec3 water=vec3(.62,.72,.82);
    float glint=core*smoothstep(.64,.92,along)*(1.0-smoothstep(.94,1.0,along));
    water=mix(water,min(vec3(1.0),water+vec3(.11,.13,.15)),glint*(.16+.035*rl));
    return vec4(water,alpha)*color;
  }
#endif
]])
  shaderCache[cacheKey]=(ok and sh) or false
  WP._warmCreated("precip.rain_shader",ok and sh~=nil)
  return shaderCache[cacheKey] or nil
end

local function getCardFallbackShader()
  if shaderCache.cardFallbackShader ~= nil then return shaderCache.cardFallbackShader or nil end
  if not (love and love.graphics and love.graphics.newShader) then
    shaderCache.cardFallbackShader = false
    return nil
  end
  WP._warmFirstUse("precip.card_fallback_shader")
  local ok, sh = V.safeCall(love.graphics.newShader, [[
#ifdef VERTEX
  extern mat4 vp;
  attribute vec4 RainTint;
  varying vec4 vCol;
  vec4 position(mat4 t, vec4 v) {
    vCol = RainTint;
    return vp * vec4(v.xyz, 1.0);
  }
#endif
#ifdef PIXEL
  varying vec4 vCol;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 p = vec2(vCol.g, vCol.b) * 2.0 - 1.0;
    float d = dot(p, p);
    float a = vCol.a * (1.0 - smoothstep(0.72, 1.0, d));
    return vec4(vec3(0.72 + 0.28 * vCol.r), a) * color;
  }
#endif
]])
  shaderCache.cardFallbackShader = (ok and sh) or false
  WP._warmCreated("precip.card_fallback_shader",ok and sh~=nil)
  return shaderCache.cardFallbackShader or nil
end

function WP._splashShader()
  if shaderCache.splashShader ~= nil then return shaderCache.splashShader or nil end
  if not (love and love.graphics and love.graphics.newShader) then shaderCache.splashShader=false; return nil end
  WP._warmFirstUse("precip.splash_shader")
  local ok,sh=V.safeCall(love.graphics.newShader, [[
#ifdef VERTEX
  extern mat4 vp;
  attribute vec4 RainTint;
  varying vec4 vCol;
  vec4 position(mat4 t, vec4 v) { vCol=RainTint; return vp*vec4(v.xyz,1.0); }
#endif
#ifdef PIXEL
  varying vec4 vCol;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 p=vec2(vCol.g,vCol.b)*2.0-1.0;
    float r=length(p);
    if(r>1.02) discard;
    float style=clamp(floor(vCol.r*5.0+0.5),1.0,5.0);
    float outer=1.0-smoothstep(.055,.145,abs(r-.72));
    float echo=1.0-smoothstep(.045,.125,abs(r-.43));
    float crown=1.0-smoothstep(.075,.18,abs(r-.88));
    float water=1.0-step(.5,abs(style-4.0));
    float ice=1.0-step(.5,abs(style-5.0));
    float vegetation=1.0-step(.5,abs(style-2.0));
    float hard=1.0-step(.5,abs(style-3.0));
    float shape=outer*(.72+.16*water+.10*hard)+echo*(.16+.24*water+.10*ice)+crown*(.08+.18*water);
    shape*=1.0-smoothstep(.93,1.02,r);
    if(shape<.018) discard;
    vec3 soil=vec3(.70,.77,.84);
    vec3 waterCol=vec3(.74,.91,1.0);
    vec3 iceCol=vec3(.82,.94,1.0);
    vec3 rgb=mix(soil,waterCol,water);
    rgb=mix(rgb,iceCol,ice);
    rgb*=1.0-.10*vegetation;
    return vec4(rgb,vCol.a*min(1.0,shape))*color;
  }
#endif
]])
  shaderCache.splashShader=(ok and sh) or false
  WP._warmCreated("precip.splash_shader",ok and sh~=nil)
  return shaderCache.splashShader or nil
end

local SNOW_PIXEL_5TIER = [=[
#ifdef PIXEL
  extern float snowRealism;
  varying vec4 vCol;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 p=vec2(vCol.g,vCol.b)*2.0-1.0;
    vec2 ap=abs(p); float r2=dot(p,p); if(r2>1.06) discard;
    float seed=clamp(vCol.r,0.0,1.0);
    float rl=clamp(floor(snowRealism+0.5),1.0,5.0);
    float shape=0.0;
    float hexr=max(ap.y,ap.x*0.8660254+ap.y*0.5);
    float d0=ap.y;
    float d1=abs(0.8660254*p.x+0.5*p.y);
    float d2=abs(0.8660254*p.x-0.5*p.y);
    float spoke=min(d0,min(d1,d2));
    if(rl<1.5){
      shape=1.0-smoothstep(.18,1.0,r2); shape*=shape;
    }else if(rl<2.5){
      shape=1.0-smoothstep(.72,.98,hexr);
      shape=max(shape*.88,1.0-smoothstep(.018,.060,abs(hexr-.48)));
    }else if(rl<3.5){
      float armW=.027+seed*.012;
      float arms=(1.0-smoothstep(armW,armW*2.20,spoke));
      arms*=smoothstep(.018,.075,r2)*(1.0-smoothstep(.78,1.04,r2));
      float ring1=1.0-smoothstep(.018,.050,abs(hexr-(.30+seed*.035)));
      float ring2=1.0-smoothstep(.016,.046,abs(hexr-(.53-seed*.025)));
      float core=1.0-smoothstep(.012,.060,r2);
      shape=max(core,max(arms,max(ring1*.78,ring2*.62)));
    }else if(rl<4.5){
      float arms=1.0-smoothstep(.020,.056,spoke);
      float b1=min(abs(d0-.22*ap.x),min(abs(d1-.22*d2),abs(d2-.22*d1)));
      float b2=min(abs(d0-.38*ap.x),min(abs(d1-.38*d2),abs(d2-.38*d1)));
      float branch=(1.0-smoothstep(.018,.054,b1))*.72+(1.0-smoothstep(.016,.050,b2))*.48;
      branch*=smoothstep(.10,.88,1.0-r2);
      float core=1.0-smoothstep(.08,.16,hexr);
      shape=max(core,max(arms,clamp(branch,0.0,1.0)))*(1.0-smoothstep(.90,1.05,r2));
    }else{
      if(seed<.22){
        float plate=1.0-smoothstep(.68,.96,hexr);
        float inner=1.0-smoothstep(.020,.062,abs(hexr-.43));
        shape=max(plate*.76,inner);
      }else if(seed<.42){
        float column=(1.0-smoothstep(.12,.24,ap.x))*(1.0-smoothstep(.78,1.0,ap.y));
        float cap=1.0-smoothstep(.26,.52,dot(vec2(p.x,p.y*.55),vec2(p.x,p.y*.55)));
        shape=max(column,cap*.72);
      }else if(seed<.76){
        float arms=1.0-smoothstep(.017,.048,spoke);
        float b1=min(abs(d0-.24*ap.x),min(abs(d1-.24*d2),abs(d2-.24*d1)));
        float b2=min(abs(d0-.43*ap.x),min(abs(d1-.43*d2),abs(d2-.43*d1)));
        float branch=max(1.0-smoothstep(.014,.044,b1),(1.0-smoothstep(.013,.041,b2))*.78);
        float core=1.0-smoothstep(.050,.13,hexr);
        shape=max(core,max(arms,branch))*(1.0-smoothstep(.91,1.05,r2));
      }else{
        vec2 q1=p-vec2(.22,-.08);vec2 q2=p+vec2(.19,.16);vec2 q3=p-vec2(-.06,.23);
        float a=1.0-smoothstep(.10,.38,dot(q1,q1));
        float b=1.0-smoothstep(.08,.34,dot(q2,q2));
        float c=1.0-smoothstep(.09,.36,dot(q3,q3));
        float rim=1.0-smoothstep(.54,.92,hexr+.04*(p.x-p.y));
        shape=max(rim*.62,max(a,max(b,c)));
      }
    }
    shape*=1.0-smoothstep(.96,1.06,r2);
    if(shape<.018) discard;
    vec3 ice=mix(vec3(.82,.90,1.0),vec3(1.0),.32+seed*.52);
    vec3 rgb=ice*(.72+shape*.42);
    return vec4(rgb,vCol.a*shape)*color;
  }
#endif
]=]
WP._SNOW_BALL_PIXEL_5TIER = [=[
#ifdef PIXEL
  extern float snowRealism;
  varying vec4 vCol;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    // BALL is a shape family, independent of realism. Every level remains
    // compact/rounded while progressively adding spherical shading, packed
    // snow facets, riming and aggregate structure.
    vec2 p=vec2(vCol.g,vCol.b)*2.0-1.0;
    vec2 ap=abs(p); float r2=dot(p,p); if(r2>1.18) discard;
    float seed=clamp(vCol.r,0.0,1.0);
    float rl=clamp(floor(snowRealism+0.5),1.0,5.0);
    float shape=0.0; float surface=0.0; float glint=0.0;
    if(rl<1.5){
      shape=1.0-smoothstep(.16,1.0,r2); shape*=shape;
      surface=.82+.18*(1.0-r2);
    }else if(rl<2.5){
      shape=1.0-smoothstep(.72,1.0,r2);
      float dome=sqrt(max(0.0,1.0-min(1.0,r2)));
      surface=.66+.30*dome+.08*(-p.x+p.y);
      glint=(1.0-smoothstep(.03,.20,dot(p-vec2(-.28,.28),p-vec2(-.28,.28))))*.20;
    }else if(rl<3.5){
      float round=1.0-smoothstep(.77,1.0,r2);
      float facet=1.0-smoothstep(.72,1.0,max(ap.x,ap.y)*.88+sqrt(max(0.0,r2))*.22);
      shape=max(round*.86,facet*.72);
      float grain=abs(p.x*p.y)*.34+abs(p.x+p.y)*.08;
      surface=.69+.24*(1.0-r2)+grain;
      glint=(1.0-smoothstep(.02,.14,dot(p-vec2(-.24,.24),p-vec2(-.24,.24))))*.24;
    }else if(rl<4.5){
      float core=1.0-smoothstep(.66,.98,r2);
      vec2 q1=p-vec2(.18,-.06); vec2 q2=p+vec2(.15,.12); vec2 q3=p-vec2(-.04,.18);
      float l1=1.0-smoothstep(.11,.34,dot(q1,q1));
      float l2=1.0-smoothstep(.10,.31,dot(q2,q2));
      float l3=1.0-smoothstep(.09,.29,dot(q3,q3));
      shape=max(core,max(l1*.62,max(l2*.58,l3*.54)))*(1.0-smoothstep(.96,1.13,r2));
      surface=.66+.27*(1.0-r2)+.10*(l1+l2+l3);
      glint=(1.0-smoothstep(.025,.16,dot(p-vec2(-.22,.25),p-vec2(-.22,.25))))*.28;
    }else{
      vec2 q1=p-vec2(.17,-.10); vec2 q2=p+vec2(.16,.12); vec2 q3=p-vec2(-.07,.20); vec2 q4=p+vec2(.04,.22);
      float core=1.0-smoothstep(.58,.93,r2);
      float l1=1.0-smoothstep(.08,.30,dot(q1,q1));
      float l2=1.0-smoothstep(.08,.28,dot(q2,q2));
      float l3=1.0-smoothstep(.07,.27,dot(q3,q3));
      float l4=1.0-smoothstep(.07,.26,dot(q4,q4));
      shape=max(core,max(l1*.70,max(l2*.67,max(l3*.62,l4*.58))));
      shape*=1.0-smoothstep(.98,1.15,r2);
      float pore1=1.0-smoothstep(.012,.050,dot(p-vec2(.12,.02),p-vec2(.12,.02)));
      float pore2=1.0-smoothstep(.010,.042,dot(p+vec2(.18,.16),p+vec2(.18,.16)));
      surface=.62+.28*(1.0-r2)+.09*(l1+l2+l3+l4)-.12*(pore1+pore2);
      glint=(1.0-smoothstep(.02,.13,dot(p-vec2(-.20,.24),p-vec2(-.20,.24))))*.32;
    }
    shape=clamp(shape,0.0,1.0); if(shape<.018) discard;
    vec3 ice=mix(vec3(.82,.89,.98),vec3(.99,1.0,1.0),.42+seed*.34);
    vec3 rgb=ice*clamp(surface,0.56,1.20)+vec3(glint);
    return vec4(rgb,vCol.a*shape)*color;
  }
#endif
]=]


local function getSnowShader(shape)
  local ball=(shape or WP._selectedSnowShape())=="ball"
  local plain=WP._ordinary708()
  local cacheKey=ball and "snowShaderBall" or "snowShader"
  if plain then cacheKey=ball and "plainSnowBall708" or "plainSnow708" end
  local telemetryName=ball and "precip.snow_ball_shader" or "precip.snow_flake_shader"
  local cached=shaderCache[cacheKey]
  if cached ~= nil then return cached or nil end
  if not (love and love.graphics and love.graphics.newShader) then shaderCache[cacheKey]=false; return nil end
  local pixel=ball and WP._SNOW_BALL_PIXEL_5TIER or SNOW_PIXEL_5TIER
  WP._warmFirstUse(telemetryName)
  local ok, sh = V.safeCall(plain and WP._plainShader708 or WP._shader672, [=[
#ifdef VERTEX
  extern mat4 vp;
  attribute vec4 RainTint;
  varying vec4 vCol;
  vec4 position(mat4 t, vec4 v) { vCol=RainTint; return vp*vec4(v.xyz,1.0); }
#endif
]=] .. pixel)
  shaderCache[cacheKey]=(ok and sh) or false
  WP._warmCreated(telemetryName,ok and sh~=nil)
  return shaderCache[cacheKey] or nil
end

local function sendSnowRealism(sh)
  if not sh or not sh.send then return end
  local rl=WP._selectedSnowRealism()
  V.safeCall(sh.send,sh,"snowRealism",rl)
end

-- Declared before drawGrains uses it. In the previous file this sat *below*
-- drawGrains, so the call resolved to a nil global and threw every frame.
-- HAIL. Snow and hail are both white, so the difference has to be entirely in
-- the EDGE and the motion. The shared snow shader fades over a wide radius,
-- which is what makes a flake a soft smudge -- run hail through it and you get
-- small snowflakes, which is exactly what it looked like.
--
-- This is a hard disc: opaque to nearly the full radius, then a one-step rim so
-- it is round rather than square. Plus a bright off-centre highlight, which is
-- what sells a lump of ice over a dot of paint.
local function getHailShader()
  local plain=WP._ordinary708()
  local cacheKey=plain and "plainHail708" or "hailShader"
  if shaderCache[cacheKey] ~= nil then return shaderCache[cacheKey] or nil end
  if not (love and love.graphics and love.graphics.newShader) then shaderCache[cacheKey]=false; return nil end
  WP._warmFirstUse("precip.hail_shader")
  local ok, sh = V.safeCall(plain and WP._plainShader708 or WP._shader672, [[
#ifdef VERTEX
  extern mat4 vp;
  attribute vec4 RainTint;
  varying vec4 vCol;
  vec4 position(mat4 t, vec4 v) { vCol=RainTint; return vp*vec4(v.xyz,1.0); }
#endif
#ifdef PIXEL
  extern float particleRealism;
  extern float particleFamily;
  varying vec4 vCol;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    float rl=clamp(floor(particleRealism+0.5),1.0,5.0);
    float sleet=step(.5,particleFamily);
    vec2 p=vec2(vCol.g,vCol.b)*2.0-1.0;
    vec2 ap=abs(p); float d=dot(p,p); float hexr=max(ap.y,ap.x*.8660254+ap.y*.5);
    float seed=clamp(vCol.r,0.0,1.0); float shape=0.0;
    if(sleet<.5){
      if(rl<1.5) shape=1.0-smoothstep(.32,1.0,d);
      else if(rl<2.5) shape=1.0-smoothstep(.62,1.0,d);
      else if(rl<3.5) shape=1.0-smoothstep(.72,.94,hexr);
      else if(rl<4.5){float body=1.0-smoothstep(.74,.96,hexr);float ring=1.0-smoothstep(.025,.08,abs(hexr-.58));shape=max(body*.88,ring);}
      else{float wob=.05*(seed-.5)*(p.x-p.y);float ir=max(ap.y*.94,ap.x*.82+ap.y*.47+wob);float body=1.0-smoothstep(.72,.98,ir);float layer=1.0-smoothstep(.022,.075,abs(ir-(.46+.08*seed)));shape=max(body*.86,layer);}
    }else{
      // Sleet: pellet -> frozen drop -> faceted ice -> irregular frozen drop -> mixed ice pellet.
      vec2 q=vec2(p.x*(1.05+.20*seed),p.y*(.78+.10*seed)); vec2 aq=abs(q); float qd=dot(q,q);
      if(rl<1.5) shape=1.0-smoothstep(.30,1.0,qd);
      else if(rl<2.5) shape=1.0-smoothstep(.54,1.0,qd);
      else if(rl<3.5){float facet=max(aq.y,aq.x*.78+aq.y*.44);shape=1.0-smoothstep(.70,.98,facet);}
      else if(rl<4.5){float ir=max(aq.y*.95,aq.x*.76+aq.y*.45+.05*(seed-.5)*(q.x-q.y));shape=1.0-smoothstep(.67,.99,ir);}
      else{float ir=max(aq.y*.93,aq.x*.80+aq.y*.42+.07*(seed-.5)*(q.x-q.y));float body=1.0-smoothstep(.66,.99,ir);float core=1.0-smoothstep(.08,.32,qd);shape=max(body*.88,core*.92);}
    }
    float spec=1.0-smoothstep(0.0,0.42,length(p-vec2(-.30,-.30)));
    vec3 rgb=vec3(.86,.92,1.0)+vec3(.14,.08,0.0)*spec;
    return vec4(rgb,vCol.a*shape)*color;
  }
#endif
]])
  shaderCache[cacheKey]=(ok and sh) or false
  WP._warmCreated("precip.hail_shader",ok and sh~=nil)
  return shaderCache[cacheKey] or nil
end

local function getAshShader()
  if shaderCache.ashShader ~= nil then return shaderCache.ashShader or nil end
  if not (love and love.graphics and love.graphics.newShader) then shaderCache.ashShader=false; return nil end
  WP._warmFirstUse("precip.ash_shader")
  local ok, sh = V.safeCall(love.graphics.newShader, [[
#ifdef VERTEX
  extern mat4 vp;
  attribute vec4 RainTint;
  varying vec4 vCol;
  vec4 position(mat4 t, vec4 v) { vCol=RainTint; return vp*vec4(v.xyz,1.0); }
#endif
#ifdef PIXEL
  extern float particleRealism;
  varying vec4 vCol;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    float rl=clamp(floor(particleRealism+0.5),1.0,5.0);
    vec2 p=vec2(vCol.g,vCol.b)*2.0-1.0;vec2 ap=abs(p);float d=dot(p,p);
    float seed=clamp(vCol.r,0.0,1.0);float shape=0.0;float ang=atan(p.y,p.x);
    if(rl<1.5){shape=1.0-smoothstep(.18,1.0,d);}
    else if(rl<2.5){shape=1.0-smoothstep(.46,1.0,d);}
    else if(rl<3.5){float hexr=max(ap.y,ap.x*.8660254+ap.y*.5);float jag=.80+(seed-.5)*.14;shape=1.0-smoothstep(jag-.18,jag,hexr);}
    else if(rl<4.5){float shard=max(ap.x*.72+ap.y*.38,ap.y*.90)+.08*(seed-.5)*p.x;shape=1.0-smoothstep(.67,.98,shard);}
    else{float shard=max(ap.x*.76+ap.y*.36,ap.y*.94)+.09*(seed-.5)*(p.x-p.y);float body=1.0-smoothstep(.65,.99,shard);float pore=1.0-smoothstep(.018,.075,abs(d-(.22+.16*seed)));float edge=.92+.08*sin(ang*5.0+seed*7.0);shape=body*(.70+.30*(1.0-pore))*edge;}
    if(shape<.012)discard;
    return vec4(1.0,1.0,1.0,vCol.a*shape)*color;
  }
#endif
]])
  shaderCache.ashShader=(ok and sh) or false
  WP._warmCreated("precip.ash_shader",ok and sh~=nil)
  return shaderCache.ashShader or nil
end

local function getLeafShader()
  if shaderCache.leafShader ~= nil then return shaderCache.leafShader or nil end
  if not (love and love.graphics and love.graphics.newShader) then shaderCache.leafShader=false; return nil end
  WP._warmFirstUse("precip.leaf_shader")
  local ok, sh = V.safeCall(love.graphics.newShader, [[
#ifdef VERTEX
  extern mat4 vp;
  attribute vec4 RainTint;
  varying vec4 vCol;
  vec4 position(mat4 t, vec4 v) { vCol=RainTint; return vp*vec4(v.xyz,1.0); }
#endif
#ifdef PIXEL
  extern float particleRealism;
  varying vec4 vCol;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    float rl=clamp(floor(particleRealism+0.5),1.0,5.0);
    float u=vCol.g,v=vCol.b,bright=vCol.r;float t=clamp(v,0.0,1.0);
    float wob=(bright-.85)*2.0;float centre=.5;float halfW=.42;
    if(rl<1.5){
      halfW=.36*(1.0-.18*t);
    }else if(rl<2.5){
      halfW=pow(max(.0,sin(3.14159*t)),.78)*(.78-.16*t);
      centre=.5+.025*wob*sin(3.14159*t);
    }else if(rl<3.5){
      // Detailed: recognizable tapered blade with mild natural asymmetry.
      halfW=pow(max(.0,sin(3.14159*t)),.62)*(1.0-.22*t);
      halfW*=1.0+.18*(.5-t);
      centre=.5+.06*wob*sin(3.14159*t);
    }else if(rl<4.5){
      // Advanced: visibly curled/asymmetric silhouette rather than only a
      // shading change from Detailed. The curl stays deterministic per leaf.
      halfW=pow(max(.0,sin(3.14159*t)),.58)*(1.0-.25*t);
      halfW*=1.0+.22*(.5-t)+.055*wob*sin(t*6.28318);
      centre=.5+.082*wob*sin(3.14159*t)+.022*sin(t*9.42477+bright*4.1);
    }else{
      // Realistic: stronger curl/irregularity; serration/veins are added below.
      halfW=pow(max(.0,sin(3.14159*t)),.54)*(1.0-.27*t);
      halfW*=1.0+.25*(.5-t)+.075*wob*sin(t*6.28318);
      centre=.5+.095*wob*sin(3.14159*t)+.030*sin(t*9.42477+bright*4.1);
    }
    float d=abs(u-centre);float edge=.018;float blade=1.0-smoothstep(halfW*.5-edge,halfW*.5+edge,d);
    if(rl>=4.5){float serr=.028*sin(t*31.4159+bright*5.0)*(1.0-smoothstep(.0,.24,t))*(1.0-smoothstep(.82,1.0,t));blade=1.0-smoothstep(halfW*.5+serr-edge,halfW*.5+serr+edge,d);}
    float stalk=(1.0-smoothstep(.010,.022,abs(u-centre)))*(1.0-smoothstep(.0,.10,t));
    float mask=clamp(blade+((rl>=2.5)?stalk:0.0),0.0,1.0);if(mask<.01)discard;
    vec3 base=color.rgb*(.72+bright*.42);float across=(u-centre)/max(halfW*.5,1e-3);float lit=.92;
    if(rl>=2.5)lit=.82+.30*smoothstep(-1.0,1.0,across);
    if(rl>=4.5)lit=.78+.42*smoothstep(-1.0,1.0,across);
    lit*=.92+.12*t;vec3 rgb=base*lit;
    if(rl>=3.5){float rib=(1.0-smoothstep(.006,.020,abs(u-centre)))*(1.0-smoothstep(.55,.97,t));rgb=mix(rgb,base*.55,rib*.75);}
    if(rl>=4.5){float veinPhase=(t*7.0)-abs(across)*1.6;float vein=smoothstep(.86,1.0,abs(fract(veinPhase)*2.0-1.0));rgb=mix(rgb,base*.74,vein*.22*blade);float rim=smoothstep(halfW*.5-.05,halfW*.5,d);rgb+=base*rim*.28;}
    if(rl>=2.5)rgb=mix(rgb,base*.42,stalk*(1.0-blade));
    return vec4(rgb,vCol.a*mask)*vec4(1.0,1.0,1.0,color.a);
  }
#endif
]])
  shaderCache.leafShader=(ok and sh) or false
  WP._warmCreated("precip.leaf_shader",ok and sh~=nil)
  return shaderCache.leafShader or nil
end

local function getGrainShader()
  if shaderCache.grainShader ~= nil then return shaderCache.grainShader or nil end
  if not (love and love.graphics and love.graphics.newShader) then
    shaderCache.grainShader = false
    return nil
  end
  WP._warmFirstUse("precip.grain_shader")
  local ok, sh = V.safeCall(love.graphics.newShader, [[
#ifdef VERTEX
  extern mat4 vp;
  attribute vec4 RainTint;
  varying vec4 vCol;
  vec4 position(mat4 t, vec4 v) {
    vCol = RainTint;
    return vp * vec4(v.xyz, 1.0);
  }
#endif
#ifdef PIXEL
  varying vec4 vCol;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    return vec4(vCol.rgb, vCol.a) * color;
  }
#endif
]])
  shaderCache.grainShader = (ok and sh) or false
  WP._warmCreated("precip.grain_shader",ok and sh~=nil)
  return shaderCache.grainShader or nil
end

-- Soft disc for sand/dust. Do NOT use the snowflake dendrite shader here:
-- dendrite discards most of each quad (arms only), so grit was invisible at
-- steep voxel angles and weak in other views.
local function getSandShader()
  if shaderCache.sandShader ~= nil then return shaderCache.sandShader or nil end
  if not (love and love.graphics and love.graphics.newShader) then shaderCache.sandShader=false; return nil end
  WP._warmFirstUse("precip.sand_shader")
  local ok, sh = V.safeCall(love.graphics.newShader, [[
#ifdef VERTEX
  extern mat4 vp;
  attribute vec4 RainTint;
  varying vec4 vCol;
  vec4 position(mat4 t, vec4 v) { vCol=RainTint; return vp*vec4(v.xyz,1.0); }
#endif
#ifdef PIXEL
  extern float particleRealism;
  extern float particleFamily;
  varying vec4 vCol;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    float rl=clamp(floor(particleRealism+0.5),1.0,5.0);float dust=step(.5,particleFamily);
    vec2 p=vec2(vCol.g,vCol.b)*2.0-1.0;float seed=fract(vCol.r*2.731+.17);vec2 q=p;float shape=0.0;
    if(dust>.5){
      // Dust: soft mote -> layered mote -> turbulent oval -> irregular particulate -> porous suspended cluster.
      q=vec2(p.x*(.82+.18*seed),p.y*(1.04-.12*seed));float d=dot(q,q);
      if(rl<1.5)shape=1.0-smoothstep(.16,1.0,d);
      else if(rl<2.5)shape=1.0-smoothstep(.30,1.0,d);
      else if(rl<3.5){float core=1.0-smoothstep(.34,.92,d);float halo=1.0-smoothstep(.62,1.08,d);shape=max(core,halo*.34);}
      else if(rl<4.5){float wob=max(abs(q.y)*.88,abs(q.x)*.72+abs(q.y)*.35+.05*(seed-.5)*(q.x-q.y));shape=1.0-smoothstep(.62,1.0,wob);}
      else{float wob=max(abs(q.y)*.90,abs(q.x)*.76+abs(q.y)*.34+.07*(seed-.5)*(q.x-q.y));float body=1.0-smoothstep(.60,1.0,wob);float pore=1.0-smoothstep(.03,.13,abs(d-(.24+.12*seed)));shape=body*(.76+.24*(1.0-pore));}
    }else{
      // Sand: grit -> oval grain -> angular grain -> chipped facet -> irregular pitted mineral grain.
      q=vec2(p.x*(.92+.18*seed),p.y);vec2 ap=abs(q);float d=dot(q,q);
      if(rl<1.5)shape=1.0-smoothstep(.20,1.0,d);
      else if(rl<2.5)shape=1.0-smoothstep(.42,1.0,d);
      else if(rl<3.5){float diamond=ap.x+ap.y*.82;shape=1.0-smoothstep(.72,1.02,diamond);}
      else if(rl<4.5){float poly=max(ap.y,ap.x*.72+ap.y*.42);shape=1.0-smoothstep(.70,1.0,poly);}
      else{float poly=max(ap.y*.94,ap.x*.78+ap.y*.40+.055*(seed-.5)*(q.x-q.y));float body=1.0-smoothstep(.68,1.0,poly);float pit=1.0-smoothstep(.05,.16,dot(q-vec2(.18*(seed-.5),-.12),q-vec2(.18*(seed-.5),-.12)));shape=body*(.76+.24*(1.0-pit));}
    }
    float br=.55+vCol.r*.55;return vec4(br,br,br,vCol.a*shape)*color;
  }
#endif
]])
  shaderCache.sandShader=(ok and sh) or false
  WP._warmCreated("precip.sand_shader",ok and sh~=nil)
  return shaderCache.sandShader or nil
end


-- Research 432 cold-cache policy: prepare only the precipitation family that
-- is actually selected/forecast, before its first draw.  This intentionally
-- does not compile every particle shader at boot; clear-weather sessions stay
-- cheap, while a weather transition can move constructor cost out of the
-- first visible precipitation frame.
function WP.prewarmForWeather(weather)
  if not (love and love.graphics and love.graphics.newShader) then return false,"no-graphics" end
  local id=type(weather)=="table" and authoritativeWeatherId(weather) or tostring(weather or ""):upper()
  if id=="" or id=="CLEAR" or id=="SUNNY" or id=="OFF" or id=="HEATWAVE" or id=="HARSH_SUN" then
    return true,"dry"
  end
  local ok=true
  local function need(v) if not v then ok=false end return v end
  local ordinary=WP._ordinary708()
  -- No successful family draw uses the fallback card. Keep the original
  -- speculative warmup on unknown providers and Fronts, and prime it on
  -- an actual shader failure below. All draw-time fallback chains remain.
  if not ordinary then
    WP._warmRequest("precip.card_fallback_shader")
    need(getCardFallbackShader())
  end
  if isRainOnlyWx(id) then
    if not (ordinary and WP._off708("rainOff")) then
      WP._warmRequest("precip.rain_shader");WP._warmRequest("precip.splash_shader")
      need(getRainShader());need(WP._splashShader())
    end
  elseif isSnowyWx(id) and id~="HAIL" then
    local shape=WP._selectedSnowShape()
    local snowName=(shape=="ball") and "precip.snow_ball_shader" or "precip.snow_flake_shader"
    -- Only these explicit CPU cards draw the physical shell. ProceduralSnowField
    -- owns the other flakes and performs its own hardware proof in preflight.
    -- The disused instanced CPU path formerly built a second shader, two meshes
    -- and 8,192 rows at every first snow prewarm without ever drawing them.
    if not (ordinary and WP._off708("snowOff")) then
      WP._warmRequest(snowName)
      need(getSnowShader(shape))
    end
    if id=="SLEET" then WP._warmRequest("precip.hail_shader");need(getHailShader()) end
  elseif id=="HAIL" then
    WP._warmRequest("precip.hail_shader");need(getHailShader())
  elseif id=="SANDSTORM" or id=="DUSTSTORM" or id=="DRAGONSTORM" then
    local key=(id=="SANDSTORM" and "sandOff") or (id=="DUSTSTORM" and "dustOff")
    if not (ordinary and key and WP._off708(key)) then
      WP._warmRequest("precip.sand_shader");need(getSandShader())
    end
  elseif id=="ASHFALL" then
    WP._warmRequest("precip.ash_shader");need(getAshShader())
  elseif id=="GALE" or id=="STRONG_WINDS" or id=="BRAWL_WIND" or id=="FLOCKSTORM" then
    WP._warmRequest("precip.leaf_shader");need(getLeafShader())
  elseif not ordinary then
    -- This shader draws accumulated ground snow. Airborne particles
    -- have their own shaders and fog alone needs neither.
    WP._warmRequest("precip.grain_shader");need(getGrainShader())
  elseif id=="SMOG" then
    WP._warmRequest("precip.ash_shader");need(getAshShader())
  elseif id=="PLAIN_FRONT" or id=="SWARM" or id=="HAUNTED_MIST" then
    WP._warmRequest("precip.leaf_shader");need(getLeafShader())
  end
  if ordinary and not ok then
    WP._warmRequest("precip.card_fallback_shader")
    getCardFallbackShader()
  end
  WP._prewarmWeather=id
  WP._prewarmReady=ok
  return ok,id
end

local function beginPass(Voxel3D, sh,kind)
  V.safeCall(love.graphics.setBlendMode, "alpha", "alphamultiply")
  V.safeCall(love.graphics.setDepthMode, "lequal", false)
  local began = false
  if Voxel3D.beginEffect and sh then began = Voxel3D.beginEffect(sh) end
  if sh then
    if not began then V.safeCall(love.graphics.setShader, sh) end
    sendVPOnce(sh, Voxel3D.vp)
    if WP._module672 then WP._module672.bind(sh,WP._field672,kind) end
  end
end

local function endPass(Voxel3D)
  if Voxel3D.endEffect then V.safeCall(Voxel3D.endEffect)
  else V.safeCall(love.graphics.setShader) end
  V.safeCall(love.graphics.setDepthMode, "lequal", true)
end

-- ---------------------------------------------------------------------------
-- CAMERA VISIBILITY
-- ---------------------------------------------------------------------------
-- S696. Only reject a complete card if the shader accepted this exact row
-- matrix. Do not use focus or a yaw surrogate for a tilted first-person view.
-- Every CPU card shader transforms the supplied position directly by vp.
-- Preserve normal host clipping for opaque matrices and legacy bindings.
-- Larger of |w+axis| and |w-axis| for a plane pair. Use the actual
-- plane normal lengths, including any skew, even when looking straight up.
function Buf.planeReach696(p,i)
  local x,y,z=p[i],p[i+1],p[i+2]
  return x*x+y*y+z*z+2*abs(x*p[13]+y*p[14]+z*p[15])
end

function Buf:clip696(sh,vp)
  if type(vp)~="table" or not sh then return end
  for i=1,16 do
    local v=vp[i]
    if type(v)~="number" or not (abs(v)<1e12) then return end
  end
  if not sendVPOnce(sh,vp) or vpSendMode[sh]~="row" then return end
  -- Bound each clip-space side plane (w +/- x and w +/- y) by the
  -- longest transformed normal. A separate rounding margin uses absolute
  -- coordinates and matrix entries to survive cancellation on large maps.
  -- No assumptions about the depth convention or near/far planes.
  local sx=abs(vp[1])+abs(vp[2])+abs(vp[3])
  local sy=abs(vp[5])+abs(vp[6])+abs(vp[7])
  local sw=abs(vp[13])+abs(vp[14])+abs(vp[15])
  local scale=max(sx,sy)+sw
  if scale<1e-12 then return end
  self.clipScale696=sqrt(vp[13]^2+vp[14]^2+vp[15]^2+
      max(Buf.planeReach696(vp,1),Buf.planeReach696(vp,5)))
  self.clipPad696=scale*1e-5
  self.clipGuard696=1e-5*(1+max(abs(vp[4]),abs(vp[8]))+abs(vp[16]))
  return vp
end

function Buf:outside696(p,x,y,z,r)
  local w=p[13]*x+p[14]*y+p[15]*z+p[16]
  local limit=w+self.clipGuard696+self.clipScale696*r+self.clipPad696*(abs(x)+abs(y)+abs(z)+r)
  return limit<0 or abs(p[1]*x+p[2]*y+p[3]*z+p[4])>limit
                or abs(p[5]*x+p[6]*y+p[7]*z+p[8])>limit
end

local celestialEngineCached=false
local function celestialEngine()
  if celestialEngineCached~=false then return celestialEngineCached end
  local ok,E=V.safeCall(V.require,"CelestialEngine")
  if ok and E then celestialEngineCached=E; return E end
  -- Keep `false` so a startup/load-order miss can recover on a later frame.
  return nil
end
-- V65 shared-atmosphere precipitation lighting.  WeatherLightingState already
-- composes CelestialEngine, cloud attenuation, ambient sky, snow/water bounce,
-- storm darkness and lightning.  Consume that one field here instead of giving
-- rain/snow/hail/ash independent time-of-day palettes.  The legacy
-- CelestialEngine tint remains the fail-open path for hosts that have not yet
-- created the shared state.
WP._weatherLightingCache=false
function WP._lightingTint(kind,r,g,b)
  r,g,b=r or 1,g or 1,b or 1
  local L=WP._weatherLightingCache
  if L==false then
    local ok,m=V.safeCall(V.require,"WeatherLightingState")
    if ok and m then WP._weatherLightingCache=m;L=m else L=nil end
  end
  local st=L and L.peek and L.peek() or nil
  if st then
    local pc=st.precipitationColor or st.skyAmbientColor
    local pr=tonumber(pc and pc[1]) or 1
    local pg=tonumber(pc and pc[2]) or 1
    local pb=tonumber(pc and pc[3]) or 1
    local lum=max(.08,pr*.2126+pg*.7152+pb*.0722)
    -- Preserve material identity: use the atmosphere mainly for chroma and a
    -- separate bounded irradiance scalar.  This avoids painting ash/sand/sleet
    -- into one global weather colour while still making blue hour, moonlight,
    -- sunset and storm ambient visible in the particles.
    local cr=max(.68,min(1.34,pr/lum))
    local cg=max(.68,min(1.34,pg/lum))
    local cb=max(.68,min(1.34,pb/lum))
    local il=max(0,min(1.25,tonumber(st.precipitationIllumination) or .7))
    local family=tostring(kind or "rain"):lower()
    local scale=.30+.70*il
    if family=="snow" then
      scale=.38+.72*il+max(0,min(.12,(tonumber(st.lowerBounceStrength) or 0)*.34))
    elseif family=="hail" or family=="sleet" then
      scale=.34+.72*il
    elseif family=="ash" then
      scale=.26+.58*il
    elseif family=="sand" or family=="dust" then
      scale=.29+.61*il
    elseif family=="debris" then
      scale=.31+.60*il
    end
    -- Lightning is an event channel, not a weather-colour transition. Keep the
    -- boost short/bounded; spatial locality remains owned by the lightning and
    -- volume systems rather than turning precipitation into a white fullscreen
    -- flash.
    scale=scale+max(0,min(.32,(tonumber(st.lightningEnergy) or 0)*.22))
    scale=max(.18,min(1.28,scale))
    return max(0,min(1.5,r*cr*scale)),max(0,min(1.5,g*cg*scale)),max(0,min(1.5,b*cb*scale))
  end
  local E=celestialEngine()
  if E and E.particleTint then
    local ok2,tr,tg,tb=V.safeCall(E.particleTint,kind)
    if ok2 and type(tr)=="number" then return r*tr,g*tg,b*tb end
  end
  return r,g,b
end
local function celestialTint(kind, r, g, b) return WP._lightingTint(kind,r,g,b) end


-- ---------------------------------------------------------------------------
-- DRAW: RAIN STREAKS
-- ---------------------------------------------------------------------------
local function drawRainStreaks(Voxel3D, wxId)
  drawnRainVerts = 0
  drawnRainHealthy = false
  local logicalActive=rain.active or 0
  local active=rain.simActive or logicalActive
  if logicalActive <= 0 or not (Voxel3D and Voxel3D.vp) then return end
  local eye = Voxel3D.eye
  local ex, ey, ez = eye and (eye[1] or 0) or 0, eye and (eye[2] or 0) or 0, eye and (eye[3] or 0) or 0
  local buf = rainBuf
  buf:reset()
  local fullGPU=rain.gpuFullVisual==true

  local ax, ay, az = rain.x, rain.y, rain.z
  local avx, avy, avz = rain.vx, rain.vy, rain.vz
  local asize, aa, alife, amax = rain.size, rain.a, rain.life, rain.maxLife
  local DEPTH = STREAM_RADIUS * 1.15
  local focal, optics
  if wxId=="STORM" or wxId=="DRAGONSTORM" then
    local settings=settingsModule()
    if settings and settings.get("stormPassage552")=="on" and settings.isFirstPerson() then
      optics=V.require("StormRainOptics552")
      focal=optics.focalScale(Voxel3D.vp,wxId)
    end
  end

  -- The CPU pool is a visible physical near shell even while the procedural
  -- backend owns the wider field. These are the drops that genuinely intersect
  -- the local ground/roofs/lens, which is critical in FPV.
  local rainSh=active>0 and getRainShader()
  local clip=buf:clip696(rainSh,Voxel3D.vp)
  local clipped=false
  for i = 1, active do
    local x, y, z = ax[i], ay[i], az[i]
    local size = asize[i]
    local tx, ty, tz = ex - x, ey - y, ez - z
    local t2=tx*tx+ty*ty+tz*tz
    -- Maximum half-length + width is size * 1.75 * (3.35/2 + .070).
    -- Storm optics and near-eye taper can only shrink those dimensions.
    if clip and buf:outside696(clip,x,y,z,abs(size)*3.1) then
      if t2>=1e-6 then clipped=true end
    elseif t2>=1e-6 then
      local tl = sqrt(t2)
      local a = aa[i]
      local lifeT = alife[i] / max(0.05, amax[i])
      if lifeT < 0.08 then a = a * (lifeT / 0.08) end
      if lifeT > 0.85 then a = a * (1 - (lifeT - 0.85) / 0.15) end
      local near = 1.0 - min(1.0, tl / DEPTH)
      size = size * (0.40 + near * 1.35)
      a = a * (0.35 + near * 0.65)
      -- Drops within a couple of units of the eye projected to enormous solid
      -- bars -- one measured 9,430 px, a slab across a twelfth of the frame.
      -- A drop that close is not resolvable in reality either; fade it out
      -- rather than let it wipe the screen.
      if tl < 3.0 then a = a * (tl / 3.0) end
      local rx, rz = -tz, tx
      local rl = sqrt(rx * rx + rz * rz)
      if rl < 1e-4 then rx, rz = 1, 0 else rx, rz = rx / rl, rz / rl end
      -- Rain streak along velocity
      local vx, vy, vz = avx[i], avy[i], avz[i]
      local vl = sqrt(vx * vx + vy * vy + vz * vz)
      if vl < 1e-3 then vx, vy, vz = 0, -1, 0 else vx, vy, vz = vx / vl, vy / vl, vz / vl end
      -- Perspective-safe near rain. Keep every drop, but a streak only a few
      -- world units from the eye must not expand into a full-height screen
      -- slab. Shrink its geometric streak length/width smoothly as it enters
      -- the near field; density and logical particle count are unchanged.
      local closeLen = max(0.20, min(1.0, tl / 14.0))
      local closeWidth = max(0.35, min(1.0, tl / 9.0))
      local len = size * 3.35 * closeLen
      local half = size * 0.070 * closeWidth
      if focal then
        len,half,a=optics.dimensions(Voxel3D.vp,focal,x,y,z,tl,vl,len,half,a)
      end
      local hx, hy, hz = x - vx * len * 0.5, y - vy * len * 0.5, z - vz * len * 0.5
      local tx2, ty2, tz2 = x + vx * len * 0.5, y + vy * len * 0.5, z + vz * len * 0.5
      local hrx, hrz = rx * half, rz * half
      -- UVs: .g along the streak (0 at tail, 1 at head), .b across it.
      -- br stays in .r for format symmetry with snow.
      buf:push(hx - hrx, hy, hz - hrz, 1, 0, 0, a)
      buf:push(hx + hrx, hy, hz + hrz, 1, 0, 1, a)
      buf:push(tx2 + hrx, ty2, tz2 + hrz, 1, 1, 1, a)
      buf:repeatCorners696()
      buf:push(tx2 - hrx, ty2, tz2 - hrz, 1, 1, 0, a)
    end
  end

  local nearHealthy=false
  local nearVerts=0
  -- A wholly clipped shell is healthy. An empty shell without any valid
  -- drop still needs the original 2D safety fallback.
  if buf.n < 3 then
    nearHealthy=(active <= 0 or clipped)
  else
    rainMesh = uploadMesh(rainMesh, RAIN_FMT, buf)
    if rainMesh then
      beginPass(Voxel3D,rainSh,"rain")
      if rainSh and rainSh.send then local S=settingsModule();local rl=(S and S.particleRealism and select(1,S.particleRealism("rain"))) or 3;V.safeCall(rainSh.send,rainSh,"particleRealism",rl) end
      local tr,tg,tb=celestialTint("rain",1,1,1)
      V.safeCall(love.graphics.setColor,tr,tg,tb,1)
      local okDraw = V.safeCall(love.graphics.draw, rainMesh)
      endPass(Voxel3D)
      if okDraw then nearVerts=buf.n;nearHealthy=true end
    end
  end

  -- Decouple visible rain phase from gameplay/update cadence. Map-edge streaming
  -- and turn states can stall update for a beat; wall-clock phase prevents the
  -- whole procedural storm from visibly slowing/freezing during that hitch.
  local rainTime=WP._rainVisualTime()
  -- First eligible frame proves the shared procedural renderer invisibly while
  -- the complete CPU path is still present. Full visual ownership begins only
  -- on a later update after this real draw succeeds.
  if not fullGPU and logicalActive>0 then
    local PP=WP._proceduralPrecipModule();local st=(PP and PP.stats and PP.stats()) or nil
    if PP and PP.probe and (not st or (not st.proven and not st.failed)) then
      local focus=lastStreamFocus or WP._procScratch.zero3
      local o=WP._procVectors(WP._procScratch.rainProbe,ex,ey,ez,(WP._visualWind.rain.x or rain.lastWindX),(WP._visualWind.rain.z or rain.lastWindZ),1,1,1)
      o.kind="rain";o.realism=(settingsModule().particleRealism and select(1,settingsModule().particleRealism("rain"))) or 3;o.focus=focus;o.nearRadius=rain.simRadius or 48;o.farRadius=STREAM_RADIUS
      o.topY=precipDeckY or ((focus[2] or 0)+RAIN_CEIL*WP._cloudHeightScale());o.bottomY=(rain.fieldBottomY or ((focus[2] or 0)-GROUND_DROP-WP._precipGroundKillMargin))
      o.span=precipDeckSpan or RAIN_CEIL_SPAN;o.time=rainTime;o.intensity=rain.lastIntensity or 0
      o.uniformField=WP._uniformPrecipField==true;o.worldGrid=WP._uniformPrecipField==true
      V.safeCall(PP.probe,Voxel3D,o)
    end
  end
  local farHealthy=true;local farDrawn=0;local farCount=rain.gpuActive or 0
  if farCount>0 then
    local PP=WP._proceduralPrecipModule()
    if not(PP and PP.draw)then farHealthy=false else
      local tr,tg,tb=celestialTint("rain",1,1,1);local focus=lastStreamFocus or WP._procScratch.zero3
      local o=WP._procVectors(WP._procScratch.rainDraw,ex,ey,ez,(WP._visualWind.rain.x or rain.lastWindX),(WP._visualWind.rain.z or rain.lastWindZ),tr,tg,tb)
      o.kind="rain";o.realism=(settingsModule().particleRealism and select(1,settingsModule().particleRealism("rain"))) or 3;o.count=farCount;o.focus=focus;o.nearRadius=rain.simRadius or 48;o.farRadius=STREAM_RADIUS
      o.topY=precipDeckY or ((focus[2] or 0)+RAIN_CEIL*WP._cloudHeightScale());o.bottomY=(rain.fieldBottomY or ((focus[2] or 0)-GROUND_DROP-WP._precipGroundKillMargin))
      o.span=precipDeckSpan or RAIN_CEIL_SPAN;o.time=rainTime;o.intensity=rain.lastIntensity or 0
      o.uniformField=WP._uniformPrecipField==true;o.worldGrid=WP._uniformPrecipField==true
      local ok,healthy,count=V.safeCall(PP.draw,Voxel3D,o)
      farHealthy=ok and healthy==true and (tonumber(count)or 0)==farCount;farDrawn=tonumber(count)or 0
    end
  end
  drawnRainVerts=nearVerts+farDrawn*6;drawnRainHealthy=nearHealthy and farHealthy
end

-- ---------------------------------------------------------------------------
-- DRAW: SNOW
-- ---------------------------------------------------------------------------
-- Each flake is a camera-facing quad *rotated by its own tumble angle* around
-- the view axis. The tumble was already simulated and previously discarded,
-- which is why every flake looked like the same stamp.
--
-- The quad UVs travel in the tint's g/b channels rather than a texture coord
-- pair, because this vertex format is position + one vec4 and adding a third
-- attribute would mean a second format and a second mesh for no gain.
local function drawSnowFlakes(Voxel3D,wxId)
  drawnSnowVerts = 0
  drawnSnowHealthy = false
  local logicalActive=snow.active or 0
  local active=snow.simActive or logicalActive
  if logicalActive <= 0 or not (Voxel3D and Voxel3D.vp) then return end
  local eye = Voxel3D.eye
  local ex, ey, ez = eye and (eye[1] or 0) or 0, eye and (eye[2] or 0) or 0, eye and (eye[3] or 0) or 0
  local fullGPU=snow.gpuFullVisual==true
  local snowTime=WP._snowVisualTime()
  -- 8.2.2: prove the procedural backend BEFORE constructing the legacy visible
  -- CPU field.  The old order guaranteed one huge per-flake Lua integration +
  -- dynamic mesh upload whenever snow started, even on a perfectly capable GPU.
  -- More importantly, drivers without instancing can now prove the immutable
  -- static-page shader fallback here and never enter the CPU hot path at all.
  if logicalActive>0 and not fullGPU then
    local PS=WP._proceduralSnowModule()
    local st=(PS and PS.stats and PS.stats()) or nil
    if PS and PS.probe and (not st or (not st.proven and not st.failed)) then
      local focus=lastStreamFocus or WP._procScratch.zero3
      local bottom=WP._precipVisualGroundY(focus[2])-WP._precipGroundKillMargin
      local top=snowDeckY or precipDeckY or ((focus[2] or 0)+SNOW_CEIL*WP._cloudHeightScale())
      local o=WP._procVectors(WP._procScratch.snowProbe,ex,ey,ez,(WP._visualWind.snow.x or snow.lastWindX),(WP._visualWind.snow.z or snow.lastWindZ),1,1,1)
      o.focus=focus;o.nearRadius=1.5;o.farRadius=SNOW_STREAM_RADIUS;o.topY=top;o.bottomY=bottom
      o.span=snowDeckSpan or precipDeckSpan or SNOW_CEIL_SPAN;o.time=snowTime;o.paused=WP._animationPaused;o.intensity=snow.lastIntensity or 0;o.realism=WP._selectedSnowRealism();o.shape=WP._selectedSnowShape();o.ball=(o.shape=="ball")
      -- 8.2.13: TSNOW now uses the same anti-fuzz population principle as
      -- ordinary snow/blizzard, but with a deliberately larger fully-dense
      -- local core and a denser detailed-card shell. The old uniform TSNOW
      -- field spent most of its MAX population on sub-pixel horizon points,
      -- reading as white fuzz while the space above the player felt empty.
      local snowWx=tostring(wxId or V.weatherFxId or ''):upper()
      local tsnow=(snowWx=='THUNDERSNOW' or snowWx=='TSNOW')
      o.radialTaper=(snowWx=='SNOW_LIGHT' or snowWx=='SNOW' or snowWx=='BLIZZARD' or snowWx=='SLEET' or snowWx=='DRAGONSTORM' or tsnow)
      if tsnow then
        -- Keep the complete render-distance contract, but make the visible
        -- storm local: 100% population through the overhead core, then a very
        -- steep deterministic falloff. More detailed flakes are submitted in
        -- the near shell so looking up reads as blowing snow, not a point fog.
        o.coreRadius,o.edgeKeep,o.taperPower=.16,.00000025,17
        o.detailRadius,o.detailDensityBoost,o.detailExtraCap=110,1.80,4096
      elseif snowWx=='BLIZZARD' then
        o.coreRadius,o.edgeKeep,o.taperPower=.08,.0000005,16
        o.detailRadius,o.detailDensityBoost,o.detailExtraCap=nil,nil,nil
      elseif snowWx=='DRAGONSTORM' then
        -- Dragonstorm combines snow, sand and physical debris. Its snow half
        -- needs the blizzard/TSNOW near-heavy population falloff rather than
        -- producing a uniform white horizon veil. Keep the SAME far radius,
        -- and retain the distinct sand/debris channels for later visual audit.
        o.coreRadius,o.edgeKeep,o.taperPower=.14,.00000035,17
        o.detailRadius,o.detailDensityBoost,o.detailExtraCap=100,1.40,2048
      elseif snowWx=='SLEET' then
        -- Sleet is a mixed RAIN+SNOW event. Its snow half must not leave a
        -- uniform horizon-wide white particulate veil when rain is active.
        -- Preserve full far-plane reach; reduce distant FLAKE POPULATION,
        -- retaining the same dense nearby precipitation as other snow types.
        o.coreRadius,o.edgeKeep,o.taperPower=.12,.00000075,15
        o.detailRadius,o.detailDensityBoost,o.detailExtraCap=nil,nil,nil
      else
        o.coreRadius,o.edgeKeep,o.taperPower=.10,.000001,14
        o.detailRadius,o.detailDensityBoost,o.detailExtraCap=nil,nil,nil
      end
      o.uniformField=WP._uniformPrecipField==true
      local ok,v=V.safeCall(PS.probe,Voxel3D,o)
      if ok and v==true then
        fullGPU=true
        snow.gpuFullVisual=true
        snow.gpuActive=logicalActive
        local qb=qualityBudget()
        local face=(lastEye~=nil) and firstPerson()
        local probeTarget=1
        snow.physicalNear=false;snow.physicalNearRadius=0
        if face then
          local qcap=max(8,floor(tonumber(qb.snowProbeCap) or 96))
          probeTarget=min(384,max(32,floor(qcap*4+0.5)))
          snow.physicalNear=true;snow.physicalNearRadius=min(SNOW_STREAM_RADIUS,28)
          snow.simRadius=snow.physicalNearRadius
        end
        snow.simActive=min(logicalActive,probeTarget)
        active=snow.simActive
      end
    end
  end
  local physicalNear=fullGPU and snow.physicalNear==true and active>0
  local nearHealthy=fullGPU and not physicalNear
  local nearVerts=0
  -- 8.1.90: do not submit visible snow through the secondary near-field
  -- instancing backend. Several drivers can accept/validate instance attributes
  -- yet collapse their world positions into one narrow vertical column. Dense
  -- snow is still GPU-virtualized by the separately proven ProceduralSnowField;
  -- when that backend is unavailable or the population is small, explicit CPU
  -- cards carry real world XYZ per vertex and cannot collapse into a fountain.
  -- This changes submission ownership only, not flake count/size/motion.
  local buf = snowBuf
  if not nearHealthy then buf:reset() end

  local ax, ay, az = snow.x, snow.y, snow.z
  local asize, aa, alife, amax = snow.size, snow.a, snow.life, snow.maxLife
  local arot, abr = snow.rot, snow.br
  local DEPTH = SNOW_DRAW_RADIUS * 1.15
  local CULL2 = SNOW_DRAW_RADIUS * SNOW_DRAW_RADIUS

  if not nearHealthy then
  local snowSh=active>0 and (getSnowShader() or getCardFallbackShader() or getRainShader())
  local clip=buf:clip696(snowSh,Voxel3D.vp)
  -- These bounds belong to the contact shell, not the individual flake.
  local fx,fz,low0,low1,inner,outer
  if physicalNear then
    local focus=lastStreamFocus or WP._procScratch.zero3
    local ground=WP._precipVisualGroundY(focus[2])
    local pr=max(2,snow.physicalNearRadius or snow.simRadius or 28)
    fx,fz=focus[1] or 0,focus[3] or 0
    low0,low1=ground+30,ground+44
    inner,outer=pr*.88,pr*1.08
  end
  for i = 1, active do
    local x, y, z = ax[i], ay[i], az[i]
    local tx, ty, tz = ex - x, ey - y, ez - z
    local t2 = tx * tx + ty * ty + tz * tz
    local contactAlpha=1
    local contactVisible=true
    if physicalNear then
      if y>=low1 then contactVisible=false
      elseif y>low0 then contactAlpha=contactAlpha*(1-(y-low0)/(low1-low0)) end
      local dx,dz=x-fx,z-fz
      local d2=dx*dx+dz*dz
      if d2>=outer*outer then contactVisible=false
      elseif d2>inner*inner then
        local d=sqrt(d2)
        contactAlpha=contactAlpha*(1-(d-inner)/max(.001,outer-inner))
      end
    end
    -- Multipliers are at most 1.65 for size and 0.55 for each half-edge.
    if contactVisible and contactAlpha>0 and t2 < CULL2 and t2 > 1e-6
       and not (clip and buf:outside696(clip,x,y,z,abs(asize[i])*1.82)) then
      local size = asize[i]
      local a = aa[i]*contactAlpha
      local lifeT = alife[i] / max(0.05, amax[i])
      if lifeT < 0.08 then a = a * (lifeT / 0.08) end
      if lifeT > 0.90 then a = a * (1 - (lifeT - 0.90) / 0.10) end

      local tl = sqrt(t2)
      local near = 1.0 - min(1.0, tl / DEPTH)
      -- FPV depth: near flakes larger; far still visible for map-wide snow.
      size = size * (0.50 + near * 1.15)
      a = a * (0.30 + near * 0.70)

      if a > 0.012 then
        tx, ty, tz = tx / tl, ty / tl, tz / tl
        -- right = worldUp x toEye, up = toEye x right; then roll both axes by
        -- the tumble angle so flakes are not all stamped at one orientation.
        local rx, rz = -tz, tx
        local rl = sqrt(rx * rx + rz * rz)
        if rl < 1e-4 then rx, rz = 1, 0 else rx, rz = rx / rl, rz / rl end
        local ux = ty * rz
        local uy = tz * rx - tx * rz
        local uz = -ty * rx
        local ul = sqrt(ux * ux + uy * uy + uz * uz)
        if ul < 1e-4 then ux, uy, uz = 0, 1, 0 else ux, uy, uz = ux / ul, uy / ul, uz / ul end

        local ang = arot[i] or 0
        local ca, sa = fcos(ang), fsin(ang)
        local hs = size * 0.55
        local axx = (rx * ca + ux * sa) * hs
        local axy = (uy * sa) * hs
        local axz = (rz * ca + uz * sa) * hs
        local ayx = (ux * ca - rx * sa) * hs
        local ayy = (uy * ca) * hs
        local ayz = (uz * ca - rz * sa) * hs

        local br = abr[i] or 1

        local c1x, c1y, c1z = x - axx + ayx, y - axy + ayy, z - axz + ayz
        local c2x, c2y, c2z = x + axx + ayx, y + axy + ayy, z + axz + ayz
        local c3x, c3y, c3z = x + axx - ayx, y + axy - ayy, z + axz - ayz
        local c4x, c4y, c4z = x - axx - ayx, y - axy - ayy, z - axz - ayz

        buf:push(c1x, c1y, c1z, br, 0, 0, a)
        buf:push(c2x, c2y, c2z, br, 1, 0, a)
        buf:push(c3x, c3y, c3z, br, 1, 1, a)
        buf:repeatCorners696()
        buf:push(c4x, c4y, c4z, br, 0, 1, a)
      end
    end
  end

  -- A fully rear/distance-culled near shell is still a healthy 3D frame.
  if buf.n < 3 then
    nearHealthy=true
  else
    snowMesh = uploadMesh(snowMesh, SNOW_FMT, buf)
    if snowMesh then
      if snowSh then
        beginPass(Voxel3D, snowSh,"snow");sendSnowRealism(snowSh)
        local tr,tg,tb=celestialTint("snow",1,1,1)
        V.safeCall(love.graphics.setColor,tr,tg,tb,1)
        local okDraw = V.safeCall(love.graphics.draw, snowMesh)
        endPass(Voxel3D)
        if okDraw then nearVerts=buf.n;nearHealthy=true end
      end
    end
  end
  end -- legacy CPU near renderer

  -- 8.2.2 probing happens before any legacy visible CPU mesh work above.

  -- Zero-upload procedural far field. Only visual distance flakes are virtual;
  -- collision / face-contact / landing particles remain in the near shell.
  local farCount=fullGPU and logicalActive or (snow.gpuActive or 0)
  local farHealthy=true
  local farDrawn=0
  if farCount>0 then
    local PS=WP._proceduralSnowModule()
    if not (PS and PS.draw) then
      farHealthy=false
    else
      local tr,tg,tb=celestialTint("snow",1,1,1)
      local focus=lastStreamFocus or WP._procScratch.zero3
      local bottom=WP._precipVisualGroundY(focus[2])-WP._precipGroundKillMargin
      local top=snowDeckY or precipDeckY or ((focus[2] or 0)+SNOW_CEIL*WP._cloudHeightScale())
      -- GPU-only presentation wind avoids reprojecting aged flakes on weather-menu wind changes.
      local o=WP._procVectors(WP._procScratch.snowDraw,ex,ey,ez,(WP._visualWind.snow.x or snow.lastWindX),(WP._visualWind.snow.z or snow.lastWindZ),tr,tg,tb)
      o.count=farCount;o.focus=focus;o.nearRadius=fullGPU and 1.5 or max(SNOW_MIN_R,snow.simRadius or 128);o.farRadius=SNOW_STREAM_RADIUS
      o.physicalNearRadius=physicalNear and (snow.physicalNearRadius or snow.simRadius or 0) or 0
      o.topY=top;o.bottomY=bottom;o.span=snowDeckSpan or precipDeckSpan or SNOW_CEIL_SPAN;o.time=snowTime;o.paused=WP._animationPaused;o.intensity=snow.lastIntensity or 0
      o.realism=WP._selectedSnowRealism();o.shape=WP._selectedSnowShape();o.ball=(o.shape=="ball")
      local snowWx=tostring(wxId or V.weatherFxId or ''):upper()
      local tsnow=(snowWx=='THUNDERSNOW' or snowWx=='TSNOW')
      o.radialTaper=(snowWx=='SNOW_LIGHT' or snowWx=='SNOW' or snowWx=='BLIZZARD' or snowWx=='SLEET' or snowWx=='DRAGONSTORM' or tsnow)
      if tsnow then
        o.coreRadius,o.edgeKeep,o.taperPower=.16,.00000025,17
        o.detailRadius,o.detailDensityBoost,o.detailExtraCap=110,1.80,4096
      elseif snowWx=='BLIZZARD' then
        o.coreRadius,o.edgeKeep,o.taperPower=.08,.0000005,16
        o.detailRadius,o.detailDensityBoost,o.detailExtraCap=nil,nil,nil
      elseif snowWx=='DRAGONSTORM' then
        -- Dragonstorm combines snow, sand and physical debris. Its snow half
        -- needs the blizzard/TSNOW near-heavy population falloff rather than
        -- producing a uniform white horizon veil. Keep the SAME far radius,
        -- and retain the distinct sand/debris channels for later visual audit.
        o.coreRadius,o.edgeKeep,o.taperPower=.14,.00000035,17
        o.detailRadius,o.detailDensityBoost,o.detailExtraCap=100,1.40,2048
      elseif snowWx=='SLEET' then
        -- Sleet is a mixed RAIN+SNOW event. Its snow half must not leave a
        -- uniform horizon-wide white particulate veil when rain is active.
        -- Preserve full far-plane reach; reduce distant FLAKE POPULATION,
        -- retaining the same dense nearby precipitation as other snow types.
        o.coreRadius,o.edgeKeep,o.taperPower=.12,.00000075,15
        o.detailRadius,o.detailDensityBoost,o.detailExtraCap=nil,nil,nil
      else
        o.coreRadius,o.edgeKeep,o.taperPower=.10,.000001,14
        o.detailRadius,o.detailDensityBoost,o.detailExtraCap=nil,nil,nil
      end
      o.uniformField=WP._uniformPrecipField==true
      local ok,healthy,count=V.safeCall(PS.draw,Voxel3D,o)
      farHealthy=ok and healthy==true and (tonumber(count) or 0)==farCount
      farDrawn=tonumber(count) or 0
    end
  end
  drawnSnowVerts=nearVerts+farDrawn*4
  drawnSnowHealthy=nearHealthy and farHealthy
end

-- ---------------------------------------------------------------------------
-- DRAW: FACE SPECKS
-- ---------------------------------------------------------------------------
-- Only reachable when a simulated flake actually intersected the eye sphere.
-- The quad is world geometry pinned a fraction of a unit off the eye along the
-- direction the flake arrived from, so it turns with the head like something
-- stuck to you rather than sliding like a screen decal. It swells slightly and
-- fades: melt, not wipe.
local function drawFaceSpecks(Voxel3D)
  local active = face.active or 0
  if active <= 0 or not (Voxel3D and Voxel3D.vp) then return end
  local eye = Voxel3D.eye
  if not eye then return end
  local ex, ey, ez = eye[1] or 0, eye[2] or 0, eye[3] or 0
  local buf = faceBuf
  buf:reset()

  for i = 1, active do
    local age = face.age[i] or 99
    if age < FACE_LIFE then
      local t = age / FACE_LIFE
      local a = (1 - t * t) * 0.55
      if t < 0.10 then a = a * (t / 0.10) end
      if a > 0.02 then
        local dx, dy, dz = face.dx[i], face.dy[i], face.dz[i]
        -- Melt: spreads a little and slides a touch downward as it goes.
        local hs = face.size[i] * (1.0 + t * 0.55)
        local x = ex + dx * FACE_DIST
        local y = ey + dy * FACE_DIST - t * face.size[i] * 0.8
        local z = ez + dz * FACE_DIST
        -- Billboard against the arrival direction.
        local rx, rz = -dz, dx
        local rl = sqrt(rx * rx + rz * rz)
        if rl < 1e-4 then rx, rz = 1, 0 else rx, rz = rx / rl, rz / rl end
        local ux = dy * rz
        local uy = dz * rx - dx * rz
        local uz = -dy * rx
        local ul = sqrt(ux * ux + uy * uy + uz * uz)
        if ul < 1e-4 then ux, uy, uz = 0, 1, 0 else ux, uy, uz = ux / ul, uy / ul, uz / ul end
        local c1x, c1y, c1z = x - rx * hs + ux * hs, y + uy * hs, z - rz * hs + uz * hs
        local c2x, c2y, c2z = x + rx * hs + ux * hs, y + uy * hs, z + rz * hs + uz * hs
        local c3x, c3y, c3z = x + rx * hs - ux * hs, y - uy * hs, z + rz * hs - uz * hs
        local c4x, c4y, c4z = x - rx * hs - ux * hs, y - uy * hs, z - rz * hs - uz * hs
        buf:push(c1x, c1y, c1z, 1, 0, 0, a)
        buf:push(c2x, c2y, c2z, 1, 1, 0, a)
        buf:push(c3x, c3y, c3z, 1, 1, 1, a)
        buf:repeatCorners696()
        buf:push(c4x, c4y, c4z, 1, 0, 1, a)
      end
    end
  end

  if buf.n<3 then return end -- Keep the VBO between isolated impacts.
  faceMesh = uploadMesh(faceMesh, SNOW_FMT, buf)
  if not faceMesh then return end
  do local sh=getSnowShader();beginPass(Voxel3D,sh);sendSnowRealism(sh) end
  local tr,tg,tb=WP._lightingTint("snow",1,1,1)
  V.safeCall(love.graphics.setColor,tr,tg,tb,1)
  V.safeCall(love.graphics.draw, faceMesh)
  endPass(Voxel3D)
end

-- ---------------------------------------------------------------------------
-- DRAW: GROUND LAYERS
-- ---------------------------------------------------------------------------
-- Ground impacts. These are SPLASHES, not stains: a drop hits, throws a short
-- expanding ring, and it is gone in a fraction of a second. Rain that lands
-- without doing anything is the single biggest tell that a rain effect is just
-- streaks drawn over a scene.
--
-- REGRESSION FIXED HERE: 4.28.72 gave the rain shader UVs in .g/.b so streaks
-- could taper, but left this function pushing (a, a, a, a) -- the old layout,
-- where every channel was alpha. So wet marks were being shaded on garbage UVs:
-- the "across" and "along" falloffs were both reading the alpha value. They
-- carry real UVs now and use the soft radial shader, which is what they wanted
-- in the first place.
local function drawWetMarks(Voxel3D)
  if not splashesEnabled() then return end
  local active = wet.active or 0
  if active <= 0 or not (Voxel3D and Voxel3D.vp) then return end
  local buf = wetBuf
  buf:reset()
  local sh,clip
  for i = 1, active do
    local age = wet.age[i] or 99
    local life = wet.life[i] or WET_LIFE
    if age < life then
      local t = age / life
      -- Splash profile: snaps to full size fast, then fades. A ring that
      -- expands while it dies reads as an impact; one that just fades reads as
      -- a stain appearing out of nowhere.
      local grow = 1.0 - (1.0 - t) * (1.0 - t)      -- ease-out
      local a = wet.a[i] * (1.0 - t) * (1.0 - t)
      if t < 0.06 then a = a * (t / 0.06) end
      if a > 0.02 then
        local x, y, z = wet.x[i], wet.y[i], wet.z[i]
        if sh==nil then
          sh=WP._splashShader() or getCardFallbackShader() or false
          clip=buf:clip696(sh,Voxel3D.vp)
        end
        -- 1.30 largest impact profile * 1.85 growth * sqrt(2) at a corner.
        if not (clip and buf:outside696(clip,x,y,z,abs(wet.size[i])*3.5)) then
          local style=wet.style[i] or 1
          local shape=(style==4 and 1.30) or (style==2 and .66) or (style==5 and 1.05) or 1
          local r = wet.size[i] * shape * (0.35 + grow * 1.5)
          if style==2 then a=a*.66 elseif style==3 then a=min(1,a*1.10) elseif style==4 then a=a*.88 end
          local styleCode=max(1,min(5,style))/5
          buf:push(x - r, y, z - r, styleCode, 0, 0, a)
          buf:push(x + r, y, z - r, styleCode, 1, 0, a)
          buf:push(x + r, y, z + r, styleCode, 1, 1, a)
          buf:repeatCorners696()
          buf:push(x - r, y, z + r, styleCode, 0, 1, a)
        end
      end
    end
  end
  if buf.n<3 then return end
  wetMesh = uploadMesh(wetMesh, SNOW_FMT, buf)
  if not wetMesh then return end
  -- Dedicated radial splash shader. Rain impacts must never inherit the
  -- six-armed snowflake material merely because snow realism is set to MAX.
  beginPass(Voxel3D,sh)
  local tr,tg,tb=WP._lightingTint("rain",1,1,1)
  V.safeCall(love.graphics.setColor,tr,tg,tb,1)
  V.safeCall(love.graphics.draw, wetMesh)
  V.safeCall(love.graphics.setColor, 1, 1, 1, 1)
  endPass(Voxel3D)
end


-- Ground snow uses the grain shader, not the rain shader: the rain shader
-- hardcodes a blue-grey pixel colour and would have painted every drift the
-- colour of a puddle. The grain shader passes the per-vertex tint through.
-- Ground snow drew as HARD-EDGED WHITE PARALLELOGRAMS. Caught by rendering the
-- real vertex stream with the historical offline rasterizer and looking at it -- no
-- simulation test could see it, because the simulation was correct: the right
-- number of patches in the right places, drawn as opaque rectangles.
--
-- Cause: it used the grain shader, which passes the vertex tint straight
-- through with no falloff, so every patch was a flat quad with a hard border
-- and alpha up to 0.9. Scattered over the ground that reads as paper confetti,
-- which is exactly the "cheap 2D overlay" look this whole rework exists to get
-- rid of.
--
-- Now it carries quad UVs and uses the snow shader's soft radial falloff, so
-- patches have no visible edge and blend into each other into a continuous
-- sheet. Peak alpha is lowered too: snow lying on ground is a tint on the
-- terrain, not a white decal hiding it.
local BankGeom = {
  cx={1.0,0.70710678,0.0,-0.70710678,-1.0,-0.70710678,0.0,0.70710678},
  cz={0.0,0.70710678,1.0,0.70710678,0.0,-0.70710678,-1.0,-0.70710678},
}

function BankGeom.tri(buf,x1,y1,z1,x2,y2,z2,x3,y3,z3,r,g,b,a)
  buf:push(x1,y1,z1,r,g,b,a); buf:push(x2,y2,z2,r,g,b,a); buf:push(x3,y3,z3,r,g,b,a)
end

function BankGeom.quad(buf,x1,y1,z1,x2,y2,z2,x3,y3,z3,x4,y4,z4,r,g,b,a)
  BankGeom.tri(buf,x1,y1,z1,x2,y2,z2,x3,y3,z3,r,g,b,a)
  BankGeom.tri(buf,x1,y1,z1,x3,y3,z3,x4,y4,z4,r,g,b,a)
end

-- Full/rectangular support: a flat interior bank with a sloped perimeter. The
-- outer ring lands exactly on the neighbouring snow top (or this object's bare
-- support height), so snow joins continuously across covered ground but tapers
-- off at roofs, walls, shorelines and other exposed edges instead of hanging.
function BankGeom.rect(buf,x,z,baseY,topY,eW,eE,eN,eS,halfX,halfZ,amt)
  local h=max(0,topY-baseY)
  if h<=0.001 then return end
  local bevel=min(2.0,max(0.55,h*0.58))
  local ix, iz=max(0.25,halfX-bevel), max(0.25,halfZ-bevel)
  local topA=min(0.99,0.72+amt*0.27)
  local tr,tg,tb=0.94,0.97,1.00
  local sr,sg,sb=0.78,0.86,0.96
  -- Interior top.
  BankGeom.quad(buf,x-ix,topY,z-iz,x+ix,topY,z-iz,x+ix,topY,z+iz,x-ix,topY,z+iz,tr,tg,tb,topA)
  -- Four side ramps.
  BankGeom.quad(buf,x-ix,topY,z-iz,x+ix,topY,z-iz,x+ix,eN,z-halfZ,x-ix,eN,z-halfZ,sr,sg,sb,topA)
  BankGeom.quad(buf,x+ix,topY,z-iz,x+ix,topY,z+iz,x+halfX,eE,z+iz,x+halfX,eE,z-iz,sr,sg,sb,topA)
  BankGeom.quad(buf,x+ix,topY,z+iz,x-ix,topY,z+iz,x-ix,eS,z+halfZ,x+ix,eS,z+halfZ,sr,sg,sb,topA)
  BankGeom.quad(buf,x-ix,topY,z+iz,x-ix,topY,z-iz,x-halfX,eW,z-iz,x-halfX,eW,z+iz,sr,sg,sb,topA)
  -- Corner wedges close the bevel without extending beyond the supporting cell.
  local nw, ne, se, sw=min(eN,eW), min(eN,eE), min(eS,eE), min(eS,eW)
  BankGeom.quad(buf,x-ix,topY,z-iz,x-ix,eN,z-halfZ,x-halfX,nw,z-halfZ,x-halfX,eW,z-iz,sr,sg,sb,topA)
  BankGeom.quad(buf,x+ix,topY,z-iz,x+halfX,eE,z-iz,x+halfX,ne,z-halfZ,x+ix,eN,z-halfZ,sr,sg,sb,topA)
  BankGeom.quad(buf,x+ix,topY,z+iz,x+ix,eS,z+halfZ,x+halfX,se,z+halfZ,x+halfX,eE,z+iz,sr,sg,sb,topA)
  BankGeom.quad(buf,x-ix,topY,z+iz,x-halfX,eW,z+iz,x-halfX,sw,z+halfZ,x-ix,eS,z+halfZ,sr,sg,sb,topA)
end

-- Tree/canopy tops get a rounded cap. The outer ring returns to the actual
-- supporting surface, so the white snow follows the crown rather than forming
-- a square cell-sized plate around the tree.
function BankGeom.round(buf,x,z,baseY,topY,radius,amt)
  local h=max(0,topY-baseY); if h<=0.001 then return end
  local bevel=min(1.6,max(0.45,h*0.55)); local inner=max(0.35,radius-bevel)
  local edgeY=baseY+min(0.12,h*0.08)
  local topA=min(0.99,0.74+amt*0.25)
  local tr,tg,tb=0.95,0.98,1.00; local sr,sg,sb=0.80,0.88,0.97
  for k=1,8 do
    local j=(k%8)+1
    local ix1=x+BankGeom.cx[k]*inner; local iz1=z+BankGeom.cz[k]*inner
    local ix2=x+BankGeom.cx[j]*inner; local iz2=z+BankGeom.cz[j]*inner
    local ox1=x+BankGeom.cx[k]*radius; local oz1=z+BankGeom.cz[k]*radius
    local ox2=x+BankGeom.cx[j]*radius; local oz2=z+BankGeom.cz[j]*radius
    BankGeom.tri(buf,x,topY,z,ix1,topY,iz1,ix2,topY,iz2,tr,tg,tb,topA)
    BankGeom.quad(buf,ix1,topY,iz1,ox1,edgeY,oz1,ox2,edgeY,oz2,ix2,topY,iz2,sr,sg,sb,topA)
  end
end


-- 4.35.27 sub-cell mound: every deposited flake contributes to a rounded
-- world-space patch. Eight independently clipped radii let a mound cross a
-- normal tile seam but stop exactly at water/object/support boundaries. This
-- eliminates the old one-square-per-cell blanket without adding draw calls.
function BankGeom.shapeMode()
  local S=settingsModule()
  if S and type(S.snowPackShape)=="function" then
    local ok,v=V.safeCall(S.snowPackShape)
    if ok and (v=="classic" or v=="natural" or v=="realistic") then return v end
  end
  return "natural"
end

function BankGeom.patch(buf,x,z,baseY,topY,amt,radii)
  local h=max(0,topY-baseY); if h<=0.001 then return end
  local topA=min(0.99,0.70+amt*0.29)
  local cr,cg,cb=0.96,0.985,1.00
  local er,eg,eb=0.82,0.90,0.98
  local mode=BankGeom.shapeMode()
  -- CLASSIC preserves the broad rounded bank. NATURAL / REALISTIC keep the
  -- same authoritative support footprint but distort only the presentation
  -- ring with deterministic world-space drift. This removes the repeated
  -- circular-hump read without changing accumulation mass or collision.
  local seed=abs(sin(x*0.071+z*0.053))*43758.5453; seed=seed-floor(seed)
  local windBiasX,windBiasZ=0,0
  local WE=windModule and windModule() or nil
  if WE and (WE.peek or WE.state) then
    local ok,w=V.safeCall(WE.peek or WE.state)
    if ok and w then
      local wx,wz=tonumber(w.x) or 0,tonumber(w.z) or 0;local wl=sqrt(wx*wx+wz*wz)
      if wl>1e-5 then windBiasX,windBiasZ=wx/wl,wz/wl end
    end
  end
  local irregular=(mode=="realistic" and .28) or (mode=="natural" and .16) or 0
  local lean=(mode=="realistic" and .18) or (mode=="natural" and .09) or 0
  -- Broad, almost-level interior with one soft perimeter slope. Coalesced banks
  -- read as settled drifts rather than overlapping domes.
  local innerY=topY-max(0.010,h*((mode=="classic") and 0.012 or 0.025))
  local edgeY=baseY+min(h*((mode=="realistic") and .15 or .22),0.34)
  for k=1,8 do
    local j=(k%8)+1
    local ph=(k-1)*0.91+seed*6.28318530718
    local ph2=(j-1)*0.91+seed*6.28318530718
    local d1=1+irregular*(sin(ph)*.68+sin(ph*2.37+1.1)*.32)
    local d2=1+irregular*(sin(ph2)*.68+sin(ph2*2.37+1.1)*.32)
    local wb1=1+lean*(BankGeom.cx[k]*windBiasX+BankGeom.cz[k]*windBiasZ)
    local wb2=1+lean*(BankGeom.cx[j]*windBiasX+BankGeom.cz[j]*windBiasZ)
    local r1=max(0.20,(radii[k] or 1.0)*d1*wb1); local r2=max(0.20,(radii[j] or 1.0)*d2*wb2)
    local innerScale=(mode=="realistic" and .61) or (mode=="natural" and .66) or .72
    local i1=r1*innerScale; local i2=r2*innerScale
    local centerLift=(mode=="classic") and 0 or h*irregular*.08*sin(ph*1.7+0.4)
    local ix1=x+BankGeom.cx[k]*i1; local iz1=z+BankGeom.cz[k]*i1
    local ix2=x+BankGeom.cx[j]*i2; local iz2=z+BankGeom.cz[j]*i2
    local ox1=x+BankGeom.cx[k]*r1; local oz1=z+BankGeom.cz[k]*r1
    local ox2=x+BankGeom.cx[j]*r2; local oz2=z+BankGeom.cz[j]*r2
    BankGeom.tri(buf,x,topY+centerLift,z,ix1,innerY,iz1,ix2,innerY,iz2,cr,cg,cb,topA)
    BankGeom.quad(buf,ix1,innerY,iz1,ox1,edgeY,oz1,ox2,edgeY,oz2,ix2,innerY,iz2,er,eg,eb,topA)
  end
end

local function drawGroundSnow(Voxel3D)
  local active=gsnow.active or 0
  if active<=0 or not (Voxel3D and Voxel3D.vp) then return end
  local revision=tonumber(WP._gsnowPoolRevision) or 0
  -- 8.2.3: bank vertices are rebuilt/uploaded only when the staged SnowPack
  -- snapshot changes. Previously this repeated identical Lua geometry and GPU
  -- uploads every rendered frame, a major snow-only CPU cost on phones.
  if not gsnowMesh or WP._gsnowMeshRevision~=revision then
    local buf=gsnowBuf; buf:reset()
    local radii=BankGeom._radii or {}; BankGeom._radii=radii
    local SSP=WP._snowSurfacePaintModule()
    for i=1,active do
      local amt=gsnow.amount[i] or 0
      local h=gsnow.height[i] or 0
      local kind=gsnow.kind[i] or "ground"
      local physical=(SSP and SSP.usePhysicalBank) and SSP.usePhysicalBank(kind,gsnow.class[i],gsnow.profile[i]) or (kind=="ground" or kind=="grass" or kind=="ice")
      if physical and amt>0.012 and h>0.015 then
        radii[1],radii[2],radii[3],radii[4]=gsnow.r1[i],gsnow.r2[i],gsnow.r3[i],gsnow.r4[i]
        radii[5],radii[6],radii[7],radii[8]=gsnow.r5[i],gsnow.r6[i],gsnow.r7[i],gsnow.r8[i]
        BankGeom.patch(buf,gsnow.x[i],gsnow.z[i],gsnow.baseY[i] or 0,gsnow.y[i] or 0,amt,radii)
      end
    end
    gsnowMesh=uploadMesh(gsnowMesh,SNOW_FMT,buf)
    WP._gsnowMeshRevision=revision
  end
  if not gsnowMesh then return end
  beginPass(Voxel3D,getGrainShader())
  local tr,tg,tb=WP._lightingTint("snow",1,1,1)
  V.safeCall(love.graphics.setColor,tr,tg,tb,1)
  V.safeCall(love.graphics.draw,gsnowMesh)
  endPass(Voxel3D)
end

-- `only` selects a colour subset. Ash alternates black and grey PER PARTICLE
-- (keyed off spin), but the soft falloff needs the vertex rgb channels for UVs,
-- so colour is now a per-pass uniform -- and one pass cannot carry two colours.
-- Rather than approximate (which would have quietly turned all ash one shade),
-- ash is drawn as two passes and each keeps its exact tint. Every other family
-- is single-coloured and draws in one pass as before.
local function drawFootprints(Voxel3D)
  local active=foot.active or 0
  if active<=0 or not (Voxel3D and Voxel3D.vp) then return end
  local buf=gsnowBuf
  buf:reset()
  for i=1,active do
    local a=foot.a[i] or 0
    if a>0.02 then
      local x,y,z=foot.x[i],foot.y[i],foot.z[i]
      local ang=foot.angle[i] or 0
      local fx,fz=cos(ang),sin(ang)
      local rx,rz=-fz,fx
      local depression=foot.depression[i] or 0
      local hw=(1.30+min(0.18,depression*0.20))*(foot.size[i] or 1)
      local hl=(2.50+min(0.25,depression*0.28))*(foot.size[i] or 1)
      local x1,z1=x-rx*hw-fx*hl,z-rz*hw-fz*hl
      local x2,z2=x+rx*hw-fx*hl,z+rz*hw-fz*hl
      local x3,z3=x+rx*hw+fx*hl,z+rz*hw+fz*hl
      local x4,z4=x-rx*hw+fx*hl,z-rz*hw+fz*hl
      buf:push(x1,y,z1,1,0,0,a)
      buf:push(x2,y,z2,1,1,0,a)
      buf:push(x3,y,z3,1,1,1,a)
      buf:push(x1,y,z1,1,0,0,a)
      buf:push(x3,y,z3,1,1,1,a)
      buf:push(x4,y,z4,1,0,1,a)
    end
  end
  if buf.n<3 then return end
  footMesh=uploadMesh(footMesh,SNOW_FMT,buf)
  if not footMesh then return end
  do local sh=getSnowShader();beginPass(Voxel3D,sh);sendSnowRealism(sh) end
  V.safeCall(love.graphics.setColor,0.22,0.28,0.36,0.82)
  V.safeCall(love.graphics.draw,footMesh)
  V.safeCall(love.graphics.setColor,1,1,1,1)
  endPass(Voxel3D)
end

local function drawGrainPass(Voxel3D, wantedKind, only, firstIdx, lastIdx, ex, ey, ez, ownerWx)
  local active = grain.active or 0
  if active <= 0 or not (Voxel3D and Voxel3D.vp) then return 0, false end
  firstIdx = firstIdx or 1
  lastIdx = lastIdx or active
  if firstIdx > lastIdx then return 0, true end
  if ex == nil then
    local eye = Voxel3D.eye
    ex, ey, ez = eye and (eye[1] or 0) or 0, eye and (eye[2] or 0) or 0, eye and (eye[3] or 0) or 0
  end
  local buf = grainBuf
  buf:reset()
  -- Tint is selected once per family pass.  The old path looked up LEAF COLOR
  -- once per leaf, every frame, then used the *last processed particle* as the
  -- colour for the entire mesh.  Besides wasting protected Settings lookups,
  -- particle recycling could make the whole field pulse between shades.
  local passKind = wantedKind or grain.kind[1]
  local grainR, grainG, grainB = 0.85, 0.72, 0.48
  if passKind == 1 then
    grainR, grainG, grainB = 0.90, 0.95, 1.00 -- hail: ice
  elseif passKind == 2 then
    grainR, grainG, grainB = 0.85, 0.72, 0.48 -- stable sand/tan pass
  elseif passKind == 3 then
    local leaf = "green"
    local S = settingsModule()
    if S and S.leafColor then leaf = S.leafColor() or "green" end
    if leaf == "yellow" then
      grainR, grainG, grainB = 0.78, 0.68, 0.18
    elseif leaf == "orange" then
      grainR, grainG, grainB = 0.82, 0.42, 0.14
    elseif leaf == "brown" then
      grainR, grainG, grainB = 0.48, 0.30, 0.14
    else
      grainR, grainG, grainB = 0.30, 0.58, 0.22
    end
  elseif passKind == 4 then
    if only == "dark" then
      grainR, grainG, grainB = 0.10, 0.10, 0.11
    else
      grainR, grainG, grainB = 0.62, 0.62, 0.60
    end
  end
  local DEPTH = STREAM_RADIUS * 1.15
  -- Per-family shader. Sand MUST NOT use the snowflake dendrite shader —
  -- pipeline audit: dendrite discards ~90% of quad pixels, so grit was
  -- effectively invisible at steep voxel angles (15/35/50) and weak elsewhere.
  local gKind = passKind
  local gSh
  if gKind == 1 then
    gSh = getHailShader() or getCardFallbackShader() or getRainShader()
  elseif gKind == 2 then
    -- Every precipitation card uses RainTint now, so shader fallbacks stay format-compatible.
    gSh = getSandShader() or getCardFallbackShader() or getRainShader()
  elseif gKind == 3 then
    -- Leaf shader can fail on a host/GLES reset; a compatible shape shader is
    -- better than no leaves at all. invalidate() clears shaderCache.leafShader so it retries.
    gSh = getLeafShader() or getSandShader() or getCardFallbackShader() or getRainShader()
  elseif gKind == 4 then
    gSh = getAshShader() or getSandShader() or getCardFallbackShader() or getRainShader()
  else
    gSh = getSnowShader() or getCardFallbackShader() or getRainShader()
  end
  local clip=buf:clip696(gSh,Voxel3D.vp)
  -- At its largest scale the hail pellet has half-edges of
  -- .98 and 1.02 times .5 * size * 1.75.
  local radiusScale=passKind==1 and 1.8 or 4
  -- Sand presentation is CAMERA-PITCH INVARIANT. A previous workaround scaled
  -- and lifted sand whenever the view tilted down, and even switched to an
  -- always-pass depth mode at steep pitch. That made a subtle world-space grit
  -- field suddenly become large opaque cards simply by looking at the ground.
  -- Camera orientation may decide what is visible; it must never change a sand
  -- particle's world-space size, alpha, clearance or occlusion behavior.
  for i = firstIdx, lastIdx do
    local kind = grain.kind[i]
    local skip = (wantedKind ~= nil and kind ~= wantedKind)
    if only then
      local dark = (grain.spin[i] or 0) >= 0.5
      if only == "dark" and not dark then skip = true end
      if only == "light" and dark then skip = true end
    end
    local x, y, z = grain.x[i], grain.y[i], grain.z[i]
    local size, a = grain.size[i], grain.a[i]
    -- Sand is lifted before projection, with its two half-edges capped
    -- at .85 and 1.6. The other cards, including a tumbling leaf at its
    -- largest 2.6x near scale, fit inside four times the authored size.
    if kind == 2 then y = y + 0.25 end
    if not skip and not (clip and buf:outside696(clip,x,y,z,kind==2 and 2.6 or abs(size)*radiusScale)) then
    local settledLeaf = kind == 3 and grain.leafSettled[i] == true
    local lifeT
    if settledLeaf then
      -- Piles have their own long visible lifetime. Do NOT fade them according
      -- to the original airborne timer (the 4.35.21 path could leave a leaf
      -- physically settled but fully transparent after its flight maxLife).
      lifeT = (grain.leafSettleT[i] or 0) / max(0.05, grain.leafSettleLife[i] or LEAF_SETTLE_LIFE_FALLBACK)
      if lifeT > 0.90 then a = a * max(0, 1 - (lifeT - 0.90) / 0.10) end
    else
      lifeT = grain.life[i] / max(0.05, grain.maxLife[i])
      if lifeT < 0.08 then a = a * (lifeT / 0.08) end
      if lifeT > 0.92 then a = a * max(0, 1 - (lifeT - 0.92) / 0.08) end
    end
    local tx, ty, tz = ex - x, ey - y, ez - z
    local t2 = tx * tx + ty * ty + tz * tz
    -- Same host rule as snow: never use focus-as-forward for grains. Sand, hail,
    -- leaves and ash must remain visible regardless of whether a host exposes
    -- focus as a camera target or a player/world anchor.
    if t2 > 1e-6 then
      local tl = sqrt(t2)
      -- Sand/dust: horizontal distance so elevated cameras do not fade the field.
      local near
      if kind == 2 then
        local horiz = sqrt(tx * tx + tz * tz)
        near = 1.0 - min(1.0, horiz / DEPTH)
        if near < 0.30 then near = 0.30 end
      else
        near = 1.0 - min(1.0, tl / DEPTH)
      end
      -- Leaves need to reach a readable physical size BEFORE they pass the
      -- player. Their PHYSICS remain fully 3D, but presentation distance uses
      -- horizontal world distance. Gen1Recomp/Battle Art can expose camera-eye
      -- Y and particle/world Y in different presentation scales; using tl here
      -- made a leaf one tile beside the player look 140+ units away and stay
      -- tiny. X/Z share the same world scale in every camera mode.
      local leafNear=nil
      if kind == 3 then
        local leafHoriz=sqrt(tx*tx+tz*tz)
        leafNear=1.0-min(1.0,leafHoriz/DEPTH)
        size = size * WP._leafDistanceScale(leafHoriz)
      else size = size * (0.40 + near * 1.35) end
      if kind == 2 then
        a = a * (0.60 + near * 0.45)
      elseif kind == 3 then
        a = a * (0.35 + (leafNear or near) * 0.65)
      else
        a = a * (0.35 + near * 0.65)
      end
      if tl < 3.0 then a = a * (tl / 3.0) end
      local hs = size * 0.5
      -- Family tint is chosen once above; shape/brightness still varies per
      -- particle through the vertex data and family shader.
      -- Grains were the LAST precipitation family still drawing as hard flat
      -- quads. Snow got a soft radial falloff in 4.28.71, ground snow and rain
      -- in 4.28.72-73; this one was missed, so sand and dust rendered as brown
      -- squares sliding across the screen in first person.
      --
      -- Two things were wrong and both had to change:
      --   * the grain shader passes the vertex tint straight through with no
      --     falloff, so a quad was a rectangle with a hard border;
      --   * the quad was axis-aligned with rotation hardcoded to 0, so every
      --     grain was the same upright square -- no tumble at all, even though
      --     spin is simulated per particle.
      --
      -- Sand is now elongated ALONG its travel and rolled by its own spin, and
      -- the shader reads quad UVs out of an unused channel to soften the edge.
      -- The tint has to move to make room: rgb no longer travels per-vertex, so
      -- the colour is sent once via setColor for the whole pass instead.
      -- Hail does not tumble the way a leaf or a snowflake does -- it is a
      -- dense lump falling ballistically. Give it a fixed slight tilt instead
      -- of the spin-driven roll, so a hail field does not shimmer.
      local rot
      if kind == 1 then
        -- Near-parallel. seed*0.6 spread the streaks over ~34 degrees, so a
        -- hail field looked like it was falling in several directions at once.
        -- Real hail comes down on one line, leaned by the wind; the small
        -- residual spread is per-stone jitter, not independent headings.
        rot = 0.10 + (grain.seed[i] or 0) * 0.10
      elseif kind == 4 then
        -- Ash plates tumble and flutter while falling.
        rot = ((grain.spin[i] or 0) * PI2) + simTime * (1.4 + (grain.seed[i] or 0) * 3.6)
      elseif kind == 3 then
        if grain.leafSettled[i] or (tonumber(grain.leafWallT[i]) or 0) > 0 then
          -- A leaf touching terrain/NPC geometry may still slide, skip or be
          -- blown away, but contact itself must not look like a propeller stuck
          -- against the obstacle. Hold one deterministic card orientation until
          -- collision memory expires, then resume airborne flutter.
          rot = (grain.spin[i] or 0) * PI2
        else
          -- Leaves tumble and flutter as they blow past
          local seed=grain.seed[i] or 0
          local flutter = fsin(simTime * (4.0 + seed * 3.0) + seed * 9.0) * 0.55
          rot = ((grain.spin[i] or 0) * PI2) + simTime * (2.8 + (grain.spin[i] or 0.5) * 5.5) + flutter
        end
      else
        rot = ((grain.spin[i] or 0) * PI2) + simTime * (0.6 + (grain.seed[i] or 0) * 2.2)
      end
      local ca2, sa2 = fcos(rot), fsin(rot)
      -- Same camera-facing billboard path for every angle (proven at 75/3rd/1st).
      local hw = hs * ((kind == 1) and 1.02 or 0.62)
      if kind == 1 then
        -- Hail is a pellet, not a streak. The old 2.2x card aspect ratio made
        -- distant stones line up as artificial white rails in the background.
        hs = hs * 0.98
      elseif kind == 2 then
        local s = grain.seed[i] or 0.5
        local speed = grain.hSpeed[i] or sqrt((grain.vx[i] or 0)^2 + (grain.vz[i] or 0)^2)
        local streak = 1.15 + min(2.4, speed * 0.028)
        if s > 0.72 then
          hs = hs * (0.70 + s * 0.25)
          hw = hs * (0.55 + s * 0.20)
        else
          hs = hs * (0.55 + s * 0.20)
          hw = hs * streak
        end
        -- Fixed world-space cap. Camera pitch must never change sand size.
        if hs > 0.85 then hs = 0.85 end
        if hw > 1.6 then hw = 1.6 end
      elseif kind == 3 then
        -- A leaf is a BLADE, not a sliver. At 0.32-0.60 of its length the
        -- silhouette had no room to read as anything but a streak, which is
        -- part of why leaves looked like coloured marks. Real leaves run
        -- roughly 0.45-0.75 as wide as they are long; the shader carves the
        -- ovate outline inside that, so the quad has to be wide enough to hold
        -- one.
        -- SEED COMPOUNDED THREE TIMES. It scales leafScale at spawn
        -- (0.45 + s*1.15), again here (1.15 + s*0.85), and again in the width
        -- (0.52 + s*0.26). A seed-1.0 leaf came out SIX times the length of a
        -- seed-0.0 one -- 3.78 world units against 0.61 -- and it is those
        -- outliers that read as fans crossing the screen rather than leaves.
        --
        -- The spawn scale already provides the small-to-large mix, so this term
        -- is flattened to a near-constant. The variety is kept; the giants are
        -- not.
        local s = grain.seed[i] or 0.5
        hs = hs * (1.15 + s * 0.25)
        hw = hs * (0.52 + s * 0.26)
        if grain.leafSettled[i] then
          hs = hs * 0.62
          hw = hw * 1.28
        end
      elseif kind == 4 then
        local seedA = grain.seed[i] or 0.5
        if seedA < 0.333 then
          hs = hs * (0.95 + seedA * 0.35)
          hw = hs * (0.80 + seedA * 0.35)
        elseif seedA < 0.666 then
          hs = hs * (1.35 + seedA * 0.45)
          hw = hs * (0.28 + (seedA - 0.333) * 0.25)
        else
          hs = hs * (0.75 + (seedA - 0.666) * 0.40)
          hw = hs * (0.70 + (seedA - 0.666) * 0.45)
        end
      end
      local invTl = 1.0 / tl
      local tnx, tny, tnz = tx * invTl, ty * invTl, tz * invTl
      local rx, rz = -tnz, tnx
      local rl = sqrt(rx * rx + rz * rz)
      if rl < 1e-4 then rx, rz = 1, 0 else rx, rz = rx / rl, rz / rl end
      local ux = tny * rz
      local uy = tnz * rx - tnx * rz
      local uz = -tny * rx
      local ul = sqrt(ux * ux + uy * uy + uz * uz)
      if ul < 1e-4 then ux, uy, uz = 0, 1, 0 else ux, uy, uz = ux / ul, uy / ul, uz / ul end

      local axx = (rx * ca2 + ux * sa2) * hs
      local axy = (uy * sa2) * hs
      local axz = (rz * ca2 + uz * sa2) * hs
      local ayx = (ux * ca2 - rx * sa2) * hw
      local ayy = (uy * ca2) * hw
      local ayz = (uz * ca2 - rz * sa2) * hw

      local q1x, q1y, q1z = x - axx + ayx, y - axy + ayy, z - axz + ayz
      local q2x, q2y, q2z = x + axx + ayx, y + axy + ayy, z + axz + ayz
      local q3x, q3y, q3z = x + axx - ayx, y + axy - ayy, z + axz - ayz
      local q4x, q4y, q4z = x - axx - ayx, y - axy - ayy, z - axz - ayz

      -- .r carries brightness, .g/.b the quad UV, .a the alpha.
      --
      -- UV INSET CONTROLS EDGE HARDNESS. The shared shader fades on
      -- d = dot(uv*2-1, uv*2-1), so mapping the quad corners to the full 0..1
      -- range gives a soft round blob -- correct for a snowflake, wrong for a
      -- hailstone. Insetting the corners keeps d small everywhere, so the
      -- falloff never reaches its soft tail and the stone reads as a hard
      -- bright pellet with a tight edge. No second shader needed.
      --
      -- This is what separates hail from snow visually: same white, completely
      -- different edge. Snow is a soft tumbling smudge; hail is a small hard
      -- dot falling fast and straight.
      local u0, u1 = 0, 1
      -- Inset 0.22/0.78 was TOO FAR. The shared shader fades on
      -- d = dot(uv*2-1, uv*2-1) and reaches zero only at d >= 1; that inset
      -- caps d at 0.63, so the corners never faded and every hailstone drew as
      -- a hard white SQUARE. Same defect the brown sand squares had, in a new
      -- colour, and introduced while trying to make hail look harder.
      --
      -- 0.05/0.95 still tightens the core relative to snow, but leaves d above
      -- 1 at the corners so they fade out completely and the stone is round.
      -- The rest of the hail read comes from size, opacity, fall speed and the
      -- absence of tumble -- not from the edge alone.
      -- INSETTING WAS THE WRONG DIRECTION. Inset keeps d small, so the falloff
      -- never completes -- 0.22/0.78 gave hard squares, and 0.05/0.95 gave a
      -- blob barely different from snow. EXPANDING the UVs past 0..1 does the
      -- opposite: d passes 1 well inside the quad, so the lit disc is a small
      -- tight core that fades to nothing before the corners. That is a bright
      -- pellet with a crisp edge and no square, which is exactly the read hail
      -- needs against snow's soft smudge.
      if kind == 1 then u0, u1 = -0.45, 1.45 end
      -- Hail and ash read the raw shape seed. Only grit and leaves need brightness.
      local br2 = (kind == 1 or kind == 4) and (grain.seed[i] or 0.5)
               or (0.80 + (grain.seed[i] or 0) * 0.35)
      buf:push(q1x, q1y, q1z, br2, u0, u0, a)
      buf:push(q2x, q2y, q2z, br2, u1, u0, a)
      buf:push(q3x, q3y, q3z, br2, u1, u1, a)
      buf:repeatCorners696()
      buf:push(q4x, q4y, q4z, br2, u0, u1, a)
    end
    end
  end
  -- A requested family can legitimately have no visible cards after rear-camera
  -- culling. Treat that as healthy ownership, not a reason to draw a 2D overlay.
  if buf.n < 3 then return 0, true end
  grainMesh = uploadMesh(grainMesh, SNOW_FMT, buf)
  if not grainMesh then return 0, false end
  if not gSh then return 0, false end
  beginPass(Voxel3D, gSh,gKind==1 and "hail" or nil)
  if gSh and gSh.send then
    local S=settingsModule();local now=tostring(ownerWx or V.weatherFxId or ''):upper();local fam="ash"
    if gKind==1 then fam=(now=="SLEET") and "sleet" or "hail"
    elseif gKind==2 then fam=(now=="DUSTSTORM" or now=="DUST") and "dust" or "sand"
    elseif gKind==3 then fam="debris" end
    local rl=(S and S.particleRealism and select(1,S.particleRealism(fam))) or 3
    V.safeCall(gSh.send,gSh,"particleRealism",rl)
    if gKind==1 then V.safeCall(gSh.send,gSh,"particleFamily",fam=="sleet" and 1 or 0)
    elseif gKind==2 then V.safeCall(gSh.send,gSh,"particleFamily",fam=="dust" and 1 or 0) end
  end
  -- Sand always keeps the normal lequal depth mode installed by beginPass().
  -- A former steep-look override used depth="always", which made downward
  -- camera pitch reveal grit through ground/props and turned a subtle storm
  -- into a dense screen layer.
  -- Colour for the whole family pass. UV/falloff data occupies the available
  -- vertex channels, so each grain family is submitted separately with a stable
  -- tint. Multiple families may coexist in the same frame.
  local tintKind=(gKind==1 and "hail") or (gKind==2 and "sand") or (gKind==3 and "debris") or "ash"
  local tr,tg,tb=celestialTint(tintKind,grainR,grainG,grainB)
  V.safeCall(love.graphics.setColor,tr,tg,tb,1)
  local okDraw = V.safeCall(love.graphics.draw, grainMesh)
  V.safeCall(love.graphics.setColor, 1, 1, 1, 1)
  endPass(Voxel3D)
  if okDraw and gKind then
    drawnGrainVerts[gKind] = (drawnGrainVerts[gKind] or 0) + buf.n
    return buf.n, true
  end
  return 0, false
end

function WP._drawProceduralGrain(Voxel3D,kind,ex,ey,ez,ownerWx)
  local count=(grain.gpuTarget and grain.gpuTarget[kind]) or 0
  if count<=0 then return true,0 end
  local PP=WP._proceduralPrecipModule();if not(PP and PP.draw)then return false,0 end
  local focus=lastStreamFocus or WP._procScratch.zero3
  local wxNow=tostring(ownerWx or V.weatherFxId or ''):upper();local name=(kind==1 and ((wxNow=="SLEET") and "sleet" or "hail"))or(kind==2 and (((wxNow=="DUSTSTORM" or wxNow=="DUST") and "dust") or "sand"))or"ash"
  local r,g,b=(kind==1 and .90 or kind==2 and .85 or .62),(kind==1 and .95 or kind==2 and .72 or .62),(kind==1 and 1.0 or kind==2 and .48 or .60)
  r,g,b=celestialTint(name,r,g,b)
  local top=precipDeckY or ((focus[2] or 0)+((kind==1)and 24 or SNOW_CEIL)*WP._cloudHeightScale())
  local span=precipDeckSpan or ((kind==1)and 110 or SNOW_CEIL_SPAN)
  -- Legacy source gate / semantic marker: PP.draw uses wind={grain.lastWindX or 0,grain.lastWindZ or 0}
  local o=WP._procVectors(WP._procScratch.grainDraw,ex,ey,ez,(WP._visualWind.grain.x or grain.lastWindX),(WP._visualWind.grain.z or grain.lastWindZ),r,g,b)
  local realismFamily=name
  local S=settingsModule();local rl=(S and S.particleRealism and select(1,S.particleRealism(realismFamily))) or 3
  o.kind=name;o.realism=rl;o.count=count;o.focus=focus
  if kind==2 then
    local origin=WP._procScratch.grainFocus
    origin[1],origin[2],origin[3]=focus[1],WP._windParticleBaseY(focus[2]),focus[3]
    o.focus=origin
  end
  if kind==1 and grain.physicalNear[kind] then
    o.nearRadius=grain.physicalNearRadius[kind] or grain.simRadius[kind] or 18
  elseif kind==1 then
    -- Hail has no procedural centre hole unless a real physical shell owns it.
    o.nearRadius=.5
  else
    o.nearRadius=(grain.gpuFullVisual and grain.gpuFullVisual[kind]) and 4 or (grain.simRadius[kind] or 96)
  end
  o.farRadius=(grain.visualRadius[kind] or grain.simRadius[kind] or STREAM_RADIUS);o.topY=top;o.bottomY=WP._precipVisualGroundY(focus[2])-WP._precipGroundKillMargin;o.span=span;o.time=simTime;o.intensity=grain.intensity[kind] or 0
  o.uniformField=WP._uniformPrecipField==true
  -- Ash/black-ash identity is absolute-world even when Front density is patchy;
  -- worldGrid selects particle identity only and does not imply uniform density.
  o.worldGrid=(WP._uniformPrecipField==true and kind~=3) or kind==4
  local ok,healthy,n=V.safeCall(PP.draw,Voxel3D,o)
  return ok and healthy==true and (tonumber(n)or 0)==count,tonumber(n)or 0
end

function WP._drawGrains(Voxel3D, ownerWx)
  for k = 1, 4 do
    drawnGrainVerts[k] = 0
    drawnGrainHealthy[k] = false
  end
  local target = grain.target
  local simTarget=grain.simTarget
  local eye = Voxel3D.eye
  local ex, ey, ez = eye and (eye[1] or 0) or 0, eye and (eye[2] or 0) or 0, eye and (eye[3] or 0) or 0
  -- Prove the shared hail/sand/ash procedural renderer with one invisible
  -- instance before any family is allowed to drop its CPU visual population.
  local PP=WP._proceduralPrecipModule();local pst=(PP and PP.stats and PP.stats()) or nil
  if PP and PP.probe and (not pst or (not pst.proven and not pst.failed)) and (((target[1] or 0)>1200) or ((target[2] or 0)>1200) or ((target[4] or 0)>1200)) then
    local focus=lastStreamFocus or WP._procScratch.zero3
    local o=WP._procVectors(WP._procScratch.grainProbe,ex,ey,ez,(WP._visualWind.grain.x or grain.lastWindX),(WP._visualWind.grain.z or grain.lastWindZ),1,1,1)
    o.kind="hail";o.realism=(settingsModule().particleRealism and select(1,settingsModule().particleRealism("hail"))) or 3;o.focus=focus;o.nearRadius=.5;o.farRadius=(grain.visualRadius[1] or STREAM_RADIUS)
    o.topY=precipDeckY or ((focus[2] or 0)+24*WP._cloudHeightScale());o.bottomY=WP._precipVisualGroundY(focus[2])-WP._precipGroundKillMargin
    o.span=precipDeckSpan or 110;o.time=simTime;o.intensity=1;o.uniformField=WP._uniformPrecipField==true
    V.safeCall(PP.probe,Voxel3D,o)
  end
  if (target[1] or 0) > 0 then
    local a, b = grain.start[1] or 1, (grain.start[1] or 1) + (simTarget[1] or 0) - 1
    local ok=true
    if (simTarget[1] or 0)>0 then local _,v=drawGrainPass(Voxel3D,1,nil,a,b,ex,ey,ez,ownerWx);ok=v end
    local farOK,farN=WP._drawProceduralGrain(Voxel3D,1,ex,ey,ez,ownerWx)
    drawnGrainVerts[1]=(drawnGrainVerts[1] or 0)+farN*6
    drawnGrainHealthy[1] = (ok and farOK) and true or false
  end
  if (target[2] or 0) > 0 then
    local a, b = grain.start[2] or 1, (grain.start[2] or 1) + (simTarget[2] or 0) - 1
    local ok=true
    if (simTarget[2] or 0)>0 then local _,v=drawGrainPass(Voxel3D,2,nil,a,b,ex,ey,ez,ownerWx);ok=v end
    local farOK,farN=WP._drawProceduralGrain(Voxel3D,2,ex,ey,ez,ownerWx)
    drawnGrainVerts[2]=(drawnGrainVerts[2] or 0)+farN*6
    drawnGrainHealthy[2] = (ok and farOK) and true or false
  end
  if (target[3] or 0) > 0 then
    local a, b = grain.start[3] or 1, (grain.start[3] or 1) + (simTarget[3] or 0) - 1
    local _, ok = drawGrainPass(Voxel3D, 3, nil, a,b,ex,ey,ez,ownerWx)
    drawnGrainHealthy[3] = ok and true or false
  end
  if (target[4] or 0) > 0 then
    local a, b = grain.start[4] or 1, (grain.start[4] or 1) + (simTarget[4] or 0) - 1
    local okLight,okDark=true,true
    if (simTarget[4] or 0)>0 then
      local _,v1=drawGrainPass(Voxel3D,4,"light",a,b,ex,ey,ez,ownerWx);okLight=v1
      local _,v2=drawGrainPass(Voxel3D,4,"dark",a,b,ex,ey,ez,ownerWx);okDark=v2
    end
    local farOK,farN=WP._drawProceduralGrain(Voxel3D,4,ex,ey,ez,ownerWx)
    drawnGrainVerts[4]=(drawnGrainVerts[4] or 0)+farN*6
    drawnGrainHealthy[4] = (okLight and okDark and farOK) and true or false
  end
end

-- ---------------------------------------------------------------------------
-- PUBLIC DRAW
-- ---------------------------------------------------------------------------
function WP.draw(Voxel3D, frame)
  if not Voxel3D then return end
  -- The update path already freezes the world field during battle. Keep draw
  -- fail-closed too so a host that calls the world atmosphere during its battle
  -- transition cannot paint one stale overworld snow frame over the battle.
  if battleActive() then
    drawnRainVerts,drawnSnowVerts=0,0
    drawnRainHealthy,drawnSnowHealthy=false,false
    for k=1,4 do drawnGrainVerts[k]=0;drawnGrainHealthy[k]=false end
    return
  end
  wpDrawSerial = wpDrawSerial + 1
  -- Record the eye for the next update's face-contact test. Draw is the only
  -- place the eye is available, and it is used purely as a *reader* — placement
  -- and orientation of the simulation still never consult it.
  if Voxel3D.eye then lastEye = Voxel3D.eye end
  do
    local e, f = Voxel3D.eye, Voxel3D.focus
    if e and f then
      local dx = (tonumber(f[1]) or 0) - (tonumber(e[1]) or 0)
      local dy = (tonumber(f[2]) or 0) - (tonumber(e[2]) or 0)
      local dz = (tonumber(f[3]) or 0) - (tonumber(e[3]) or 0)
      local l = sqrt(dx * dx + dy * dy + dz * dz)
      if l > 1e-6 then lastLookY = dy / l end
    end
  end
  -- Track how far the host is actually rendering, so the snow volume can match
  -- it. Same source NightSky and CelestialBodies read for the sky radius.
  local f = Voxel3D.far or (Voxel3D.camera and Voxel3D.camera.far)
  if type(f) == "number" and f > 80 then lastFar = f end

  local weather = (frame and frame.weather) or {}
  local wxId = authoritativeWeatherId(weather)
  local rainI, snowI, hailI, sandI, ashI, debrisI
  rainI, snowI, hailI, sandI, ashI, debrisI, wxId = resolveFamilyIntensities(weather, wxId)
  snowI=WP._snowDemand(weather,wxId,snowI)

  drawWetMarks(Voxel3D)
  do local PI=WP._interactionPrecip();if PI and PI.draw then PI.draw(Voxel3D) end end
  drawGroundSnow(Voxel3D)
  drawFootprints(Voxel3D)
  -- 8.1.76: update() is the precipitation ownership authority. Do not gate the
  -- draw pass a second time from the frame-local weather bag: that bag can be
  -- transiently zero/clear for one pose or ledge-hop frame even though update()
  -- correctly kept the rain stream alive. If update allocated rain this frame,
  -- draw it. Explicit OFF / real transitions already drive rain.active to zero.
  local rainPass=(rain.active or 0) > 0 and (tonumber(rain.lastIntensity) or 0) > 0.02
  if rainPass then
    drawRainStreaks(Voxel3D,wxId)
  else
    drawnRainVerts = 0
    drawnRainHealthy = false
  end
  if snowI > 0.02 then
    drawSnowFlakes(Voxel3D,wxId)
  else
    -- Belt and braces. `snow.active` drops to 0 in update() when the weather
    -- stops being snowy, and drawingSnow() checks that too, so this is not the
    -- only thing standing between clear weather and a suppressed 2D layer --
    -- but a stale vertex count is a trap for the next reader either way.
    drawnSnowVerts = 0
    drawnSnowHealthy = false
  end
  -- Rain and snow share the same physical contact ring. Mixed sleet must
  -- submit each lens hit only once, after the airborne cards.
  if rainPass or snowI > 0.02 then drawFaceSpecks(Voxel3D) end
  if hailI > 0.02 or sandI > 0.02 or ashI > 0.02 or debrisI > 0.02 then
    WP._drawGrains(Voxel3D, wxId)
  else
    for k = 1, 4 do
      drawnGrainVerts[k] = 0
      drawnGrainHealthy[k] = false
    end
  end
end

function WP.markDrawFailed()
  -- Draw ownership is a safety signal, not simulation state. If a host/shader
  -- call fails, immediately revoke 3D ownership without throwing away particle
  -- positions; the next healthy frame can resume seamlessly while Draw keeps
  -- the 2D fallback visible in the meantime.
  drawnRainVerts = 0
  drawnSnowVerts = 0
  drawnRainHealthy = false
  drawnSnowHealthy = false
  for k = 1, 4 do
    drawnGrainVerts[k] = 0
    drawnGrainHealthy[k] = false
  end
  lastEye = nil
end

-- Release 3D falling-weather working sets when no enabled feature consumes them.
-- Persistent SnowPack/world accumulation is deliberately NOT cleared: toggling
-- presentation must not melt/reset authored world state. Only transient falling
-- particles, GPU resources and interaction marks are retired.
function WP.suspend()
  local PI=WP._interactionPrecip();if PI and PI.clear then PI.clear() end
  rain.active,rain.simActive,rain.gpuActive,rain.gpuFullVisual=0,0,0,false
  snow.active,snow.simActive,snow.gpuActive,snow.gpuFullVisual=0,0,0,false
  snow.physicalNear,snow.physicalNearRadius=false,0
  grain.active=0
  for k=1,4 do
    grain.target[k],grain.simTarget[k],grain.gpuTarget[k],grain.gpuFullVisual[k]=0,0,0,false
    grain.physicalNear[k],grain.physicalNearRadius[k]=false,0
  end
  wet.active,face.active=0,0
  drawnRainVerts,drawnSnowVerts=0,0
  drawnRainHealthy,drawnSnowHealthy=false,false
  for k=1,4 do
    drawnGrainVerts[k]=0
    drawnGrainHealthy[k]=false
  end
  for _,q in pairs(WP._visualWind) do q.ready=false end
  WP._trimPool(rain,0,"rain")
  WP._trimPool(snow,0,"snow")
  WP._trimPool(grain,0,"grain")
  rainBuf:retire696(); snowBuf:retire696(); grainBuf:retire696()
  wetBuf:retire696(); faceBuf:retire696(); gsnowBuf:retire696()
  WP.invalidate()
  return true
end

function WP.invalidate()
  WP._field672=nil
  if WP._module672 then WP._module672.reset() end
  -- GPU resources only. Particle positions, velocities, and active counts
  -- stay alive so weather continues seamlessly across map loads / GL resets.
  -- Wiping the pools here is what made precipitation "restart" on every
  -- route change.
  rainMesh, snowMesh, wetMesh, grainMesh, gsnowMesh, footMesh, faceMesh = nil, nil, nil, nil, nil, nil, nil
  WP._gsnowMeshRevision=nil
  shaderCache.rainShader, shaderCache.cardFallbackShader, shaderCache.snowShader, shaderCache.snowShaderBall, shaderCache.grainShader, shaderCache.splashShader = nil, nil, nil, nil, nil, nil
  local PS=WP._proceduralSnowModule(); if PS and PS.invalidate then V.safeCall(PS.invalidate) end
  local PP=WP._proceduralPrecipModule(); if PP and PP.invalidate then V.safeCall(PP.invalidate) end
  do local PI=WP._interactionPrecip();if PI and PI.invalidate then V.safeCall(PI.invalidate) end end
  shaderCache.plainRain708,shaderCache.plainHail708=nil,nil
  shaderCache.plainSnow708,shaderCache.plainSnowBall708=nil,nil
  shaderCache.hailShader = nil
  shaderCache.ashShader = nil
  shaderCache.sandShader = nil
  shaderCache.leafShader = nil
  meshCap = {}
  prefixUpload = nil
  vpSentSerial = setmetatable({}, { __mode = "k" })
  vpSendMode = setmetatable({}, { __mode = "k" })
  lastEye = nil
  -- do NOT zero rain.active / snow.active / grain.active / wet / gsnow / face
  -- do NOT clear groundSnowTarget — packs persist across adjacent maps
end


function WP.describe()
  local fate = snowLanded + snowExpiredAir
  return string.format("wp rain=%d snow=%d(sim=%d gpu=%d full=%s v%d) grain=%d gsnow=%d foot=%d face=%d/%d land=%d/%d fpv=%s q=%.2f",
    rain.active or 0, snow.active or 0, snow.simActive or snow.active or 0, snow.gpuActive or 0, tostring(snow.gpuFullVisual==true), drawnSnowVerts,
    grain.active or 0, gsnow.active or 0, foot.active or 0,
    face.active or 0, faceHitTotal,
    snowLanded, fate,
    tostring(fpv), tonumber(qBudget.worldPrecip) or 1.0)
end

--- True only when flake geometry was actually emitted on the last drawn frame.
--- DramalessAtmos.handlesSnow() uses this to decide whether the 2D snow sheet
--- is redundant. It deliberately reports what happened, not what was intended:
--- "snow intensity is nonzero" was the assumption that let the 2D layer get
--- switched off while the 3D layer was silently failing to load.
--- Share (0..1) of currently live flakes within `radius` of a world XZ point,
--- measured across the WHOLE active pool.
---
--- This exists because the obvious way to check near-field density -- read
--- WP.sample() every frame and count -- is a peephole: sample() returns at most
--- 12 entries and always the same low pool indices, so it is a small correlated
--- sample whose answer swung between 36% and 68% run to run. The near field is
--- the whole point of the FPV rework, so it gets a real statistic rather than
--- one that has to be eyeballed for flakiness.
function WP.snowNearShare(px, pz, radius)
  local active = snow.active or 0
  local simActive=snow.simActive or active
  if active <= 0 then return 0, 0 end
  local r2 = (radius or 25) * (radius or 25)
  local sxa, sza = snow.x, snow.z
  local hits = 0
  for i = 1, simActive do
    local dx, dz = sxa[i] - px, sza[i] - pz
    if (dx * dx + dz * dz) < r2 then hits = hits + 1 end
  end
  return hits / active, active
end

--- Flakes per 1000 square world units inside the annulus [r0, r1).
--- The statistic that says whether it is snowing over the world or only on the
--- player: for a correct field this is the same number in every annulus.
function WP.snowAreaDensity(px, pz, r0, r1)
  local active = snow.active or 0
  if active <= 0 or r1 <= r0 then return 0 end
  -- Procedural far snow is analytically uniform by area. Reporting its designed
  -- density avoids pretending that a CPU-only sample can inspect GPU instances.
  if (snow.gpuActive or 0)>0 then
    local fullArea=math.pi*max(1,SNOW_STREAM_RADIUS*SNOW_STREAM_RADIUS-SNOW_MIN_R*SNOW_MIN_R)
    return active*1000.0/fullArea
  end
  local a2, b2 = r0 * r0, r1 * r1
  local sxa, sza = snow.x, snow.z
  local hits = 0
  local simActive=snow.simActive or active
  for i = 1, simActive do
    local dx, dz = sxa[i] - px, sza[i] - pz
    local d2 = dx * dx + dz * dz
    if d2 >= a2 and d2 < b2 then hits = hits + 1 end
  end
  local area = math.pi * (b2 - a2)
  return hits * 1000.0 / area
end

--- How many ground splashes are currently alive. Nonzero means drops are
--- actually reaching the ground plane rather than expiring above it.
function WP.wetActive()
  return wet.active or 0
end

--- Drops that have reached the ground plane and splashed. Unlike wetActive()
--- this counts impacts only, not ambient scatter.
function WP.rainLanded()
  return rainLanded
end

--- Grains per 1000 square world units inside the annulus [r0, r1). Whole-pool,
--- not WP.sample() -- that returns twelve entries from the same low indices and
--- is far too small a sample to measure a radial distribution with.
function WP.grainAreaDensity(px, pz, r0, r1)
  local active = grain.active or 0
  if active <= 0 or r1 <= r0 then return 0 end
  local a2, b2 = r0 * r0, r1 * r1
  local gxa, gza = grain.x, grain.z
  local hits = 0
  for i = 1, active do
    local dx, dz = gxa[i] - px, gza[i] - pz
    local d2 = dx * dx + dz * dz
    if d2 >= a2 and d2 < b2 then hits = hits + 1 end
  end
  return hits * 1000.0 / (math.pi * (b2 - a2))
end

--- Drops per 1000 square world units inside the annulus [r0, r1).
---
--- The rain twin of snowAreaDensity, and it exists for a specific reason: the
--- obvious way to measure rain's radial spread is to poll WP.sample() each
--- frame, but sample() returns 12 entries from the same low pool indices. That
--- is a peephole, not a sample. Measured that way rain's spread bounced between
--- 1.24x and 1.98x across warm-up lengths with no trend -- pure noise that was
--- briefly mistaken for a real distribution problem. Walk the whole pool.
function WP.rainAreaDensity(px, pz, r0, r1)
  local active = rain.active or 0
  if active <= 0 or r1 <= r0 then return 0 end
  if (rain.gpuActive or 0)>0 then return active*1000.0/(math.pi*max(1,STREAM_RADIUS*STREAM_RADIUS-.36)) end
  local a2, b2 = r0 * r0, r1 * r1
  local rxa, rza = rain.x, rain.z
  local hits = 0
  for i = 1, (rain.simActive or active) do
    local dx, dz = rxa[i] - px, rza[i] - pz
    local d2 = dx * dx + dz * dz
    if d2 >= a2 and d2 < b2 then hits = hits + 1 end
  end
  return hits * 1000.0 / (math.pi * (b2 - a2))
end

--- The rain stream radius and the drops-per-tile actually being achieved.
function WP.rainCoverage()
  local r = STREAM_RADIUS
  local tiles = (math.pi * r * r) / (TILE * TILE)
  return r, (rain.active or 0) / max(1, tiles), TILE
end

--- The radius the sim is currently covering, and the flakes-per-tile it is
--- achieving there. Both are derived at runtime from the host's far plane, so
--- this is the only honest way to report them.
function WP.snowCoverage()
  local r = SNOW_STREAM_RADIUS
  local tiles = (math.pi * r * r) / (TILE * TILE)
  return r, (snow.active or 0) / max(1, tiles)
end

--- How many flakes finished their life on the ground versus in mid air.
--- Used by the test suite; also the fastest way to tell from the debug HUD
--- whether snow is actually reaching the world or just decorating the air.
--- Deepest a flake has descended below the focus (world units), and the ground
--- plane it is aiming for. Behavioural, not declarative: this reports where
--- flakes got to, so a change to GROUND_DROP that the sim does not actually
--- honour shows up as a discrepancy rather than passing silently.
function WP.snowDepth()
  -- V69 diagnostic truth: report the floor the live simulation is actually
  -- targeting, not the historical constant one-tile-below-focus fallback.
  -- In FPV/third-person the focus can already be the player's feet and V65+
  -- may also resolve an authoritative host-terrain plane; returning GROUND_DROP
  -- unconditionally made the debug/test surface claim the flakes were 17.5
  -- units short even when they were correctly crossing the resolved floor.
  local focusY=lastStreamFocus and tonumber(lastStreamFocus[2]) or 0
  local ground=tonumber(WP._resolvedGroundY)
  local drop=GROUND_DROP
  if ground and ground==ground then drop=focusY-ground end
  return snowDeepest,drop,TILE,ground,WP._resolvedGroundAuthoritative==true
end

function WP.snowFate()
  return snowLanded, snowExpiredAir
end

-- Physical hail contact witness. Procedural hail remains the large visual field;
-- this counts only bounded CPU near-shell pellets that actually cross the same
-- authoritative terrain plane used by rain/snow before being recycled.
function WP.hailGroundContacts()
  return tonumber(WP._hailGroundContacts) or 0
end

--- True only when rain geometry was actually emitted on the last drawn frame.
--- The twin of drawingSnow(), and it exists for the same reason: the 2D rain
--- gate in Draw used to test `VoxelAtmos.active or VoxelAtmos.handlesPrecipitation`
--- -- FUNCTION REFERENCES, never called, so always truthy. That gate could not
--- fail, which meant it never actually checked anything.
function WP.drawingRain()
  -- Health, not visible-vertex count, owns the 2D fallback. A healthy family
  -- may submit zero vertices when every particle is conservatively culled behind
  -- the camera; drawing 2D in that case would create a screen-space overlay.
  return (rain.active or 0) > 0 and drawnRainHealthy == true
end

--- True only when the requested grain family submitted geometry on the most
--- recent 3D draw. This is deliberately behavioural: a nonzero intensity is
--- not proof that a shader/mesh/host draw actually happened.
function WP.drawingGrain(kind)
  kind = tonumber(kind)
  if not kind or kind < 1 or kind > 4 then return false end
  local target = grain.target and (grain.target[kind] or 0) or 0
  return target > 0 and drawnGrainHealthy[kind] == true
end

function WP.drawingLeaves()
  return WP.drawingGrain(3)
end

--- True only when EVERY active precipitation family requested by the current
--- 3D simulation actually submitted geometry. DramalessAtmos uses this as the
--- authority for suppressing the 2D safety layer. Any missing pass returns
--- false so the player gets visible 2D weather instead of an invisible effect.
function WP.drawingAllRequested()
  if lastEye == nil then return false end
  local any = false
  if (rain.active or 0) > 0 then
    any = true
    if not WP.drawingRain() then return false end
  end
  if (snow.active or 0) > 0 then
    any = true
    if not WP.drawingSnow() then return false end
  end
  local target = grain.target or {}
  for kind = 1, 4 do
    if (target[kind] or 0) > 0 then
      any = true
      if not WP.drawingGrain(kind) then return false end
    end
  end
  return any
end

--- Debug/test surface: requested and successfully submitted counts per family.
function WP.grainStatus()
  local target = grain.target or {}
  return {
    hail={target=target[1] or 0,simulated=grain.simTarget[1] or 0,procedural=grain.gpuTarget[1] or 0,verts=drawnGrainVerts[1] or 0},
    sand={target=target[2] or 0,simulated=grain.simTarget[2] or 0,procedural=grain.gpuTarget[2] or 0,verts=drawnGrainVerts[2] or 0},
    debris={target=target[3] or 0,simulated=grain.simTarget[3] or 0,procedural=grain.gpuTarget[3] or 0,verts=drawnGrainVerts[3] or 0},
    ash={target=target[4] or 0,simulated=grain.simTarget[4] or 0,procedural=grain.gpuTarget[4] or 0,verts=drawnGrainVerts[4] or 0},
  }
end

--- True at voxel tilt 75, third person and first person; false at 15/35/50.
--- Defaults to TRUE when the look direction is unknown, because the immersive
--- path is what every other camera-aware behaviour here already assumes.
function WP.immersiveCamera()
  if lastLookY == nil then return true end
  return lastLookY > IMMERSIVE_SIN
end

function WP.liveCounts(out)
  out=out or {}
  local target=grain.target or {}
  out.rain=rain.active or 0
  out.snow=snow.active or 0
  out.hail=target[1] or 0
  out.sand=target[2] or 0
  out.debris=target[3] or 0
  out.ash=target[4] or 0
  out.groundSnow=gsnow.active or 0
  out.footprints=foot.active or 0
  out.wet=wet.active or 0
  return out
end

-- 8.2.10 on-demand leaf-size diagnostic. This performs no work in the normal
-- update/draw path. It reports each sampled leaf's intrinsic base size and the
-- presentation size derived from its CURRENT eye distance, which lets live QA
-- prove that a far-born leaf grows correctly as it approaches the player.
function WP.leafSizeSamples(limit)
  limit=min(max(1,floor(tonumber(limit) or 8)),512)
  local out={}
  local eye=lastEye or {0,0,0}
  local ex,ey,ez=eye[1] or 0,eye[2] or 0,eye[3] or 0
  local DEPTH=STREAM_RADIUS*1.15
  local n=0
  for i=1,(grain.active or 0) do
    if grain.kind[i]==3 then
      local dx,dy,dz=ex-(grain.x[i] or 0),ey-(grain.y[i] or 0),ez-(grain.z[i] or 0)
      local dist=sqrt(dx*dx+dy*dy+dz*dz)
      local horizontalDistance=sqrt(dx*dx+dz*dz)
      local near=1.0-min(1.0,dist/DEPTH)
      local distanceScale=WP._leafDistanceScale(horizontalDistance)
      local seed=grain.seed[i] or 0.5
      local cardScale=1.15+seed*0.25
      local base=grain.size[i] or 0
      local vx,vy,vz=grain.vx[i] or 0,grain.vy[i] or 0,grain.vz[i] or 0
      -- Positive means the leaf's current velocity is carrying it toward the
      -- camera eye (ignoring eye motion). This is diagnostic-only and lets
      -- native QA follow an existing world leaf instead of teleporting or
      -- respawning one merely to exercise the near-size ramp.
      local closingSpeed=0
      if dist>1e-6 then
        local rx,ry,rz=(grain.x[i] or 0)-ex,(grain.y[i] or 0)-ey,(grain.z[i] or 0)-ez
        closingSpeed=-(rx*vx+ry*vy+rz*vz)/dist
      end
      n=n+1
      out[n]={
        index=i,id=grain.id[i] or i,
        x=grain.x[i],y=grain.y[i],z=grain.z[i],seed=seed,
        vx=vx,vy=vy,vz=vz,closingSpeed=closingSpeed,
        eyeX=ex,eyeY=ey,eyeZ=ez,
        horizontalDistance=horizontalDistance,verticalDistance=abs(dy),
        distance=dist,baseSize=base,distanceScale=distanceScale,
        displayLength=base*distanceScale*cardScale,
        alpha=grain.a[i] or 0,settled=grain.leafSettled[i]==true,
        spin=grain.spin[i] or 0,
        wallT=tonumber(grain.leafWallT[i]) or 0,
        npcT=tonumber(grain.leafNpcT[i]) or 0,
      }
      if n>=limit then break end
    end
  end
  return out
end

-- On-demand diagnostic for tests/DEBUG. This deliberately performs no work in
-- the normal frame path; callers can verify that live physical rain spans the
-- expected vertical column without confusing mesh submission with visibility.
function WP.rainColumnRange()
  local n = rain.simActive or rain.active or 0
  if n <= 0 then return nil, nil, 0, precipDeckY, precipDeckSpan end
  local lo, hi = 1e30, -1e30
  for i = 1, n do
    local y = rain.y[i]
    if y and y < lo then lo = y end
    if y and y > hi then hi = y end
  end
  if lo == 1e30 then return nil, nil, 0, precipDeckY, precipDeckSpan end
  return lo, hi, n, precipDeckY, precipDeckSpan
end

-- Column telemetry for the other physical precipitation families. Pools are
-- deliberately phase-stratified on activation so a storm appears as a mature
-- vertical column immediately instead of growing downward from a camera-centred
-- ceiling. Therefore the *first pool entry* is not a spawn-height witness.
-- These helpers inspect the complete simulated pool and expose its highest and
-- lowest live particle against the shared cloud-deck metadata.
function WP.snowColumnRange()
  local n=snow.simActive or snow.active or 0
  if n<=0 then return nil,nil,0,snowDeckY or precipDeckY,snowDeckSpan or precipDeckSpan end
  local lo,hi=1e30,-1e30
  for i=1,n do
    local y=snow.y[i]
    if y and y<lo then lo=y end
    if y and y>hi then hi=y end
  end
  if lo==1e30 then return nil,nil,0,snowDeckY or precipDeckY,snowDeckSpan or precipDeckSpan end
  return lo,hi,n,snowDeckY or precipDeckY,snowDeckSpan or precipDeckSpan
end

function WP.grainColumnRange(kind)
  kind=tonumber(kind)
  if not kind or kind<1 or kind>5 then return nil,nil,0,precipDeckY,precipDeckSpan end
  local lo,hi,n=1e30,-1e30,0
  for i=1,(grain.active or 0) do
    if grain.kind[i]==kind then
      local y=grain.y[i]
      if y then
        n=n+1
        if y<lo then lo=y end
        if y>hi then hi=y end
      end
    end
  end
  if n==0 then return nil,nil,0,precipDeckY,precipDeckSpan end
  return lo,hi,n,precipDeckY,precipDeckSpan
end

function WP.spawnStatus()
  local target = grain.target or {}
  return {
    wxId = tostring((V and V.weatherFxId) or ""),
    rain = rain.active or 0,
    snow = snow.active or 0,
    hail = target[1] or 0,
    sand = target[2] or 0,
    debris = target[3] or 0,
    ash = target[4] or 0,
  }
end

-- Runtime submission proof. Counts here are written only by the actual draw
-- functions after mesh upload + love.graphics.draw succeeds. This lets the
-- debug/audit path distinguish "weather requested" from "particles allocated"
-- and from "geometry really submitted".
function WP.drawStatus()
  local target = grain.target or {}
  return {
    rain = { active=rain.active or 0, simulated=rain.simActive or rain.active or 0, procedural=rain.gpuActive or 0, verts=drawnRainVerts or 0, healthy=drawnRainHealthy == true, fieldBottomY=rain.fieldBottomY, coverageMode=(WP._uniformPrecipField==true and 'render-grid' or 'regional'), renderRadius=STREAM_RADIUS },
    snow = { active=snow.active or 0, simulated=snow.simActive or snow.active or 0, procedural=snow.gpuActive or 0, verts=drawnSnowVerts or 0, healthy=drawnSnowHealthy == true, fullVisual=snow.gpuFullVisual==true, physicalNear=snow.physicalNear==true, physicalNearRadius=snow.physicalNearRadius or 0, cpuFallback=(snow.active or 0)>0 and snow.gpuFullVisual~=true },
    hail = { active=target[1] or 0, simulated=grain.simTarget[1] or 0, procedural=grain.gpuTarget[1] or 0, verts=drawnGrainVerts[1] or 0, healthy=drawnGrainHealthy[1] == true, physicalNear=grain.physicalNear[1]==true, physicalNearRadius=grain.physicalNearRadius[1] or 0 },
    sand = { active=target[2] or 0, simulated=grain.simTarget[2] or 0, procedural=grain.gpuTarget[2] or 0, verts=drawnGrainVerts[2] or 0, healthy=drawnGrainHealthy[2] == true },
    debris = { active=target[3] or 0, simulated=grain.simTarget[3] or 0, procedural=grain.gpuTarget[3] or 0, verts=drawnGrainVerts[3] or 0, healthy=drawnGrainHealthy[3] == true },
    ash = { active=target[4] or 0, simulated=grain.simTarget[4] or 0, procedural=grain.gpuTarget[4] or 0, verts=drawnGrainVerts[4] or 0, healthy=drawnGrainHealthy[4] == true },
  }
end

function WP.worldParticleLifeMinimum(kind)
  return WP._worldParticleLifeMin[tostring(kind or ""):lower()] or 0
end

function WP.precipGroundKillMargin()
  return WP._precipGroundKillMargin
end

function WP.worldParticleLifetimeStats(kind)
  kind=tostring(kind or ""):lower()
  local lo,hi,count=nil,nil,0
  local function take(v)
    v=tonumber(v)
    if not v then return end
    count=count+1;lo=(not lo or v<lo) and v or lo;hi=(not hi or v>hi) and v or hi
  end
  if kind=="rain" then
    for i=1,(rain.simActive or rain.active or 0) do take(rain.maxLife[i]) end
  elseif kind=="snow" then
    for i=1,(snow.simActive or snow.active or 0) do take(snow.maxLife[i]) end
  else
    local want=({hail=1,sand=2,debris=3,leaf=3,ash=4})[kind]
    if want then for i=1,(grain.n or 0) do if grain.kind[i]==want then take(grain.maxLife[i]) end end end
  end
  return {count=count,min=lo,max=hi,floor=WP.worldParticleLifeMinimum(kind=="leaf" and "debris" or kind)}
end

function WP.drawingSnow()
  -- Successful 3D path owns snow even when the camera culls every flake. Actual
  -- upload/draw failures still leave this false and restore the 2D safety layer.
  return (snow.active or 0) > 0 and drawnSnowHealthy == true
end

--- Sample independent particle identities (debug HUD / tests).
function WP.sample(limit)
  limit = min(limit or 6, 12)
  local out = {}
  local n = 0
  for i = 1, (rain.simActive or rain.active or 0) do
    if n >= limit then break end
    n = n + 1
    out[n] = string.format(
      "Rain#%d pos=(%.1f,%.1f,%.1f) vel=(%.1f,%.1f,%.1f) life=%.2f/%.2f",
      rain.id[i] or i, rain.x[i], rain.y[i], rain.z[i],
      rain.vx[i], rain.vy[i], rain.vz[i],
      rain.life[i] or 0, rain.maxLife[i] or 0)
  end
  for i = 1, (snow.simActive or snow.active or 0) do
    if n >= limit then break end
    n = n + 1
    out[n] = string.format(
      "Snow#%d pos=(%.1f,%.1f,%.1f) vel=(%.1f,%.1f,%.1f) life=%.2f/%.2f",
      snow.id[i] or i, snow.x[i], snow.y[i], snow.z[i],
      snow.vx[i], snow.vy[i], snow.vz[i],
      snow.life[i] or 0, snow.maxLife[i] or 0)
  end
  for i = 1, (grain.active or 0) do
    if n >= limit then break end
    n = n + 1
    local kn = ({[1]="Hail",[2]="Sand",[3]="Leaf",[4]="Ash",[5]="BlkAsh"})[grain.kind[i] or 2] or "Grain"
    out[n] = string.format(
      "%s#%d pos=(%.1f,%.1f,%.1f) vel=(%.1f,%.1f,%.1f) life=%.2f/%.2f",
      kn, grain.id[i] or i, grain.x[i], grain.y[i], grain.z[i],
      grain.vx[i], grain.vy[i], grain.vz[i],
      grain.life[i] or 0, grain.maxLife[i] or 0)
  end
  return out
end

--- Live tuning hook. The snow numbers live here rather than baked in because
--- none of them can be validated without a human looking at the screen.
function WP.tune(t)
  if type(t) ~= "table" then return false end
  if tonumber(t.radius) then
    -- An explicit radius pins the volume: clear the tracked far plane, or the
    -- next update would immediately recompute over the top of it.
    SNOW_STREAM_RADIUS = max(40, tonumber(t.radius))
    SNOW_DRAW_RADIUS = SNOW_STREAM_RADIUS
    lastFar = nil
  end
  if tonumber(t.drawRadius) then SNOW_DRAW_RADIUS = max(20, tonumber(t.drawRadius)) end
  if tonumber(t.bias) then SNOW_RADIAL_BIAS = max(0.3, tonumber(t.bias)) end
  if tonumber(t.max) then SNOW_MAX = max(64, floor(tonumber(t.max))) end
  if tonumber(t.ceil) then SNOW_CEIL = tonumber(t.ceil) end
  if tonumber(t.ceilSpan) then SNOW_CEIL_SPAN = tonumber(t.ceilSpan) end
  if tonumber(t.perTile) then SNOW_PER_TILE = max(0.05, tonumber(t.perTile)) end
  if tonumber(t.groundTiles) then
    GROUND_EXTRA_TILES = tonumber(t.groundTiles)
    GROUND_DROP = 1.5 + GROUND_EXTRA_TILES * TILE
  end
  if tonumber(t.faceRadius) then
    FACE_R = max(0, tonumber(t.faceRadius))
    FACE_R2 = FACE_R * FACE_R
    -- WP.update shadows this value from UPDATE_CONST to stay below LuaJIT's
    -- upvalue limit. Keep the live tuning/debug surface honest by updating the
    -- grouped constant too; otherwise tune({faceRadius=...}) changed only the
    -- reported tunable while collision continued using the startup radius.
    UPDATE_CONST.FACE_R2=FACE_R2
  end
  return true
end

--- Exposed for the test suite: what the module thinks a WX id means, and the
--- current snow tunables. `fhash` is exported so it has a caller and cannot be
--- mistaken for the dead helper it replaced.
WP.snowyTarget = snowyTarget
WP.hash = fhash
function WP.precipVirtualization()
  local PP=WP._proceduralPrecipModule();local ps=(PP and PP.stats and PP.stats()) or {}
  return {rain={logical=rain.active or 0,simulated=rain.simActive or rain.active or 0,procedural=rain.gpuActive or 0,radius=rain.simRadius or STREAM_RADIUS,fullVisual=rain.gpuFullVisual==true,pool=rain.n or 0,fieldBottomY=rain.fieldBottomY,cpuAnchorX=rain.cpuAnchorX,cpuAnchorZ=rain.cpuAnchorZ,cpuAnchorCell=rain.cpuAnchorCell},grain={logical=grain.target,simulated=grain.simTarget,procedural=grain.gpuTarget,fullVisual=grain.gpuFullVisual,physicalNear=grain.physicalNear,physicalNearRadius=grain.physicalNearRadius,radius=grain.simRadius,visualRadius=grain.visualRadius,pool=grain.n or 0},backend=ps}
end

function WP.snowVirtualization()
  local PS=WP._proceduralSnowModule()
  local ps=(PS and PS.stats and PS.stats()) or {}
  return {logical=snow.active or 0,simulated=snow.simActive or snow.active or 0,procedural=snow.gpuActive or 0,simRadius=snow.simRadius or SNOW_STREAM_RADIUS,fieldRadius=SNOW_STREAM_RADIUS,fullVisual=snow.gpuFullVisual==true,physicalNear=snow.physicalNear==true,physicalNearRadius=snow.physicalNearRadius or 0,pool=snow.n or 0,groundCollision=(snow.gpuFullVisual~=true) or snow.physicalNear==true,cpuFallback=(snow.active or 0)>0 and snow.gpuFullVisual~=true,backend=ps}
end

function WP.snowGroundCollisionEnabled() return true end

function WP.snowTunables()
  return {
    radius = SNOW_STREAM_RADIUS, drawRadius = SNOW_DRAW_RADIUS,
    bias = SNOW_RADIAL_BIAS, max = SNOW_MAX,
    ceil = SNOW_CEIL * WP._cloudHeightScale(), ceilBase = SNOW_CEIL, ceilSpan = SNOW_CEIL_SPAN,
    perTile = SNOW_PER_TILE, groundTiles = GROUND_EXTRA_TILES,
    groundDrop = GROUND_DROP,
    faceRadius = FACE_R,
  }
end

return WP
