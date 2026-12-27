local root=assert(os.getenv('WFX_S421_SOURCE'))
local M=assert(loadfile(root..'/lib/RegionalOvercast421.lua'))({})
local function region(key,lc,cloud,precip,lightning)
  return {worldOwned=true,sourceKey=key,systemRegime='regional-canopy',localCloud=lc,
    sequenceCloud=cloud,cloud=cloud,localPrecip=precip,lightning=lightning,
    sequenceLightning=lightning,lifeU=.55}
end
local clear=region('front:OLIVINE:12',0,1,0,.5)
assert(M.sample({clear},1)==nil,'remote storm must not colour local sky')
assert(M.sample({region('front:OLIVINE:12',1,0,0,0)},1)==nil,'unformed cloud no forced overcast')
local matured=region('front:OLIVINE:12',1,1,.8,.8)
local q=assert(M.sample({matured},1))
assert(q.coverage>.85 and q.sourceKey==matured.sourceKey)
local sky=assert(M.skyStyle(q,{skyAmbientColor={.31,.54,.88}},1))
assert(sky.blend>.80,'large source-owned cloud must block blue sky')
assert(sky.color[3]-sky.color[1]<.06,'sky still saturated blue')
assert(sky.key:find(matured.sourceKey,1,true),'cloud owner lost')
assert(sky.flash==0,'overcast should not insert new global lightning')
-- Sky transition is spatial, continuous, source-specific, not a discrete
-- weather='STORM' switch or a camera-seeded colour replacement.
local p=.0
for i=1,100 do
  local c=region('front:OLIVINE:12',i/100,1,.9,.8)
  local v=M.sample({c},1)
  local s=v and M.skyStyle(v,nil,1) or nil
  local b=s and s.blend or 0
  assert(b+1e-8>=p,'spatial overcast has discontinuity')
  p=b
end
assert(p>.8)
for _,kind in ipairs({'synoptic-shield','frontal-line'}) do
  local c=region('front:KANTO:27',1,1,.8,.8);c.systemRegime=kind
  assert(M.sample({c},1),'real regional weather class excluded '..kind)
end
for _,kind in ipairs({'embedded-cell','unknown',''}) do
  local c=region('front:OLIVINE:12',1,1,1,1);c.systemRegime=kind
  assert(not M.sample({c},1),'small/unknown storm must not trigger regional grade')
end
local noOwner=region('front:OLIVINE:12',1,1,1,1);noOwner.worldOwned=false
assert(not M.sample({noOwner},1))
noOwner.worldOwned=true;noOwner.sourceKey=nil
assert(not M.sample({noOwner},1))
local a=region('front:OLIVINE:12',.35,.78,.2,.2)
local b=region('front:KANTO:17',.87,.92,.8,.5)
local x=M.sample({a,b},2)
local y=M.sample({b,a},2)
assert(x.sourceKey==y.sourceKey and x.coverage==y.coverage,'cloud iteration order dependence')
assert(M.skyStyle(x,nil,1).blend==M.skyStyle(y,nil,1).blend)
for i=1,800 do
  local q=region('front:TEST:'..i,(i%99)/99,(i%91)/91,(i%23)/23,(i%71)/71)
  local s=M.sample({q},1)
  if s then
    assert(s.coverage>=0 and s.coverage<=1)
    local col=M.skyStyle(s,{skyAmbientColor={.70,.65,.60}},1)
    assert((not col and s.coverage<.025) or (col and col.blend>=0 and col.blend<=.94))
  end
end
local code=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua','r')):read('*a')
assert(code:find('CinematicAtmos._S421RegionalOvercastTrial=false',1,true),'trial must default OFF')
assert(code:find('storm._S420RegionalStormTrial==true',1,true),'requires opt-in regional parent')
assert(code:find('body.sample(items,count)',1,true),'source owner not passed through sky')
assert(code:find('tr=min(tr,1-.94*o)',1,true),'sun/moon optical transmission lacks source-owned overcast')
assert(code:find('E.observeCloudField(tr,regional,qualifiedStormCover)',1,true),'source-owned celestial sample not connected')
local ce=assert(io.open(root..'/lib/CelestialEngine.lua','r')):read('*a')
assert(ce:find('Engine._S421QualifiedRegionalOvercast',1,true),'celestial ownership sample missing')
assert(ce:find('localDisc=min(localDisc,1-.997*occlude)',1,true),'qualified 3D overcast must actually cover visible moon and sun')
assert(ce:find('Engine._S421QualifiedRegionalOvercast=nil',1,true),'source clear must release cached overcast')
assert(not code:find('WEATHER=="STORM"'))
print('WFX_S421_OVERCAST_SOURCE_PASS','800 cases','local/remote world ownership','lightning cloud-first','stage transition','stable source','off default')
