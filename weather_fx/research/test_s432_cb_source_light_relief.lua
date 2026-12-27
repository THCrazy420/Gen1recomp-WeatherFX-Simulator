-- S432 source-registered solar/sky material relief, default OFF.
local root=assert(os.getenv('WFX_S432_SOURCE'),'WFX_S432_SOURCE missing')
local load=function(n) return assert(loadfile(root..'/lib/'..n..'.lua'))({}) end
local Cells=load('RegionalConvectiveCells425')
local Morph=load('RegionalConvectiveMorph429')
local Split=load('RegionalConvectiveSupport431')
local New=load('RegionalConvectiveLight432')
local n=0
for i=1,1200 do
  local source='front:OLIVINE:'..i
  local owner=tostring(340000+i)..':8'
  local region={sourceKey=source,ownerKey=owner,worldOwned=true,
    coverage=.88,x=i*17,z=-i*13,rx=4500+i%25*60,rz=5700+i%23*43,low=225,high=485}
  local front={front=true,mode=2,key=owner,convective=.93}
  local old=assert(Cells.build(region,front));local tower=assert(Morph.build(region,front,old))
  assert(Split.qualified(tower,old,front,{field=8},true,true,true))
  assert(New.qualified(tower,old,front,{field=8},true,true,true))
  assert(not New.qualified(tower,old,front,{field=8},true,true,false))
  assert(not New.qualified(tower,old,front,{field=8},false,true,true))
  assert(not New.qualified(tower,old,front,{field=8},true,false,true))
  assert(not New.qualified(tower,old,front,{field=9},true,true,true))
  local wrong={worldOwned=true,sourceKey='wrong',ownerKey=owner,band=tower.band,
    cell0=tower.cell0,cell1=tower.cell1,cell2=tower.cell2}
  assert(not New.qualified(wrong,old,front,{field=8},true,true,true))
  local detached={front=true,mode=2,key=owner,_detachedWispOnly=true}
  assert(not New.qualified(tower,old,detached,{field=8},true,true,true))
  local brighter=assert(New.relief(.32,.05,.50,.8,.9,.90))
  local darker=assert(New.relief(.32,.50,.05,.2,.2,.90))
  assert(brighter>1 and darker<1 and brighter<=1.33 and darker>=.81)
  assert(math.abs(assert(New.relief(.3,.1,.5,.7,0,.8))-1)<.11)
  n=n+1
end
local code=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
local function has(v)assert(code:find(v,1,true),'missing S432 source '..v)end
has('CinematicAtmos._S432ConvectiveLightReliefTrial=false')
has('uniform float frontS432CbLightRelief;')
has('float behind=wxS429OneCell(coreP-sunDir*probe*.48,s426DaughterCell);')
has('if (s426DaughterOwned && frontS426DaughterOptics>.5)')
has('Light432.qualified(f429,f425,r,owner,valid>0,')
has("V.safeCall(sh.send,sh,'frontS432CbLightRelief',s432Enabled and 1 or 0)")
has('coreColor*=1.0+relief;')
local metadata=assert(io.open(root..'/manifest.json')):read('*a')
assert(metadata:find('"version": "8.5.7%-dev%.307"'))
print('WFX_S432_SOURCE_RELIEF_PASS',n,'source-only exact original Field8 3D density directional relief / OFF preserves S431')
