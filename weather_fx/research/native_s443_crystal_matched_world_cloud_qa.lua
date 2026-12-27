-- S443 focused Gen1Recomp native world-owner and sky-layer matched A/B.
-- No fake images, screen overlays or synthetic diagnostic volumes. Native QA still required.
local game=assert(os.getenv('POKEPORT_VERSION'))
local branch='S443_MATCHED_CRYSTAL'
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
 io.stdout:setvbuf('no');print('WFX_S443_NATIVE_BEGIN',game,branch)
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
 -- S443: clean ordinary cirrus staging, NO artificial regional storm cell.
 local vox=assert(WX._ns.require('Voxel3D'))
 local W=assert(wx.require('WeatherWorldSpace'))
 local Forest=assert(WX._ns.require('ForestAtmos'))
 local Sky=assert(wx.require('SmoothSky'))
 local Match=assert(wx.require('NativeCloudMatch443'))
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
  if stats.resident==4 and stats.building==0 then
   local ledger=Cin._S442CloudLayerReport()
   if ledger and ledger.counts.generated.submitted>0 then ready=true;break end
  end
  if i%60==0 then print('WFX_S443_SOURCE_READY_WAIT',game,i,
    stats.resident,stats.building) end
  coroutine.yield()
 end
 assert(ready,'S443: real generated cirrus source did not become resident')
 wait(6)
 local function snapshot()
  assert(vox.eye and vox.map and vox.map.id,'S443: real voxel map/camera missing')
  local worldX,worldZ=W.toWorld(vox.eye[1],vox.eye[3])
  assert(type(worldX)=='number' and type(worldZ)=='number')
  local keys={}
  for k,e in pairs(gen.entries) do
    if e and e.state=='ready' then keys[#keys+1]=k end
  end
  local sky=Sky.status()
  return assert(Match.capture({map=tostring(vox.map.id),
    family='cirrus',palette='redpp',weather='CLEAR',
    timePin=tostring(Time.pin),hour=assert(tonumber(Time.hour)),
    worldX=worldX,worldZ=worldZ,eyeY=assert(tonumber(vox.eye[2])),
    yaw=assert(tonumber(fp.yaw)),pitch=assert(tonumber(fp.pitch)),
    simTime=assert(tonumber(Forest.time)),resident=gen.stats().resident,
    ownerKeys=keys,sourceKey='s415:cirrus',
    skySourceKey=tostring(sky.s422Source or '')}))
 end
 local reference=snapshot()
 local function matched(label)
  local current=snapshot()
  local ok,reason,drift=Match.compare(reference,current)
  assert(ok,('S443 unqualified native A/B %s: %s'):format(label,reason))
  print('WFX_S443_MATCHED_FRAME',game,label,'ownerCount=',current.resident,
   'map=',current.map,'yaw=',current.yaw,'pitch=',current.pitch,
   'liveClockDriftSeconds=',drift,'notFrozen=true')
 end
 local function case(label,cloudMode,skyMode)
  Cin._S442CloudLayerIsolationMode=cloudMode
  Sky._S442SkyIsolationTrial=skyMode
  wait(7)
  local ledger=Cin._S442CloudLayerReport()
  local sky=Sky.status()
  assert(ledger and ledger.mode==cloudMode,'S443 missing cloud layer report')
  if cloudMode=='hide-generated' or cloudMode=='hide-ordinary' then
    assert(ledger.counts.generated.ablation>0 and
      ledger.counts.generated.submitted==0,'S443 missing actual R16F draw ablation')
  elseif cloudMode=='observe' or cloudMode=='hide-procedural' then
    assert(ledger.counts.generated.submitted>0,
      'S443 restored generated source not submitted')
  end
  if skyMode=='host' then
    assert(sky.path=='host-s442-isolated',
      'S443 SmoothSky host isolation did not execute')
    assert(sky.s430Single==false,'S443 host sky still claimed physical sky lease')
  end
  print('WFX_S443_LAYER',game,label,'mode=',cloudMode,
   'generated=',ledger.counts.generated.submitted,
   'procedural=',ledger.counts.procedural.submitted,
   'ablatedR16F=',ledger.counts.generated.ablation,
   'ablatedProcedural=',ledger.counts.procedural.ablation,
   'sky=',tostring(sky.s442SkyIsolation),'skyPath=',tostring(sky.path))
  matched(label..'-before')
  capture(label)
  matched(label..'-after')
 end
 case('S443_OBSERVE','observe',false)
 case('S443_NO_R16F_DRAWS','hide-generated',false)
 case('S443_NO_PROCEDURAL_DRAWS','hide-procedural',false)
 case('S443_NO_ORDINARY_VOLUMES','hide-ordinary',false)
 case('S443_REGIONAL_NS_NEGATIVE','observe','regional-ns-off')
 case('S443_SKY_GRADIENT','observe','gradient-only')
 case('S443_SKY_HOST','observe','host')
 case('S443_RESTORED','observe',false)
 Cin._S442CloudLayerIsolationMode='off'
 Sky._S442SkyIsolationTrial=false
 print('WFX_S443_MATCHED_NATIVE_COMPLETE',game,
   'Original PNGs plus matched source log REQUIRED for pixel interpretation')
 love.event.quit(0)
end
