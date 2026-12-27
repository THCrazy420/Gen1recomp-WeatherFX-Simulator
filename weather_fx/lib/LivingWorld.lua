local V = ...

-- LIVING POKEMON WEATHER
--
-- Renderer-neutral authority for ambient life, Pokemon-facing weather
-- personality, and cosmetic actor/surface interaction. It never owns movement,
-- battle stats, encounters, or scripts. Companion mods may consume the same
-- descriptors used by Weather FX's 2D/3D presentation.

local L = {}
local state = {
  enabled=true, ambient=true, actorFX=true,
  fireflies=0, petals=0, coldBreath=0, heatShimmer=0,
  wetPlay=0, snowPlay=0, lightningPulse=0, recovery=0,
  precip=0, storm=0, wind=0, temperature=14, humidity=.45,
  season="SPRING", tod="DAY", outdoors=true, serial=0,time=0,dt=.1,
}
local last = {fireflies=false,petals=false,cold=false,recovery=false}
local lightningAge = 99
local lightningSerial = 0
local previousStorm=0
local recoveryAge=999
local actorState=setmetatable({}, {__mode='k'})

local function clamp(v,a,b)
  v=tonumber(v) or 0
  if v<a then return a elseif v>b then return b end
  return v
end
local function ease(now,target,dt,seconds)
  local f=1-math.exp(-math.max(0,tonumber(dt) or 0)/math.max(.05,seconds or 1))
  return (tonumber(now) or target)+(target-(tonumber(now) or target))*f
end
local function config()
  local ok,C=pcall(V.require,"Config")
  if not ok or not C or type(C.get)~="function" then return {enabled=true,ambient=true,actorFX=true,surfaceTracks=true,actorMaterials=true,speciesPersonality=true,maxActorFX=12,maxSurfaceMarks=192} end
  local ok2,cfg=pcall(C.get); local q=ok2 and cfg and cfg.livingWorld or nil
  if type(q)~="table" then return {enabled=true,ambient=true,actorFX=true,surfaceTracks=true,actorMaterials=true,speciesPersonality=true,maxActorFX=12,maxSurfaceMarks=192} end
  return q
end
local function season()
  local ok,S=pcall(V.require,"Seasons")
  if ok and S and type(S.current)=="function" then local ok2,v=pcall(S.current); if ok2 and v then return tostring(v):upper() end end
  return "SPRING"
end
local function tod()
  local ok,T=pcall(V.require,"TimeOfDay")
  if ok and T then return tostring(T.tod or "DAY"):upper(), tonumber(T.hour) or 13 end
  return "DAY",13
end
local function publish(kind,data)
  local ok,E=pcall(V.require,"EnvironmentalEvents")
  if ok and E and type(E.publish)=="function" then pcall(E.publish,kind,data or {}) end
end
local function edge(name,on,data)
  if last[name]~=on then
    last[name]=on
    publish("living_"..name..(on and "_begin" or "_end"),data)
  end
end

