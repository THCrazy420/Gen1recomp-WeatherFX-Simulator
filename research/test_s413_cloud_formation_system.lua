-- S413 system QA: 10 WMO genera, persistent world identity, multiple individuals,
-- weather inputs, lifecycle, bounded geometry and RNG/camera independence.
local source=assert(loadfile('lib/CloudFormationSystem413.lua'))
local F=assert(source({}))
local seen={};local samples=0;local unique=0;local nchange=0
local diagnostics={}
assert(#F.FAMILIES==10)
for _,family in ipairs(F.FAMILIES) do
  local signatures={}
  local lobeCounts={}
  for i=1,36 do
    local owner={ix=i-12,iz=i*3-26,genomeFormationSeed=91,
      humidity=.28+(i%6)*.12,visualStorm=(i%8)/8,
      vShear=(i%7)/7,visualHumidity=.28+(i%6)*.12}
    local g={baseComplexity=(i%9)/9}
    local r=assert(F.derive(owner,family,g))
    local repeatA=assert(F.derive(owner,family,g))
    assert(r.key==repeatA.key and r.hash==repeatA.hash)
    assert(r.count==repeatA.count and r.count>=2 and r.count<=8)
    assert(r.lobes[1].x==repeatA.lobes[1].x and r.lobes[r.count].radius==repeatA.lobes[r.count].radius)
    local key=family..':'..tostring(r.hash)..':'..tostring(r.count)..':'..string.format('%.4f',r.lobes[1].x)
    assert(not signatures[key],'duplicate identical cloud phenotype in family '..family)
    signatures[key]=true;unique=unique+1
    lobeCounts[r.count]=true
    local moved=false
    for k=1,19 do
      local px=-.66+(k-1)*.073;local py=-.42+(k-1)*.044;local pz=.32-(k-1)*.038
      local a,y,c,w,h,alpha=F.remap(r,k,px,py,pz,.28,.36,.5,k<6 and 'core' or 'edge')
      assert(a==a and y==y and c==c and w==w and h==h and alpha==alpha)
      assert(math.abs(a)<=1.2 and math.abs(y)<=1.2 and math.abs(c)<=1.2)
      assert(w>=.04 and w<=1.3 and h>=.03 and h<=1.3 and alpha>=0 and alpha<=1)
      if math.abs(a-px)+math.abs(y-py)+math.abs(c-pz)>.001 then moved=true end
      samples=samples+1
    end
    assert(moved,'no geometry generation in '..family)
    local e0=F.lifecycle(r,0);local e1=F.lifecycle(r,.55);local e2=F.lifecycle(r,1)
    assert(e0.condensation<e1.condensation and e2.condensation<e1.condensation)
    assert(e0.owner==r.key and e1.owner==r.key)
    assert(e2.entrainment>e1.entrainment)
    if i%5==0 then
      -- No camera or map entered this pure world-identity recipe. Draw/cull
      -- history and call order must be immaterial.
      owner.camera={999,888,777};owner.map='TEST_ROUTE_CHANGED'
      local ag=F.derive(owner,family,g)
      assert(r.hash==ag.hash and r.lobes[1].x==ag.lobes[1].x)
    end
  end
  local distinct=0;for _ in pairs(lobeCounts) do distinct=distinct+1 end
  assert(distinct>=2,'insufficient different macro architectures in '..family)
  diagnostics[family]={unique=36,macroCountVariants=distinct}
end
local frontA={_frontVolumeOwnerKey='STORMCELL:8:12123',_frontCompositeLayer='low',ix=0,iz=4,cloudSeed=12123}
local frontB={_frontVolumeOwnerKey='STORMCELL:9:12123',_frontCompositeLayer='low',ix=0,iz=4,cloudSeed=12123}
local frontC={_frontVolumeOwnerKey='STORMCELL:8:12123',_frontCompositeLayer='high-ice',ix=0,iz=4,cloudSeed=12123}
assert(F.derive(frontA,'cumulonimbus').key~=F.derive(frontB,'cumulonimbus').key)
assert(F.derive(frontA,'cumulonimbus').key~=F.derive(frontC,'cumulonimbus').key)
assert(not F.derive(frontA,'unknown'))
-- Stable, continuous age response; no clock or RNG owned by this module.
local p=F.derive(frontA,'cumulonimbus')
local last=0
for age=0,1000 do
  local state=F.lifecycle(p,age/1000)
  assert(state.condensation>=0 and state.condensation<=1)
  assert(state.entrainment>=0 and state.entrainment<=1)
  if age<340 then assert(state.condensation+1e-12>=last) end
  last=state.condensation
end
print('S413_SYSTEM_PASS WMO=10 distinct_owners='..unique..' generated_puff_samples='..samples)
for _,f in ipairs(F.FAMILIES) do print('S413_FAMILY '..f..' variants='..diagnostics[f].unique..' macro_counts='..diagnostics[f].macroCountVariants) end
