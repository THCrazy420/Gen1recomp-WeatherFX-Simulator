local V=...
local Air=V.require('CloudAirMass570')
local Morph=V.require('CloudMorphology575')
local Condensate=V.require('CloudCondensate580')
local Regional=V.require('CloudRegionalAir579')
local Decay608=V.require('CloudDecay608')
local LocalFlow=V.require('CloudLocalFlow614')
local World=V.require('CloudWorldSeed657')
-- Registry owns cloud identities. Render residency never deletes simulation.
local P={_S591IntegralAdvectionTrial=false,_S614LocalFlowTrial=false,_S615ContactTransportTrial=false,_S617ResidentContactTrial=false,_S617SharedMaterialUploadTrial=false,cell=185,records={},time=0,offsetX=0,offsetZ=0,serial=0,initialized=false,
 vx=0,vz=0,nextBirth=0,nextSweep=0,count=0,MAX=1600,BIRTH_RADIUS=8,OUTER=5.35,INNER=4.3,layerCount=3}
P._S656FragmentSaveTrial=false
P._S657WorldSeedTrial=false
P._S665RegionalForecastTrial=false
local function regional665()return P._S665RegionalForecastTrial and P._S657WorldSeedTrial end
local floor,abs,sqrt,exp,min,max=math.floor,math.abs,math.sqrt,math.exp,math.min,math.max
local function clamp(x)return max(0,min(1,tonumber(x) or 0))end
local function ease(x)x=clamp(x);return x*x*(3-2*x)end
-- Only a completed S654 transfer may become durable. A pending lease always
-- saves its parent. Retain the live lattice reservation during play, but omit
-- transferred parents from the base checkpoint even after child retirement.
local function markCommitted()
 if not (P._S656FragmentSaveTrial and P._s646) or P._s656Paused then return end
 for id,g in pairs(P._s646.groups)do
  if g._s651Committed and not g._s651Pending and g._s654 and not g._s656Durable then
   local o=P.findOwner(id,g.family)
   if not o or o.seed==g.seed then
    if o then o._s656Transferred=true end
    g._s656Durable=true
   end
  end
 end
end
local function durableGroups()
 markCommitted()
 local saved=P._s656Paused or {}
 if P._s646 then
  for id,g in pairs(P._s646.groups) do if g._s656Durable then saved[id]=g end end
 end
 return next(saved) and saved or nil
end
-- Called by S606 only after the current slot's settings become authoritative.
-- A disabled trial retains a suspended snapshot. GPU staging is always fresh.
function P.resumeFragments656()
 if not P._s656Paused or not P._S656FragmentSaveTrial then return end
 local F=V.require('CloudFragment646')
 if not F._S646FragmentRegistryTrial then return end
 local st=P._s646 or F.new()
 local count,bytes=0,st.bytes
 for _ in pairs(st.groups) do count=count+1 end
 for id,g in pairs(P._s656Paused) do
  if st.groups[id] then return end
  count=count+1;bytes=bytes+g.bytes
 end
 if count>F.MAX_GROUPS or bytes>F.MAX_BYTES then return end
 for id,g in pairs(P._s656Paused) do
  st.groups[id]=g;st.stats.restored=(st.stats.restored or 0)+1
 end
 st.bytes=bytes;st.stats.peakBytes=max(st.stats.peakBytes,bytes)
 P._s646=st;P._s656Paused=nil
end
local function hash(a,b,c)
 local n=(a*73856093+b*19349663+c*83492791)%2147483647
 n=(n*48271)%2147483647;n=(n*48271)%2147483647;return n/2147483647
end
function P.legacyOpticalDepth(o)
 -- Keep the old multiplicative hash inside Lua's exact integer range.
 local n=o.generation
 if n>=World.FIRST then n=n%100000000 end
 return .26+.26*hash(o.ix,o.iz,n+9)
end
local function key(x,z,l)return tostring(l)..':'..tostring(x)..':'..tostring(z)end
local banks={stratus=true,stratocumulus=true,altostratus=true,cirrostratus=true}
local families={cumulus=true,stratus=true,stratocumulus=true,altocumulus=true,altostratus=true,cirrus=true,cirrocumulus=true,cirrostratus=true}
local function newLayers()local a={};for i=1,3 do a[i]={x=0,z=0,vx=0,vz=0}end;return a end
P.layers=newLayers()
local function aliases()local l=P.layers[1];P.offsetX,P.offsetZ,P.vx,P.vz=l.x,l.z,l.vx,l.vz end
function P.ready()return P.initialized end
-- Validate against the live slot, not a retained owner pointer. The compact
-- renderer queries this on warm frames too. Reindex on cold lookup or when a
-- save, adapter or test driver replaces the registry behind the normal API.
local indexed,slots
function P.findOwner(id,family)
 if not id then return nil end
 local changed=indexed~=P.records
 if changed then
  slots={};indexed=P.records
  for k,v in pairs(indexed)do if v.id then slots[v.id]=k end end
 end
 local slot=slots[id]
 local o=slot and indexed[slot]
 if not changed and (not o or o.id~=id) then
  -- S693. A released GPU source or pending split may outlive its parcel.
  -- Repair just this address, including in-place moves by save adapters.
  -- Never memoize a miss or rebuild a 1,600-slot table for each stale ID.
  local found
  for k,v in pairs(indexed)do if v.id==id then found=k end end
  if found or slots[id] then slots[id]=found end
  o=found and indexed[found]
 end
 if o and o.family==family and (not o.life or not o.age or o.age<o.life) then return o end
