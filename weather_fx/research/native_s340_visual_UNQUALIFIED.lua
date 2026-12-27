-- S269 PRIVATE genuine Gen1Recomp original-game observer test.
-- Captures baseline/relief and owner-anchored rain/snow far optics.
-- Golden saves are cloned. No weather is persisted or ROM packaged.
local game=assert(os.getenv('POKEPORT_VERSION'))
local function wait(n) for i=1,n do coroutine.yield() end end
local function req(G,id)
 local m=assert(G.mods.mods[id],id..' not discovered')
 assert(m.enabled,id..' disabled')
 return assert(G.mods.exports[id] and G.mods.exports[id].lib,id..' no exports')
end
local function capture(name)
 local done=false
 love.graphics.captureScreenshot(function(im) im:encode('png',name);done=true end)
 for i=1,200 do if done then print('S274_SEA_CLEAR_CAPTURE',name);return true end coroutine.yield() end
 error('screenshot timeout '..name)
end
return function(G)
 print('S279_GAME_BEGIN',game)
 wait(42)
 local Save=require(game=='yellow' and 'src.core.SaveData' or 'src.core.gen2.Save')
 local data,record=Save.load(game);assert(data,'disposable golden save missing')
 if game=='yellow' then assert(G:restoreSave(data,record,{freshBoot=true,continued=true})~=false)
 else G:continueGame(data) end
 wait(25)
 local top=G.stack:top()
 if top and (top.screenId=='QuarantineReport' or (top.lines and top.report)) then G:keypressed('z');wait(4);G:keyreleased('z') end
 require('src.render.PaletteFX').setMode('redpp')
 require('src.render.Pipelines').setLevel('voxel',6)
 local ba=req(G,game=='yellow' and 'BATTLE_ART_VOXEL_FORK' or 'BATTLE_ART_VOXEL_GEN2')
 local wx=req(G,'weather_fx')
 local S=wx.require('Settings');local Time=wx.require('TimeOfDay')
 local Arch=wx.require('CloudArchitecture');local Config=wx.require('Config')
 local Weather=wx.require('WeatherState')
 local fp=ba.require('FirstPerson');local Day=ba.require('DayNight')
 local WX=wx.require('DramalessAtmos');local Cin=assert(WX._cin,'cinematic missing')
 local function opt(k,v) S._runtimeValues=S._runtimeValues or {};S._runtimeValues[k]=v; if S._frameStamps then S._frameStamps[k]=nil end end
 Config.get().fronts.enabled=true;Config.get().legendary.enabled=false
 Config.get().force='CLEAR';Weather.set('CLEAR',true)
 for k,v in pairs({weatherStyle='front3d',fronts='on',clouds='on',cloudDensity='veryhigh',allCloudVolumesResearch='on',quality='high',cloudSculptPreview='on',cloudSkyPreview='on',cloudWeatherColorPreview='on',cloudDefinitionPreview='relight',allCloudRaySamplesResearch='32',cloudS257FamilyTopologyPreview='off',cloudS258ScAcOpticalCouplingPreview='off',cloudS261MoistureDensityPreview='off'}) do opt(k,v) end
 Cin._S137AllCloudVolumesManualTrial=true;Cin._S236AllCloudRayStepsManual=32
 Cin._S243FamilyFinishManualTrial=0
 Cin._S257FamilyTopologyManualTrial=0;Cin._S258ScAcOpticalCouplingManualTrial=0
 Cin._S255CarrierVoidsManualTrial=0;Cin._S254CarrierReliefManualTrial=0
 Cin._S252HalfResReconstructionManualTrial=false
 Cin._S228AllCloudSunShadingManualTrial=true
 Cin._S266PrecipContinuityTrial=true
 Cin._S267FarPrecipStructureTrial=false;Cin._S267StormDefinitionManualTrial=false
 Cin._S269ShieldFrameTrial=false;Cin._S269FarDockTrial=false;Cin._S270FarVisibilityTrial=false;Cin._S271FarMorphologyTrial=false
 Day.setting:setIndex(2,G);Time.pin='DAY';Time.hour=13
 opt('cloudFamilyPreview','stratocumulus');Arch.reset()
 -- ONLY disposable native QA: original engine map-set/warp, no injected sky or camera.
 local warpOK,warpResult=false,nil
 if game=='yellow' then
   warpOK,warpResult=pcall(G.overworld.setMap,G.overworld,'ROUTE_20',42,9,'down',{})
 else
   warpOK,warpResult=pcall(G.world.warpToMapId,G.world,'ROUTE_40',4,24,'down')
 end
 print('S274_SEA_CLEAR_WARP',game,warpOK,tostring(warpResult))
 wait(140)
 local ready=false
 for i=1,1200 do
   local st=Cin._residentStratiformVolumeState
   if st and st.nativeCatalog then ready=true;print('S274_STORM_VOLUME_READY',game,i);break end
   coroutine.yield()
 end
 assert(ready,'resident-volume timed out')
 local VState=ba.require('VoxelState')
 local settled=false
 for i=1,115 do
   if fp.engaged() and fp.blend>=.995 then
     print('S274_SEA_CLEAR_CAMERA_READY',game,i,'rung',VState.level,'blend',fp.blend,'ready',VState.ready)
     settled=true;break
   end
   coroutine.yield()
 end
 if not settled then print('S274_SEA_CLEAR_CAMERA_INCOMPLETE',game,'rung',VState.level,'blend',fp.blend,'ready',VState.ready) end
 assert(settled,'not valid matched FPV')
 fp.yaw=(game=='yellow') and math.pi or -math.pi*.5
 fp.pitch=-.085
 fp.lastYaw,fp.lastPitch=fp.yaw,fp.pitch
 wait(14)
 print('S274_SEA_CLEAR_ATTITUDE',game,'yaw',fp.yaw,'pitch',fp.pitch,'blend',fp.blend)
 local C=wx.require('StormCells')
 local D=wx.require('DistantWeather')
 local W=wx.require('WeatherWorldSpace')
 local F=WX._ns.require('FarStormMorphology271')
 local F273=WX._ns.require('FarStormHydrometeors273')
 local F274=WX._ns.require('FarStormBounds274')
 local F276=WX._ns.require('FarStormHybrid276')
 local F269=WX._ns.require('FarStormStructure269')
 local F267=WX._ns.require('FarStormStructure267')
 local vox=WX._ns.require('Voxel3D')
 wait(8)
 assert(vox and vox.eye and vox.vp,'live voxel renderer not initialized')
 local eye=vox.eye
 local rays=F.rays(vox.vp,{eye[1],eye[2],eye[3]});assert(rays,'real camera VP inversion failed')
 local dx,dz=0,0
 for i=1,4 do dx=dx+rays[i][1];dz=dz+rays[i][3] end
 local dl=math.sqrt(dx*dx+dz*dz);assert(dl>.05,'camera heading invalid')
 dx,dz=dx/dl,dz/dl
 local wx0,wz0=W.toWorld(eye[1],eye[3])
 local cells=C.cells()
 local originalN=#cells
 local id=2670000+(game=='yellow' and 1 or 2)
 local test={id=id,cloudSeed=8,weather='RAIN_HEAVY',x=wx0,z=wz0,
  rx=950,rz=1150,age=350,life=1050,maxLife=1600,vx=dx,vz=dz,speed=.8,
  cloudFormationSeconds=50,speedMul=1,sizeClass='broad',phase=1.731,
  targetX=wx0,targetZ=wz0,reachedTarget=false,trajectoryLocked=true,
  source='S269 ephemeral QA only',sourceKey='qa:S269:nonpersisted:'..game,
  worldOwned=false,frontType='cold',charge=0,flash=0,strikeSerial=0,nextStrike=300}
 cells[#cells+1]=test
 local function location(dist,weather)
   test.x=wx0+dx*dist;test.z=wz0+dz*dist;test.weather=weather
   test.targetX=wx0;test.targetZ=wz0
   D.update(0,wx0,wz0)
   local items,n=D.items();local found,shaft,kind=false,0,'none'
   for i=1,n do if items[i].id==id then found=true;shaft=items[i].shaft or 0;kind=items[i].kind or 'none' end end
   print('S274_SEA_CLEAR_OWNER',game,weather,'dist',dist,'id',id,'listed',found,'shaft',shaft,'kind',kind,'far',vox.far,'world',wx0,wz0)
   assert(found and (dist<=150 or shaft>.004),'owner/shaft not found at '..dist..' for '..weather)
 end

 -- S280: native SmoothSky exact-mesh integration. Original S279 reference run
 -- and S280 coded trial use IDENTICAL script, separate disposable profiles.
 local Sky=wx.require('SmoothSky')
 local F277=WX._ns.require('WeatherFrustum277')
 local P278=WX._ns.require('WeatherPassProfile278')
 assert(Sky and F277 and P278,'S280 sky/culling profiler absent')
 D._S267ExtendedPresentationRange=8500
 Cin._S277WeatherFrustumCullTrial=true
 Cin._S278ProfileWeatherPassesTrial=true
 Cin._S274ProjectedBoundsTrial=true
 Cin._S276ProjectedParticleTrial=false
 location(2200,'RAIN_HEAVY')
 local savedId=test.id;local initialYaw=fp.yaw
 Cin._S283GeneralVdbMaterialManualTrial=false
 local firstCalls,backCalls=nil,nil
 local totalFrames=0
 local function pose(label,deg,pitch)
   local y=initialYaw+math.rad(deg)
   fp.yaw=y;fp.pitch=pitch;fp.lastYaw,fp.lastPitch=y,pitch
   love.graphics.captureScreenshot(function(im)
     im:encode('png',game..'_S300_FIELD8_'..label..'.png')
     print('S290_SCREENSHOT',game,label)
   end)
   local pre=Sky.status().drawSerial
   -- Driver may run four game-update coroutines before a real draw.
   -- Wait for a real native paint before asserting sky/culling metrics.
   wait(6)
   local st=Sky.status();local m=P278.latest()
   totalFrames=totalFrames+1
   assert(st.enabled and st.path=='mesh' and st.mode=='world',
      'S282 SmoothSky missing projected world horizon: '..tostring(st.path)..'/'..tostring(st.mode))
   assert(st.drawSerial>pre, 'S282 no SmoothSky draw this frame')
   assert(st.deepBlueWeight~=nil,'S282 missing deep-blue diagnostic')
   if game=='crystal' then
     assert(st.deepBlueWeight>=.30,'Crystal noon sky not restored to deeper blue: '..tostring(st.deepBlueWeight))
   else
     assert(st.deepBlueWeight==0,'Yellow sky was unexpectedly recoloured')
   end

   assert(m and m.failCount==0, 'S280 native render failures')
   assert(m.cull and m.cull.guardDegrees==15, 'S280 S279 15-degree culling guard changed')
   assert(test.id==savedId,'S282 storm owner id changed')
   if label=='FRONT' then firstCalls=m.drawCalls end
   if label=='BACK' then backCalls=m.drawCalls end
   local physical=vox.horizonY and vox.horizonY(768) or nil
   print('S282_HOST_HORIZON',game,label,'real',tostring(physical),'sky',tostring(st.horizon))
   print('S290_NATIVE_FRAME',game,label,'drawCalls',m.drawCalls,'smoothBuilds',tostring(st.meshBuilds),
    'smoothUploads',tostring(st.meshUploads),'smoothReuses',tostring(st.meshReuses),
    'skyMode',st.mode,'horizon',st.horizon,'fov',st.fovY,'drawSerial',st.drawSerial,
    'owner',test.id,'fps',love.timer.getFPS(),'deepBlueWeight',st.deepBlueWeight)
 end




 local function shot(label)
   local ok,err=pcall(function() love.graphics.captureScreenshot(function(im)
      im:encode('png',game..'_S340_'..label..'.png');print('S340_NATIVE_CAPTURE',label)
   end) end)
   assert(ok,tostring(err))
   wait(10)
 end
 local function view(yawDegrees,pitch)
   fp.yaw=initialYaw+math.rad(yawDegrees);fp.pitch=pitch
   fp.lastYaw,fp.lastPitch=fp.yaw,fp.pitch
   wait(15)
 end
 -- S340: ACTUAL engine front and A/B sunlight bindings. Disposable test
 -- weather/camera, not a player asset or accepted visual artwork.
 local chain={'_S290SourceConditionedTrial','_S294NativeRidgeMaterialTrial',
 '_S297SourceAtlasTrial','_S298NativeTissueCalibrationTrial',
 '_S299BoundedFrankenstormTrial','_S300NativeAtlasCompositionTrial',
 '_S301SourceCentroidTurretsTrial','_S303LiftedNativeTowersTrial',
 '_S304ExpandedNativeAtlasTrial','_S305AtlasYoungerMorphologyTrial',
 '_S306FlankingInflowUnionTrial','_S307CoalescedUnderbaseTrial',
 '_S308RestoreNativeUnderbaseTrial','_S309RootedPannusTrial',
 '_S310ExpandedBasalVolumeTrial','_S311PreservePhysicalShearTrial',
 '_S312VdbRootedPannusTrial','_S315RootedFingersTrial','_S316ConnectedRootTrial',
 '_S326VisibleRootLoftTrial','_S329RootedLobeDefinitionTrial',
 '_S322SourceLightTrial','_S330SourceSkyTransportTrial',
 '_S333SunAzimuthRegistrationTrial','_S335MetricSolarDepthTrial',
 '_S336TransactionalLightPairTrial','_S317BasalRayPartitionTrial',
 '_S323SourceSampleStratificationTrial','_S324SourceHullClipTrial',
 '_S325SourceScatterTrial'}
 Cin._S283GeneralVdbMaterialManualTrial=true
 Cin._S289SourceRecoveryMode=2
 for _,k in ipairs(chain) do Cin[k]=true end
 Cin._S305Atlas128QualityTrial=false -- source 32-tier correctness first
 Day.setting:setIndex(2,G);Time.pin='DAY';Time.hour=12.0
 print('S340_NATIVE_SCENE_START',game,'trial count',#chain)
 wait(140)
 view(36,-.06)
 print('S340_LIGHT_BEFORE',game)
 shot('S336_REFERENCE_NOON')
 Cin._S337VerticalSunVolumeTrial=true
 Cin._S338AngularSolarTransportTrial=true
 Cin._S339ZenithSkyAccessTrial=true
 wait(120)
 view(36,-.06)
 shot('S340_ZENITH_NOON')
 view(100,.15)
 shot('S340_ZENITH_SIDE_UP')
 local st=Cin._residentStratiformVolumeState
 local z=st and st._s337Zenith
 local zl=z and z.stats() or nil
 print('S340_NATIVE_SCENE_SOURCE',game,'field',tostring(Cin._S288LastSourceContract and Cin._S288LastSourceContract.field),
   's329',tostring(st and st._s329Active),'sourceZenithValid',tostring(st and st._s337Valid),
   'loads',tostring(zl and zl.loads),'errors',tostring(zl and zl.errors),
   'resident',tostring(zl and zl.resident))
 if zl and zl.loads>=2 and zl.errors==0 and st._s337Valid then
  print('S340_NATIVE_ACTUAL_STORM_ZENITH_RENDER_PASS',game)
 else
  print('S340_NATIVE_ACTUAL_STORM_ZENITH_RENDER_NOT_CONFIRMED',game)
 end
 Cin._S337VerticalSunVolumeTrial=false
 Cin._S338AngularSolarTransportTrial=false
 Cin._S339ZenithSkyAccessTrial=false
 wait(20)
 if z then assert(z.stats().resident==0,'zenith GPU leak on S340 source rollback') end
 while #cells>originalN do table.remove(cells) end
 print('S340_NATIVE_SCENE_FINISHED',game)
 love.event.quit(0)
end
