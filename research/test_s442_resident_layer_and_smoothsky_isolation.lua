-- S442 private source-only regression. Native GPU pixels are NOT tested here.
local root=assert(os.getenv('WFX_SOURCE'))
local function read(path)
 local f=assert(io.open(root..'/'..path,'rb'));local s=f:read('*a');f:close();return s
end
local cin=read('lib/voxel_atmos/CinematicAtmos.lua')
local sky=read('lib/SmoothSky.lua')
local manifest=read('manifest.json')
assert(manifest:find('8.5.7%-dev%.317'))
for _,needle in ipairs({
  "CinematicAtmos._S442CloudLayerIsolationMode = 'off'",
  "V.require('CloudLayerIsolation442')",
  "CinematicAtmos._s442CloudLayerIsolation.beginFrame(",
  "CinematicAtmos._s442CloudLayerIsolation.allow(r,st)",
  "CinematicAtmos._s442CloudLayerIsolation.record(r,st,drawOk,s182Empty)",
  "drawOk=false;drawErr='S442 diagnostic skipped renderer submission'",
  "CinematicAtmos._S442CloudLayerReport()",
  "CinematicAtmos._s418Presentation.claim(r,st)",
  "CinematicAtmos._S441CloudPresentationAuditTrial = false",
}) do assert(cin:find(needle,1,true),'missing native integration: '..needle) end
for _,needle in ipairs({
  'SmoothSky._S442SkyIsolationTrial=false',
  "SmoothSky._S442SkyIsolationTrial=='host'",
  "SmoothSky._S442SkyIsolationTrial~='gradient-only'",
  "SmoothSky._S442SkyIsolationTrial=='regional-ns-off'",
  '_s422Material[1]=0',
}) do assert(sky:find(needle,1,true),'missing sky gating: '..needle) end
local M=assert(loadfile(root..'/lib/CloudLayerIsolation442.lua'))()
local families={'cirrus','cirrostratus','cirrocumulus','altocumulus',
 'altostratus','stratocumulus','stratus','cumulus'}
