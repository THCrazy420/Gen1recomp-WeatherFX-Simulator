local game=assert(os.getenv('POKEPORT_VERSION'))
local function wait(n) for _=1,n do coroutine.yield() end end
local function capture(label)
  local file='WFX_S451_'..game..'_'..label..'.png'
  local ready=false
  love.graphics.captureScreenshot(function(img)
    img:encode('png',file)
    print('WFX_S451_REAL_NATIVE_CAPTURE',game,label,file,img:getWidth(),img:getHeight())
    ready=true
  end)
  for i=1,80 do if ready then return end coroutine.yield() end
  error('native capture callback missed '..file)
end
return function(G)
  io.stdout:setvbuf('no')
  print('WFX_S451_NATIVE_BEGIN',game)
  wait(5)
  local Save=require(game=='yellow' and 'src.core.SaveData' or 'src.core.gen2.Save')
  local data,record=Save.load(game)
  assert(data,'missing disposable saved game')
  if game=='yellow' then
    assert(G:restoreSave(data,record,{freshBoot=true,continued=true})~=false)
  else
    G:continueGame(data)
  end
  wait(9)
  local top=G.stack:top()
  if top and (top.screenId=='QuarantineReport' or (top.lines and top.report)) then
    G:keypressed('z');wait(4);G:keyreleased('z')
  end
  require('src.render.PaletteFX').setMode('redpp')
  local wx=assert(G.mods.exports.weather_fx and G.mods.exports.weather_fx.lib, 'weather fx not loaded')
  local baId=game=='yellow' and 'BATTLE_ART_VOXEL_FORK' or 'BATTLE_ART_VOXEL_GEN2'
  local ba=assert(G.mods.exports[baId] and G.mods.exports[baId].lib,baId..' missing')
  local Cfg=wx.require('Config')
  local Settings=wx.require('Settings')
  local Weather=wx.require('WeatherState')
  local Time=wx.require('TimeOfDay')
  local Arch=wx.require('CloudArchitecture')
  local Day=ba.require('DayNight')
  local VState=ba.require('VoxelState')
  local fp=ba.require('FirstPerson')
  local WX=wx.require('DramalessAtmos')
  local Cin=assert(WX._cin)
  local function opt(k,v)
    Settings._runtimeValues=Settings._runtimeValues or {}
    Settings._runtimeValues[k]=v
    if Settings._frameStamps then Settings._frameStamps[k]=nil end
  end
  Cfg.get().fronts.enabled=false;opt('fronts','off');opt('clouds','off')
  require('src.render.Pipelines').setLevel('voxel',6)
  Day.setting:setIndex(2,G)
  Time.pin='DAY';Time.hour=12
  if game=='crystal' then
    local ok,err=pcall(G.world.warpToMapId,G.world,'ROUTE_40',4,24,'down')
    print('WFX_S451_WARP',ok,tostring(err))
  end
  local ready=false
  for i=1,510 do
    if fp.engaged() and fp.blend>=.99 and VState.ready then ready=true;break end
    if i%90==0 then print('WFX_S451_TERRAIN_WAIT',game,i,tostring(VState.ready),tostring(fp.engaged()),tostring(fp.blend)) end
    coroutine.yield()
  end
  assert(ready,'voxel terrain not ready')
  fp.yaw=game=='yellow' and math.pi or -math.pi*.5
  fp.pitch=-.34;fp.lastYaw=fp.yaw;fp.lastPitch=fp.pitch
  local Sky=wx.require('SmoothSky')
  Cfg.get().fronts.enabled=false
  Cfg.get().legendary.enabled=false
  Cfg.get().force='CLEAR';Weather.set('CLEAR',true)
  for k,v in pairs({weatherStyle='front3d',fronts='off',clouds='on',cloudDensity='veryhigh',
    allCloudVolumesResearch='on',quality='medium',cloudSculptPreview='on',
    cloudSkyPreview='on',cloudWeatherColorPreview='on',cloudDefinitionPreview='relight',
    allCloudRaySamplesResearch='12'}) do opt(k,v) end
  Cin._S137AllCloudVolumesManualTrial=true
  Cin._S236AllCloudRayStepsManual=12
  Cin._S283GeneralVdbMaterialManualTrial=true
  Cin._S289SourceRecoveryMode=2
  Cin._S415AmbientGeneratedVdbTrial=false -- original procedure only
  Cin._S439CloudPrewarmTrial=false
  Cin._S418GeneratedVolumePresentationTrial=false
  Cin._S419SourceAnatomyTrial=false
  Cin._S446LowMaterialCardFallbackTrial=false
  Cin._S450CirrusSourceFilamentTrial=false
  Cin._S451CirrusSourceMode=0
  Cin._S182CirrusDensityTrial=false -- do not switch to generated 3D atlas
  Cin._S442CloudLayerIsolationMode='observe'
  Sky._S442SkyIsolationTrial=false
  Sky.invalidate()
  opt('cloudFamilyPreview','cirrus');Arch.reset()
  wait(30)
  local vox=WX._ns.require('Voxel3D')
  local fs=WX._ns.require('ForestAtmos')
  local originalMap=(vox.map and vox.map.id) or '?'
  print('WFX_S451_SCENE',game,originalMap,'weather='..tostring(Weather.id),
    'camera='..tostring(fp.yaw)..':'..tostring(fp.pitch),'time='..tostring(fs.time))
  -- A/B/A plus a second AB bracket. Cloud clock may still drift between
  -- frames; score trial against BOTH surrounding OFF frames, not only the first.
  local function frame(label,mode)
    assert(mode==0 or mode==1 or mode==2)
    Cin._S450CirrusSourceFilamentTrial=false
    Cin._S451CirrusSourceMode=mode
    wait(15)
    local layerReport=Cin._S442CloudLayerReport and Cin._S442CloudLayerReport()
    print('WFX_S451_STAGE',game,label,'sourceMode='..tostring(mode),
      'clock='..tostring(fs.time),'skyLayerFrame='..tostring(layerReport and layerReport.frame))
    capture(label)
  end
  frame('BASELINE_PROCEDURAL',0)
  frame('CI_SOURCE_ABLATED',1)
  frame('RESTORED_AFTER_ABLATION',0)
  frame('INTERNAL_FIBER',2)
  frame('RESTORED_AFTER_FIBER',0)
  Cin._S451CirrusSourceMode=0
  Cin._S450CirrusSourceFilamentTrial=false
  Cin._S442CloudLayerIsolationMode='off'
  print('WFX_S451_NATIVE_COMPLETE',game)
  love.event.quit(0)
end
