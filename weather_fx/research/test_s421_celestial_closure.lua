-- Source-only executable test of the actual imported CelestialEngine optics.
-- This does not synthesize images; native Yellow/Crystal QA is required.
local root=assert(os.getenv('WFX_S421_SOURCE'))
local V={require=function(_) return nil end}
local E=assert(loadfile(root..'/lib/CelestialEngine.lua'))(V)
assert(E and E.observeCloudField and E.update)
local weatherOptics=nil
for i=1,60 do
  local name,fn=debug.getupvalue(E.update,i)
  if not name then break end
  if name=='weatherOptics' then weatherOptics=fn; break end
end
assert(weatherOptics,'cannot inspect actual CelestialEngine weather optics')
local state={id='STORM',channel=function(_) return 0 end}
E.observeCloudField(.02,.9,nil) -- hold original geometry sample constant for exact A/B
local original=weatherOptics(state)
assert(original.disc>.04,'broken baseline: original geometry cloud disc already hidden')
E.observeCloudField(.02,.9,{sourceKey='front:TEST:8',coverage=.89,worldOwned=true})
local under=weatherOptics(state)
assert(under.disc<=.02,'real source-owned regional deck must hide the projected sun/moon')
assert(under.localCloudTransmission==.02)
assert(under.skyTransmission<original.skyTransmission)
assert(under.direct<original.direct)
E.observeCloudField(.02,.9,nil)
local uncovered=weatherOptics(state)
assert(math.abs(uncovered.disc-original.disc)<1e-10,'lost/disabled regional source still hides the sun')
E.observeCloudField(.02,.9,{sourceKey='front:TEST:8',coverage=.98,worldOwned=true})
E.time=1
E._S421RegionalObservedAt=0
local expired=weatherOptics(state)
assert(math.abs(expired.disc-original.disc)<1e-10,'stale regional source did not expire')
E.observeCloudField(.02,.9,{sourceKey='front:TEST:8',coverage=.30,worldOwned=true})
local partial=weatherOptics(state)
assert(partial.disc>=under.disc and partial.disc<=original.disc,'source cloud-cover signal not continuous')
E.observeCloudField(.02,.9,{sourceKey='front:TEST:8',coverage=.99,worldOwned=false})
assert(math.abs(weatherOptics(state).disc-original.disc)<1e-10,'unowned regional cover must not occlude sky')
E._cloudTransmission=nil;E._cloudCoverage=nil -- explicit clear-weather cloud-observation baseline
local clear=weatherOptics({id='CLEAR',channel=function(_) return 0 end})
assert(clear.disc>.9,'clear sky baseline must stay clear')
print('WFX_S421_CELESTIAL_OPTICS_SOURCE_PASS','owner-source gating','sun-moon extinction','expired state','off reversion','clear-sky preservation')
