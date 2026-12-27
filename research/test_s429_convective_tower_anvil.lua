-- S429 real source ownership/proxy/morphology regression; no host or ROM.
local root=assert(os.getenv('WFX_S429_SOURCE'),'WFX_S429_SOURCE missing')
local Cells=assert(loadfile(root..'/lib/RegionalConvectiveCells425.lua'))({})
local Morph=assert(loadfile(root..'/lib/RegionalConvectiveMorph429.lua'))({})
local function make(i)
  local key='front:OLIVINE:'..i;local owner=tostring(340000+i)..':8'
  local field={sourceKey=key,ownerKey=owner,worldOwned=true,coverage=.88,
    x=i*17,z=-i*13,rx=4500+i%25*60,rz=5700+i%23*43,low=225,high=485}
  local front={front=true,mode=2,key=owner,convective=.93}
  return field,front
end
local function equals(a,b)
  if type(a)~='table' or type(b)~='table' then return a==b end
  for i=1,#a do if not equals(a[i],b[i]) then return false end end
  return #a==#b
end
local count=0
for i=1,1000 do
  local f,r=make(i)
  local baseline=assert(Cells.build(f,r))
  local a=assert(Morph.build(f,r,baseline))
  local b=assert(Morph.build(f,r,baseline))
  assert(a.sourceKey==f.sourceKey and a.ownerKey==f.ownerKey)
  assert(a.worldOwned==true and equals(a.band,b.band))
  assert(a.band[1]==baseline.band[1] and a.band[2]>=baseline.band[2]+250)
  assert(a.band[3]==baseline.band[3] and a.band[4]==baseline.band[4])
  assert(Morph.qualified(a,baseline,r,{field=8},true,true))
  assert(not Morph.qualified(a,baseline,r,{field=2},true,true))
  assert(not Morph.qualified(a,baseline,r,{field=8},false,true))
  assert(not Morph.qualified(a,baseline,r,{field=8},true,false))
  for k=0,2 do
    local c=a['cell'..k];local d=baseline['cell'..k]
    assert(equals(c,d),'S429 must reuse immutable original S425 cell centers/scales')
  end
  local bounds=assert(Morph.bounds(a))
  for k=1,3 do
    local c=a['cell'..(k-1)];local box=bounds[k]
    assert(box[1]<c[1] and box[2]>c[1] and box[5]<c[2] and box[6]>c[2])
    assert(math.abs(box[2]-c[1]-4.35*c[3])<.0001)
    assert(math.abs(box[6]-c[2]-4.35*c[3])<.0001)
    assert(box[3]==a.band[1] and box[4]==a.band[2])
  end
  local copy={worldOwned=a.worldOwned,ownerKey=a.ownerKey,sourceKey=a.sourceKey,
    cell0=a.cell0,cell1=a.cell1,cell2=a.cell2,band=a.band}
  assert(Morph.qualified(copy,baseline,r,{field=8},true,true))
  copy.sourceKey='front:FALSE';assert(not Morph.qualified(copy,baseline,r,{field=8},true,true))
  count=count+1
end
local f,r=make(101)
local baseline=assert(Cells.build(f,r))
assert(not Morph.build(f,{front=true,mode=4,key=r.key,convective=1},baseline))
assert(not Morph.build(f,{front=true,mode=2,key='other:8'},baseline))
local falseField=make(102);falseField.sourceKey='front:WRONG'
assert(not Morph.build(falseField,r,baseline))
local a=assert(Morph.build(f,r,baseline));local falseFront={front=true,mode=2,key='wrong:8'}
assert(not Morph.qualified(a,baseline,falseFront,{field=8},true,true))
local mutated=assert(Morph.build(f,r,baseline));mutated.cell0={mutated.cell0[1],mutated.cell0[2],mutated.cell0[3]+1,mutated.cell0[4]}
assert(not Morph.qualified(mutated,baseline,r,{field=8},true,true))
assert(Morph.bounds(nil)==nil)
local src=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
local function contains(s) assert(src:find(s,1,true),'renderer missing '..s) end
contains('CinematicAtmos._S429ConvectiveTowerAnvilTrial=false')
contains('uniform float frontS429CbMorphology;')
contains('float wxS429OneCell(vec3 p,vec4 c)')
contains('if (frontS429CbMorphology>.5) return wxS429OneCell(p,c);')
contains('float lateral=frontS429CbMorphology>.5 ? 4.35 : 1.75;')
contains("V.safeCall(sh.send,sh,'frontS429CbMorphology',s429Enabled and 1 or 0)")
contains('Morph.qualified(f429,f425,r,owner,valid>0,')
contains('CinematicAtmos._S426DaughterOpticalTransportTrial==true and')
contains('hx=max(hx,abs(cell[1]-cx0)+4.35*cell[3])')
contains('hz=max(hz,abs(cell[2]-cz0)+4.35*cell[3])')
contains('nsTau*=1.0-smoothstep(.14,.52,winner.y)*.72;')
-- Preserve OLD exact physical source function after an OFF branch, no deleting baseline.
contains('float wxS425OneCell(vec3 p,vec4 c)')
contains('float glaciation=smoothstep(0.63,0.87,h);')
contains('float wxS424PhysicalNsDensity(vec3 p)')
local meta=assert(io.open(root..'/manifest.json')):read('*a')
assert(meta:find('"version": "8.5.7%-dev%.304"'))
print('WFX_S429_SOURCE_PASS',count,'world-owned deterministic tower/anvil fixtures, exact per-draw owner and 4.35x world proxy parity; original S425 when trial OFF')
