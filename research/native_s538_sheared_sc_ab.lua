-- S531 PRIVATE/OFF: actual game volumetric WMO anatomy A/B via existing
-- original S415 R16F generator, original owner UUIDs and authentic gameplay.
-- Targeted genus QA is STAGED, not naturally developed/front lifecycle proof.
local game=assert(os.getenv('POKEPORT_VERSION'))
local genus=os.getenv('WFX_S531_FAMILY') or 'stratocumulus'
assert(({cirrus=true,cirrocumulus=true,cirrostratus=true,altocumulus=true,
 altostratus=true,cumulus=true,stratocumulus=true,stratus=true,
 nimbostratus=true,cumulonimbus=true})[genus],'invalid test WMO genus')
local function wait(n) for _=1,n do coroutine.yield() end end
local function log(...)print('S538_NATIVE_SHEARED_SC',game,genus,...)end
local function capture(label)
 local done=false;local name=game..'_S538_'..genus..'_'..label..'.png'
 love.graphics.captureScreenshot(function(img)
  local ok,err=pcall(function()img:encode('png',name)end)
  log('CAPTURE',name,ok,tostring(err or ''),img:getWidth(),img:getHeight())
  done=ok
 end)
 for i=1,100 do if done then return end coroutine.yield() end
 error('original native callback timed out '..name)
end
return function(G)
 io.stdout:setvbuf('no');log('BEGIN_S538_NATIVE_SHEARED_SOURCE_A_B_ART_NO_GO')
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
 local WL=assert(WX.require('WeatherLightingState'))
 local Incident=assert(WX.require('CloudIllumination533'))
 local SkyFix=assert(WX.require('CloudIllumination536'))
 local function n(v) return string.format('%.5f',tonumber(v) or -999) end
 local function c(v)
  if type(v)~='table' then return 'missing' end
  return n(v[1])..','..n(v[2])..','..n(v[3])
 end
 local function lightAudit(tag)
  local st=WL.peek()
  local _,_,_,_,vis,_,mode=Cin._cloudDirectionalLight({})
  local out,err=Incident.resolve(st,mode)
  local corrected=out and SkyFix.correct(st,out)
  log('CELESTIAL_STAGE',tag,'clock',Clock.hour,
    'activeMode',mode,'vis',n(vis),
    'sunAltDeg',n(st.sunAltitude),'moonAltDeg',n(st.moonAltitude),
    'sharedSerial',st.serial,'solar',n(st.cloudIncidentSunIntensity),
    'lunar',n(st.cloudIncidentMoonIntensity),'ambient',n(st.receiverAmbientIntensity),
    'skyExposure',n(st.skyExposure),'sunColor',c(st.directSunColor),
    'moonColor',c(st.moonlightColor),'skyColor',c(st.skyAmbientColor),
    'directRGB',out and c(out.directRGB) or tostring(err),
    'diffuseRGB',out and c(out.diffuseRGB) or tostring(err),
    'onceSkyRGB',corrected and c(corrected.diffuseRGB) or 'invalid',
    'privateGrade',tostring(Cin._S534NoDoubleWeatherToneTrial),
    'privateS536',tostring(Cin._S536NoDoubleSkyEnergyTrial),
    'privateS164',tostring(WL._S164CelestialEnergyTrial),
    'palette',Palette.mode)
 end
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
  for i=1,2000 do
   local n,a,ready=census(i%100==0 and label..':'..i or 'quiet')
   if i==10 and label~='LEGACY_SOURCE' then
    local b=Gen.stats()
    log('TRANSITION_CENSUS',label,'oldReadyDuringSwitch',ready,'fallbackCountDelta',b.s532Fallbacks-baselineFallbacks,'entries',b.entries,'resident',b.resident,'cap',Gen.MAX_OWNERS+Gen.S532_EXTRA_STAGING)
   end
   if n>=10 and ready>=10 and ((not mode) or a>=10) then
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

 Cin._S533IncidentTransportTrial=true
 Cin._S533OpticalProbe=0
 Cin._S534NoDoubleWeatherToneTrial=true
 Cin._S536NoDoubleSkyEnergyTrial=true
 Gen._S537RootedStratocumulusTrial=true
 Gen._S538ShearedStratocumulusDeckTrial=false
 stabilize('S537_ROOTED_BLOB_SOURCE',true)
 local st=WL.peek();local sunBefore=st and st.sunAltitude or -999
 local moonBefore=st and st.moonAltitude or -999
 log('BASE_CELESTIAL','sunAltitude',n(sunBefore),'moonAltitude',n(moonBefore))
 Gen._S538ShearedStratocumulusDeckTrial=true
 local readyTrial=false
 local newReadyCount=0
 local starts=Gen.stats()
 for i=1,1800 do
   local owned,prepared,ready=census(i%150==0 and 'TRIAL_'..i or 'quiet')
   local actualNew=0
   for _,e in pairs(Gen.entries) do
     if e.family==genus and e.state=='ready' and
        e.textureA and e.textureB and e.recipe and
        e.recipe._s538ShearedDeck==true then
        actualNew=actualNew+1
     end
   end
   newReadyCount=actualNew
   if i%150==0 then log('S538_REVISION_COVERAGE',i,'newReady',newReadyCount,'resident',Gen.stats().resident) end
   if newReadyCount>=10 then readyTrial=true;break end
   coroutine.yield()
 end
 log('TRIAL_READY',tostring(readyTrial),'newSourceReady',newReadyCount,'fallbackCountDelta',
     Gen.stats().s532Fallbacks-starts.s532Fallbacks,
     'promotionsDelta',Gen.stats().s532Promotions-starts.s532Promotions,
     'slicesPerFrameMax',Gen.stats().maxFrameSlices)
 assert(readyTrial,'Less than 10 S538 3D R16F source owners became GPU-ready; A/B would be contaminated by old fallback')
 wait(10)
 capture('S538_CONNECTED_SHEARED_3D_SOURCE')
 local now=WL.peek();local sunAfter=now and now.sunAltitude or -999
 local moonAfter=now and now.moonAltitude or -999
 log('CELESTIAL_DELTA','sunAltitudeDeg',n(math.abs(sunAfter-sunBefore)),
     'moonAltitudeDeg',n(math.abs(moonAfter-moonBefore)),
     'palette',Palette.mode,'ownerStyle','world_R16F_3D_not_2D')
 local _,_,readypost,display=census('FINAL_PRESENTATION')
 assert(readypost>=1,'GPU source not ready at end')
 log('S538_COMPLETE_NATIVE_PRIVATE_NO_ART_APPROVAL')
 love.event.quit(0)
end
