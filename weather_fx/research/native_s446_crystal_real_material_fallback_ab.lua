-- S445 focused Gen1Recomp native world-owner and sky-layer matched A/B.
-- No fake images, screen overlays or synthetic diagnostic volumes. Native QA still required.
local game=assert(os.getenv('POKEPORT_VERSION'))
local branch='S446_MATERIAL_FALLBACK_CRYSTAL'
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
 Cin._S446LowMaterialCardFallbackTrial=true -- MEASURE while source is first built
 gen.MAX_OWNERS=4
 local ready=false
 for i=1,400 do
  local stats=gen.stats()
  local material=Cin._S446MaterialGateReport()
  if stats.resident==4 and stats.building==0 and
      material and material.rejected>=1 then ready=true;break end
  if i%60==0 then print('WFX_S446_REAL_MATERIAL_WAIT',game,i,
    'ready='..tostring(stats.resident),'building='..tostring(stats.building)) end
  coroutine.yield()
 end
 assert(ready,'S446 requires four complete measured original cirrus R16F sources')
 Cin._S446LowMaterialCardFallbackTrial=false -- reference is S445 3D presentation
 wait(7)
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
 local originalFrame=reference.simTime
 local function currentScene()
  local wx0,wz0=W.toWorld(vox.eye[1],vox.eye[3],vox.map.id)
  local keys={}
  for key,e in pairs(gen.entries) do
   assert(e.family=='cirrus' and e.state=='ready',
     'S446 source changed family/readiness mid-comparison')
   keys[#keys+1]=key
  end
  table.sort(keys)
  local p=assert(Match.capture({map=tostring(vox.map.id),
   family='cirrus',palette='redpp',weather=tostring(Weather.id),
   timePin=tostring(Time.pin),hour=assert(tonumber(Time.hour)),
   worldX=wx0,worldZ=wz0,eyeY=assert(tonumber(vox.eye[2])),
   yaw=assert(tonumber(fp.yaw)),pitch=assert(tonumber(fp.pitch)),
   simTime=assert(tonumber(Forest.time)),resident=#keys,
   ownerKeys=keys,sourceKey='s415:cirrus',
   skySourceKey=tostring(Sky.status().s422Source or '')}))
  return p
 end
 local function take(label,guard)
  Cin._S446LowMaterialCardFallbackTrial=guard
  wait(7)
  local now=currentScene()
  local ok,why,drift=Match.compare(reference,now)
  assert(ok,('S446 native camera/source drift %s: %s'):format(label,tostring(why)))
  local evidence=Cin._S441CloudPresentationReport()
  local family=evidence and evidence.families and evidence.families.cirrus
  assert(family,'S446 missing real original primary cloud draw ledger')
  local report=Cin._S446MaterialGateReport()
  local ledger=Cin._S442CloudLayerReport()
  if guard then
   assert(report and report.rejected>=1 and report.accepted==0,
    'S446 original R16F cirrus too low material but was not rejected')
   assert(family.generatedDraws==0,
    'S446 guard still presented low-material generated cirrus')
   assert(family.originalPrimaryQuads>0,
    'S446 card fallback did not restore visible primary cloud geometry')
  else
   assert(family.generatedDraws>0,
    'S446 unguarded source baseline did not produce generated 3D draws')
  end
  print('WFX_S446_NATIVE_SOURCE_CARD_GATE',game,label,
   'generatedDraws='..tostring(family.generatedDraws),
   'primaryQuads='..tostring(family.originalPrimaryQuads),
   'rejected='..tostring(report and report.rejected or 0),
   'cameraDrift='..tostring(drift),'pixelProof=false')
  capture(label)
  local after=currentScene()
  local match,reason=Match.compare(reference,after)
  assert(match,'S446 native post-frame unqualified: '..tostring(reason))
 end
 take('S446_GENERATED_NO_GUARD',false)
 take('S446_MEASURED_CARD_FALLBACK',true)
 take('S446_GENERATED_RESTORED',false)
 Cin._S446LowMaterialCardFallbackTrial=false
 Cin._S442CloudLayerIsolationMode='off';Sky._S442SkyIsolationTrial=false
 print('WFX_S446_NATIVE_COMPLETE',game,
  'three untouched real 1024x768 screenshots REQUIRED; host and pixel proof separate')
 love.event.quit(0)
end
