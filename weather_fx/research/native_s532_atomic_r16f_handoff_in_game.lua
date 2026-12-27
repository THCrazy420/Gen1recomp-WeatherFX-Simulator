-- S532 PRIVATE/OFF: actual game volumetric WMO anatomy A/B via existing
-- original S415 R16F generator, original owner UUIDs and authentic gameplay.
-- Targeted genus QA is STAGED, not naturally developed/front lifecycle proof.
local game=assert(os.getenv('POKEPORT_VERSION'))
local genus=os.getenv('WFX_S531_FAMILY') or 'stratocumulus'
assert(({cirrus=true,cirrocumulus=true,cirrostratus=true,altocumulus=true,
 altostratus=true,cumulus=true,stratocumulus=true,stratus=true,
 nimbostratus=true,cumulonimbus=true})[genus],'invalid test WMO genus')
local function wait(n) for _=1,n do coroutine.yield() end end
local function log(...)print('S532_NATIVE_WORLD_3D',game,genus,...)end
local function capture(label)
 local done=false;local name=game..'_S532_'..genus..'_'..label..'.png'
 love.graphics.captureScreenshot(function(img)
  local ok,err=pcall(function()img:encode('png',name)end)
  log('CAPTURE',name,ok,tostring(err or ''),img:getWidth(),img:getHeight())
  done=ok
 end)
 for i=1,100 do if done then return end coroutine.yield() end
 error('original native callback timed out '..name)
