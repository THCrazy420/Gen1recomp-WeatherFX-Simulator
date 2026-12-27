-- Weather FX S527 PRIVATE: original Sc member source stage-of-loss native comparison.
-- NATURAL = no staged weather/family/Director setting; REGIME = deliberately jumped
-- among the existing CloudArchitecture world-regime serials; family decisions
-- still come from the original regime sampler, not manually selected.
local game=assert(os.getenv('POKEPORT_VERSION'))
local only=os.getenv('WFX_AUDIT_ONLY_SERIAL')
local compileMode=tonumber(os.getenv('WFX_S517_COMPILER_MODE')) or 1
local function wait(n) for _=1,n do coroutine.yield() end end
local function log(...) print('S527_STAGE_LOSS_NATIVE',game,...) end
local function snap(name)
 local done=false;local filename=game..'_S527_STAGE_'..name..'.png'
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
 io.stdout:setvbuf('no');log('BEGIN_PRIVATE_S527_SOURCE_STAGE_LOSS')
 love.window.setMode(640,480,{resizable=false,vsync=0});wait(5)
 local Save=require(game=='yellow' and 'src.core.SaveData' or 'src.core.gen2.Save')
 local SaveData=require('src.core.SaveData')
 log('SAVEPATH',love.filesystem.getSaveDirectory(),SaveData.saveFilename(game),'cart',tostring(SaveData.getCart and SaveData.getCart()))
 local saved,rec=Save.load(game);assert(saved,'original copied FLY save unavailable')
 if game=='yellow' then assert(G:restoreSave(saved,rec,{freshBoot=true,continued=true})~=false)
 else G:continueGame(saved) end
 wait(8)
 local top=G.stack and G.stack:top();local Q=require('src.ui.QuarantineReport')
 if top and (getmetatable(top)==Q or top.screenId=='QuarantineReport' or (top.lines and top.report)) then G.stack:pop() end
 local Palette=require('src.render.PaletteFX');Palette.setMode('redpp');assert(Palette.mode=='redpp')
 local WX=assert(G.mods.exports.weather_fx.lib)
 local AtlasS518=assert(WX.require('ScSourceAtlasS516'))
 AtlasS518._S518BoundedTextureReuseTrial=1
 log('S519_BOUNDED_GPU_REUSE_TRIAL','enabled',AtlasS518._S518BoundedTextureReuseTrial)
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
     allCloudVolumesResearch='on',allCloudRaySamplesResearch=os.getenv('WFX_S510_RAYS') or '12',frontCloudRaySamples='12'}) do opt(Settings,k,v) end
 Weather.set('CLEAR',true) -- no precipitation front at the player; Director keeps active world authority
 Cin._S137AllCloudVolumesManualTrial=true
 Cin._S517ShaderIsolationMode=compileMode
 assert(compileMode==1 or compileMode==2,'S517 compileMode must be 1 or 2')
 log('SELECTED_COMPILE_MODE',compileMode,compileMode==1 and 'S515-exact' or 'S516-original')
 Cin._S413CloudSystemTrial=true
 Cin._S496ActiveUniformGuardTrial=os.getenv('WFX_GUARD')=='on'
 Cin._S503CohortPhysicalCoverageTrial=true
 Cin._S504CohortLocalWorldRegionsTrial=true
 Cin._S505SpecializedMemberUniformTrial=os.getenv('WFX_S505_MEMBER_GUARD')=='on'
 log('S505_GUARD_STATE',Cin._S505SpecializedMemberUniformTrial)
 log('S504_OPTS','regionPartition',Cin._S504CohortLocalWorldRegionsTrial,'sourceCoverage',Cin._S503CohortPhysicalCoverageTrial,'shaderGuard',Cin._S496ActiveUniformGuardTrial)
 Cin._S493HomogeneousFamilyShaderTrial=true
 Cin._S494TwoFamilyShaderTrial=false
 Cin._S495ThreeModeTwoFamilyTrial=false
 Cin._S252HalfResReconstructionManualTrial=true
 Cin._S252ReconstructionScaleManual=.5
 Cin._S498ThreeFamilyMorphologyTrial=true
 Cin._S499RegionalVolumeTrial=true
 Form._S497IndependentGenusVariationTrial=true
 Arch._S489NaturalCirrostratusRegimeTrial=true
 Arch._S490MixedAmbientCohortsTrial=false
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

 -- S517 shader compile isolation: A/B source identical cloud owners. Original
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
 -- S527 native compare: SAME two-world-family existing Director population.
 -- The original positions/world IDs are NEVER modified by this toggle.
 Cin._S228AllCloudSunShadingManualTrial=false
 Cin._S258ScAcOpticalCouplingManualTrial=0
 Cin._S506StratocumulusPhysicalPathTrial=true
 -- PRIVATE READ-ONLY QA: S519 source unchanged; same source owners,
 -- S508 physical AABB support toggled under the same source atlas.
 -- 0 = historical S519 clipped box; 1 = conservative; 2 = strong.
 local stages={
  -- 1 source member max; 2 after S519; 3 after S509; 4 after S243.
  -- 0 baseline/restore. Use stable original world members at fixed views.
  {'N_BASELINE',true,2,2,0,-.32,13,12,2,1,0,0},
  {'N_BEFORE',true,2,2,0,-.32,13,12,2,1,2,1},
  {'N_ENVELOPE',true,2,2,0,-.32,13,12,2,1,2,2},
  {'N_BASE',true,2,2,0,-.32,13,12,2,1,2,3},
  {'N_FINISH',true,2,2,0,-.32,13,12,2,1,2,4},
  {'E_BEFORE',true,2,2,1.5707963,-.52,13,12,2,1,2,1},
  {'E_ENVELOPE',true,2,2,1.5707963,-.52,13,12,2,1,2,2},
  {'E_BASE',true,2,2,1.5707963,-.52,13,12,2,1,2,3},
  {'E_FINISH',true,2,2,1.5707963,-.52,13,12,2,1,2,4},
  {'S_BEFORE',true,2,2,3.1415927,-.29,13,12,2,1,2,1},
  {'S_ENVELOPE',true,2,2,3.1415927,-.29,13,12,2,1,2,2},
  {'S_BASE',true,2,2,3.1415927,-.29,13,12,2,1,2,3},
  {'S_FINISH',true,2,2,3.1415927,-.29,13,12,2,1,2,4},
  {'W_BEFORE',true,2,2,4.712389,-.46,13,12,2,1,2,1},
  {'W_ENVELOPE',true,2,2,4.712389,-.46,13,12,2,1,2,2},
  {'W_BASE',true,2,2,4.712389,-.46,13,12,2,1,2,3},
  {'W_FINISH',true,2,2,4.712389,-.46,13,12,2,1,2,4},
  {'N_RESTORE',true,2,2,0,-.32,13,12,2,1,0,0},
  {'UP_FINISH',true,2,2,0,-1.03,7,12,2,1,2,4},
 }

 local initialOwnerCount=0
 for _,reg in ipairs(regs) do if reg.family=='stratocumulus' then initialOwnerCount=initialOwnerCount+reg.n end end
 assert(initialOwnerCount>=4,'valid original source members absent')
 Cin._S514ScFineMemberTrial=0
 Cin._S515ScMemberShapeTrial=0
 Cin._S511ScWorldRollTrial=0
 Cin._S510ScTrueEnvelopeTrial=0
 Cin._S510ScCausalRayProbe=0
 Cin._S509ScOccupiedBaseTrial=0
 -- S509 sender is also vetoed when the S516 member atlas is active,
 -- so stage 3 is an intentional no-change control against stage 2.
 Cin._S243FamilyFinishManualTrial=2 -- QA only: exercise the real family finish.
 log('S527_STAGE_CONTROL','S509-sender-vetoed-by-atlas','S243-family-finish',Cin._S243FamilyFinishManualTrial)
 Cin._S507ScUnderfaceReliefTrial=0
 Cin._S508ScSourceDepthTrial=0
 local hitRegionMode=false;local budgetVeto=false
 for pass,spec in ipairs(stages) do
   local label,trial,atlasMode,s519Mode,yaw,pitch,eyeY,rays,depthMode,s520Trial,s524Trial,s527Probe=unpack(spec)
   local memberMode=atlasMode>0 and 0 or 2
   Cin._S512ScSourceWorldRegionsTrial=trial
   Cin._S514ScFineMemberTrial=0
   Cin._S515ScMemberShapeTrial=memberMode
   Cin._S516ScSourceAtlasTrial=atlasMode
   Cin._S519ScMemberVolumeTrial=s519Mode
   Cin._S508ScSourceDepthTrial=depthMode
   Cin._S520ScFixedDensityFrameTrial=s520Trial
   Cin._S521ScBelowBoxProbeTrial=0
   Cin._S522ScSourceSupportTrial=0
   Cin._S523ScMemberCoreTrial=0
   Cin._S524ScMember3DTrial=s524Trial
   Cin._S525ScOpticalAttributionTrial=0
   Cin._S526ScFinalAlphaProbeTrial=0
   Cin._S527ScStageLossProbeTrial=s527Probe
   assert(Cin._S525ScOpticalAttributionTrial==0,'S525 upper-bound mode excluded')
   Cin._S236AllCloudRayStepsManual=rays
   FP.EYE_HEIGHT=eyeY;FP.yaw=yaw;FP.lastYaw=yaw
   FP.pitch=pitch;FP.lastPitch=pitch
   wait(14)
   local nextRegions=Cin._stratiformVolumeCombined or {}
   local scRegions=0;local scMembers=0;local s512Enabled=0
   local keys={}
   for _,reg in ipairs(nextRegions) do
     if reg.family=='stratocumulus' then
       scRegions=scRegions+1;scMembers=scMembers+(reg.n or 0)
       if reg._S512ScSourceWorldRegion then s512Enabled=s512Enabled+1 end
       if reg.key then assert(not keys[reg.key],'duplicate region key');keys[reg.key]=true end
     end
   end
   assert(scMembers>=initialOwnerCount-14 and scMembers<=initialOwnerCount+14,'unexpected source population discontinuity')
   log('OWNER_DRIFT',label,'sourceMemberCount',scMembers,'baseline',initialOwnerCount,'naturalLifecycle',true)
   -- The exact source-owned world region and the same conservative 3D
   -- box function used by the renderer are logged for each native frame.
   local boxConfirmed=0
   for i,reg in ipairs(nextRegions) do
     if reg.family=='stratocumulus' and reg.mode==5 and reg.front~=true then
       local cy=tonumber(reg.cy) or 0
       local span=(tonumber(reg.maxY) or 0)-(tonumber(reg.minY) or 0)
       local parentHy=math.max(24,math.min(76,math.max(8,span*.56)))
       local expanded,accepted=Cin._S508ScSourceDepthBounds(reg,false,5,true,parentHy)
       log('ACTUAL_SC_AABB',label,'key',tostring(reg.key),'centerY',fmt(cy),
         'sourceMinY',fmt(reg.minY),'sourceMaxY',fmt(reg.maxY),
         'parentHy',fmt(parentHy),'depthTrial',depthMode,
         'trialHy',fmt(expanded),'lowerBound',fmt(cy-expanded),
         'upperBound',fmt(cy+expanded),'applied',tostring(accepted),
         'members',tonumber(reg.n) or -1)
       -- Renderer-local confirmation: actual shader draws are using the same
       -- original physical Y dimension for OFF and ON expanded bounds.
       local phys=tonumber(reg._S520ScPhysicalHalfY) or 0
       if s520Trial==1 then
         assert(phys>0 and math.abs(phys-parentHy)<.001 and expanded>phys,
           'S521 native preserved-density frame not reached')
       else
         assert(phys==0,'S520 shader frame leaked into OFF trial')
       end
       log('S520_PHYSICAL_FRAME',label,'original',fmt(parentHy),
         'rayBoxHalfY',fmt(expanded),'activeShaderHalfY',fmt(phys),
         'sourceMemberCount',tonumber(reg.n) or -1)
       if accepted then boxConfirmed=boxConfirmed+1 end
     end
   end
   log('SC_DEPTH_BOX_COUNT',label,'depthMode',depthMode,'appliedRegions',boxConfirmed)
   local plan=Cin._S512ScRegionPreflight
   if trial and plan and not plan.accepted then budgetVeto=true end
   if trial and s512Enabled>=2 then hitRegionMode=true end
   if not trial then assert(scRegions==1 and s512Enabled==0,'S512 OFF must equal original one-deck render') end
   if trial and plan and plan.accepted then
      assert(s512Enabled>=2 and scRegions==s512Enabled,'authenticated region grouping not reached')
   end
   local atlas=Cin._S516AtlasReport
   local shape=Cin._S515ShapeFieldReport
   local pre=Cin._S514FineFieldReport
   if atlasMode>0 then log('ATLAS_PREFLIGHT',label,'atlas',type(atlas),atlas and atlas.reason or 'nil',
     'accepted',atlas and tostring(atlas.accepted) or 'nil',
     'members',atlas and tostring(atlas.members) or 'nil',
     'regions',atlas and tostring(atlas.regions) or 'nil',
     'volMode',atlas and tostring(atlas.s519MemberVolumeMode) or 'nil',
     'shape',shape and tostring(shape.accepted) or 'nil','shapeReason',shape and tostring(shape.reason) or 'nil',
     'fine',pre and tostring(pre.accepted) or 'nil',
     's512',plan and tostring(plan.accepted) or 'nil','s512Reason',plan and tostring(plan.reason) or 'nil') end
   if atlasMode>0 then
     assert(atlas and atlas.accepted and atlas.regions==s512Enabled and atlas.grid==33 and
       (atlas.s519MemberVolumeMode or 0)==s519Mode,
       'S517 unexpected atlas branch')
     assert((atlas.s524Member3DMode or 0)==(s524Trial>0 and 1 or 0) and
       (atlas.s523MemberCoreMode or 0)==(s524Trial>0 and 1 or 0),
       'S524 source-member RGB atlas not staged correctly')
    if s524Trial>0 then
      assert(atlas.minimumPeakFraction and atlas.minimumPeakFraction>=.2 and
        atlas.maximumPeakFraction and atlas.maximumPeakFraction<=.8,
        'S524 source member Y centroid outside physical bounds')
      assert(atlas.maximumCore and atlas.maximumCore>.2 and
        atlas.minimumCore and atlas.minimumCore>=0,
        'S524 real original wet member cores absent')
    end
    log('S524_REAL_MEMBER_XYZ','trial',s524Trial,'min',fmt(atlas.minimumCore),'max',fmt(atlas.maximumCore),'peakFrac',fmt(atlas.minimumPeakFraction),fmt(atlas.maximumPeakFraction),'channels',atlas.sampledChannels)
    log('S516_ATLAS_REAL','members',atlas.members,'regions',atlas.regions,'grid',atlas.grid,
       'pitch',fmt(atlas.pitch),'built',atlas.built,'cached',atlas.cached,
       'savedBounded',atlas.savedBounded or 0,'maxTexelDelta8bit',atlas.maxReusedTexelDelta8bit or 0,
       'amplitude',fmt(atlas.amplitude),'mean',fmt(atlas.mean),
       'realLower',fmt(atlas.minimum),fmt(atlas.maximum),
       'realSourceUpper',fmt(atlas.minimumRoof),fmt(atlas.maximumRoof),
       'occupancyMode',s519Mode,'channels',atlas.sampledChannels)
     assert((atlas.maxReusedTexelDelta8bit or 0)<=1,'S518 reused more than one red-channel LSB')
   end
   local field=Cin._S515ShapeFieldReport
   if memberMode>0 then
     assert(field and field.accepted and field.regions==s512Enabled,
       'S515 real member source field not active on every genuine S512 member region')
     log('S515_FIELD','heightAmplitude',fmt(field.amplitude),'knotsWorld',field.knotsWorld,'realMembers',field.members,'activeRegionCount',field.regions,
       'meanHeight',fmt(field.mean),'sourceMean',fmt(field.sourceMean))
   end
   local stats=Cin._s496UniformStats or {}
   assert(Palette.mode=='redpp','both games must use same Advanced GBA redpp')
   assert(stats.realSendFailures==nil or stats.realSendFailures==0,'shader send failure')
   log('NATIVE_PASS',pass,label,'trial',trial,'regions',scRegions,'sourceMembers',scMembers,
    'partitioned',s512Enabled,'memberMode',memberMode,'atlasMode',atlasMode,'s519PhysicalOccupancy',s519Mode,'plan',plan and plan.reason or 'off',
    'budget',rays,'palette',Palette.mode,'depthMode',depthMode,'s520DensitySeparate',s520Trial,'shaderSendFailures',stats.realSendFailures or 0,'s524MemberXYZ',s524Trial,'s527StageLossProbe',s527Probe)
   assert(snap(label),'native screenshot timeout')
 end
 Cin._S514ScFineMemberTrial=0
 Cin._S515ScMemberShapeTrial=0
 Cin._S516ScSourceAtlasTrial=0
 Cin._S519ScMemberVolumeTrial=0
 Cin._S508ScSourceDepthTrial=0
 Cin._S520ScFixedDensityFrameTrial=0
 Cin._S521ScBelowBoxProbeTrial=0
 Cin._S522ScSourceSupportTrial=0
 Cin._S523ScMemberCoreTrial=0
 Cin._S524ScMember3DTrial=0
 Cin._S525ScOpticalAttributionTrial=0
 Cin._S526ScFinalAlphaProbeTrial=0
 Cin._S527ScStageLossProbeTrial=0
 Cin._S243FamilyFinishManualTrial=nil
 Cin._S512ScSourceWorldRegionsTrial=false
 Cin._S236AllCloudRayStepsManual=nil
 Cin._S506StratocumulusPhysicalPathTrial=false
 log('END_PRIVATE_ART_NO_GO_S527','hitRegionMode',hitRegionMode,'budgetVeto',budgetVeto,
    'sourceMembers',initialOwnerCount,'palette',Palette.mode,'stagedSourceSeconds',225,'naturalElapsedSeconds',0)
 love.event.quit(0)
end