end
-- S678. The descriptor scan walks up to 15x15 cells on each of three
-- layers. Cache only the formatted address, never the owner or the lookup
-- result. Every probe still reads the live registry, including empty cells.
-- Bound the cache across travel and retain exact key() for unusual callers.
local keyX678,keyZ678,keys678={},{},{}
-- Numeric equality need not imply the same text on split integer/float VMs.
local unifiedNumbers678=tostring(1.0)==tostring(1)
function P.get(ix,iz,layer)
 local l=layer or 1
 if unifiedNumbers678 and (l==1 or l==2 or l==3) and type(ix)=='number' and type(iz)=='number'
    and abs(ix)<2147483648 and abs(iz)<2147483648 and floor(ix)==ix and floor(iz)==iz
    and (ix~=0 or 1/ix>0) and (iz~=0 or 1/iz>0) then
  local slot=1+256*(l-1)+16*(iz%16)+ix%16
  if keyX678[slot]~=ix or keyZ678[slot]~=iz then
   keys678[slot]=key(ix,iz,l)
   keyX678[slot],keyZ678[slot]=ix,iz
  end
  return P.records[keys678[slot]]
 end
 return P.records[key(ix,iz,l)]
end
-- Restored parent reservations affect the supply and coverage proxies until
-- natural expiry, but never enter the descriptor, source or prewarm queues.
local function reservedOrLive(ix,iz,layer)
 local k=key(ix,iz,layer)
 return P.records[k] or (P._s656Reserved and P._s656Reserved[k])
end
function P.offset(layer)local l=P.layers[layer or 1];return l.x,l.z end
function P.displacement(o)return o.localX or 0,o.localZ or 0 end
function P.velocity(o)
 local l=P.layers[o.layer or Air.layer(o.family)]
 if not P._S614LocalFlowTrial then return l.vx,l.vz end
 if o.localVX==nil then
  if World.seeded(o.generation) or o._s657Reservation then
   LocalFlow.worldStep(o,P.cell,P.time,0)
  elseif o.localX or o.localZ then
   o.localVX,o.localVZ=LocalFlow.velocity(o,P.cell,P.time,l)
  end
 end
 return l.vx+(o.localVX or 0),l.vz+(o.localVZ or 0)