end
return function(G)
 io.stdout:setvbuf('no');log('BEGIN_PRIVATE_SOURCE_ONLY_ART_NO_GO')
 love.window.setMode(640,480,{resizable=false,vsync=0});wait(5)
 local Save=require(game=='yellow' and 'src.core.SaveData' or 'src.core.gen2.Save')
 local saved,record=Save.load(game);assert(saved,'golden Fly save unavailable')
 if game=='yellow' then assert(G:restoreSave(saved,record,{freshBoot=true,continued=true})~=false)
 else G:continueGame(saved) end
 wait(8)
 local top=G.stack:top()
 if top and (top.screenId=='QuarantineReport' or (top.lines and top.report)) then G.stack:pop() end
 local Palette=require('src.render.PaletteFX');Palette.setMode('redpp');assert(Palette.mode=='redpp')
 local WX=assert(G.mods.exports.weather_fx.lib)
 local BA=assert(G.mods.exports[game=='yellow' and 'BATTLE_ART_VOXEL_FORK' or 'BATTLE_ART_VOXEL_GEN2'].lib)
 local Settings=assert(WX.require('Settings'))
 local Cfg=assert(WX.require('Config'))
 local Form=assert(WX.require('CloudFormationSystem413'))
 local Arch=assert(WX.require('CloudArchitecture'))
 local Gen=assert(WX.require('CloudVolumeGenerator414'))
 local Cin=assert(WX.require('DramalessAtmos')._cin)
 local FP=assert(BA.require('FirstPerson'))
 local VS=assert(BA.require('VoxelState'))
 local RD=assert(BA.require('RenderDistance'))
 local Day=assert(BA.require('DayNight'))
 local Weather=assert(WX.require('WeatherState'))
 local Clock=assert(WX.require('TimeOfDay'))
 local Pipes=require('src.render.Pipelines')
 local function opt(k,v)
  Settings._runtimeValues=Settings._runtimeValues or {};Settings._runtimeValues[k]=v
  if Settings._frameStamps then Settings._frameStamps[k]=nil end
 end
 Cfg.get().fronts.enabled=false;opt('fronts','off');opt('clouds','off')
 RD.setting:setIndex(1,G);Pipes.setLevel('voxel',6)
 Day.setting:setIndex(2,G);Clock.pin='DAY';Clock.hour=13
 local terrainReady=false
 for i=1,400 do
  if VS.ready and FP.engaged() and (FP.blend or 0)>=.98 then terrainReady=true;break end
  coroutine.yield()
 end
 assert(terrainReady,'original voxel terrain unavailable')
 FP.yaw=game=='yellow' and math.pi or -math.pi*.5;FP.lastYaw=FP.yaw
 FP.pitch=-.47;FP.lastPitch=FP.pitch
 Cfg.get().fronts.enabled=false;Cfg.get().legendary.enabled=false
 Cfg.get().force='CLEAR';Weather.set('CLEAR',true)
 for k,v in pairs({weatherStyle='front3d',fronts='off',clouds='on',
   cloudDensity='veryhigh',allCloudVolumesResearch='on',quality='potato',
   textureDetail='minimum',cloudSculptPreview='on',cloudSkyPreview='on',
   cloudWeatherColorPreview='on',cloudDefinitionPreview='relight',
   allCloudRaySamplesResearch='12',cloudFamilyPreview=genus}) do opt(k,v) end
 Cin._S137AllCloudVolumesManualTrial=true
 Cin._S236AllCloudRayStepsManual=12
 Cin._S283GeneralVdbMaterialManualTrial=true
 Cin._S289SourceRecoveryMode=2
 Cin._S415AmbientGeneratedVdbTrial=true
 Cin._S439CloudPrewarmTrial=true
 Cin._S418GeneratedVolumePresentationTrial=true
 Cin._S419SourceAnatomyTrial=false
 Cin._S446LowMaterialCardFallbackTrial=false
 Cin._S441CloudPresentationAuditTrial=true
 Cin._S493HomogeneousFamilyShaderTrial=true
 Cin._S496ActiveUniformGuardTrial=true
 Cin._S505SpecializedMemberUniformTrial=true
 Cin._S517ShaderIsolationMode=2
 Gen.MAX_OWNERS=12
 Gen._S532AtomicRevisionHandoffTrial=true
 Gen.S532_EXTRA_STAGING=2
 Gen.anatomyTrial=false
 Gen._S531AllGenusSourceAnatomyTrial=false
 Arch.reset();wait(24)
 local function census(tag)
  local n,a,ready,failed=0,0,0,0
  for k,e in pairs(Gen.entries) do
   if e.family==genus then
    n=n+1;if e.recipe and e.recipe._s531Anatomy then a=a+1 end
    if e.state=='ready' then ready=ready+1 elseif e.state=='failed' then failed=failed+1 end
   end
  end
  local p=Cin._S441CloudPresentationReport and Cin._S441CloudPresentationReport()
  local fam=p and p.families and p.families[genus] or {}
  if tag~='quiet' then log('CENSUS',tag,'resident',Gen.stats().resident,
    'worldOwners',n,'anatomyOwners',a,'ready',ready,'failed',failed,
    'generatedDraws',fam.generatedDraws or -1,
    'originalPrimaryQuads',fam.originalPrimaryQuads or -1,
    'frameSliceBudget',Gen.stats().maxFrameSlices,
    'palette',Palette.mode) end
  return n,a,ready,fam
 end
 local function stabilize(label,mode)
  Gen._S531AllGenusSourceAnatomyTrial=mode
  local okay=false
  local baselineFallbacks=Gen.stats().s532Fallbacks
  for i=1,850 do
   local n,a,ready=census(i%100==0 and label..':'..i or 'quiet')
   if i==10 and label~='LEGACY_SOURCE' then
    local b=Gen.stats()
    log('TRANSITION_CENSUS',label,'oldReadyDuringSwitch',ready,'fallbackCountDelta',b.s532Fallbacks-baselineFallbacks,'entries',b.entries,'resident',b.resident,'cap',Gen.MAX_OWNERS+Gen.S532_EXTRA_STAGING)
   end
   if n>=1 and ready>=1 and ((not mode) or a>=1) then
    local actualReady=false
    for _,v in pairs(Gen.entries) do if v.family==genus and v.state=='ready' and (not mode or (v.recipe and v.recipe._s531Anatomy)) then actualReady=true;break end end
    if actualReady then okay=true;break end
   end
   coroutine.yield()
  end
  log('READY',label,okay,'original',not mode)
  assert(okay,'no actual ready original generated 3D volume: '..label)
  wait(18)
  local _,_,readyAfter=census(label..'_PRESENTED')
  assert(readyAfter>=1,'generated source disappeared just before capture')
  capture(label)
 end
 stabilize('LEGACY_SOURCE',false)
 stabilize('S531_WMO_SOURCE_WITH_S532_ATOMIC',true)
 stabilize('LEGACY_RESTORE',false)
 Gen._S531AllGenusSourceAnatomyTrial=false
 local stat=Gen.stats()
 log('S532_ATOMIC_STATS','fallbackUses',stat.s532Fallbacks,'promotions',stat.s532Promotions,'retired',stat.s532Retired,'entries',stat.entries,'maxSlicesPerFrame',stat.maxFrameSlices)
 log('COMPLETE_ART_NO_GO','QA family staging',genus,
   'not unforced fronts','not AAA approval','palette',Palette.mode)
 love.event.quit(0)
end
