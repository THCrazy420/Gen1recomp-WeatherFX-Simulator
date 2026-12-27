local path=(arg and arg[1] and arg[1]..'/lib/') or 'lib/'
local R=assert(loadfile(path..'CloudRouteContractS403.lua'))()
local C=assert(loadfile(path..'CloudArchitecture.lua'))({require=function() return {} end})
local ok,why=R.checkTaxonomy(C)
assert(ok,why)
local count=0
for family,r in pairs(R.families) do
  count=count+1
  assert(C.systemForFamily(family)==r.system,family..' Director mismatch')
  local producer=assert(R.producerForFamily(family))
  assert(producer==(r.system=='front-storm' and 'stormcell-front-volume' or (family=='cumulus' and 'source-owned-cumulus-volume' or 'family-aggregated-resident-volume')),family..' producer mismatch')
  local eligible=R.ambientEligible(family,false,true)
  assert(eligible==(r.system=='ambient'),family..' owner route misclassified')
  assert(R.ambientEligible(family,true,true,false)==false,'front went flat: '..family)
  local permitted=R.ambientEligible(family,true,true,true)
  assert(permitted==(r.system=='ambient'),'wrong front-associated volume '..family)
  assert(R.ambientEligible(family,false,false)==true,'legacy mode lost '..family)
  local region={mode=r.mode,family=family,front=false}
  local out=R.inspect(region,nil,{frontTierActive=false})
  assert(out.status=='PASS',family..' should work in legacy')
  out=R.inspect(region,nil,{frontTierActive=true})
  assert((out.status=='PASS')==(r.system=='ambient'),family..' owner contract fail')
  region.mode=(r.mode+1)%10
  assert(R.inspect(region,nil,{frontTierActive=false}).status=='FAIL','wrong shader path not detected '..family)
  local front={front=true,family=family,mode=r.mode,key='1:8'}
  if family=='nimbostratus' or family=='cumulonimbus' then
    if family=='cumulonimbus' then front.mode=4 end
    assert(R.inspect(front,{field=8},{frontTierActive=true}).status=='PASS',family..' front route')
  else
    assert(R.inspect(front,{field=8}).status=='FAIL',family..' illegally in StormCell')
  end
end
assert(count==10)
local field8={front=true,family='nimbostratus',mode=2,key='42:8'}
local opts={requireVdb=true,vdbReady=true,requireS88=true,s88Ready=true,requireOrdered=true,orderedReady=true}
assert(R.field8CoreEligible(field8,{field=8},opts))
local function blocked(r,o,x)
  local yes=R.field8CoreEligible(r,o,x or opts)
  assert(not yes,'wrongly authorized Field8 source')
end
for field in pairs(R.validStormFields) do
  if field==8 then assert(R.field8CoreEligible(field8,{field=field},opts))
  else
    blocked(field8,{field=field})
    local safe=R.inspect({front=true,family='nimbostratus',mode=2,key='42:'..field},
      {field=field},{frontTierActive=true})
    assert(safe.status=='PASS' and safe.material=='rain-shield-with-field-'..field,
      'wrong non-Field8 genus pipeline '..field)
  end
end
assert(R.inspect({front=true,family='nimbostratus',mode=2,key='bad'},{field=13}).status=='FAIL')
blocked(field8,{field=2})
blocked(field8,{field=6})
blocked({front=true,family='cumulonimbus',mode=9,key='42:8'},{field=8})
blocked({front=true,family='cumulonimbus',mode=4,key='42:8'},{field=8})
blocked({front=false,family='nimbostratus',mode=2,key='42:8'},{field=8})
blocked({front=true,family='nimbostratus',mode=2,_detachedWispOnly=true,key='42:8'},{field=8})
blocked(field8,{field=8},{requireVdb=true,vdbReady=false})
blocked(field8,{field=8},{requireS88=true,s88Ready=false})
blocked(field8,{field=8},{requireOrdered=true,orderedReady=false})
assert(R.inspect({front=true,mode=2,family='nimbostratus',key='42:8'},{field=8}).embedded=='cumulonimbus')
assert(R.inspect({front=true,mode=2,family='nimbostratus',key='42:6'},{field=6}).material=='rain-shield-with-field-6')
assert(R.inspect({front=true,mode=4,family='cumulonimbus',key='42:8'},{field=8}).status=='PASS')
assert(R.inspect({front=true,mode=4,_detachedWispOnly=true,family='cumulonimbus',key='42:8'},nil).status=='PASS')
assert(R.inspect({front=false,mode=10,family='cumulus'}).status=='PASS')
assert(R.inspect({front=false,mode=9,family='cumulonimbus'},{field=8},{frontTierActive=true}).status=='FAIL')
local corrupted={FAMILY_SYSTEMS={}};for family,entry in pairs(C.FAMILY_SYSTEMS) do corrupted.FAMILY_SYSTEMS[family]={owner=entry.owner} end
corrupted.FAMILY_SYSTEMS.nimbostratus.owner='ambient';assert(not R.checkTaxonomy(corrupted))
print('S403 ROUTE CONTRACT: PASS 10 genera and explicit Cumulus producer, multiple owner and shader negative tests; wrong-Field8 rejection; Director taxonomy exact')