end
-- Shared physical steering for regional systems. Caller decides whether
-- to use this layer's wind. Never substitute a surface or viewer velocity.
function P.regionalWind665(layer)
 if not regional665() or not P.initialized then return end
 layer=layer or 1
 local l=P.layers[layer]
 if not l then return end
 if l.vx*l.vx+l.vz*l.vz>.0025 then return l.vx,l.vz end
 local history=P._s657Air
 local a=history and history[#history]
 if not a then return end
 local _,w,dx,dz,t=World.forecast665(a._ambientSalt,P.time)
 return Air.wind(layer,dx,dz,1.19+1.02*w,t,a._ambientSalt)
end
function P.position(o)local l=P.layers[o.layer or Air.layer(o.family)];return (o.ix+.5)*P.cell+l.x+(o.localX or 0),(o.iz+.5)*P.cell+l.z+(o.localZ or 0) end
function P.envelope(o)
 local age=max(0,o.age or (P.time-o.born));local phase=clamp(age/o.life)
 local grow=ease(age/o.grow);local erosion=Decay608._S608AmbientErosionTrial and Decay608.ambientErosion(o,age) or ease((age-(o.life-o.dissolve))/o.dissolve)
 local alpha=grow*(1-erosion)
 if regional665() and P._s665Front then
  -- Screen ordinary opacity under the live shield at its current position.
  -- Reuse the result for lighting and coverage on this simulation tick.
  -- The cloud keeps its intrinsic moisture, age and erosion while screened.
  if o._s665Sample~=P._s665Sample then
   local front=P._s665Front(P.position(o))
   -- StormCells already supplies a smooth formation, footprint and decay
   -- envelope. A second threshold and smoothstep hid the ambient bank
   -- almost twice as fast near contact. Mix over the entire crossing.
   local f=clamp(tonumber(front) or 0)
   o._s665Shield=1-.86*f*(.70+.30*f)
   o._s665Sample=P._s665Sample
  end
  alpha=alpha*o._s665Shield
 end
 return alpha,grow,erosion,phase
end
function P.renderWeight(d)return 1-ease((d/P.cell-P.INNER)/(P.OUTER-P.INNER))end
-- Query the same advected regional field for every altitude. The weather
-- field is fixed to physical world coordinates, never observer coordinates.
function P.sampleAt(layer,x,z,arch,frontAt)
 local front,conv=0,nil
 if frontAt then front,conv=frontAt(x,z) end
 local anchor=P.layers[1]
 local coverage,h,w,shape,family,primary,stability=Air.sampleRegional(layer,(x-anchor.x)/P.cell,(z-anchor.z)/P.cell,P.time,arch,front)
 -- The stability proxy shapes only newborn cloud species, not storm severity.
 local lift=(1-stability)*.44
 conv=max(tonumber(conv) or 0,lift)
 return coverage,h,w,shape,conv,family,primary
end
local function sample(layer,ix,iz,arch,frontAt)
 local l=P.layers[layer]
 return P.sampleAt(layer,(ix+.5)*P.cell+l.x,(iz+.5)*P.cell+l.z,arch,frontAt)
end
local function birthClimate(layer,ix,iz,arch,frontAt,cohort)
 if not cohort then return sample(layer,ix,iz,arch,frontAt) end
 local a,x,z=World.airAt(P,layer,ix,iz,cohort.born)
 -- The world trial applies live storm screening to the current envelope.
 -- An arriving front cannot alter a cloud's historical birth conditions.
 local l=P.layers[layer]
 local front,conv=0,nil
 if frontAt and not regional665() then front,conv=frontAt((ix+.5)*P.cell+l.x,(iz+.5)*P.cell+l.z) end
 local p,h,w,shape,family,primary,stability=Air.sampleRegional(layer,x,z,cohort.born,a,front)
 return p,h,w,shape,max(tonumber(conv) or 0,(1-stability)*.44),family,primary
end
local function makeOwner(ix,iz,layer,arch,CA,preexisting,frontAt,cohort)
 local coverage,h,w,shape,localConv,selected,primary=birthClimate(layer,ix,iz,arch,frontAt,cohort)
 if not selected or coverage<=.001 or (cohort and cohort.gate>=coverage) then return nil end
 local g,seed,life,grow,dissolve,born,roll
 if cohort then
  g,seed,life,grow,dissolve,born,roll=cohort.id,cohort.seed,cohort.life,cohort.grow,cohort.dissolve,cohort.born,cohort.gate
 else
  -- On returning to legacy supply, never allocate a sequential ID inside
  -- the high-range seeded namespace. Keep the old hash arithmetic small.
  g=P.serial+1
  if World.seeded(g) then g=World.TAIL end
  if g>=1e12 then return nil end
  local seq=g>=World.TAIL and (g-World.TAIL)%100000000+1 or g
  seed=1+floor(hash(ix,iz,seq+91)*1000000000)
  life=2200+hash(ix,iz,seq+5)*2200
  grow=155+hash(ix,iz,seq+6)*160
  dissolve=300+hash(ix,iz,seq+7)*360
  born=P.time-(preexisting and (grow+hash(ix,iz,seq+8)*(life-grow)*.85) or 0)
  roll=hash(ix,iz,seq+1081)
 end
 local family=Air.family(layer,primary,h,coverage,w,shape,roll,selected)
 local band=CA.DECK_BANDS[family] or CA.DECK_BANDS.cumulus
 local conv=Morph.birthConvection(arch,h,w,shape,seed,localConv)
 local pr=CA.profileInto(family,{humidity=h,wind=w,shear=w,convectiveEnergy=conv,lifecycleU=.55},seed,{})
 local o={id='s559:'..g,ix=ix,iz=iz,layer=layer,generation=g,seed=seed,family=family,
  subtype=pr.subtype,modifierMask=pr.modifierMask,patternMask=pr.patternMask,
  born=born,
  life=life,grow=grow,dissolve=dissolve,baseY=band[1],topY=band[2],coverage=coverage,humidity=h,wind=w,
  opticalDepth=Condensate.target(family,h),deck=banks[family] and clamp(coverage*.75) or 0}
 o.age=P.time-o.born
 if cohort and P._S614LocalFlowTrial then LocalFlow.worldStep(o,P.cell,P.time,o.age) end
 if cohort and regional665() then
  World.backfill665(P,o,Regional,Condensate)
 end
 return o
end
local function cohortAt(salt,x,z,layer)
 local id,seed,born,life,grow,dissolve,gate=World.cohort(salt,x,z,layer,P.time)
 return {id=id,seed=seed,born=born,life=life,grow=grow,dissolve=dissolve,gate=gate}
end
-- Reconstruct through the actual birth path before relinquishing a slot.
-- The same saved air history covers every still-live S657 lifetime. This
-- cannot discard a non-reproducible legacy birth, transfer or trajectory.
local function makeRoom(pressure,arch,CA)
 local rows=pressure.rows
 if not rows then
  rows=World.distant671(P,pressure.x,pressure.z)
  pressure.rows=rows
 end
 while #rows>0 do
  local row=rows[#rows];rows[#rows]=nil
  local o=row.owner
  local cohort=cohortAt(pressure.salt,o.ix,o.iz,o.layer)
  if o.generation==cohort.id and o.seed==cohort.seed then
   local q=makeOwner(o.ix,o.iz,o.layer,arch,CA,false,nil,cohort)
   if World.replayMatches671(o,q) then
    P.records[row.key]=nil
    P.count=P.count-1
    if indexed==P.records then slots[o.id]=nil end
    P._s671Released=(P._s671Released or 0)+1
    return true
   end
  end
 end
 return false
end
local function birth(ix,iz,layer,arch,CA,preexisting,frontAt,cohort,pressure)
 local k=key(ix,iz,layer)
 if P.records[k] or (P._s656Reserved and P._s656Reserved[k]) then return end
 local full=P.count+(P._s656Reservations or 0)>=P.MAX
 if full and not pressure then return end
 local o=makeOwner(ix,iz,layer,arch,CA,preexisting,frontAt,cohort)
 if not o then return end
 if full and not makeRoom(pressure,arch,CA) then
  -- No disposable state. Keep this specific cohort eligible for the next
  -- scheduled pass while it remains in the chart, never busy-loop per frame.
  pressure.deferred=pressure.deferred or {}
  pressure.deferred[k]=cohort.id
  return
 end
 P.serial=max(P.serial,o.generation);P.records[k]=o;P.count=P.count+1
 if indexed==P.records then slots[o.id]=k end
 return o
end
-- S670. On upgrade there may be live clouds but no saved sampling
-- window. Keep the visible sky intact and restore only the incoming ring.
-- If the entire old population is elsewhere, the new chart needs its
-- full pre-existing population, as on a cold start.
local windowRadius=11.25
-- Each candidate occupies a distinct unit square contained in the disk
-- padded by its half-diagonal. Bound all three decks before allocating
-- the distance queue, including when the observer crosses a chart seam.
local maxSupply=math.ceil(3*math.pi*(windowRadius+math.sqrt(.5))^2)
local function nearby(records,x,z)
 if records then for _,o in pairs(records) do
  local px,pz=P.position(o)
  if (px-x)^2+(pz-z)^2<=(P.cell*(windowRadius+LocalFlow.MAX_FRACTION))^2 then return true end
 end end
 return false
end
local function outsideWindow(x,z)
 local prior=P._s657Window
 if not prior then return true end
 -- Once a jump exposes a previously unsampled visible cell, populate it
 -- immediately instead of waiting for the next six-second supply pass.
 local margin=windowRadius-P.OUTER-LocalFlow.MAX_FRACTION
 for i,l in ipairs(P.layers) do
  local dx=(x-l.x)/P.cell-.5-prior[i][1]
  local dz=(z-l.z)/P.cell-.5-prior[i][2]
  if dx*dx+dz*dz>margin*margin then return true end
 end
 return false
end
-- S695. A cohort lasts 2300 to 4300 seconds. Most six-second
-- sweeps hash the same empty cell just to discard the recipe. Retain
-- only its next boundary in a bounded 24 x 24 calendar per layer.
-- A replaced window, salt or nonconsecutive sweep invalidates its layer.
-- Admission, climate, deferred work and live identities stay authoritative.
local calendars695={}
local function calendar695(i,old,current,salt,since)
 local rows=calendars695[i]
 if not rows or not old or rows.window~=old or rows.salt~=salt or rows.time>since then
  rows={salt=salt}
  calendars695[i]=rows
 end
 rows.time,rows.window=P.time,current
 return rows
end
-- S657. A newly visible survivor is an evaluation of the existing cohort
-- clock, never a fresh centered spawn. Inside a supported chart only actual
-- cohort boundaries can start a replacement. There is no camera-facing
-- score, demand quota or global draw order in this decision.
local function worldSupply(x,z,arch,CA,frontAt,initial)
 local salt=floor(tonumber(arch._ambientSalt) or 570)
 World.record(P,arch)
 local prior=P._s657Window
 if not initial and not prior then
  initial=not nearby(P.records,x,z) and not nearby(P._s656Reserved,x,z)
 end
 local due=P.time>=P.nextBirth
 local taken
 local window={}
 local since=P.nextBirth-World.STEP
 local regional=regional665()
 local deferred=regional and P._s671Deferred
 -- A full older checkpoint may already have unserved chart cells. No
 -- queue is serialized. Re-evaluate only unoccupied cells on the first
 -- normal supply pass, using the restored history and any reservations.
 if regional and P._s671Recheck and prior then initial=true end
 P._s671Recheck=nil
 local pressure,requests
 if regional and P.count+(P._s656Reservations or 0)+maxSupply>P.MAX then
  pressure,requests={x=x,z=z,salt=salt},{}
 end
 -- Immediate births copy scalar values into their own owner record. A
 -- pressure queue, in contrast, must retain every separate cohort.
 local immediate
 -- Every chart address is visited once. An empty initial chart has
 -- no preexisting owner or reservation to resolve for each probe.
 local empty695=initial and not P._s656Reserved and not next(P.records)
 for layer,l in ipairs(P.layers)do
  local fx,fz=(x-l.x)/P.cell-.5,(z-l.z)/P.cell-.5
  local old=prior and prior[layer]
  window[layer]={fx,fz}
  local ix,iz=floor(fx),floor(fz)
  local deadline=calendar695(layer,old,window[layer],salt,since)
  for zz=iz-11,iz+12 do for xx=ix-11,ix+12 do
   local d2=(xx-fx)^2+(zz-fz)^2
   if d2<=windowRadius^2 then
    local entering=old and (xx-old[1])^2+(zz-old[2])^2>windowRadius^2
    local incoming=not old and d2>=P.BIRTH_RADIUS^2
    -- Diameter 22.5 is smaller than the stride. No two cells in
    -- one window can use the same address. Forget a wrapped entry
    -- on ingress even when the new cell is already occupied.
    local slot=1+24*(zz%24)+xx%24
    if entering then deadline[slot]=nil end
    local retry=deferred and deferred[key(xx,zz,layer)]
    -- A previous evaluation at or before since proves that the
    -- current birth cannot be newer until this exact deadline.
    if (initial or entering or incoming or retry or (due and (not deadline[slot] or P.time>=deadline[slot])))
       and (empty695 or not reservedOrLive(xx,zz,layer)) then
     local id,seed,born,life,grow,dissolve,gate=World.cohort(salt,xx,zz,layer,P.time,deadline,slot)
     if initial or entering or incoming or (due and born>since) or retry==id then
      taken=taken or World.identities(P)
      local k='s559:'..id
      if not taken[k] then
       if requests then
        local c={id=id,seed=seed,born=born,life=life,grow=grow,dissolve=dissolve,gate=gate}
        c.ix,c.iz,c.layer,c.d2,c.key=xx,zz,layer,d2,k
        requests[#requests+1]=c
       else
        immediate=immediate or {}
        immediate.id,immediate.seed,immediate.born,immediate.life=id,seed,born,life
        immediate.grow,immediate.dissolve,immediate.gate=grow,dissolve,gate
        if birth(xx,zz,layer,arch,CA,false,frontAt,immediate,pressure) then taken[k]=true end
       end
      end
     end
    end
   end
  end end
 end
 if requests then
  -- Visible cells precede the outer prewarm ring when protected state
  -- leaves less room than the whole chart. No camera direction is used.
  if #requests+P.count+(P._s656Reservations or 0)>P.MAX then
   table.sort(requests,function(a,b)
    if a.d2==b.d2 then return a.id<b.id end
    return a.d2<b.d2
   end)
  end
  for _,c in ipairs(requests)do
   if not taken[c.key] and birth(c.ix,c.iz,c.layer,arch,CA,false,frontAt,c,pressure) then taken[c.key]=true end
  end
 end
 P._s671Deferred=pressure and pressure.deferred or nil
 P._s657Window=window
 if due or P.nextBirth>P.time+World.STEP then
  P.nextBirth=(floor(P.time/World.STEP)+1)*World.STEP
 end
end
-- Admission is based on the incoming crosswind reservoir's live occupancy.
-- No permanent per-slot rejection: a later moist episode can fill a dry slot.
-- The entire annulus is outside the protected visible ring. Upwind is favored,
-- but lateral sources are retained so a veering flow does not starve the sky.
local function replenish(layer,x,z,arch,CA,frontAt,dx,dz)
 local l=P.layers[layer];local speed=sqrt(l.vx*l.vx+l.vz*l.vz)
 local ux,uz=dx,dz;if speed>.02 then ux,uz=l.vx/speed,l.vz/speed end
 local fx,fz=(x-l.x)/P.cell-.5,(z-l.z)/P.cell-.5
 local ix,iz=floor(fx),floor(fz)
 local supply,occupied,totalDemand=0,0,0;local candidates={};local epoch=floor(P.time/6)
 for rz=-12,12 do for rx=-12,12 do
  local xx,zz=ix+rx,iz+rz
  local ox,oz=xx-fx,zz-fz;local r=sqrt(ox*ox+oz*oz)
  local incoming=-(ox*ux+oz*uz)/max(r,.001)
  -- Select a wide crosswind corridor, not the narrow angular cone of S569.
  -- Keep an upstream margin as cloud growth/erosion is independent of position.
  local cross=abs(-ox*uz+oz*ux)
  -- Account for already-arrived and lateral clouds too. Filling just the
  -- upstream strip creates a runaway surplus when the wind turns back.
  if r<=11.25 then
   local demand,_,_,_,_,family=sample(layer,xx,zz,arch,frontAt)
   local area=Air.area(family)
   local w=(1-ease((r-4.3)/6.95))*.68+.32
   supply=supply+demand*w*area;totalDemand=totalDemand+demand*w
   local old=reservedOrLive(xx,zz,layer)
   if old then
    local remaining=old.life-old.age
    occupied=occupied+w*Air.area(old.family)*ease((remaining-180)/420)
   elseif r>=P.BIRTH_RADIUS and incoming>.04 and cross<7.5 and demand>.001 then
    local h=hash(xx,zz,817+layer*73+floor(P.time/420)*17)
    -- Each moist interval gets a different set of eligible source slots.
    -- Preserve dispersed source positions instead of overfilling the same
    -- central upwind streamline every six seconds.
    if h<demand then
     local score=incoming*.32+demand*.55+hash(xx,zz,epoch+1231)*.68
     candidates[#candidates+1]={x=xx,z=zz,score=score,demand=demand}
    end
   end
  end
 end end
 -- Area-weighted average for mixed regional demand; no global primary quota.
 local meanArea=totalDemand>0 and supply/totalDemand or 1
 local amount=min(2,max(0,supply-occupied)*.23/max(.001,meanArea))
 local n=floor(amount);if hash(ix,iz,epoch+991+layer*13)<amount-n then n=n+1 end
 if n>0 then
  table.sort(candidates,function(a,b)if a.score==b.score then if a.x==b.x then return a.z<b.z end return a.x<b.x end return a.score>b.score end)
  for i=1,min(n,#candidates)do local c=candidates[i];birth(c.x,c.z,layer,arch,CA,false,frontAt)end
 end
end
-- S591: integrate the continuous relaxation trajectory, not the final wind
-- velocity multiplied by the entire step. Midpoint regional wind sampling
-- reduces cadence error; the stable small-step series avoids cancellation.
-- Same world chart, owner, population admissions, and persistence schema.
function P.integrateWind(v,target,dt,tau)
 local h=dt/tau
 local a=1-exp(-h)
 local b=h<.001 and tau*h*h*(.5-h/6+h*h/24) or dt-tau*a
 return v+(target-v)*a, v*dt+(target-v)*b
end
local function advanceParcel(o,dt,keep695)
 if World.seeded(o.generation) or o._s657Reservation then
  o.age=o.age+dt
  if P._S614LocalFlowTrial then LocalFlow.worldStep(o,P.cell,P.time,dt,keep695)
  elseif o.localVX or o.localVZ then o.localVX,o.localVZ=nil,nil end
  return
 end
 local l=P.layers[o.layer];local ws=sqrt(l.vx*l.vx+l.vz*l.vz)
 local rate=.85+.30*(1-o.humidity)+.10*min(2,ws)
 o.age=o.age+dt*rate
 if P._S614LocalFlowTrial then LocalFlow.step(o,P.cell,P.time-.5*dt,dt,l,keep695)
 elseif o.localVX or o.localVZ then o.localVX,o.localVZ=nil,nil end
end
local layerTau={62,82,108}
local function tick(dt,x,z,arch,wind,CA,frontAt)
 if not(arch and CA and type(x)=='number' and type(z)=='number')then return end
 if type(arch.ambientCoverage)~='number' or not families[arch.ambientFamily] then return end
 -- A load callback can run before the active simulation profile is
 -- synchronized. Do not expose a saved contact to the renderer yet.
 if P._s672Await then
  if P._S615ContactTransportTrial and P._S614LocalFlowTrial then P._s615Contact=P._s672Await end
  P._s672Await=nil
 end
 dt=max(0,tonumber(dt) or 0);P.time=P.time+dt
 -- Surface outflow can change local gusts beneath a storm. Keep the
 -- original upper wind independent of where the player samples it.
 local dx,dz,drift
 local regional=regional665()
 P._s665Front=regional and frontAt or nil
 if P._s665Front then P._s665Sample=(P._s665Sample or 0)+1 end
 local targetTime=P.time-.5*dt
 if regional then
  local h,w
  h,w,dx,dz,targetTime=World.forecast665(arch._ambientSalt or 570,targetTime)
  drift=1.19+1.02*w
  if CA.advanceForecast665 then CA.advanceForecast665(arch,dt,h,w) end
 else
  local wx,wz=tonumber(wind and (wind.aloftX or wind.x)) or 0,tonumber(wind and (wind.aloftZ or wind.z)) or 0
  local speed=sqrt(wx*wx+wz*wz)
  if speed>.00001 then dx,dz=wx/speed,wz/speed
  else
   local heading=tonumber(wind and wind.angle) or .37
   dx,dz=math.cos(heading),math.sin(heading)
  end
  drift=max(1.25+.75*clamp(arch.wind or 0),speed*2.2)
 end
 for i,l in ipairs(P.layers)do
  local tau=layerTau[i]
  if regional or P._S591IntegralAdvectionTrial then
   local tx,tz=Air.wind(i,dx,dz,drift,targetTime,arch._ambientSalt)
   local vx,sx=P.integrateWind(l.vx,tx,dt,tau)
   local vz,sz=P.integrateWind(l.vz,tz,dt,tau)
   l.vx,l.vz=vx,vz;l.x=l.x+sx;l.z=l.z+sz
  else
   local tx,tz=Air.wind(i,dx,dz,drift,P.time,arch._ambientSalt)
   local a=1-exp(-dt/tau);l.vx=l.vx+(tx-l.vx)*a;l.vz=l.vz+(tz-l.vz)*a
   l.x=l.x+l.vx*dt;l.z=l.z+l.vz*dt
  end
 end
 aliases()
 local initializedHere695
 if not P.initialized and P._S657WorldSeedTrial then
  -- Regional birth backfills displacement, velocity and optical state
  -- to this very instant. On an empty t=0 bootstrap there is no older
  -- parcel to refresh and the next physical substep will advance all.
  initializedHere695=regional and dt==0 and not next(P.records)
  worldSupply(x,z,arch,CA,frontAt,true)
  P.initialized=true;P.nextSweep=P.time+2
 elseif not P.initialized then
  for layer,l in ipairs(P.layers)do
   local ix=floor((x-l.x)/P.cell);local iz=floor((z-l.z)/P.cell)
   for rz=-11,11 do for rx=-11,11 do
    local xx,zz=ix+rx,iz+rz
    if hash(xx,zz,817+layer*73)<sample(layer,xx,zz,arch,frontAt) then birth(xx,zz,layer,arch,CA,true,frontAt) end
   end end
  end
  P.initialized=true;P.nextBirth=P.time+3;P.nextSweep=P.time+2
 end
 local sweep=P.time>=P.nextSweep or (P._S657WorldSeedTrial and P.time>=P.nextBirth)
 -- Validate restored climate against the authoritative forecast before
 -- any optical sample, including frames between two admission passes.
 if P._S657WorldSeedTrial and (regional or P._s657Air) then World.record(P,arch) end
 -- S695. Every parcel in this physical substep shares the two
 -- exponential factors. Birth and backfill still use their own times.
 local keep695=P._S614LocalFlowTrial and dt>0 and LocalFlow.retention695(dt)
 local relax695=Condensate.relaxation695(dt)
 if P._s656Reserved then
  for k,o in pairs(P._s656Reserved)do
   advanceParcel(o,dt,keep695)
   if o.age>=o.life and sweep then
    P._s656Reserved[k]=nil;P._s656Reservations=P._s656Reservations-1
   end
  end
 end
 if not initializedHere695 then
  for _,o in pairs(P.records)do
   advanceParcel(o,dt,keep695)
   -- Local humidity is evaluated in the shared advecting air mass. Re-evaluate
   -- the target at a bounded cadence, but integrate continuously on simulation
   -- time. Keep birth humidity/geometry/seed immutable for cache regeneration.
   if regional then
    -- Integrate the *previous* target over the completed interval. Updating
    -- first would apply future weather retroactively on batched frames.
    o.opticalDepth=Condensate.advance(o.opticalDepth,o._s580Target,dt,relax695)
    if not o._s580Target or P.time>=(o._s580Next or 0) then
     local history=P._s657Air
     o._s580Target=World.target665(o,history[#history],Regional,Condensate)
     o._s580Next=(floor(P.time/World.STEP)+1)*World.STEP
    end
   elseif o._s580Target==nil or P.time>=(o._s580Next or 0) then
    local xx,zz=P.position(o);local a=P.layers[1]
    local humidity=Regional.humidityAt((xx-a.x)/P.cell,(zz-a.z)/P.cell,arch)
    local h=clamp(humidity+(o.layer==1 and .06 or o.layer==3 and -.07 or 0))
    o._s580Target=Condensate.target(o.family,h)
    o._s580Next=P.time+Condensate.sampleSeconds
   end
   if not regional then o.opticalDepth=Condensate.advance(o.opticalDepth,o._s580Target,dt,relax695) end
  end
 end
 if sweep then
  P.nextSweep=P.time+2
  for k,o in pairs(P.records)do if o.age>=o.life then
   P.records[k]=nil;P.count=P.count-1
   if indexed==P.records then slots[o.id]=nil end
  end end
 end
 if P._S657WorldSeedTrial and (P.time>=P.nextBirth or (dt>0 and outsideWindow(x,z))) then
  worldSupply(x,z,arch,CA,frontAt,false)
 elseif P.time>=P.nextBirth then
  P.nextBirth=P.time+6
  for i=1,3 do replenish(i,x,z,arch,CA,frontAt,dx,dz)end
 end
 if P._S615ContactTransportTrial and P._S614LocalFlowTrial then
  local C=V.require('CloudContact615');local S=V.require('Settings')
  P._s615Contact=C.update(P._s615Contact or C.new(),P,V.require('CloudVolumeGenerator414'),S.cloudHeightScale())
 elseif P._s615Contact then P._s615Contact=nil end
 -- S646 detached material research advances on the world simulation clock.
 local F646=V.require('CloudFragment646')
 if P._S656FragmentSaveTrial then markCommitted() end
 if F646._S646FragmentRegistryTrial then P._s646=F646.update(P._s646,P,V.require('CloudVolumeGenerator414'),arch,dt)
 elseif P._s646 then P.clearFragments646() end
 if not P._S617SharedMaterialUploadTrial or not P._S617ResidentContactTrial or not P._s615Contact then
  if P._s617GPU then P._s617GPU:clear();P._s617GPU=nil end
 end
end
function P.update(dt,x,z,arch,wind,CA,frontAt)
 if not P._S657WorldSeedTrial then
  P._s671Deferred=nil;P._s671Recheck=nil;P._s657Window=nil
  return tick(dt,x,z,arch,wind,CA,frontAt)
 end
 -- Bootstrap the same t=0 chart for a 60 Hz frame and a batched simulation
 -- step. Split at world-clock supply boundaries. Bound extreme catch-up:
 -- the last step samples the current cohort without replaying a long absence.
 dt=max(0,tonumber(dt) or 0)
 if not P.initialized and dt>0 then tick(0,x,z,arch,wind,CA,frontAt) end
 for _=1,63 do
  local gap=P.nextBirth-P.time
  -- Keep S659's eight-second transport clock independent of how a host
  -- batches world time. Preparation uses at most 16 compact slices per
  -- second at the larger source size. Retain the catch-up ceiling below.
  local contact=P._s615Contact or P._s672Await
  if contact and contact.world672 and contact.clock then
   local left=contact.clock+V.require('CloudContact615').INTERVAL-P.time
   if left>0 then gap=min(gap,left) end
   if contact.source672 then gap=min(gap,1) end
  end
  if gap<=0 or dt<=gap then break end
  tick(gap,x,z,arch,wind,CA,frontAt);dt=dt-gap
 end
 return tick(dt,x,z,arch,wind,CA,frontAt)
end
function P.coverAt(x,z)
 if not P.initialized then return nil end
 -- S679. Most worlds have no pending reservations. Reuse the render
 -- lookup for those coverage probes and leave the wider supply scan
 -- and restored worlds with reservations on the full lookup.
 local lookup=P._s656Reserved and reservedOrLive or P.get
 local transmission=1
 for i,l in ipairs(P.layers)do
  local fx,fz=(x-l.x)/P.cell-.5,(z-l.z)/P.cell-.5
  local ix,iz=floor(fx),floor(fz);local total,weight=0,0
  for dz=-4,5 do for dx=-4,5 do
   local rx,rz=ix+dx-fx,iz+dz-fz;local rr=rx*rx+rz*rz
   local w=(1-ease((sqrt(rr)-3.4)/1.1))/(1+.16*rr);weight=weight+w
   local o=lookup(ix+dx,iz+dz,i);if o then
    -- Retain lattice reservation but use the same translated parcel in the coverage proxy.
    if o.localX or o.localZ then
     local qx,qz=rx+(o.localX or 0)/P.cell,rz+(o.localZ or 0)/P.cell
     local qr=qx*qx+qz*qz;w=(1-ease((sqrt(qr)-3.4)/1.1))/(1+.16*qr)
    end
    total=total+P.envelope(o)*w end
  end end
  transmission=transmission*(1-clamp(total/max(weight,.001)))
 end
 return 1-transmission
end
function P.clearFragments646(resetSlot)
 if not resetSlot then P._s656Paused=durableGroups() end
 if P._s647GPU then P._s647GPU:clear();P._s647GPU=nil end
 P._s646=nil;for _,o in pairs(P.records)do o._s646Fragmented=o._s656Transferred;o._s646Frame=nil end
end
function P.reset()
 P.clearFragments646(true)
 calendars695={}
 indexed=nil;slots=nil;P._s657Window=nil
 P._s671Deferred=nil;P._s671Released=nil;P._s671Recheck=nil
 P._s672Await=nil;P._s672Saved=nil;P._s672Rejected=nil
 P._s665Sample=nil;P._s665Front=nil
 P._s657Air=nil;P._s657Saved=nil;P._s657HistoryRejected=nil;P._s665Retired=nil
 P._s656Paused=nil;P._s656Error=nil;P._s656Base=nil;P._s656Extra=nil
 P._s656Reserved=nil;P._s656Reservations=nil
 if P._s617GPU then P._s617GPU:clear();P._s617GPU=nil end
 P._s615Contact=nil;P.records={};P.count=0;P.serial=0;P.time=0;P.layers=newLayers();aliases()
 P.initialized=false;P.nextBirth=0;P.nextSweep=0
end
local fields={'ix','iz','generation','seed','born','age','life','grow','dissolve','baseY','topY','coverage','humidity','wind','opticalDepth','deck','modifierMask','patternMask'}
local function num(n)return string.format('%.17g',n)end
function P.encode()
 local rows,row={},{};local drift=false
 for _,o in pairs(P.records)do if o.age<o.life and not o._s656Transferred and ((o.localX or 0)~=0 or (o.localZ or 0)~=0) then drift=true;break end end
 -- Every record in one checkpoint uses the same columns. Only the
 -- concatenated strings escape this loop, never the local field array.
 for _,o in pairs(P.records)do if o.age<o.life and not o._s656Transferred then
  row[1],row[2]=o.family,o.subtype
  for i,k in ipairs(fields)do row[i+2]=num(o[k])end
  if drift then row[#fields+3],row[#fields+4]=num(o.localX or 0),num(o.localZ or 0) end
  rows[#rows+1]=table.concat(row,',')
 end end
 table.sort(rows)
 local head={drift and '614' or '570',P.initialized and 1 or 0,num(P.time),P.serial,num(P.nextBirth)}
 for _,l in ipairs(P.layers)do for _,k in ipairs({'x','z','vx','vz'})do head[#head+1]=num(l[k])end end
 head[#head+1]=table.concat(rows,';');return table.concat(head,'|')
end
function P.decode(data)
 P.reset();if type(data)~='string' or #data>1000000 then return false end
 local function finite(n)n=tonumber(n);return n and n==n and abs(n)<1e12 and n or nil end
 local header,body=data:match('^(.*)|([^|]*)$');if not header then return false end
 local a={};for part in header:gmatch('[^|]+')do a[#a+1]=part end
 local old=a[1]=='559';local drift=a[1]=='614'
 if not((old and #a==9)or((a[1]=='570' or drift) and #a==17))or(a[2]~='0' and a[2]~='1')then return false end
 local t,s=finite(a[3]),finite(a[4]);local nextBirth=finite(a[old and 9 or 5])
 if not(t and t>=0 and s and s>=0 and s==floor(s) and nextBirth)then return false end
 local layers=newLayers()
 for i,l in ipairs(layers)do for j,k in ipairs({'x','z','vx','vz'})do
  l[k]=finite(a[(old and 4 or 5+(i-1)*4)+j]);if l[k]==nil then return false end
 end end
 local records,count,ids={},0,{}
 -- Reuse the parser buffer within this decode only. Count the columns
 -- explicitly so a truncated row cannot inherit a previous row's tail.
 local parts,width={},#fields+2+(drift and 2 or 0)
 for row in body:gmatch('[^;]+')do
  local columns=0
  for p in row:gmatch('[^,]+')do
   columns=columns+1
   if columns>width then return false end
   parts[columns]=p
  end
  if columns~=width or not families[parts[1]] or not parts[2]:match('^[a-z_]+$') or count>=P.MAX then return false end
  local o={family=parts[1],subtype=parts[2],layer=Air.layer(parts[1])}
  for i,k in ipairs(fields)do o[k]=finite(parts[i+2]);if o[k]==nil then return false end end
  if drift then
   local a,b=finite(parts[#fields+3]),finite(parts[#fields+4]);local limit=P.cell*LocalFlow.MAX_FRACTION+1e-6
   if not(a and b) or a*a+b*b>limit*limit then return false end
   if a~=0 or b~=0 then o.localX,o.localZ=a,b end
  end
  if o.life<=0 or o.grow<=0 or o.dissolve<=0 or o.generation>s or o.generation<1 or o.generation~=floor(o.generation) or o.age<0 or o.born>t or o.ix~=floor(o.ix) or o.iz~=floor(o.iz) then return false end
  local k=key(o.ix,o.iz,o.layer);if records[k] or ids[o.generation] then return false end;ids[o.generation]=true
  if o.age<o.life then o.id='s559:'..o.generation;records[k]=o;count=count+1 end
 end
 if P._s617GPU then P._s617GPU:clear();P._s617GPU=nil end
 P._s615Contact=nil
 P.records,P.count,P.time,P.serial=records,count,t,s;P.layers=layers;aliases()
 P.initialized=a[2]=='1';P.nextBirth=nextBirth;P.nextSweep=t+2;return true
end
local baseKey,extraKey,worldKey='ambientPopulation559','ambientFragments656','ambientCohorts657'
local retiredKey='ambientRetired665'
local contactKey='ambientContact672'
function P.persist()
 if not P.initialized or P._s656Error then return false,P._s656Error or 'uninitialized' end
 local save=V.mod.save
 -- Refuse to write if the host changed save buckets before save.loaded, or
 -- if a valid checkpoint appeared only after an early empty load callback.
 if save:get(baseKey,nil)~=P._s656Base or save:get(extraKey,nil)~=P._s656Extra or save:get(contactKey,nil)~=P._s672Saved
  or save:get(worldKey,nil)~=P._s657Saved or save:get(retiredKey,nil)~=P._s665Retired then
  return false,'ambient save bucket changed'
 end
 local groups=durableGroups()
 local base=P.encode()
 if #base>1000000 then return false,'ambient checkpoint too large' end
 local extra=groups and V.require('CloudFragmentSave656').encode(P,base,groups)
 -- The host commits the mod bucket with the save. Publish the bound extension
 -- first and restore the previous value on a rejected base write.
 local worldData=World.encode(P,base,extra~=nil)
 local retired=World.retired665(P,base,groups)
 local contacts=P._s672Await or P._s615Contact
 local mixed
 if contacts and contacts.conservative then
  mixed=V.require('CloudContactSave672').encode(P,base,contacts)
 end
 local writes={
  {contactKey,mixed,P._s672Saved,'contact'},
  {extraKey,extra,P._s656Extra,'fragment'},
  {worldKey,worldData,P._s657Saved,'cohort'},
  {retiredKey,retired,P._s665Retired,'reservation'},
  {baseKey,base,P._s656Base,'ambient'}
 }
 for i,row in ipairs(writes)do
  if row[2]~=row[3] or row[1]==baseKey then
   local ok,result=pcall(save.set,save,row[1],row[2])
   if not ok or result==false then
    for j=i-1,1,-1 do
     local previous=writes[j]
     if previous[2]~=previous[3] then pcall(save.set,save,previous[1],previous[3]) end
    end
    return false,row[4]..' write rejected'
   end
  end
 end
 P._s672Saved=mixed
 P._s656Base,P._s656Extra,P._s657Saved,P._s665Retired=base,extra,worldData,retired
 return true
end
function P.restore()
 -- Never inherit another slot's registry or textures after a read failure.
 P.reset();P._s656Error='ambient read failed'
 local base=V.mod.save:get(baseKey,nil)
 local extra=V.mod.save:get(extraKey,nil)
 local saved=V.mod.save:get(worldKey,nil)
 local retired=V.mod.save:get(retiredKey,nil)
 local mixed=V.mod.save:get(contactKey,nil)
 if not base and not extra then
  P._s657Saved,P._s665Retired,P._s672Saved=saved,retired,mixed
  P._s656Error=nil;return false
 end
 if not P.decode(base) then P._s656Error='invalid ambient checkpoint';return false end
 P._s656Base,P._s656Extra,P._s657Saved,P._s665Retired=base,extra,saved,retired
 P._s672Saved=mixed
 if mixed then
  local ok,state=pcall(V.require('CloudContactSave672').decode,P,base,mixed)
  if ok and state then P._s672Await=state else P._s672Rejected=true end
 end
 if retired and not pcall(World.restoreRetired665,P,base,retired) then
  P._s656Error='invalid retired checkpoint';return false,P._s656Error
 end
 if saved then
  local ok,valid=pcall(World.restore,P,base,saved,families)
  P._s657HistoryRejected=not(ok and valid)
  P._s671Recheck=ok and valid and P.count+(P._s656Reservations or 0)>=P.MAX
 end
 if extra then
  P._s656Error='invalid fragment checkpoint'
  local ok,groups,reason,cadence=pcall(V.require('CloudFragmentSave656').decode,P,base,extra)
  if not ok then return false,P._s656Error end
  -- An older build may have saved a newer base without touching the extension.
  -- Never attach such stale groups, even when their generation IDs coincide.
  if groups then
   local reservations,n=P._s656Reserved or {},P._s656Reservations or 0
   for _,g in pairs(groups)do
    local o=g._s656Reservation
    if o then
     local k=key(o.ix,o.iz,o.layer)
     n=n+1
     if P.records[k] or reservations[k] or P.count+n>P.MAX then return false,P._s656Error end
     o._s657Reservation=World.seeded(tonumber(g.owner:match('^s559:(%d+)$')))
     reservations[k]=o
    end
   end
   P._s656Reserved,P._s656Reservations=reservations,n
   if P._s657Window and P.count+n>=P.MAX then P._s671Recheck=true end
   P.nextSweep=cadence.sweep
   for k,c in pairs(cadence)do
    if type(k)=='number' then c.owner._s580Target,c.owner._s580Next=c.target,c.at end
   end
  end
  P._s656Paused=groups;P._s656Error=nil
  return true,reason
 end
 return true
end
return P