function L.update(dt,climate,surface,scene)
  climate=climate or {}; surface=surface or {}; scene=scene or {}
  dt=math.max(0,math.min(.5,tonumber(dt) or 0))
  local cfg=config(); local enabled=cfg.enabled~=false
  local okSet,Settings=pcall(V.require,"Settings")
  if okSet and Settings and Settings.get then
    local master=Settings.get("livingWorld")
    if master=="off" then enabled=false elseif master=="on" then enabled=true end
  end
  local ambient=enabled and cfg.ambient~=false and (not okSet or not Settings.seasonalAmbienceOn or Settings.seasonalAmbienceOn())
  local actorFX=enabled and cfg.actorFX~=false
  local pokemonFX=actorFX and (not okSet or not Settings.pokemonReactionsOn or Settings.pokemonReactionsOn())
  local npcFX=actorFX and (not okSet or not Settings.npcWeatherReactionsOn or Settings.npcWeatherReactionsOn())
  local s,h=tod(); local seas=season()
  local temp=tonumber(climate.temperature) or 14
  local humid=clamp(climate.humidity,0,1)
  local precip=clamp(climate.precip,0,1)
  local storm=clamp(climate.storm,0,1)
  local wind=clamp(climate.wind,0,1.5)
  local canopy=clamp(climate.canopy,0,1);local water=clamp(climate.water,0,1);local built=clamp(climate.built,0,1)
  local visible=scene.visible==nil or scene.visible=="world" or scene.visible=="overworld"
  local outdoors=visible and not scene.indoors

  local night=(s=="NITE" or h>=19 or h<6) and 1 or 0
  local daylight=(h>=6 and h<19) and 1 or 0
  local fireflyTarget=0
  if ambient and outdoors and seas=="SUMMER" and night>0 and temp>=15 and humid>=.55 and precip<.18 and storm<.22 and wind<.55 then
    -- Fireflies are strongest beside water/vegetation and deliberately weaker
    -- in dense built-up town footprints. This uses the existing horizontal
    -- microclimate fields; it invents no terrain geometry.
    local habitat=clamp(.78+water*.24+canopy*.24-built*.20,.42,1.15)
    fireflyTarget=clamp((temp-13)/12,0,1)*clamp((humid-.48)/.32,0,1)*clamp(1-wind/.65,0,1)*habitat
  end
  local petalTarget=0
  if ambient and outdoors and seas=="SPRING" and daylight>0 and precip<.20 and storm<.18 and wind<.85 then
    local habitat=clamp(.62+canopy*.48-built*.16,.35,1.15)
    petalTarget=clamp(.34+wind*.85,0,1)*clamp(1-precip*4,0,1)*habitat
  end
  -- Cold breath belongs to human NPC presentation only. Reuse the Settings
  -- module already resolved above; do not introduce a second loader/authority.
  local coldBreathOn=not (okSet and Settings and Settings.npcColdBreathOn and Settings.npcColdBreathOn()==false)
  local breathTarget=(actorFX and coldBreathOn and outdoors and temp<=4) and clamp((5-temp)/9,.12,1) or 0
  local shimmerTarget=(ambient and outdoors and temp>=27 and precip<.06 and storm<.08)
    and clamp((temp-26)/12,0,1) or 0

  if previousStorm>.42 and storm<.16 and precip<.16 then recoveryAge=0 end
  previousStorm=storm; recoveryAge=recoveryAge+dt
  local recoveryTarget=(outdoors and recoveryAge<90) and (1-recoveryAge/90) or 0

  state.enabled=enabled; state.ambient=ambient; state.actorFX=actorFX; state.pokemonFX=pokemonFX; state.npcFX=npcFX
  state.fireflies=ease(state.fireflies,fireflyTarget,dt,1.4)
  state.petals=ease(state.petals,petalTarget,dt,1.0)
  state.coldBreath=ease(state.coldBreath,breathTarget,dt,.8)
  state.heatShimmer=ease(state.heatShimmer,shimmerTarget,dt,2.0)
  state.wetPlay=ease(state.wetPlay,math.max(tonumber(surface.puddle) or 0,precip*.45),dt,.8)
  state.snowPlay=ease(state.snowPlay,math.max(tonumber(surface.snow) or 0,(temp<=1 and precip*.35 or 0)),dt,.8)
  state.recovery=ease(state.recovery,recoveryTarget,dt,2.5)
  state.precip,state.storm,state.wind=precip,storm,wind
  state.temperature,state.humidity=temp,humid
  state.season,state.tod,state.hour,state.outdoors=seas,s,h,outdoors
  state.canopy,state.water,state.built=canopy,water,built
  state.dt=dt;state.time=(state.time or 0)+dt

  local okL,Lightning=pcall(V.require,"Lightning")
  local serial=okL and Lightning and tonumber(Lightning.strikeSerial) or 0
  if serial and serial~=lightningSerial then lightningSerial=serial; lightningAge=0 end
  lightningAge=lightningAge+dt
  local pulse=(actorFX and lightningAge<1.1) and (1-lightningAge/1.1) or 0
  state.lightningPulse=ease(state.lightningPulse,pulse,dt,.10)
  state.lightningSerial=lightningSerial; state.lightningAge=lightningAge
  state.serial=(state.serial or 0)+1

  local okT,Trails=pcall(V.require,'SurfaceTrails')
  if okT and Trails and Trails.update and (not okSet or not Settings.surfaceTracksOn or Settings.surfaceTracksOn()) then pcall(Trails.update,dt,(temp<=1 and precip or 0)) end

  local data={season=seas,tod=s,temperature=temp,climate=climate,surface=surface}
  edge("fireflies",state.fireflies>.12,data)
  edge("petals",state.petals>.12,data)
  edge("cold",state.coldBreath>.12,data)
  edge("recovery",state.recovery>.08,data)
  return state
