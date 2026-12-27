-- Genuine Gen1Recomp native S414 procedural per-owner 3D source A/B.
-- No fake images, no screen overlays, no runtime synthetic diagnostic volume.
local game=assert(os.getenv('POKEPORT_VERSION'))
local branch='S442_LAYER_CRYSTAL'
local function wait(n) for _=1,n do coroutine.yield() end end
local function capture(label)
 local file=game..'_'..branch..'_real_native_NS_'..label..'.png';local ok=false
 love.graphics.captureScreenshot(function(img)
  img:encode('png',file)
  print('WFX_DIAGNOSTIC_ORIGINAL_NATIVE',file,img:getWidth(),img:getHeight());ok=true
 end)
 for _=1,65 do if ok then return end coroutine.yield() end
 error('native screenshot callback missing: '..file)
end
return function(G)
 io.stdout:setvbuf('no');print('WFX_S438_NATIVE_BEGIN',game,branch)
 wait(4)
 local Save=require(game=='yellow' and 'src.core.SaveData' or 'src.core.gen2.Save')
 local data,record=Save.load(game); assert(data,'missing disposable save')
 if game=='yellow' then assert(G:restoreSave(data,record,{freshBoot=true,continued=true})~=false)
 else G:continueGame(data) end
 wait(4)
 local top=G.stack:top();if top and (top.screenId=='QuarantineReport' or (top.lines and top.report)) then
   G:keypressed('z');wait(3);G:keyreleased('z')
 end
 require('src.render.PaletteFX').setMode('redpp')
 local wx=assert(G.mods.exports.weather_fx.lib)
 local ba=assert(G.mods.exports[game=='yellow' and 'BATTLE_ART_VOXEL_FORK' or 'BATTLE_ART_VOXEL_GEN2'].lib)
 local Cfg=wx.require('Config');local S=wx.require('Settings')
 local Time=wx.require('TimeOfDay');local Day=ba.require('DayNight')
 local Arch=wx.require('CloudArchitecture');local Weather=wx.require('WeatherState')
 local VState=ba.require('VoxelState');local fp=ba.require('FirstPerson')
 local WX=wx.require('DramalessAtmos');local Cin=assert(WX._cin)
 local function opt(k,v)
   S._runtimeValues=S._runtimeValues or {};S._runtimeValues[k]=v
   if S._frameStamps then S._frameStamps[k]=nil end
 end
 Cfg.get().fronts.enabled=false;opt('fronts','off');opt('clouds','off')
 require('src.render.Pipelines').setLevel('voxel',6)
 Day.setting:setIndex(2,G);Time.pin='DAY';Time.hour=12
 if game=='crystal' then assert(pcall(G.world.warpToMapId,G.world,'ROUTE_40',4,24,'down')) end
 local ready=false
 for i=1,400 do
   if fp.engaged() and fp.blend>=.99 and VState.ready then ready=true;break end
   if i%50==0 then print('WFX_TERRAIN_GATE',i,tostring(VState.ready)) end
   coroutine.yield()
 end
 assert(ready,'native voxel terrain not ready')
 fp.yaw=(game=='yellow') and math.pi or -math.pi*.5
 fp.pitch=-.34;fp.lastYaw=fp.yaw;fp.lastPitch=fp.pitch
 wait(3)
 local F=WX._ns.require('FarStormMorphology271')
 local vox=WX._ns.require('Voxel3D');local W=wx.require('WeatherWorldSpace')
 assert(vox and vox.eye and vox.vp)
 local rays=assert(F.rays(vox.vp,{vox.eye[1],vox.eye[2],vox.eye[3]}))
 local dx,dz=0,0
 for i=1,4 do dx=dx+rays[i][1]; dz=dz+rays[i][3] end
 local dl=math.sqrt(dx*dx+dz*dz);assert(dl>.05);dx,dz=dx/dl,dz/dl
 local wx0,wz0=W.toWorld(vox.eye[1],vox.eye[3])
 local cells=wx.require('StormCells').cells();local original=#cells
 assert(Arch.familyFor('STORM',{cloud=.84,precip=.64,storm=.9,humidity=.8,wind=.4},{})=='cumulonimbus')
 local cell={id=340202603,cloudSeed=8,weather='STORM',x=wx0+dx*2100,z=wz0+dz*2100,
  rx=950,rz=1150,age=350,life=1050,maxLife=1600,vx=dx,vz=dz,speed=.8,
  cloudFormationSeconds=50,speedMul=1,sizeClass='broad',phase=1.731,
  targetX=wx0,targetZ=wz0,reachedTarget=false,trajectoryLocked=true,
  source='S412 S411 source-matched 3D light residency',sourceKey='qa:s412:'..game,
  worldOwned=false,frontType='cold',charge=0,flash=0,strikeSerial=0,nextStrike=300}
 cells[#cells+1]=cell
 wx.require('DistantWeather')._S267ExtendedPresentationRange=8500
 wx.require('DistantWeather').update(0,wx0,wz0)
 Cfg.get().fronts.enabled=true;Cfg.get().legendary.enabled=false
 Cfg.get().force='CLEAR';Weather.set('CLEAR',true)
 for k,v in pairs({weatherStyle='front3d',fronts='on',clouds='on',
  cloudDensity='veryhigh',allCloudVolumesResearch='on',quality='medium',
  cloudSculptPreview='on',cloudSkyPreview='on',cloudWeatherColorPreview='on',
  cloudDefinitionPreview='relight',allCloudRaySamplesResearch='12'}) do opt(k,v) end
 Cin._S137AllCloudVolumesManualTrial=true;Cin._S236AllCloudRayStepsManual=12
 Cin._S283GeneralVdbMaterialManualTrial=true
 Cin._S289SourceRecoveryMode=2 -- crucial: legacy S289 overwrote S393 bounds
 Cin._S305Atlas128QualityTrial=false
 Cin._S341StormFamilySourceSeparationTrial=true
 Cin._S387CbConnectedAtlasTrial=true;Cin._S390CbRootedLobesTrial=false
 Cin._S395WideStormAtlasTrial=true; Cin._S397ExactLightTrial=false; Cin._S396CbMatchedLightTrial=false
 Cin._S392StormRelativeVdbFootprintTrial=true
 Cin._S393StormSourceRayBoundsTrial=true
 Cin._S364SourceCbContourTrial=false
 Cin._S368CbOriginalVdbShellTrial=false
 opt('cloudFamilyPreview','director');Arch.reset()
 print('WFX_OWNER',game,'at',cell.x,cell.z,'source recovery MODE 2 S392 ON S393 ON')
 Cin._S397MultiturretCbTrial=true
 Cin._S397DeepValleyTrial=false
 Cin._S397ThreeProngGeometryProof=false
 Cin._S396CbMatchedLightTrial=false
 Cin._S397ExactLightTrial=false
 Cin._S398ExactMatchedLightTrial=false
 local Contract=wx.require('CloudRouteContractS403')
 local passed=0
 for _,family in ipairs(Arch.FAMILIES) do
   local want=Arch.systemForFamily(family)
   assert(Contract.families[family] and Contract.families[family].system==want,
     'S403 taxonomy route drift '..family)
   if want=='ambient' then
     assert(Contract.ambientEligible(family,false,true))
   else
     assert(not Contract.ambientEligible(family,false,true))
   end
   passed=passed+1
 end
 assert(passed==10)
 print('WX_S403_NATIVE_TEN_FAMILY_TAXONOMY_VERIFIED',passed)
 Cin._S403AuditCloudRoutesTrial=true
 Cin._S404CollectDrawReceipts=true
 Cin._S404RenderIntegrityOn=true
 Cin._S322SourceLightTrial=true
 Cin._S400ExactMatchedLightTrial=true
 Cin._S290SourceConditionedTrial=true -- deliberate conflicting producer stress test
 print('WX_S404_QA_DRAW_INSTRUMENTATION_ENABLED',tostring(Cin._S404CollectDrawReceipts),tostring(Cin._S404RenderIntegrityOn))
 Cin._S377NativeCbOwnerModeTrial=true -- simulate prior cross-owner hazard, must be owner-gated

 Cin._S403StrictCloudRoutesTrial=true
 Cin._S404SourcePriorityOn=true
 Cin._S404RenderIntegrityOn=true
 Cin._S404CollectDrawReceipts=true
 Cin._S290SourceConditionedTrial=true -- explicit legacy visual control only
 Cin._S322SourceLightTrial=false -- equal safe two-probe baseline for all 3
 Cin._S400ExactMatchedLightTrial=false
 Cin._S397ExactLightTrial=false
 Cin._S398ExactMatchedLightTrial=false
 Cin._S396CbMatchedLightTrial=false
 Cin._S397SourceOnlyDiagnostic=false -- full gameplay Ns+Cb, not a lab isolate

 -- Native: source is ALWAYS S405b density; only its light path changes.
 Cin._S405NaturalStormTrial=false
 Cin._S405FullerStormTrial=true
 Cin._S400GlaciatedAnvilTrial=false
 Cin._S404SourcePriorityOn=true
 Cin._S401StormSourceFootprintTrial=1
 Cin._S330SourceSkyTransportTrial=true
 Cin._S333SunAzimuthRegistrationTrial=true
 Cin._S335MetricSolarDepthTrial=false
 Cin._S322SourceLightTrial=true


 Cin._S407S405bSourceLightTrial=false
 Cin._S408S405bZenithTrial=false
 Cin._S335MetricSolarDepthTrial=false
 Cin._S337VerticalSunVolumeTrial=false
 Cin._S338AngularSolarTransportTrial=false
 Cin._S339ZenithSkyAccessTrial=false

 -- All opt-in source/light flags disabled before each native QA session.
 Cin._S411ReliefTrial=0;Cin._S411MatchedLightTrial=false
 Cin._S411MatchedZenithTrial=false
 Cin._S409ChannelIsolationMode=1;Cin._S410RainCanopyTrial=0

 local Storm=wx.require('StormCells')
 local R=wx.require('RegionalStormSystems420')
 local D=wx.require('DistantWeather')
 local sourceKey='front:OLIVINE:12' -- chosen deterministic settled regional canopy
 local p=assert(R.profile(sourceKey,0,{rain=1,strike=8}))
 assert(p.settled and not p.legacy,'S420 test must qualify broad stationary canopy')

 -- Keep original source/light/material constant for all four exposures.
 -- S420 world-owned regional canopy is matured in the SAME world pose.
 Storm._S420RegionalStormTrial=true
 cell.sourceKey=sourceKey;cell.worldOwned=true;cell.sourceRegion='OLIVINE'
 cell._s420Regime=p;cell.rx=p.rx;cell.rz=p.rz;cell.speed=p.speed
 cell.life=p.life;cell.maxLife=p.life+900;cell.age=p.life*.55
 cell.sizeClass=p.sizeClass
 cell.x=wx0+dx*7600;cell.z=wz0+dz*7600
 cell.targetX=cell.x;cell.targetZ=cell.z;cell.reachedTarget=true
 local Ns422=wx.require('RegionalNsVolume422')
 assert(Ns422._S436SourceOwnedExteriorNsTrial==false)
 Ns422._S436SourceOwnedExteriorNsTrial=true -- PRIVATE QA only, source-owned original front
 print('WX_S436_EXTERIOR_SOURCE_VISIBILITY_EXPERIMENT_ON')
 local Smooth=wx.require('SmoothSky')
 Cin._S421RegionalOvercastTrial=true  -- SAME S421 storm-grade in baseline + S422
 local HostDisc=assert(wx.require('HostRegionalDisc423'))
 Smooth._S422RegionalNsVolumeTrial=true
 HostDisc._S423HostRegionalDiscTrial=true
 -- Identical original regional owner / source, same camera and weather.
 -- Flip only S424 world-owned Ns-in-S108 ray material between A and B.
 local function case(label,morphTrial,upward,combined,s430Trial,s431Trial,s432Trial)
   fp.pitch=upward and -.64 or -.25;fp.lastPitch=fp.pitch
   Cin._S424PhysicalRegionalNsTrial=true
   Cin._S425RegionalConvectiveCellsTrial=true
   Cin._S426DaughterOpticalTransportTrial=true
   Cin._S427RegionalNsQuadratureTrial=true
   Cin._S429ConvectiveTowerAnvilTrial=morphTrial
   -- Baseline isolated Cb, matched S429 isolated Cb, and combined sky+Ns+Cb.
   Cin._S409ChannelIsolationMode=combined and 0 or 1
   Smooth._S428RegionalSkyRayParityTrial=combined
   Smooth._S430SingleRegionalPresentationTrial=s430Trial
   Cin._S431ConvectiveSupportIntegratorTrial=s431Trial
   Cin._S432ConvectiveLightReliefTrial=s432Trial
   D.update(0,wx0,wz0)
   wait(9)
   local sky=Smooth.status()
   local st=HostDisc.status()
   print('WFX_S429_NATIVE_SOURCE',game,label,'S424',tostring(Cin._S424PhysicalRegionalNsTrial),'S425',tostring(Cin._S425RegionalConvectiveCellsTrial),'S426',tostring(Cin._S426DaughterOpticalTransportTrial),'S427',tostring(Cin._S427RegionalNsQuadratureTrial),'S429',tostring(morphTrial),'S430',tostring(s430Trial),'S431',tostring(s431Trial),'S432',tostring(s432Trial),'isolation',tostring(Cin._S409ChannelIsolationMode),
     'frontOwner',cell.id,cell.cloudSeed,cell.sourceKey,'regional',p.regime or p.name or 'regional',
     'S422skySource',sky.s422Source or 'nil','S423hostStatus',st.reason or 'nil',
     'S422overcast',Cin._S421RegionalOvercastTrial)
   assert(sky.s422Source==sourceKey,'S430 sky owner mismatch')
   assert(sky.s430Single==s430Trial,'S430 source owner lease failed or leaked')
   if s430Trial then assert(sky.s430Source==sourceKey,'S430 suppressed wrong world source') end
   capture(label)
   if s432Trial then
     local src=assert(Cin._residentStratiformVolumeState,'S432 state missing')
     assert(src._s432LoggedSource==sourceKey,'S432 actual physical shader never bound')
     print('WFX_S432_REAL_SOURCE_RELIEF_SHADER_BOUND',src._s432LoggedSource)
   end
   if s431Trial then
     local bound=assert(Cin._residentStratiformVolumeState,'S431 resident field state missing')
     assert(bound._s431LoggedSource==sourceKey,'S431 physical tower+anvil support shader never bound')
     print('WFX_S431_REAL_TOWER_AND_ANVIL_SUPPORT_BOUND',bound._s431LoggedSource)
   end
   if morphTrial then
     local state=assert(Cin._residentStratiformVolumeState,'S427 resident state missing')
     assert(state._s429LoggedSource==sourceKey, 'S429 morphology was never submitted for original Field8 source')
     print('WFX_S429_REAL_CUMULONIMBUS_MORPH_SOURCE_BOUND',state._s429LoggedSource)
   end
   local source=assert(Cin._residentStratiformVolumeState and Cin._residentStratiformVolumeState._s425LoggedSource, 'S425 source was never submitted')
   assert(source==sourceKey,'S425 wrong 3D daughter source')
   print('WFX_S429_REAL_CB_DAUGHTER_SOURCE_BOUND',source)
   print('WFX_S436_NATIVE_CASE_PASS',game,label)
 end
 -- S436 ORIGINAL native game-rendered source-position sequence.
 -- QA stages advance the SAME persistent owned cell down its original wind
 -- direction in several snapshots, NOT normal-speed continuous advection.
 -- Gameplay camera stays on original protected-save map coordinates.
 Cin._S424PhysicalRegionalNsTrial=true
 Cin._S425RegionalConvectiveCellsTrial=true
 Cin._S426DaughterOpticalTransportTrial=true
 Cin._S427RegionalNsQuadratureTrial=true
 Cin._S429ConvectiveTowerAnvilTrial=true
 Cin._S431ConvectiveSupportIntegratorTrial=true
 Cin._S432ConvectiveLightReliefTrial=false
 Cin._S409ChannelIsolationMode=0
 Cin._S151MaterialAblation=0;Cin._S149TraceMode=false;Cin._S128E1Mode=0
 Smooth._S428RegionalSkyRayParityTrial=true
 Smooth._S430SingleRegionalPresentationTrial=true
 Cin._S433StormEdgeAuditMode=0
 local originalEyeHeight=fp.EYE_HEIGHT
 local initialAge=p.life*.55
 local function shot(label,stageDistance,eyeHeight,pitch,natural)
   -- Source and camera held fixed between old-S436 and new-S437 pairs.
   cell.x=wx0+dx*stageDistance;cell.z=wz0+dz*stageDistance
   cell.targetX=cell.x;cell.targetZ=cell.z;cell.reachedTarget=true
   cell.age=initialAge
   fp.EYE_HEIGHT=eyeHeight;fp.pitch=pitch;fp.lastPitch=pitch;fp.lastYaw=fp.yaw
   Ns422._S436SourceOwnedExteriorNsTrial=true
   Cin._S433StormEdgeAuditMode=0
   Cin._S437NaturalAnvilTrial=natural
   D.update(0,wx0,wz0)
   wait(12)
   local sky=Smooth.status()
   local state=assert(Cin._residentStratiformVolumeState,'source state missing')
   assert(sky.s422Source==sourceKey and sky.s430Single,
      'S437 matched exterior world storm missing')
   assert(state._s425LoggedSource==sourceKey,'S437 lost actual S425 Field8')
   if natural then
     assert(state._s437LoggedSource==sourceKey,
       'S437 new actual Field8 geometry never reached real shader')
   end
   print(('WFX_S437_MATCHED_CASE game=%s case=%s sculpt=%s dist=%.1f eyeHeight=%.1f pitch=%.3f owner=%s originalField8=%s'):format(
     game,label,tostring(natural),stageDistance,eyeHeight,pitch,sourceKey,
     tostring(state._s425LoggedSource)))
   capture(label)
 end

  -- S442 source/sky material-layer test plan. REAL NATIVE RUN REQUIRED.
  -- Private diagnostic only, ordinary cloud IDs and weather unchanged.
  Cin._S438TenGenusEvidenceTrial=true
  Cin._S441CloudPresentationAuditTrial=true
  Cin._S442CloudLayerIsolationMode='off'
  Smooth._S442SkyIsolationTrial=false
  Cin._S137AllCloudVolumesManualTrial=true
  Cin._S415AmbientGeneratedVdbTrial=false
  Cin._S439CloudPrewarmTrial=false
  Cin._S418GeneratedVolumePresentationTrial=false
  Cin._S419SourceAnatomyTrial=false
  Cin._S440GeneratedSourceBoundaryTrial=false
  cell.x=wx0+dx*95000;cell.z=wz0+dz*95000
  cell.targetX=cell.x;cell.targetZ=cell.z
  Storm._S420RegionalStormTrial=false
  Smooth._S422RegionalNsVolumeTrial=false
  Cin._S424PhysicalRegionalNsTrial=false
  Cin._S425RegionalConvectiveCellsTrial=false
  opt('cloudFamilyPreview','cirrus');Arch.reset()
  fp.EYE_HEIGHT=originalEyeHeight;fp.pitch=-.34;fp.lastPitch=fp.pitch
  D.update(0,wx0,wz0)
  wait(12)
  capture('S442_PREWARM_LEGACY_NATIVE')
  local gen=wx.require('CloudVolumeGenerator414')
  gen.MAX_OWNERS=4
  Cin._S415AmbientGeneratedVdbTrial=true
  Cin._S439CloudPrewarmTrial=true
  for i=1,72 do coroutine.yield() end
  local stat=gen.stats()
  assert(stat.resident==4,'S442 generated volumes must be resident')
  print('WFX_S442_NATIVE_READY',game,'resident=',stat.resident)
  local function case(label,cloudMode,skyMode)
    Cin._S442CloudLayerIsolationMode=cloudMode
    Smooth._S442SkyIsolationTrial=skyMode
    wait(7)
    local ledger=Cin._S442CloudLayerReport()
    local s=Smooth.status()
    if cloudMode~='off' then
      assert(ledger and ledger.mode==cloudMode,'S442 cloud draw ledger missing')
      print('WFX_S442_LAYER',game,label,'generated=',ledger.counts.generated.submitted,
        'proc=',ledger.counts.procedural.submitted,'ablG=',ledger.counts.generated.ablation,
        'ablP=',ledger.counts.procedural.ablation,'storm=',ledger.counts.storm.submitted)
    end
    print('WFX_S442_SKY',game,label,'path=',s.path,'s422=',tostring(s.s422Source),
      'skyMode=',tostring(s.s442SkyIsolation),'skyDrawSerial=',tostring(s.drawSerial),
      'cameraYaw=',tostring(fp.yaw),'pitch=',tostring(fp.pitch))
    capture(label)
  end
  case('S442_OBSERVE','observe',false)
  case('S442_NO_R16F_DRAWS','hide-generated',false)
  case('S442_NO_PROCEDURAL_DRAWS','hide-procedural',false)
  case('S442_NO_ORDINARY_VOLUMES','hide-ordinary',false)
  case('S442_SKY_REGIONAL_NS_OFF','observe','regional-ns-off')
  case('S442_SKY_GRADIENT_ONLY','observe','gradient-only')
  case('S442_SKY_HOST_ONLY','observe','host')
  case('S442_ALL_RESTORED','off',false)
  -- This marker is evidence of a completed native run ONLY when found in an
  -- actual game log with matching untouched screenshot PNGs. Not executed here.
  print('WFX_S442_NATIVE_COMPLETE',game,'pixel diagnosis requires evidence review')
  love.event.quit(0)
end
