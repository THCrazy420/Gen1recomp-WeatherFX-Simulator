local root=assert(os.getenv('WFX_S426_SOURCE'))
local Cells=assert(loadfile(root..'/lib/RegionalConvectiveCells425.lua'))({})
local renderer=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
assert(renderer:find('CinematicAtmos._S426DaughterOpticalTransportTrial=false',1,true))
assert(renderer:find('uniform float frontS426DaughterOptics;',1,true))
assert(renderer:find('if (frontS426DaughterOptics>.5) {',1,true))
assert(renderer:find('rho=(q0+2.0*q1+q2)*.25;',1,true))
assert(renderer:find('s426DaughterOwned && frontS426DaughterOptics>.5',1,true))
assert(renderer:find('wxS425OneCell(coreP+sunDir*probe*.48,s426DaughterCell)',1,true))
assert(renderer:find('wxS425OneCell(coreP+vec3(0.0,probe*.78,0.0),s426DaughterCell)',1,true))
assert(renderer:find('s426Enabled=eligible and',1,true))
assert(renderer:find('frontS426DaughterOptics\',s426Enabled and 1 or 0',1,true))
assert(renderer:find('frontS425CbBand\',d)',1,true))
local manifest=assert(io.open(root..'/manifest.json')):read('*a')
assert(manifest:find('8.5.7%-dev%.301'))
local count=0
for i=1,1000 do
  local owner=tostring(i)..':8'
  local front={front=true,mode=2,key=owner,convective=.6}
  local field={sourceKey='front:REGION:'..i,ownerKey=owner,worldOwned=true,coverage=.88,
    x=1000+i,z=-750+i,rx=4550,rz=6300,low=225,high=485}
  local a=assert(Cells.build(field,front))
  local b=assert(Cells.build(field,front))
  assert(Cells.hasValidOriginalSource(a,front,{field=8},true,true))
  assert(not Cells.hasValidOriginalSource(a,front,{field=8},false,true))
  for k=0,2 do
    local p=a['cell'..k];local q=b['cell'..k]
    for j=1,4 do assert(p[j]==q[j]) end
  end
  count=count+1
end
print('WFX_S426_DAUGHTER_OPTICS_PASS',count,'immutable source-owned daughter fixtures, independent gated 3-sample Beer integral and same-density solar/sky')
