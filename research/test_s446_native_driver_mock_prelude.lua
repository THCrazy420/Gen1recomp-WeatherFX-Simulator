-- S446: execute genuine S445 script prelude with fake host APIs only.
-- This protects the user from another Lua nil-global startup regression.
local root=assert(os.getenv('WFX_SOURCE'))
local function ledger(mode) return {frame=4,mode=mode,counts={generated={attempted=0,submitted=0,ablation=0,failed=0,empty=0}}} end
local PreflightStub=assert(loadfile(root..'/lib/NativeSourcePreflight444.lua'))()
local PaintGateStub={}
-- Execute the actual driver prelude with STRICT mocks only: no host or screenshots.
local sourceTests=0
local realRequire=require
local fp={blend=1,yaw=0,pitch=0,engaged=function() return true end}
local voxel={ready=true}
local config={fronts={enabled=true},legendary={enabled=false},force='CLEAR'}
local cloudStats={resident=0,building=1}
local Gen={entries={},MAX_OWNERS=12,stats=function() return cloudStats end}
local skyMock={_S442SkyIsolationTrial=false,invalidate=function()end,
 status=function()return {path='mesh',s442SkyIsolation=false,s430Single=false}end}
local Time={pin='DAY',hour=12}
local WX={_cin={_S442CloudLayerReport=function()return ledger('observe') end,
 _S446MaterialGateReport=function() return {rejected=0,accepted=0} end},
 _ns={require=function(k)
  if k=='Voxel3D' then return {eye={1,2,3},map={id='QA_MAP'}} end
  if k=='ForestAtmos' then return {time=1} end
  error('unexpected mock Wx ns require: '..tostring(k))
 end}}
local weather={id='CLEAR'}
weather.set=function(id)weather.id=id end
local settings={_runtimeValues={},_frameStamps={}}
local Wx={require=function(k)
 local map={Config={get=function()return config end},Settings=settings,
 TimeOfDay=Time,CloudArchitecture={reset=function()end},WeatherState=weather,
 DramalessAtmos=WX,WeatherWorldSpace={},SmoothSky=skyMock,
 NativeCloudMatch443={},NativeSourcePreflight444=PreflightStub,NativeSkyPaintGate445=PaintGateStub,CloudVolumeGenerator414=Gen}
 assert(map[k],'Unexpected Weather FX module '..tostring(k));return map[k]
end}
local Battle={require=function(k)
 if k=='DayNight' then return {setting={setIndex=function()end}} end
 if k=='VoxelState' then return voxel end
 if k=='FirstPerson' then return fp end
 error('Unexpected Battle Art module '..tostring(k))
end}
local host={mods={exports={weather_fx={lib=Wx},BATTLE_ART_VOXEL_FORK={lib=Battle},
 BATTLE_ART_VOXEL_GEN2={lib=Battle}}},
 stack={top=function()return nil end},world={warpToMapId=function()return true end},
 restoreSave=function()return true end,continueGame=function()end}
local mockRequirements={
 ['src.core.SaveData']={load=function()return {} end},
 ['src.core.gen2.Save']={load=function()return {} end},
 ['src.render.PaletteFX']={setMode=function()end},
 ['src.render.Pipelines']={setLevel=function()end},
}
_G.require=function(k)
 if mockRequirements[k] then return mockRequirements[k] end
 return realRequire(k)
end
for _,g in ipairs({'yellow','crystal'}) do
 config.fronts.enabled=true;settings._runtimeValues={}
 local oldGetenv=os.getenv
 os.getenv=function(k)if k=='POKEPORT_VERSION' then return g end return oldGetenv(k) end
 local f=assert(loadfile(root..'/research/native_s446_'..g..'_real_material_fallback_ab.lua'))()
 os.getenv=oldGetenv
 local c=coroutine.create(f)
 local ok,why=coroutine.resume(c,host)
 -- A missing correct POKEPORT_VERSION could cause file loading assertion.
 assert(ok,why)
 for i=1,18 do
  local pass,detail=coroutine.resume(c)
  assert(pass,'mock native prelude '..g..': '..tostring(detail))
 end
 assert(settings._runtimeValues.fronts=='off','fronts setting did not execute: '..g)
 assert(settings._runtimeValues.clouds=='on','clouds restore did not execute: '..g)
 assert(settings._runtimeValues.cloudFamilyPreview=='cirrus','cirrus staging did not run: '..g)
 assert(settings._runtimeValues.allCloudRaySamplesResearch=='12','ray preflight failed: '..g)
 assert(fp.blend==1 and config.fronts.enabled==false)
 assert(WX._cin._S446LowMaterialCardFallbackTrial==true,'source guard not enabled BEFORE generation')
 sourceTests=sourceTests+1
end
_G.require=realRequire
print('S446_NATIVE_DRIVER_MOCK_PRELUDE_PASS',sourceTests,'mock scripted game initializations; NO NATIVE SCREENSHOTS')
