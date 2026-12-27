-- S443 native test-support regression; no GPU, game host, or pixel proof.
local root=assert(os.getenv('WFX_SOURCE'))
local function read(f)
 local h=assert(io.open(root..'/'..f,'rb'));local s=h:read('*a');h:close();return s
end
local cin=read('lib/voxel_atmos/CinematicAtmos.lua')
local sky=read('lib/SmoothSky.lua')
local manifest=read('manifest.json')
assert(manifest:find('8.5.7%-dev%.318'))
assert(cin:find("proof.s442SkyIsolation~='host'",1,true),
  'host-only sky A/B must NOT mint a stale S430 sky-source ticket')
assert(cin:find("proof.path~='host'",1,true))
assert(sky:find("SmoothSky._lastPath='host-s442-isolated'",1,true))
assert(sky:find("SmoothSky._S430LastSingleEnabled=false",1,true))
-- Prove the previous boolean gate incorrectly accepted stale host sky status.
local function previousAllows(p)
 return p and p.path~='host' and type(p.drawSerial)=='number' and
   p.drawSerial>0
end
local function s443Allows(p)
 return p and p.s442SkyIsolation~='host' and p.path~='host' and
   type(p.drawSerial)=='number' and p.drawSerial>0
end
local host={path='host-s442-isolated',s442SkyIsolation='host',drawSerial=128}
assert(previousAllows(host)==true,'test precondition: former bug must reproduce')
assert(not s443Allows(host),'host-sky ablation must deny stale physical lease')
for _,p in ipairs({
 {path='mesh',s442SkyIsolation=false,drawSerial=128},
 {path='fallback',s442SkyIsolation='gradient-only',drawSerial=3},
 {path='mesh',s442SkyIsolation='regional-ns-off',drawSerial=4},
}) do assert(s443Allows(p),'valid prior sky should remain accepted') end
for _,p in ipairs({
 {path='host',s442SkyIsolation=false,drawSerial=4},
 {path='host-s442-isolated',s442SkyIsolation='host',drawSerial=4},
 {path='mesh',s442SkyIsolation=false,drawSerial=0},
}) do assert(not s443Allows(p)) end

local M=assert(loadfile(root..'/lib/NativeCloudMatch443.lua'))()
local function input()
 return {map='ROUTE_40',family='cirrus',palette='redpp',weather='CLEAR',
  timePin='DAY',worldX=325,worldZ=-531,eyeY=21.2,
  yaw=3.14,pitch=-.34,hour=12,simTime=200.5,resident=4,
  ownerKeys={'cirrus:world:4','cirrus:world:2','cirrus:world:1','cirrus:world:3'},
  sourceKey='s415:cirrus',skySourceKey=''}
end
local anchor=assert(M.capture(input()))
assert(anchor.pixelProof==false and anchor.simulationFrozen==false)
local t=0
for _,delta in ipairs({0,.00001,.05,.24,.25}) do
 local v=input();v.worldX=v.worldX+delta
 local now=assert(M.capture(v));assert(M.compare(anchor,now));t=t+1
end
local cases={
 {'map','NEW_MAP'}, {'family','cumulus'}, {'palette','original'},
 {'weather','STORM'}, {'timePin','NIGHT'}, {'worldX',325.3},
 {'worldZ',-531.3}, {'eyeY',22.5}, {'yaw',3.15}, {'pitch',-.35},
 {'hour',12.03}, {'simTime',204.6},{'simTime',199.4},
 {'resident',3}, {'sourceKey','s415:cumulus'},
 {'skySourceKey','world:storm:fake'} }
for _,case in ipairs(cases) do
 local v=input();v[case[1]]=case[2]
 local result=M.capture(v)
 if result then
  local ok,why=M.compare(anchor,result)
  assert(not ok,'unqualified drift passed '..case[1])
  assert(type(why)=='string' and #why>0)
 else assert(case[1]=='resident') end
 t=t+1
end
local v=input();v.ownerKeys={'cirrus:world:1','cirrus:world:2','cirrus:world:3','changed-owner'}
local changed=assert(M.capture(v))
assert(not M.compare(anchor,changed),'changed source owners must fail')
v=input();v.ownerKeys={'repeat','repeat','other','more'}
assert(M.capture(v)==nil,'duplicate owner source IDs must fail')
v=input();v.worldX=0/0;assert(M.capture(v)==nil)
v=input();v.ownerKeys={};assert(M.capture(v)==nil)
v=input();v.simTime=201.8
local ok,why,dt=M.compare(anchor,assert(M.capture(v)))
assert(ok and dt>1 and dt<2 and why=='matched-pose-owners-with-live-clock')
for _,g in ipairs({'yellow','crystal'}) do
 local script=read('research/native_s443_'..g..'_matched_world_cloud_qa.lua')
 for _,part in ipairs({'NativeCloudMatch443',
  'S443_OBSERVE','S443_NO_R16F_DRAWS','S443_NO_PROCEDURAL_DRAWS',
  'S443_NO_ORDINARY_VOLUMES','S443_REGIONAL_NS_NEGATIVE',
  'S443_SKY_GRADIENT','S443_SKY_HOST','S443_RESTORED',
  'WFX_S443_MATCHED_NATIVE_COMPLETE','matched(label..\'-after\')'}) do
  assert(script:find(part,1,true),'native stage missing '..part..' in '..g)
 end
 assert(script:find("assert(ready,'S443: real generated cirrus source did not become resident')",1,true))
end
print('S443_MATCHED_WORLD_SOURCE_REGRESSION_PASS',t,
  'scene/owner cases, stale sky lease veto, both native drivers prepared; native pixel QA pending')
