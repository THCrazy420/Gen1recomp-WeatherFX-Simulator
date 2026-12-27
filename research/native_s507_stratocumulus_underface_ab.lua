-- Weather FX S499 PRIVATE QA ONLY. Real Gen1Recomp game screenbuffers.
-- NATURAL = no staged weather/family/Director setting; REGIME = deliberately jumped
-- among the existing CloudArchitecture world-regime serials; family decisions
-- still come from the original regime sampler, not manually selected.
local game=assert(os.getenv('POKEPORT_VERSION'))
local only=os.getenv('WFX_AUDIT_ONLY_SERIAL')
local function wait(n) for _=1,n do coroutine.yield() end end
local function log(...) print('S507_UNDERFACE_NATIVE',game,...) end
local function snap(name)
 local done=false;local filename=game..'_S507_UNDERFACE_'..name..'.png'
 love.graphics.captureScreenshot(function(img)
  local ok,err=pcall(function() img:encode('png',filename) end)
  log('CAPTURE',filename,ok,tostring(err or ''),img:getWidth(),img:getHeight())
  done=ok
 end)
 for i=1,85 do if done then return true end coroutine.yield() end
 log('CAPTURE_TIMEOUT',filename);return false
end
local function opt(Settings,k,v)
 Settings._runtimeValues=Settings._runtimeValues or {};Settings._runtimeValues[k]=v
 if Settings._frameStamps then Settings._frameStamps[k]=nil end
