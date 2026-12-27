local root=assert(os.getenv('WFX_S420_SOURCE'))
local R=assert(loadfile(root..'/lib/RegionalStormSystems420.lua'))({})
local seen={}
for i=1,128 do
  local key='front:REGION:'..i
  local a=assert(R.profile(key,0,{rain=1,strike=6}))
  local b=assert(R.profile(key,0,{rain=1,strike=6}))
  assert(a.kind==b.kind and a.rx==b.rx and a.rz==b.rz and a.speed==b.speed and a.life==b.life,'non deterministic regime')
  assert(not R.profile(key,0,{sand=1}) and not R.profile(nil,0,{rain=1}),'ineligible front became a storm')
  local x,z,tx,tz=R.position(a,2048,2048,4096,.82,.572,key)
  if not a.legacy then
    assert(x and tx and math.abs(x-tx)<10000 and math.abs(z-tz)<10000)
    if a.settled then assert(math.abs(x-tx)<1e-8 and math.abs(z-tz)<1e-8 and a.speed<.3) end
    assert(a.rz>=3700 and a.rx>=1850 and a.life>=1750)
    local fake={sourceKey=key,_s420Regime=a}
    local up,rain=R.regionalStructure(fake,0,.15,1,0,0,function(cx,cz,rx,rz)
      local dx,dz=(cx/rx),(.15-cz)/rz
      return math.max(0,1-math.sqrt(dx*dx+dz*dz))
    end)
    assert(up>=0 and up<=1 and rain>=0 and rain<=1)
  end
  seen[a.kind]=(seen[a.kind] or 0)+1
end
assert((seen['regional-canopy'] or 0)>20 and (seen['synoptic-shield'] or 0)>10,'all sources are compact')
assert((seen['embedded-cell'] or 0)>3 and (seen['frontal-line'] or 0)>7,'no storm regime diversity')
local W={enabled=function()return false end,climateFor=function() return nil end}
local defs={THUNDER={ch={rain=1,strike=8}},CLEAR={ch={}}}
local Types={DEFAULT='CLEAR',get=function(id)return defs[id] end}
local store={}
local m={save={get=function(self,k,f)return store[k] or f end,set=function(self,k,v)store[k]=v end}}
local front={weather='THUNDER',sourceKey='front:PALLET:27',sourceRegion='PALLET',worldOwned=true,regionId='PALLET'}
local Fronts={systemFor=function()return front end,approachingSystems=function()return {},0 end}
local module={RegionalStormSystems420=R,Types=Types,StormRecipeCatalog={choose=function()return 'research420' end,get=function()return {id='research420'} end},WorldAtmosphere=W,WeatherWorldSpace={epoch=function()return 1 end},Fronts=Fronts,WindEngine={peek=function()return {x=.82,z=.572,strength=.3} end}}
local V={mod=m,require=function(name)assert(module[name],name);return module[name] end}
local C=assert(loadfile(root..'/lib/StormCells.lua'))(V)
local function tick(n)
  for j=1,n do C.update(.25,'PALLET','THUNDER',200,400,1) end
end
local function fresh(trial)
 C.reset();C._S420RegionalStormTrial=trial;tick(200)
 local c=C.cells()[1];assert(c,'no persistent front spawned')
 return c
end
local old=fresh(false)
assert(old.sizeClass and old.rx<2000 and old.rz<4500,'legacy source changed unexpectedly')
local fresh420=fresh(true)
assert(fresh420.sourceKey==front.sourceKey and fresh420.worldOwned)
local p=R.profile(front.sourceKey,0,defs.THUNDER.ch)
assert(p and not p.legacy, 'fixture unexpectedly compact')
assert(fresh420.rx==p.rx and fresh420.rz==p.rz and fresh420.speed==p.speed)
assert(fresh420.life>=p.life and fresh420.life<=p.life*2,'long weather system got invalid life: '..tostring(fresh420.life)..' / '..tostring(p.life))
local e=C.renderDescriptorInto(fresh420,200,400,{})
assert(e.sizeClass==p.sizeClass and e.systemRegime==p.kind,'regime descriptor lost')
assert(math.abs(e.cloudFootprintCross-e.rz*2*p.cloudOverhang)<1e-6)
assert(math.abs(e.cloudFootprintAlong-e.rx*2*p.cloudOverhang)<1e-6)
if p.settled then
 assert(e.bankX==fresh420.x and e.bankZ==fresh420.z,'regional shield glued to a distant frontal edge')
end
local ox,oz=fresh420.x,fresh420.z
local life=fresh420.life
-- Persist restore: identity, region, geometry, speed and source hierarchy.
C.persist();C.reset();C._S420RegionalStormTrial=true;C.restore()
local restored=C.cells()[1];assert(restored and restored.sourceKey==front.sourceKey)
assert(math.abs(restored.rx-fresh420.rx)<1e-8 and math.abs(restored.rz-fresh420.rz)<1e-8 and math.abs(restored.speed-fresh420.speed)<1e-8)
assert(restored._s420Regime and restored._s420Regime.kind==p.kind)
assert(math.abs(restored.life-life)<1e-8)
C.update(.25,'PALLET','THUNDER',900,900,1)
assert(math.abs(restored.x-(ox+restored.vx*restored.speed*.25))<1e-6)
assert(math.abs(restored.z-(oz+restored.vz*restored.speed*.25))<1e-6)
local d=C.renderDescriptorInto(restored,900,900,{})
assert(d.systemRegime==e.systemRegime and math.abs(d.cloudFootprintCross-d.rz*2*p.cloudOverhang)<1e-6)
-- Second scenario: region-born settled shield does not require constant
-- translation through the map. It stays where the world source put it.
front.sourceKey='front:OLIVINE:12';front.sourceRegion='OLIVINE';front.regionId='OLIVINE'
local c2=fresh(true);local p2=assert(R.profile(front.sourceKey,0,defs.THUNDER.ch))
assert(p2.settled and not p2.legacy and c2.speed<.3 and c2.life>=2250)
local f2=C.renderDescriptorInto(c2,0,0,{})
assert(f2.bankX==c2.x and f2.bankZ==c2.z and f2.systemRegime==p2.kind)
local centerX,centerZ=c2.x,c2.z
for j=1,100 do C.update(.25,'OLIVINE','THUNDER',23000,-14000,1) end
assert(math.sqrt((c2.x-centerX)^2+(c2.z-centerZ)^2)<10,'regional shield raced across world')
assert(C.cloudInfluenceAt(c2.x,c2.z)>.3,'large overhead canopy does not cover its world source')
C._S420RegionalStormTrial=false
-- Disable flag, old rendering stays default (no scale change to older saved world)
front.sourceKey='front:PALLET:27';front.sourceRegion='PALLET';front.regionId='PALLET'
C.reset();local prior=fresh(false)
assert(prior.rx==old.rx and prior.rz==old.rz and prior.life==old.life)
print('WFX_S420_WORLD_STORM_PASS','regimes',seen['regional-canopy'],seen['synoptic-shield'],seen['frontal-line'],seen['embedded-cell'],'world ownership','save/reload','stationary and moving','baseline byte parity')
