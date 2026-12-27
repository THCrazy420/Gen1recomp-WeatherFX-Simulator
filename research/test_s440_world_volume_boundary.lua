-- S440 PRIVATE source regression, not a screenshot or perceptual approval.
local root=assert(os.getenv('WFX_S440_SOURCE') or os.getenv('WFX_SOURCE'))
local src=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua','rb')):read('*a')
local manifest=assert(io.open(root..'/manifest.json','rb')):read('*a')
local names={'cirrus','cirrostratus','cirrocumulus','altocumulus',
  'altostratus','stratocumulus','stratus','cumulus'}
assert(manifest:find('8.5.7%-dev%.315'))
for _,needle in ipairs({
 'CinematicAtmos._S440GeneratedSourceBoundaryTrial = false',
 'uniform float s440GeneratedBoundaryFeather;',
 'V.safeCall(sh.send,sh,\'s440GeneratedBoundaryFeather\',0)',
 'CinematicAtmos._S440GeneratedSourceBoundaryTrial==2 and 2 or 1',
 'st._S440BoundaryUniformAck=',
 'st._S418GeneratedUniformAck=st._S440BoundaryUniformAck',
 "V.safeCall(sh.send,sh,'s415AmbientGeneratedValid',0)",
 'genuine*=lateral*vertical;',
 'if (s440GeneratedBoundaryFeather>0.5)',
 'if (s440GeneratedBoundaryFeather>1.5) genuine=0.0;',
 'CinematicAtmos._S440GeneratedSourceBoundaryTrial==2',
 'float lateral=smoothstep(0.018,0.130,min(faceDistance.x,faceDistance.z));',
 'float vertical=smoothstep(0.024,0.155,faceDistance.y);',
}) do assert(src:find(needle,1,true),'missing source contract '..needle) end
local grammar=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local route=assert(loadfile(root..'/lib/CloudRouteContractS403.lua'))()
local modules={CloudFormationSystem413=grammar,CloudRouteContractS403=route,CloudAnatomy419={SUPPORTED={}}}
local stub={require=function(n)return assert(modules[n],n) end}
local gen=assert(loadfile(root..'/lib/CloudVolumeGenerator414.lua'))(stub)
local binding=assert(loadfile(root..'/lib/CloudVolumeBinding415.lua'))(stub)
local function smooth(u)
  if u<=0 then return 0 end;if u>=1 then return 1 end;return u*u*(3-2*u)
end
local function edge(uv)
  local x,y,z=uv[1],uv[2],uv[3]
  local side=math.min(x,1-x,z,1-z)
  local top=math.min(y,1-y)
  return smooth((side-.018)/(.130-.018))*smooth((top-.024)/(.155-.024))
end
local eps=1e-9
local zero={{0,.5,.5},{1,.5,.5},{.5,0,.5},{.5,1,.5},{.5,.5,0},{.5,.5,1}}
for _,uv in ipairs(zero) do assert(edge(uv)==0,'cube face was not zero') end
for _,uv in ipairs({{.5,.5,.5},{.2,.5,.2},{.5,.25,.5}}) do assert(math.abs(edge(uv)-1)<eps,'incorrect untouched core') end
for _,uv in ipairs({{.02,.5,.4},{.04,.5,.5},{.07,.5,.5},{.115,.5,.5}}) do
 assert(edge(uv)>=0 and edge(uv)<=1,'unbounded feather')
 assert(math.abs(edge(uv)-edge({1-uv[1],uv[2],uv[3]}))<eps,'x face is asymmetric')
 assert(math.abs(edge(uv)-edge({uv[1],uv[2],1-uv[3]}))<eps,'z face is asymmetric')
end
local last=0
for i=0,100 do local v=edge({i/100*.13,.5,.5});assert(v+1e-9>=last,'non-monotone source boundary');last=v end
local owners=0
for _,family in ipairs(names) do
 local mode=assert(route.families[family]).mode
 local owner='source:fixed:1337:'..family
 local profile=assert(gen.recipe(owner,family,{humidity=.74,shear=.39,convection=.62}))
 local r={family=family,mode=mode,front=false,key=owner,_S415StableOwner=true}
 assert(binding.qualify(r,false).family==family,'wrong 3D source owner')
 assert(gen.sample(profile,0,0,0,0)>=0,'no 3D sample')
 local central=edge({.5,.5,.5});assert(central==1)
 owners=owners+1
end
assert(not binding.qualify({family='nimbostratus',mode=2,front=true,key='world-storm'},true))
assert(not binding.qualify({family='cumulonimbus',mode=9,front=true,key='world-storm'},true))
print('S440_8_FAMILY_3D_WORLD_BOUNDARY_SOURCE_QA_PASS',owners,'original genuses retained; six faces fade; storm excluded; OFF exact')
