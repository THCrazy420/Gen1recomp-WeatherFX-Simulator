-- Executable pure-Lua S404 source QA; call run(CloudDrawContractS404,CloudRouteContractS403)
return function(D,Routes)
  D.setRoutes(Routes)
  local tex={}
  local p={nativeVdbReady=true,lightReady=true,densityA=tex,densityB=tex,
    lightA=tex,lightB=tex,densityProfile='s400',lightProfile='s400',
    densityFrameA=3,densityFrameB=4,lightFrameA=3,lightFrameB=4}
  local checked=0
  local function check(want,label)
    local actual,why=D.matchLight(p)
    assert(actual==want,label..' '..tostring(why));checked=checked+1
  end
  check(true,'registered source-light base')
  p.lightProfile='original';check(false,'legacy sunlight wrong source');p.lightProfile='s400'
  p.lightFrameB=5;check(false,'source/light animation mismatch');p.lightFrameB=4
  p.worldFootprintExpanded=true;check(false,'uncalibrated enlarged light')
  p.registeredWorldTransform=true;check(true,'explicitly calibrated enlarged light')
  p.registeredWorldTransform=false;p.worldFootprintExpanded=false
  p.densityA=nil;check(false,'missing native source');p.densityA=tex
  p.lightB=nil;check(false,'missing light volume');p.lightB=tex
  for family,row in pairs(Routes.families) do
    local front=row.system=='front-storm'
    local r={family=family,mode=(family=='cumulonimbus' and 4 or row.mode),front=front,key='s404:owner'}
    local result=D.inspectDraw({region=r,owner=front and {field=8} or nil,
       producer=Routes.producerForFamily(family),premiumPath=true,
       frontTierActive=true,nativeVdbReady=front,lightBound=false})
    assert(result.status=='PASS' or result.status=='WARN',family..':'..tostring(result.reason))
    checked=checked+1
  end
  local r={family='nimbostratus',mode=2,front=true,key='s404:8'}
  local x={region=r,owner={field=8},producer='stormcell-front-volume',
    nativeVdbReady=true,lightBound=false,field8TrialActive=true,frontTierActive=true}
  assert(D.inspectDraw(x).status=='PASS');checked=checked+1
  x.producer='family-aggregated-resident-volume'
  assert(D.inspectDraw(x).status=='FAIL');checked=checked+1
  x.producer='stormcell-front-volume';x.owner={field=12}
  assert(D.inspectDraw(x).status=='FAIL');checked=checked+1
  x.field8TrialActive=false
  assert(D.inspectDraw(x).status=='PASS');checked=checked+1
  x.owner={field=8};x.field8TrialActive=true;x.nativeVdbReady=false
  assert(D.inspectDraw(x).status=='FAIL');checked=checked+1
  x.nativeVdbReady=true;x.field8TrialActive=false;x.lightBound=true;x.lightContractValid=false
  assert(D.inspectDraw(x).status=='FAIL');checked=checked+1
  return checked
end