assert(#M.FAMILIES==8)
local state={_S404DensityA={},_S404DensityB={},_S418GeneratedUniformAck=true}
local tests=0
for _,f in ipairs(families) do
 local region={key='ambient:'..f..':1',family=f,front=false}
 state._S404SourceProfile='s415:'..f
 assert(M.classify(region,state)=='generated')
 for _,mode in ipairs({'off','observe','hide-generated','hide-procedural','hide-ordinary'}) do
  M.beginFrame(mode)
  local allowed=M.allow(region,state)
  assert(allowed==(mode~='hide-generated' and mode~='hide-ordinary'))
  M.record(region,state,allowed,false)
  local c=M.snapshot().families[f].generated
  assert(c.attempted==1 and c.submitted==(allowed and 1 or 0) and c.ablation==(allowed and 0 or 1))
  assert(M.snapshot().nativePixelProof==false and M.snapshot().artApproved==false)
  tests=tests+1
 end
 local bad={_S404SourceProfile='s415:'..f,_S404DensityA={},_S418GeneratedUniformAck=true}
 M.beginFrame('hide-procedural')
 for _,s in ipairs({bad,{_S404SourceProfile='s415:'..f,_S404DensityA={},_S404DensityB={},_S418GeneratedUniformAck=false},{_S404SourceProfile='s415:wrong',_S404DensityA={},_S404DensityB={},_S418GeneratedUniformAck=true},{}}) do
  assert(M.classify(region,s)=='procedural' and not M.allow(region,s))
  M.record(region,s,false,false)
  tests=tests+1
 end
 local c=M.snapshot().families[f].procedural
 assert(c.ablation==4 and c.attempted==4)
 M.beginFrame('hide-generated'); M.record(region,state,true,true)
 assert(M.snapshot().families[f].generated.empty==1)
 assert(M.snapshot().families[f].generated.submitted==0)
 tests=tests+1
end
local severe={{family='cirrus',front=true,key='detached:wisp'},
 {family='nimbostratus',front=true,key='storm:ns'},
 {family='cumulonimbus',front=true,key='storm:cb'},
 {family='UNKNOWN',key='unrelated'}}
for _,mode in ipairs({'hide-generated','hide-procedural','hide-ordinary'}) do
 M.beginFrame(mode)
 for _,r in ipairs(severe) do
  assert(M.allow(r,state),'failed to protect independent storm/other route')
  M.record(r,state,true,false)
 end
 local v=M.snapshot();assert(v.counts.storm.submitted==3 and v.counts.other.submitted==1)
 assert(v.counts.generated.submitted==0 and v.counts.procedural.ablation==0)
 tests=tests+4
end
M.beginFrame('not-a-mode');assert(M.mode=='off')
assert(M.allow({family='cirrus'},state))
M.record({family='cirrus'},state,false,false)
assert(M.snapshot().counts.procedural.failed==1)
tests=tests+1
-- Mock the actual SmoothSky entrypoint without claiming GPU shader execution.
local calls={draw=0,shaderNonNil=0,newShader=0,sends={}}
local shader={send=function(_,name,v)
 if type(v)=='table' then
  local copy={};for i=1,#v do copy[i]=v[i] end;calls.sends[name]=copy
 else calls.sends[name]=v end
end}
local graphics={
 newShader=function() calls.newShader=calls.newShader+1;return shader end,
 newMesh=function(verts) return {setVertices=function() end,release=function() end} end,
 draw=function() calls.draw=calls.draw+1 end,
 setShader=function(v) if v then calls.shaderNonNil=calls.shaderNonNil+1 end end,
 getShader=function() return nil end,
 setBlendMode=function() end,getBlendMode=function() return 'alpha','alphamultiply' end,
 setDepthMode=function() end,getDepthMode=function() return 'lequal',false end,
 setColor=function() end,getColor=function() return 1,1,1,1 end,
}
_G.love={graphics=graphics}
local chosen={sourceKey='storm:ns',coverage=.65}
local modules={
 Settings={get=function() return 'on' end},
 Config={get=function() return {celestial={smoothSky=true}} end},
 WeatherLightingState={peek=function()return {sunDirection={1,0,0},moonDirection={0,0,1},sunwardColor={1,1,1},fogColor={.6,.6,.8}} end,skyDirectionalWeights=function()return 1,0 end},
 StormCells={_S420RegionalStormTrial=true},
 DramalessAtmos={_cin={_S421RegionalOvercastTrial=true}},
 DistantWeather={items=function()return {chosen},1 end,observerWorld=function()return 0,0 end},
 RegionalNsVolume422={choose=function()return chosen end,uniforms=function()return {0,0,1000,1000},{.8,.1,120,310} end},
}
local V={require=function(name)return assert(modules[name],'unexpected require '..tostring(name)) end}
local S=assert(loadfile(root..'/lib/SmoothSky.lua'))(V)
S._S422RegionalNsVolumeTrial=true
local skyColors={bands={{.2,.4,.8},{.5,.8,1}}}
local ctx={world3d=true,opaque=true,viewX=1,viewZ=0,horizonY=80,
  fovY=1.14,eyeY=120}
assert(S.draw(160,144,skyColors,144,ctx))
assert(calls.shaderNonNil==1 and calls.sends.ns422Material[1]==.8)
local originalSerial=S.status().drawSerial
S._S442SkyIsolationTrial='regional-ns-off'
assert(S.draw(160,144,skyColors,144,ctx))
assert(calls.sends.ns422Material[1]==0 and S.status().s442NsSuppressed)
assert(S.status().s422Source=='storm:ns') -- no source identity mutation
local shaderBefore=calls.shaderNonNil
S._S442SkyIsolationTrial='gradient-only'
assert(S.draw(160,144,skyColors,144,ctx))
assert(calls.shaderNonNil==shaderBefore,'gradient isolation applied directional shader')
local drawsBefore,serialBefore=calls.draw,S.status().drawSerial
S._S442SkyIsolationTrial='host'
assert(S.draw(160,144,skyColors,144,ctx)==false)
assert(calls.draw==drawsBefore and S.status().drawSerial==serialBefore)
assert(S.status().path=='host-s442-isolated')
S._S442SkyIsolationTrial=false
assert(S.draw(160,144,skyColors,144,ctx))
assert(calls.sends.ns422Material[1]==.8 and not S.status().s442NsSuppressed)
assert(S.status().drawSerial>originalSerial)
S.invalidate();assert(S.status().drawSerial==0)
print('S442_CLOUD_SKY_LAYER_SOURCE_REGRESSION_PASS',tests,'cloud routes + five SmoothSky states; native pixel proof still pending')
