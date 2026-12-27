-- S418: no fake cloud render, but assert exact owner/source gate logic.
-- Lua 5.1-compatible pure module; extra native GPU A/B separately required.
local root=assert(os.getenv('WFX_S418_SOURCE'))
local M=assert(loadfile(root..'/lib/CloudPresentationArbitration418.lua'))()
local a,b,c,d={id='cloudA'},{id='cloudB'},{id='unrelated'},{id='dedicatedCu'}
local texA,texB={},{}
local good={_S404SourceProfile='s415:cirrocumulus',_S404DensityA=texA,
 _S404DensityB=texB,_S418GeneratedUniformAck=true}
M.beginFrame()
assert(M.owns(a)==false and M.owns(b)==false)
local region={key='cirrocumulus:s415:0:0:1',family='cirrocumulus',members={a,b}}
assert(M.claim(region,good)==true)
assert(M.owns(a) and M.owns(b) and not M.owns(c))
assert(M.stats().claims==2)
M.beginFrame()
assert(not M.owns(a) and not M.owns(b))
local negative={
 {region,{_S404SourceProfile='s415:cirrocumulus',_S404DensityA=texA,_S404DensityB=texB,_S418GeneratedUniformAck=false}},
 {region,{_S404SourceProfile='s415:stratus',_S404DensityA=texA,_S404DensityB=texB,_S418GeneratedUniformAck=true}},
 {region,{_S404SourceProfile='s415:cirrocumulus',_S404DensityA=texA,_S418GeneratedUniformAck=true}},
 {{key='bad',family='nimbostratus',members={a}},good},
 {{key='bad',family='cumulonimbus',members={a}},good},
 {{key='bad',family='cirrocumulus',front=true,members={a}},good},
 {{key='bad',family='cirrocumulus',_detachedWispOnly=true,members={a}},good},
 {{key='bad',family='cirrocumulus',_S209CuBank=true,members={a}},good},
 {{key=nil,family='cirrocumulus',members={a}},good},
 {{key='bad',family='cirrocumulus',members={}},good},
}
for i,pair in ipairs(negative) do
 local ok=M.claim(pair[1],pair[2]);assert(not ok and not M.owns(a),'false source claim '..i)
end
local cuRegion={key='cu:s136:independent',family='cumulus',_S136CuOwner=d}
local cuSource={_S404SourceProfile='s415:cumulus',_S404DensityA=texA,
 _S404DensityB=texB,_S418GeneratedUniformAck=true}
assert(M.claim(cuRegion,cuSource)==true and M.owns(d) and not M.owns(a))
M.beginFrame();assert(not M.owns(d) and M.stats().claims==0)
local ordinary={'cirrus','cirrocumulus','cirrostratus','altocumulus','altostratus','cumulus','stratocumulus','stratus'}
for _,family in ipairs(ordinary) do
 local member={family=family};local r={key='world:'..family,family=family,members={member}}
 local st={_S404SourceProfile='s415:'..family,_S404DensityA=texA,
   _S404DensityB=texB,_S418GeneratedUniformAck=true}
 assert(M.claim(r,st)==true and M.owns(member),'genus claim '..family)
 M.beginFrame();assert(not M.owns(member),'old frame retained '..family)
end
print('WFX_S418_PRESENTATION_ARBITRATION_PASS',#ordinary,'genera',#negative,'fail-closed cases','original identities only')