end
local function fmt(n) return string.format('%.3f',tonumber(n) or 0) end
local views={
 {'NORTH_HORIZON',0,-.24,13}, {'EAST_UP',1.5707963,-.52,13},
 {'SOUTH_HORIZON',3.1415927,-.25,13}, {'WEST_UP',4.712389,-.47,13},
 {'LOW_ZENITH',0,-1.05,7}, {'HIGH_LOOKDOWN',.86,.22,690},
}
return function(G)
 io.stdout:setvbuf('no');log('BEGIN')
 love.window.setMode(640,480,{resizable=false,vsync=0});wait(5)
 local Save=require(game=='yellow' and 'src.core.SaveData' or 'src.core.gen2.Save')
 local saved,rec=Save.load(game);assert(saved,'original copied FLY save unavailable')
 if game=='yellow' then assert(G:restoreSave(saved,rec,{freshBoot=true,continued=true})~=false)
 else G:continueGame(saved) end
 wait(8)
 local top=G.stack and G.stack:top();local Q=require('src.ui.QuarantineReport')
 if top and (getmetatable(top)==Q or top.screenId=='QuarantineReport' or (top.lines and top.report)) then G.stack:pop() end
 local Palette=require('src.render.PaletteFX');Palette.setMode('redpp');assert(Palette.mode=='redpp')
 local WX=assert(G.mods.exports.weather_fx.lib)
 local BA=assert(G.mods.exports[game=='yellow' and 'BATTLE_ART_VOXEL_FORK' or 'BATTLE_ART_VOXEL_GEN2'].lib)
 local Arch=assert(WX.require('CloudArchitecture'))
 local Co=assert(WX.require('CloudCohortPlan490'))
 local Cin=assert(WX.require('DramalessAtmos')._cin)
 local Settings=assert(WX.require('Settings'))
 local Cfg=assert(WX.require('Config'))
 local Clock=assert(WX.require('TimeOfDay'))
 local Weather=assert(WX.require('WeatherState'))
 local Director=assert(WX.require('WeatherDirector'))
 local Form=assert(WX.require('CloudFormationSystem413'))
 local FP=assert(BA.require('FirstPerson'))
 local D=assert(BA.require('DayNight'))
 local RD=assert(BA.require('RenderDistance'))
 local VS=assert(BA.require('VoxelState'))
 local VX=assert(BA.require('Voxel3D'))
 local Pipes=require('src.render.Pipelines')
 Cfg.get().fronts.enabled=false;opt(Settings,'fronts','off');opt(Settings,'clouds','off')
 D.setting:setIndex(2,G);Clock.pin='DAY';Clock.hour=13
 RD.setting:setIndex(1,G);Pipes.setLevel('voxel',6)
 FP.yaw=game=='yellow' and math.pi or -math.pi*.5;FP.lastYaw=FP.yaw
 FP.pitch=-.34;FP.lastPitch=FP.pitch
 local warm=false
 for i=1,300 do
  if VS.ready and FP.engaged() and (FP.blend or 0)>=.98 then warm=true;break end
  coroutine.yield()
 end
 log('TERRAIN_READY',warm,'blend',fmt(FP.blend),'palette',Palette.mode)
 if not warm then snap('ERROR_TERRAIN_NOT_READY');love.event.quit();return end
 Cfg.get().fronts.enabled=true;Cfg.get().legendary.enabled=false
 Cfg.get().force=nil
 for k,v in pairs({weatherStyle='front3d',fronts='on',clouds='on',cloudDensity='veryhigh',
     quality='potato',textureDetail='minimum',cloudSculptPreview='on',cloudSkyPreview='on',
     cloudWeatherColorPreview='on',cloudDefinitionPreview='relight',cloudFamilyPreview='director',
     allCloudVolumesResearch='on',allCloudRaySamplesResearch='12',frontCloudRaySamples='12'}) do opt(Settings,k,v) end
 Weather.set('CLEAR',true) -- no precipitation front at the player; Director keeps active world authority
 Cin._S137AllCloudVolumesManualTrial=true
 Cin._S413CloudSystemTrial=true
 Cin._S496ActiveUniformGuardTrial=os.getenv('WFX_GUARD')=='on'
 Cin._S503CohortPhysicalCoverageTrial=true
 Cin._S504CohortLocalWorldRegionsTrial=true
 Cin._S505SpecializedMemberUniformTrial=os.getenv('WFX_S505_MEMBER_GUARD')=='on'
 log('S505_GUARD_STATE',Cin._S505SpecializedMemberUniformTrial)
 log('S504_OPTS','regionPartition',Cin._S504CohortLocalWorldRegionsTrial,'sourceCoverage',Cin._S503CohortPhysicalCoverageTrial,'shaderGuard',Cin._S496ActiveUniformGuardTrial)
 Cin._S493HomogeneousFamilyShaderTrial=true
 Cin._S494TwoFamilyShaderTrial=true
 Cin._S495ThreeModeTwoFamilyTrial=true
 Cin._S252HalfResReconstructionManualTrial=true
 Cin._S252ReconstructionScaleManual=.5
 Cin._S498ThreeFamilyMorphologyTrial=true
 Cin._S499RegionalVolumeTrial=true
 Form._S497IndependentGenusVariationTrial=true
 Arch._S489NaturalCirrostratusRegimeTrial=true
 Arch._S490MixedAmbientCohortsTrial=true
 Arch.reset();wait(36)
 log('DIRECTOR_ENABLED',Director.active(),'selectedCloudType',Settings.cloudType(),'fronts',Cfg.get().fronts.enabled)
 local function inspect(tag)
  local state=Arch.peek() or {};local regs=Cin._stratiformVolumeCombined or {}
  local kinds={};local n=0;local ids={};local distances={}
  local eye=VX.eye or {0,0,0}
  for _,r in ipairs(regs) do
   if (r.n or 0)>0 then
    n=n+1;local k=tostring(r.family or 'nil');kinds[k]=(kinds[k] or 0)+1
    for _,c in ipairs(r.members or {}) do
     local id=tostring(c.id or c.cloudID or ((c.ix or 0)..':'..(c.iz or 0)..':'..(c.genomeFormationSeed or 0)))
     ids[id]=true
     if c.cx and c.cy and c.cz then distances[#distances+1]=math.sqrt((c.cx-eye[1])^2+(c.cy-eye[2])^2+(c.cz-eye[3])^2) end
    end
   end
  end
  local klist={};for k,v in pairs(kinds) do klist[#klist+1]=k..':'..v end;table.sort(klist)
  local count=0;for _ in pairs(ids) do count=count+1 end
  local minD,maxD=math.huge,0;for _,d in ipairs(distances)do minD=math.min(minD,d);maxD=math.max(maxD,d)end
  local s504RegionN=0;for _,rr in ipairs(regs) do if rr._S504CohortLocalWorldRegion then s504RegionN=s504RegionN+1 end end
  log('S504_REGION_CENSUS',tag,'actualWorldCohortRegions',s504RegionN)
  log('WORLD_CENSUS',tag,'serial',state._ambientSerial,'natural',state._naturalAmbientFamily,
    'family',state._ambientFamily,'target',fmt(state._ambientTarget),'actual',fmt(state._ambientCoverage),
    'cohorts',state._s490Plan and state._s490Plan.count or -1,'regions',n,
    'unique_region_members',count,'family_region_counts',table.concat(klist,','),
    'owner_center_distance_minmax',fmt(minD),fmt(maxD),'director_active',Director.active())
 end
 local function camera(tag)
  for _,v in ipairs(views) do
   local name=tag..'_'..v[1]
   FP.EYE_HEIGHT=v[4];FP.yaw=v[2];FP.pitch=v[3];FP.lastYaw=v[2];FP.lastPitch=v[3]
   wait(4)
   inspect(name)
   log('VIEW',name,'yaw',fmt(FP.yaw),'pitch',fmt(FP.pitch),'eyeY',fmt(VX.eye and VX.eye[2]),
     'renderRegions',#(Cin._stratiformVolumeCombined or {}),'volumeEnabled',Cin._S137AllCloudVolumesManualTrial,
     'palette',Palette.mode)
   snap(name)
  end
 end
 local ss=assert(Arch.peek())
 inspect('NATURAL_BEFORE_QA_STAGING')
 local serial=tonumber(os.getenv('WFX_QA_SERIAL')) or 2
 local humid=.68;local wind=.50
 local probe=Arch._S489AmbientRegimeProbe(serial,humid,wind)
 local candidate=Co.plan(serial,probe.family,probe.coverage,humid,wind)
 log('QA_AUTHORED_PLAN','serial',serial,'primary',probe.family,'coverage',fmt(probe.coverage),
     'planned_cohorts',candidate.count,'staged',true,'not_natural_elapsed',true)
 for i,l in ipairs(candidate.layers or {}) do log('QA_AUTHORED_LAYER',i,l.role,l.family,fmt(l.partialCoverage)) end
 assert(candidate.count>=1,'not a multiple-family source plan')
 ss._ambientSerial=serial;ss._ambientAge=0;ss._ambientDuration=1000000
 ss._ambientCoverage=probe.coverage;ss._ambientTarget=probe.coverage
 ss._ambientFamily=probe.family;ss._naturalAmbientFamily=probe.family;ss._ambientFamilyU=1
 ss._ambientHumidity=humid;ss._ambientWind=wind
 ss._morph={};ss._morph[probe.family]=1;ss._ambientMorphFrom=ss._morph
 ss._s490PlanKey=nil;ss._s490Actual={}
 -- Accelerate ORIGINAL CloudArchitecture source evolution without moving
 -- cloud IDs/camera or painting pixels; 900 * .25 = 225 simulated seconds.
 for i=1,900 do
   ss._ambientHumidity=humid;ss._ambientWind=wind
   Arch.update(.25)
 end
 for role,rt in pairs(ss._s490Actual or {}) do
  log('QA_PHYSICAL_LAYER',role,rt.family or 'nil',fmt(rt.coverage),
      'source_evolution_seconds',225,'not_natural_elapsed',true)
 end
 wait(9)
 inspect('QA_SOURCE_SETTLED_BEFORE_VIEWS')

 -- S506 native QA: no change to mod sources or world ownership. Original
 -- shared GLSL stages are exposed one at a time at the SAME camera pose.
 local regs=Cin._stratiformVolumeCombined or {}
 local eye=VX.eye or {0,0,0}
 log('S506_EYE',fmt(eye[1]),fmt(eye[2]),fmt(eye[3]))
 for i,reg in ipairs(regs) do
   log('S506_REGION',i,tostring(reg.family),tostring(reg.mode),tostring(reg.key),
     'n',tostring(reg.n),'center',fmt(reg.cx),fmt(reg.cy),fmt(reg.cz),
     'bbox',fmt(reg.minX),fmt(reg.maxX),fmt(reg.minY),fmt(reg.maxY),fmt(reg.minZ),fmt(reg.maxZ),
     'half',fmt(reg.halfX),fmt(reg.halfZ),'cover',fmt(reg.coverage),
     'visibility',fmt(reg.visibility),'optical',fmt(reg.optical))
 end
 FP.EYE_HEIGHT=13;FP.yaw=0;FP.lastYaw=0;FP.pitch=-.32;FP.lastPitch=-.32
 wait(4)
 -- S507 native compare: SAME two-world-family existing Director population.
 -- The original positions/world IDs are NEVER modified by this toggle.
 Cin._S228AllCloudSunShadingManualTrial=false
 Cin._S258ScAcOpticalCouplingManualTrial=0
 Cin._S506StratocumulusPhysicalPathTrial=true
 local stages={
   {'NORTH_S506_PARENT',0,0,-.32,13},
   {'NORTH_S507_GENTLE',1,0,-.32,13},
   {'NORTH_S507_STRONG',2,0,-.32,13},
   {'NORTH_S507_RESTORED',0,0,-.32,13},
   {'EAST_S507_STRONG',2,1.5707963,-.53,13},
   {'ZENITH_S507_STRONG',2,0,-1.03,9},
 }
 local hadSc=false;local hadCs=false
 for _,reg in ipairs(regs) do
   if reg.family=='stratocumulus' and reg.n>0 then hadSc=true end
   if reg.family=='cirrostratus' and reg.n>0 then hadCs=true end
 end
 assert(hadSc and hadCs,'not a two-family source population')
 for pass,spec in ipairs(stages) do
   local label,trial,yaw,pitch,eyeY=unpack(spec)
   Cin._S507ScUnderfaceReliefTrial=trial
   FP.EYE_HEIGHT=eyeY; FP.yaw=yaw;FP.lastYaw=yaw
   FP.pitch=pitch;FP.lastPitch=pitch
   wait(5)
   for _,reg in ipairs(regs) do
     local originals={}
     for _,member in ipairs(reg.members or {}) do
       originals[#originals+1]=tostring(member.id or member.cloudID or member.cx)..':'..tostring(member.cz)
     end
     local snapshot={cx=reg.cx,cy=reg.cy,cz=reg.cz,coverage=reg.coverage,
       optical=reg.optical,visibility=reg.visibility,n=reg.n,
       ownerIds=table.concat(originals,'|')}
     local mode=reg.family=='stratocumulus' and 5 or (reg.family=='cirrostratus' and 3 or reg.mode)
     local selected=Cin._S507ScUnderfaceMode(reg,false,mode,true)
     local expected=(reg.family=='stratocumulus') and trial or 0
     log('S507_NATIVE_SELECTOR',label,reg.family,'trial',trial,'selected',selected,
       'n',reg.n,'coverage',fmt(reg.coverage),'cy',fmt(reg.cy))
     assert(selected==expected,'incorrect Sc-only boundary selector')
     local now={}
     for _,member in ipairs(reg.members or {}) do
       now[#now+1]=tostring(member.id or member.cloudID or member.cx)..':'..tostring(member.cz)
     end
     assert(reg.cx==snapshot.cx and reg.cy==snapshot.cy and reg.cz==snapshot.cz and
       reg.coverage==snapshot.coverage and reg.optical==snapshot.optical and
       reg.visibility==snapshot.visibility and reg.n==snapshot.n and
       table.concat(now,'|')==snapshot.ownerIds,'S507 altered source owner within same frame')
   end
   inspect(label)
   local stats=Cin._s496UniformStats or {}
   log('S507_NATIVE_PASS',pass,label,'physical',Cin._S506StratocumulusPhysicalPathTrial,
     'underface',Cin._S507ScUnderfaceReliefTrial,'shaderSendFailures',stats.realSendFailures or 0,
     'palette',Palette.mode,'yaw',fmt(FP.yaw),'pitch',fmt(FP.pitch))
   assert(snap(label),'missing original native screenshot')
 end
 Cin._S507ScUnderfaceReliefTrial=0
 Cin._S506StratocumulusPhysicalPathTrial=false
 local stats=Cin._s496UniformStats or {}
 log('S507_END_RESTORED','trial',Cin._S507ScUnderfaceReliefTrial,'physical',
   Cin._S506StratocumulusPhysicalPathTrial,'sendFailures',stats.realSendFailures or 0)
 log('END_STAGED_QA_NOT_NATURAL');love.event.quit(0)
end