end

function L.peek() return state end
function L.sample()
  local o={}; for k,v in pairs(state) do o[k]=v end
  local ok,T=pcall(V.require,'SurfaceTrails');if ok and T and T.stats then o.surfaceTrails=T.stats() end
  return o
end
function L.maxActorFX()
  local n=tonumber(config().maxActorFX) or 12
  return math.max(0,math.min(32,math.floor(n+.5)))
end

local function speciesOf(entity)
  if type(entity)~="table" then return nil end
  local d=type(entity.def)=="table" and entity.def or nil
  return entity.species or entity.speciesId or entity.pokemonSpecies
    or (d and (d.species or d.speciesId or d.pokemonSpecies))
end
local function normalizeTypes(v)
  local out={}
  if type(v)=="string" then out[1]=v:upper()
  elseif type(v)=="table" then
    for _,q in ipairs(v) do if type(q)=="string" then out[#out+1]=q:upper() end end
  end
  return out
end
local function normalizedName(v)
  local s=tostring(v or ''):upper():gsub('[^A-Z0-9]+','_'):gsub('^_+',''):gsub('_+$','')
  return s
end
local NO_TRACK={GASTLY=true,HAUNTER=true,MAGNEMITE=true,MAGNETON=true,KOFFING=true,WEEZING=true,UNOWN=true,MISDREAVUS=true}
local SLIDE={EKANS=true,ARBOK=true,ONIX=true,DRATINI=true,DRAGONAIR=true,GYARADOS=true,DUNSPARCE=true}
local TALON={PIDGEY=true,PIDGEOTTO=true,PIDGEOT=true,SPEAROW=true,FEAROW=true,FARFETCH_D=true,DODUO=true,DODRIO=true,HOOTHOOT=true,NOCTOWL=true,MURKROW=true,SKARMORY=true,DELIBIRD=true}
local HOOF={PONYTA=true,RAPIDASH=true,TAUROS=true,STANTLER=true,MILTANK=true}
local TINY={CATERPIE=true,METAPOD=true,WEEDLE=true,KAKUNA=true,PARAS=true,VENONAT=true,DIGLETT=true,DITTO=true,SENTRET=true,SPINARAK=true,LEDYBA=true,SUNKERN=true}
local HEAVY={SNORLAX=true,RHYDON=true,KANGASKHAN=true,LAPRAS=true,BLASTOISE=true,GOLEM=true,MACHAMP=true,TYRANITAR=true,DONPHAN=true,URSARING=true}

local function footprintFor(name,set,def,entity)
  local override=entity and (entity.footprintClass or entity.trackClass) or def and (def.footprintClass or def.trackClass)
  if type(override)=='string' then return {kind=override,size=tonumber(entity.footprintSize or def.footprintSize) or 1,weight=.55,noTrack=override=='none'} end
  if NO_TRACK[name] then return {kind='none',size=.7,weight=.15,noTrack=true} end
  if SLIDE[name] then return {kind='slide',size=1.25,weight=.55} end
  if TALON[name] then return {kind='talon',size=.72,weight=.30} end
  if HOOF[name] then return {kind='hoof',size=1.00,weight=.60} end
  if TINY[name] then return {kind='tiny',size=.48,weight=.12} end
  if HEAVY[name] then return {kind='heavy',size=1.55,weight=.95} end
  local rawWeight=tonumber((entity and entity.weight) or (def and def.weight))
  local weight=rawWeight and clamp(rawWeight/1000,.15,1) or .48
  local size=tonumber((entity and entity.footprintSize) or (def and def.footprintSize)) or (.78+weight*.62)
  if set.FLYING and not set.DRAGON then return {kind='talon',size=size*.82,weight=weight*.65} end
  return {kind='paw',size=size,weight=weight}
end
local function personalityFor(name,set)
  local p={rainJoy=set.WATER and .86 or 0,snowJoy=set.ICE and .88 or 0,lightningInterest=set.ELECTRIC and .88 or 0,
    stormCaution=set.FLYING and .78 or .28,rainDislike=set.FIRE and .72 or 0,fogAffinity=set.GHOST and .80 or 0,shakeDry=.52}
  if name=='PIKACHU' or name=='RAICHU' or name=='PICHU' then p.lightningInterest=1;p.stormCaution=.12 end
  if name=='SQUIRTLE' or name=='WARTORTLE' or name=='BLASTOISE' or name=='TOTODILE' or name=='CROCONAW' or name=='FERALIGATR' or name=='LAPRAS' or name=='VAPOREON' then p.rainJoy=1 end
  if name=='SNORLAX' then p.stormCaution=.06;p.shakeDry=.18 end
  if set.ROCK or set.GROUND then p.stormCaution=p.stormCaution*.65 end
  return p
end

function L.actorProfile(entity)
  local species=speciesOf(entity)
  local d=type(entity)=="table" and type(entity.def)=="table" and entity.def or {}
  local types=normalizeTypes(entity and (entity.types or entity.type) or d.types or d.type)
  local resolved=nil
  if species~=nil then
    -- Engine data is generation-specific, so resolve it at CALL time.
    pcall(function()
      local Game=require("src.core.Game")
      local defs=Game and Game.data and Game.data.pokemon
      resolved=defs and (defs[species] or defs[tostring(species):upper()])
      if #types==0 then types=normalizeTypes(resolved and resolved.types) end
    end)
  end
  local set={}; for i=1,#types do set[types[i]]=true end
  local src=(resolved or d or {})
  local name=normalizedName((entity and (entity.speciesName or entity.name)) or src.name or src.id or species)
  local sprite=tostring(d.sprite or d.id or entity and entity.id or ""):upper()
  local pokemon=species~=nil or d.pokemon==true or entity and entity.isPokemon==true
  local footprint=footprintFor(name,set,src,entity)
  return {
    species=species,speciesName=name,types=types,typeSet=set,isPokemon=pokemon,isHuman=not pokemon,
    fire=set.FIRE==true,electric=set.ELECTRIC==true,water=set.WATER==true,
    ice=set.ICE==true,flying=set.FLYING==true,ghost=set.GHOST==true,
    sprite=sprite,footprint=footprint,personality=personalityFor(name,set),
  }
end

local function modeOf(entity,extra)
  local m=tostring(extra and extra.mode or ''):lower();if m~='' then return m end
  if type(entity)=='table' then
    if entity.surfing==true or entity.isSurfing==true or entity.onWater==true then return 'surf' end
    if entity.biking==true or entity.onBike==true or entity.bicycle==true or entity.ridingBike==true then return 'bike' end
    local v=tostring(entity.vehicle or entity.mount or ''):lower();if v:find('bike',1,true) then return 'bike' end
  end
  return 'walk'
end

-- S704. Ordinary 2D actors are revisited on every clip and map frame.
-- Only cache the untyped human profile on the renderer's weak actor entry.
-- Resolve species and live type tables through the public path every time.
local function flatProfile(e,rec)
  local d=type(e.def)=='table' and e.def or nil
  if speciesOf(e)~=nil or e.isPokemon==true or e.types or e.type
      or (d and (d.pokemon==true or d.types or d.type)) then
    return L.actorProfile(e)
  end
  local name=e.speciesName or e.name or (d and (d.name or d.id))
  local class=e.footprintClass or e.trackClass or (d and (d.footprintClass or d.trackClass))
  local size=e.footprintSize or (d and d.footprintSize)
  local weight=e.weight or (d and d.weight)
  if not rec.profile or rec.name~=name or rec.class~=class or rec.size~=size or rec.weight~=weight then
    rec.profile=L.actorProfile(e)
    rec.name,rec.class,rec.size,rec.weight=name,class,size,weight
  end
  return rec.profile
end

local function effects(entity,extra,flat)
  extra=extra or {}; local cfg=config()
  if cfg.enabled==false or cfg.actorFX==false then return {enabled=false} end
  local p=flat and flatProfile(entity,flat) or L.actorProfile(entity)
  local isPlayer=extra.isPlayer==true
  if p.isPokemon and state.pokemonFX==false then return {enabled=false,kind="pokemon_reactions_off"} end
  if p.isHuman and state.npcFX==false then return {enabled=false,kind="npc_reactions_off"} end
  local movement=clamp(extra.movement,0,2)
  local wet=math.max(state.precip or 0,tonumber(extra.wet) or 0)
  local puddle=tonumber(extra.puddle) or 0
  local snow=tonumber(extra.snow) or (state.snowPlay or 0)
  local mud=tonumber(extra.mud) or 0
  local seek=0
  -- The flat compositor consumes only visible reactions and trail data.
  -- The public behavior API still computes its original shelter hint.
  if not flat then
    local ok,B=pcall(V.require,"EnvironmentBehavior")
    if ok and B and B.npc and p.isHuman and not isPlayer then
      local hint=B.npc({storm=state.storm,precip=state.precip,wind=state.wind,temperature=state.temperature},{ice=extra.ice or 0,mud=mud})
      seek=tonumber(hint and hint.seekShelter) or 0
    end
  end

  local mem=type(entity)=='table' and actorState[entity] or nil
  if type(entity)=='table' and not mem then mem={wetness=0,snowCover=0,lastSerial=-1};actorState[entity]=mem end
  if mem and mem.lastSerial~=state.serial then
    mem.lastSerial=state.serial
    local dt=math.max(.02,tonumber(state.dt) or .1);local exposure=1-clamp(extra.shelter,0,1)
    local wetTarget=clamp(math.max(tonumber(extra.wet) or 0,(state.precip or 0)*exposure),0,1)
    mem.wetness=ease(mem.wetness,wetTarget,dt,wetTarget>(mem.wetness or 0) and 2.2 or (extra.sheltered and 4.5 or 10.0))
    local snowTarget=(state.temperature<=1 and exposure>.1) and clamp(snow*exposure,0,1) or 0
    mem.snowCover=ease(mem.snowCover,snowTarget,dt,snowTarget>(mem.snowCover or 0) and 5.0 or 6.0)
  end
  local actorWet=cfg.actorMaterials==false and wet or (mem and mem.wetness or wet)
  local actorSnow=cfg.actorMaterials==false and snow or (mem and mem.snowCover or snow)
  local personality=cfg.speciesPersonality==false and {rainJoy=p.water and .86 or 0,snowJoy=p.ice and .88 or 0,lightningInterest=p.electric and .88 or 0,stormCaution=p.flying and .78 or .28,rainDislike=p.fire and .72 or 0,shakeDry=.5} or p.personality
  local shakeDry=clamp((actorWet-.28)*movement*(1-(state.precip or 0))*personality.shakeDry*2.2,0,1)
  local breath=(p.isHuman and not isPlayer) and (state.coldBreath or 0) or 0
  local steam=p.fire and clamp(math.max(actorWet,wet)*.85,0,1) or 0
  local sparks=p.electric and clamp((state.lightningPulse or 0)*(personality.lightningInterest or 1),0,1) or 0
  local snowEnjoy=p.isPokemon and clamp(snow*(personality.snowJoy or 0),0,1) or 0
  local puddleSplash=clamp(puddle*movement*(.75+(p.footprint.weight or .5)*.45),0,1)
  if flat then
    local fx=flat.visual or {}
    flat.visual=fx
    fx.movementMode=modeOf(entity,extra)
    fx.breath,fx.steam,fx.sparks=breath,steam,sparks
    fx.snowEnjoy,fx.puddleSplash=snowEnjoy,puddleSplash
    fx.footprint,fx.shakeDry=p.footprint,shakeDry
    return fx
  end
  return {
    enabled=true,profile=p,personality=personality,movementMode=modeOf(entity,extra),
    -- Cold breath is a human/NPC presentation only. Pokémon retain their own
    -- species weather reactions and never inherit the generic human breath puff.
    breath=breath,
    steam=steam,
    sparks=sparks,
    rainEnjoy=p.isPokemon and clamp(wet*(personality.rainJoy or 0),0,1) or 0,
    rainDislike=p.isPokemon and clamp(wet*(personality.rainDislike or 0),0,1) or 0,
    snowEnjoy=snowEnjoy,
    fogAffinity=p.isPokemon and clamp((tonumber(extra.fog) or 0)*(personality.fogAffinity or 0),0,1) or 0,
    stormCaution=clamp((state.storm or 0)*(personality.stormCaution or .28)+(state.wind or 0)*.16,0,1),
    puddleSplash=puddleSplash,
    seekShelter=clamp(seek,0,1),
    wet=clamp(wet,0,1),snow=clamp(snow,0,1),mud=clamp(mud,0,1),
    wetness=clamp(actorWet,0,1),snowCover=clamp(actorSnow,0,1),shakeDry=shakeDry,
    footprint=p.footprint,recovery=state.recovery or 0,
  }
end

function L.actorEffects(entity,extra)
  return effects(entity,extra)
end
function L._flatEffects704(entity,extra,record)
  return effects(entity,extra,record)
end

function L.mapKey(map)
  if type(map)=='string' or type(map)=='number' then return tostring(map) end
  if type(map)~='table' then return '' end
  return tostring(map.id or map.mapId or map.name or map.label or map._id or '')
end
function L.surfaceAt(x,z)
  local ok,S=pcall(V.require,'EnvironmentSurface');if ok and S and S.sample then local ok2,q=pcall(S.sample,x,z);if ok2 then return q end end
  return {wet=state.wetPlay or 0,puddle=state.wetPlay or 0,snow=state.snowPlay or 0,mud=0,ice=0,material='soil'}
end
function L.recordSurfaceStep(entity,map,x,y,z,fx,extra)
  local cfg=config();if cfg.surfaceTracks==false then return nil end
  local ok,T=pcall(V.require,'SurfaceTrails');if not ok or not T or not T.record then return nil end
  extra=extra or {};extra.surface=extra.surface or L.surfaceAt(x,z);extra.mode=extra.mode or (fx and fx.movementMode)
  local profile=(fx and fx.footprint) or (fx and fx.profile and fx.profile.footprint) or L.actorProfile(entity).footprint
  return T.record(entity,L.mapKey(map),x,y,z,profile,extra)
end
function L.surfaceMarks(map,out)
  local ok,T=pcall(V.require,'SurfaceTrails');return ok and T and T.marks and T.marks(L.mapKey(map),out or {}) or (out or {})
end

function L.animationRequests(entity,extra,out)
  out=out or {};for i=#out,1,-1 do out[i]=nil end
  local fx=L.actorEffects(entity,extra or {})
  if not fx or fx.enabled==false then return out end
  local function add(name,strength,priority,loop)
    strength=clamp(strength,0,1);if strength<=.08 then return end
    out[#out+1]={name=name,strength=strength,priority=priority or 0,loop=loop==true,source='weather_fx',cosmetic=true}
  end
  local p=fx.profile or {};local personality=fx.personality or {}
  add('shake_dry',fx.shakeDry,90,false)
  if (state.lightningPulse or 0)>.08 then
    if p.electric then add('charge_lightning',(state.lightningPulse or 0)*(personality.lightningInterest or 1),100,false)
    else add('react_lightning',(state.lightningPulse or 0)*(.45+(personality.stormCaution or .28)*.55),95,false) end
  end
  add('brace_wind',math.max((state.wind or 0)-.52,(fx.stormCaution or 0)-.34)*1.55,72,true)
  -- Generic visible breath is human-NPC-only, but cold discomfort is a separate
  -- species/animation reaction. Pokémon must not lose shiver just because they
  -- no longer inherit the human breath-puff renderer. Ice types are naturally
  -- resistant; Fire types keep the older strongly reduced cold response.
  local coldReaction=(state.outdoors and (tonumber(state.temperature) or 14)<=4)
    and clamp((5-(tonumber(state.temperature) or 14))/9,.12,1) or 0
  add('shiver',coldReaction*(p.fire and .20 or p.ice and .12 or 1),64,true)
  add('play_snow',(fx.snowEnjoy or 0)*(.45+math.min(1,(extra and extra.movement) or 0)*.55),58,false)
  add('play_rain',(fx.rainEnjoy or 0)*(.42+math.min(1,(extra and extra.movement) or 0)*.58),56,false)
  add('hurry_shelter',math.max(fx.seekShelter or 0,(fx.stormCaution or 0)*.78),80,true)
  table.sort(out,function(a,b) if a.priority==b.priority then return a.name<b.name end return a.priority>b.priority end)
  return out
end

function L.followerEffects()
  local entity=nil
  local mon=nil
  pcall(function()
    local Game=require("src.core.Game")
    mon=Game and Game.save and Game.save.party and Game.save.party[1] or nil
    if mon then
      entity={species=mon.species,types=mon.types,def={pokemon=true}}
      local defs=Game and Game.data and Game.data.pokemon
      local d=defs and defs[mon.species]
      if d and d.types then entity.types=d.types end
      if d and d.name then entity.speciesName=d.name end
    end
  end)
  local fx=L.actorEffects(entity or {},{})
  fx.species=mon and mon.species or nil
  return fx
end

function L.describe()
  return string.format("living fireflies=%.2f petals=%.2f breath=%.2f lightning=%.2f recovery=%.2f season=%s",
    state.fireflies or 0,state.petals or 0,state.coldBreath or 0,state.lightningPulse or 0,state.recovery or 0,tostring(state.season))
end

return L
