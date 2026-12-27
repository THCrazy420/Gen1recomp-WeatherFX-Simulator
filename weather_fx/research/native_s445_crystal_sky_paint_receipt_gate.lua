-- S445 focused Gen1Recomp native world-owner and sky-layer matched A/B.
-- No fake images, screen overlays or synthetic diagnostic volumes. Native QA still required.
local game=assert(os.getenv('POKEPORT_VERSION'))
local branch='S445_MATCHED_CRYSTAL'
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
 io.stdout:setvbuf('no');print('WFX_S445_NATIVE_BEGIN',game,branch)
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
 -- S445: clean ordinary cirrus staging, NO artificial regional storm cell.
 local vox=assert(WX._ns.require('Voxel3D'))
 local W=assert(wx.require('WeatherWorldSpace'))
 local Forest=assert(WX._ns.require('ForestAtmos'))
 local Sky=assert(wx.require('SmoothSky'))
 local Match=assert(wx.require('NativeCloudMatch443'))
 local Pre=assert(wx.require('NativeSourcePreflight444'))
 local SkyGate=assert(wx.require('NativeSkyPaintGate445'))
 local gen=assert(wx.require('CloudVolumeGenerator414'))
 Cfg.get().fronts.enabled=false;Cfg.get().legendary.enabled=false
 Cfg.get().force='CLEAR';Weather.set('CLEAR',true)
 for k,v in pairs({weatherStyle='front3d',fronts='off',clouds='on',
  cloudDensity='veryhigh',allCloudVolumesResearch='on',quality='medium',
  cloudSculptPreview='on',cloudSkyPreview='on',cloudWeatherColorPreview='on',
  cloudDefinitionPreview='relight',allCloudRaySamplesResearch='12'}) do opt(k,v) end
 Cin._S137AllCloudVolumesManualTrial=true
 Cin._S236AllCloudRayStepsManual=12
 Cin._S283GeneralVdbMaterialManualTrial=true
 Cin._S289SourceRecoveryMode=2
 Cin._S415AmbientGeneratedVdbTrial=true
 Cin._S439CloudPrewarmTrial=true
 Cin._S418GeneratedVolumePresentationTrial=false
 Cin._S419SourceAnatomyTrial=false
 Cin._S440GeneratedSourceBoundaryTrial=false
 Cin._S441CloudPresentationAuditTrial=true
 Cin._S442CloudLayerIsolationMode='observe'
 Sky._S422RegionalNsVolumeTrial=false
 Sky._S428RegionalSkyRayParityTrial=false
 Sky._S430SingleRegionalPresentationTrial=false
 Sky._S442SkyIsolationTrial=false
 Sky.invalidate()
 opt('cloudFamilyPreview','cirrus');Arch.reset()
 gen.MAX_OWNERS=4
 local ready=false
 for i=1,400 do
  local stats=gen.stats()
  local ledger=Cin._S442CloudLayerReport()
  local sky=Sky.status()
  local p=Pre.provenance(gen.entries,stats,ledger,sky,Weather.id,
    'cirrus','observe')
  if p and p.generated.submitted>0 then ready=true;break end
  if i%60==0 then print('WFX_S445_SOURCE_READY_WAIT',game,i,
    stats.resident,stats.building,'actualWeather=',tostring(Weather.id)) end
  coroutine.yield()
 end
 assert(ready,'S445: real generated cirrus source did not become resident')
 wait(6)
 local function snapshot()
  assert(vox.eye and vox.map and vox.map.id,'S445: real voxel map/camera missing')
  local worldX,worldZ=W.toWorld(vox.eye[1],vox.eye[3],vox.map.id)
  assert(type(worldX)=='number' and type(worldZ)=='number')
  local sky=Sky.status()
  local ledger=Cin._S442CloudLayerReport()
  local proof,why=Pre.provenance(gen.entries,gen.stats(),ledger,sky,
    Weather.id,'cirrus',Cin._S442CloudLayerIsolationMode)
  assert(proof,'S445 unqualified live volume scene: '..tostring(why))
  return assert(Match.capture({map=tostring(vox.map.id),
    family=proof.family,palette='redpp',weather=proof.weather,
    timePin=tostring(Time.pin),hour=assert(tonumber(Time.hour)),
    worldX=worldX,worldZ=worldZ,eyeY=assert(tonumber(vox.eye[2])),
    yaw=assert(tonumber(fp.yaw)),pitch=assert(tonumber(fp.pitch)),
    simTime=assert(tonumber(Forest.time)),resident=proof.resident,
    ownerKeys=proof.ownerKeys,sourceKey=proof.sourceKey,
    skySourceKey=proof.skySourceKey})),proof
 end
 local reference=snapshot()
 local function matched(label)
  local current,proof=snapshot()
  local ok,reason,drift=Match.compare(reference,current)
  assert(ok,('S445 unqualified native A/B %s: %s'):format(label,reason))
  -- Source list is gathered from actual ready resident 3D generator entries,
  -- not a hard-coded family label or an assertion about visible pixels.
  print('WFX_S445_SOURCE_STATE',game,label,
   'owners='..table.concat(proof.ownerKeys,'|'),
   'weather='..proof.weather,'source='..proof.sourceKey,
   'sky='..proof.skySourceKey,'drawFrame='..proof.frame)
  print('WFX_S445_MATCHED_FRAME',game,label,'ownerCount=',current.resident,
   'map=',current.map,'yaw=',current.yaw,'pitch=',current.pitch,
   'liveClockDriftSeconds=',drift,'notFrozen=true')
 end
 local lastFrame,lastSkyAttempt=0,0
 local baselineDirectional=false
 local function case(label,cloudMode,skyMode)
  Cin._S442CloudLayerIsolationMode=cloudMode
  Sky._S442SkyIsolationTrial=skyMode
  wait(7)
  local ledger=Cin._S442CloudLayerReport()
  local sky=Sky.status()
  assert(ledger and ledger.mode==cloudMode,'S445 missing live cloud layer report')
  assert(type(ledger.frame)=='number' and ledger.frame>lastFrame,
    'S445 reused an old draw ledger / no fresh renderer frame')
  lastFrame=ledger.frame
  local skyOK,skyReason,paint=SkyGate.verify(sky,skyMode,lastSkyAttempt,baselineDirectional)
  assert(skyOK,'S445 unqualified real sky paint: '..tostring(skyReason))
  lastSkyAttempt=paint.attempt
  if label=='S445_OBSERVE' then baselineDirectional=paint.directionalBound end
  print('WFX_S445_SKY_PAINT',game,label,'attempt='..paint.attempt,
    'mode='..paint.mode,'outcome='..paint.outcome,
    'submitted='..tostring(paint.submitted),
    'directionalBound='..tostring(paint.directionalBound),
    'drawBefore='..paint.drawBefore,'drawAfter='..paint.drawAfter,
    'nativePixelProof=false')
  local ok,effect=Pre.effect(ledger,cloudMode,skyMode,sky)
  assert(ok,'S445 unqualified actual ablation: '..tostring(effect))
  print('WFX_S445_LAYER',game,label,'mode=',cloudMode,
   'generated=',ledger.counts.generated.submitted,
   'procedural=',ledger.counts.procedural.submitted,
   'ablatedR16F=',ledger.counts.generated.ablation,
   'ablatedProcedural=',ledger.counts.procedural.ablation,
   'sky=',tostring(sky.s442SkyIsolation),'skyPath=',tostring(sky.path),
   'actualSourceEvidence=',effect)
  matched(label..'-before')
  capture(label)
  matched(label..'-after')
 end
 case('S445_OBSERVE','observe',false)
 case('S445_NO_R16F_DRAWS','hide-generated',false)
 case('S445_NO_PROCEDURAL_DRAWS','hide-procedural',false)
 case('S445_NO_ORDINARY_VOLUMES','hide-ordinary',false)
 case('S445_REGIONAL_NS_NEGATIVE','observe','regional-ns-off')
 case('S445_SKY_GRADIENT','observe','gradient-only')
 case('S445_SKY_HOST','observe','host')
 case('S445_RESTORED','observe',false)
 Cin._S442CloudLayerIsolationMode='off'
 Sky._S442SkyIsolationTrial=false
 print('WFX_S445_MATCHED_NATIVE_COMPLETE',game,
   'Original PNGs plus matched source log REQUIRED for pixel interpretation')
 love.event.quit(0)
end
