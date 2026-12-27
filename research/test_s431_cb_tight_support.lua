-- S431 PRIVATE source-bound 3D support regression, original host/assets untouched.
local root=assert(os.getenv('WFX_S431_SOURCE'),'WFX_S431_SOURCE missing')
local Cells=assert(loadfile(root..'/lib/RegionalConvectiveCells425.lua'))({})
local Morph=assert(loadfile(root..'/lib/RegionalConvectiveMorph429.lua'))({})
local New=assert(loadfile(root..'/lib/RegionalConvectiveSupport431.lua'))({})
local function make(i)
  local key='front:OLIVINE:'..i;local owner=tostring(340000+i)..':8'
  local field={sourceKey=key,ownerKey=owner,worldOwned=true,coverage=.88,
    x=i*17,z=-i*13,rx=4500+i%25*60,rz=5700+i%23*43,low=225,high=485}
  local front={front=true,mode=2,key=owner,convective=.93}
  return field,front
end
local n=0
for i=1,1200 do
  local field,front=make(i)
  local old=assert(Cells.build(field,front));local tower=assert(Morph.build(field,front,old))
  assert(New.qualified(tower,old,front,{field=8},true,true,true))
  assert(not New.qualified(tower,old,front,{field=8},true,true,false))
  assert(not New.qualified(tower,old,front,{field=2},true,true,true))
  assert(not New.qualified(tower,old,front,{field=8},false,true,true))
  assert(not New.qualified(tower,old,front,{field=8},true,false,true))
  local renamed={worldOwned=true,sourceKey='wrong',ownerKey=tower.ownerKey,band=tower.band,
    cell0=tower.cell0,cell1=tower.cell1,cell2=tower.cell2}
  assert(not New.qualified(renamed,old,front,{field=8},true,true,true))
  local detached={front=true,mode=2,key=front.key,_detachedWispOnly=true}
  assert(not New.qualified(tower,old,detached,{field=8},true,true,true))
  for k=0,2 do
    local c=tower['cell'..k];local s=assert(New.supports(tower,k))
    local root=s.body;local cap=s.anvil
    local h=tower.band[2]-tower.band[1]
    assert(root[1]==-1.80*c[3] and root[4]==1.80*c[3])
    assert(cap[3]==-2.40*c[3] and cap[6]==4.45*c[3])
    assert(root[5]==cap[2] and cap[5]==h)
    assert(math.abs(root[5]/h-.58)<1e-10)
    assert(root[2]==0 and root[3]==-1.80*c[3])
    assert(cap[1]==-2.45*c[3] and cap[4]==2.45*c[3])
  end
  n=n+1
end
local cin=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
local function contains(s) assert(cin:find(s,1,true),'missing shader/owner gate '..s) end
contains('CinematicAtmos._S431ConvectiveSupportIntegratorTrial=false')
contains('uniform float frontS431CbSplitSupport;')
contains('vec2 wxS431CellClip(vec3 ray,float lo,float hi,vec4 c,bool upper)')
contains('float tau=min(6.0,root.x+crown.x);')
contains('return wxS431CellSegment(ray,lo,hi,c);')
contains('float lateral=frontS429CbMorphology>.5 ? 4.35 : 1.75;')
contains("V.safeCall(sh.send,sh,'frontS431CbSplitSupport',s431Enabled and 1 or 0)")
contains('Sky431._S430SingleRegionalPresentationTrial==true')
contains('S431.qualified(f429,f425,r,owner,valid>0,')
contains('float wxS429OneCell(vec3 p,vec4 c)')
local meta=assert(io.open(root..'/manifest.json')):read('*a')
assert(meta:find('"version": "8.5.7%-dev%.306"'))
print('WFX_S431_CB_TIGHT_SUPPORT_PASS',n,'world-owned direct VDB Field8 owner gates and disjoint stem/anvil real 3D supports; OFF preserves S429 integrator')
