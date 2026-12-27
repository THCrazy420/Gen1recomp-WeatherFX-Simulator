-- Weather FX S444: ONLY pure source QA + mock preflight (NO native game/pixels).
local root=assert(os.getenv('WFX_SOURCE'))
local function read(rel)
 local h=assert(io.open(root..'/'..rel,'rb'));local t=h:read('*a');h:close();return t
end
local m=assert(loadfile(root..'/lib/NativeSourcePreflight444.lua'))()
local function count(at,sub,abl,failed,empty)
 return {attempted=at,submitted=sub,ablation=abl,failed=failed or 0,empty=empty or 0}
end
local function ledger(mode,g,p)
 return {frame=22,mode=mode,counts={generated=g or count(4,4,0),
  procedural=p or count(1,1,0),storm=count(0,0,0),other=count(0,0,0)}}
end
local sky={path='mesh',s442SkyIsolation=false,s430Single=false}
local entries={}
for i=1,4 do
 local id='cirrus:world:'..i; local key='cirrus:'..id
 entries[key]={key=key,owner=id,family='cirrus',state='ready',
  textureA={},textureB={},recipe={family='cirrus'}}
end
local stats={resident=4,building=0}
local p=assert(m.provenance(entries,stats,ledger('observe'),sky,'CLEAR','cirrus','observe'))
assert(p.resident==4 and p.sourceKey=='s415:cirrus' and #p.ownerKeys==4)
assert(p.ownerKeys[1]=='cirrus:cirrus:world:1' and p.generated.submitted==4)
local original=entries['cirrus:cirrus:world:4']
entries['cirrus:cirrus:world:4']=nil
assert(not m.provenance(entries,stats,ledger('observe'),sky,'CLEAR','cirrus','observe'))
entries['cirrus:cirrus:world:4']=original
for _,mutation in ipairs({
 function() original.family='stratus' end,
 function() original.textureA=nil end,
 function() original.key='mismatched' end,
 function() original.owner='cirrus:world:3' end,
}) do
 local prev={family=original.family,textureA=original.textureA,key=original.key,owner=original.owner}
 mutation()
 assert(not m.provenance(entries,stats,ledger('observe'),sky,'CLEAR','cirrus','observe'))
 for k,v in pairs(prev) do original[k]=v end
end
assert(not m.provenance(entries,stats,ledger('observe'),sky,'RAIN','cirrus','observe'))
assert(not m.provenance(entries,{resident=3,building=0},ledger('observe'),sky,'CLEAR','cirrus','observe'))
assert(not m.provenance(entries,stats,ledger('hide-generated'),sky,'CLEAR','cirrus','observe'))
assert(not m.provenance(entries,stats,ledger('observe',count(4,1,0)),sky,'CLEAR','cirrus','observe'))
local ok,reason=m.effect(ledger('observe'), 'observe',false,sky)
assert(ok and reason=='ACTUALLY_SUBMITTED_OR_ABLATED')
ok,reason=m.effect(ledger('hide-generated',count(4,0,4)),'hide-generated',false,sky)
assert(ok and reason=='ACTUALLY_SUBMITTED_OR_ABLATED')
ok,reason=m.effect(ledger('hide-procedural',count(4,4,0),count(1,0,1)), 'hide-procedural',false,sky)
assert(ok and reason=='ACTUALLY_SUBMITTED_OR_ABLATED')
ok,reason=m.effect(ledger('hide-procedural',count(4,4,0),count(0,0,0)),'hide-procedural',false,sky)
assert(ok and reason=='UNTESTABLE_PROCEDURAL_ABSENT')
ok,reason=m.effect(ledger('hide-ordinary',count(4,0,4),count(0,0,0)),'hide-ordinary',false,sky)
assert(ok and reason=='UNTESTABLE_PROCEDURAL_ABSENT')
ok,reason=m.effect(ledger('hide-generated',count(4,3,1)), 'hide-generated',false,sky)
assert(not ok and reason=='R16F-ABLATABLE-SUBMISSIONS-NOT-ISOLATED')
ok,reason=m.effect(ledger('observe'), 'observe','host',{path='mesh',s430Single=false})
assert(not ok and reason=='host-sky-ablation-not-acknowledged')
ok,reason=m.effect(ledger('observe'),'observe','host', {path='host-s442-isolated',s430Single=false})
assert(ok)
ok,reason=m.effect(ledger('observe'),'observe','gradient-only',sky)
assert(not ok)
ok,reason=m.effect(ledger('observe'),'observe','gradient-only', {path='mesh',s442SkyIsolation='gradient-only'})
assert(ok)
local sourceTests=0
for _,g in ipairs({'yellow','crystal'}) do
 local s=read('research/native_s444_'..g..'_source_truth_pixel_gate.lua')
 local old=read('research/native_s443_'..g..'_matched_world_cloud_qa.lua')
 local helper='local function opt(k,v)'
 assert(s:find(helper,1,true) and s:find(helper,1,true)<s:find("opt('fronts','off')",1,true))
 assert(old:find(helper,1,true)<old:find("opt('fronts','off')",1,true))
 assert(s:find('NativeSourcePreflight444',1,true) and s:find('Weather.id',1,true))
 assert(s:find('WFX_S444_MATCHED_NATIVE_COMPLETE',1,true))
 assert(s:find('actualSourceEvidence=',1,true))
 for _,case in ipairs({'OBSERVE','NO_R16F_DRAWS','NO_PROCEDURAL_DRAWS',
 'NO_ORDINARY_VOLUMES','REGIONAL_NS_NEGATIVE','SKY_GRADIENT','SKY_HOST','RESTORED'}) do
  assert(s:find('S444_'..case,1,true))
 end
 sourceTests=sourceTests+1
end

-- Execute the actual driver prelude with STRICT mocks only: no host or screenshots.
local realRequire=require
local fp={blend=1,yaw=0,pitch=0,engaged=function() return true end}
local voxel={ready=true}
local config={fronts={enabled=true},legendary={enabled=false},force='CLEAR'}
local cloudStats={resident=0,building=1}
local Gen={entries={},MAX_OWNERS=12,stats=function() return cloudStats end}
local skyMock={_S442SkyIsolationTrial=false,invalidate=function()end,
 status=function()return {path='mesh',s442SkyIsolation=false,s430Single=false}end}
local Time={pin='DAY',hour=12}
local WX={_cin={_S442CloudLayerReport=function()return ledger('observe') end},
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
 NativeCloudMatch443={},NativeSourcePreflight444=m,CloudVolumeGenerator414=Gen}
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
 local f=assert(loadfile(root..'/research/native_s444_'..g..'_source_truth_pixel_gate.lua'))()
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
 sourceTests=sourceTests+1
end
_G.require=realRequire
print('S444_SOURCE_CONTRACT_PASS',sourceTests,'driver source/mock prelude cases; NO NATIVE SCREENSHOTS')
