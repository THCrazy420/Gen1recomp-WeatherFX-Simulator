-- S657. Coordinates are signed cells in the advecting air chart. The
-- observer selects a bounded window to evaluate, never the parcel recipe.
-- Disjoint numeric namespaces keep S559 owner IDs and S656 saves readable.
local M={FIRST=100000000000,TAIL=700000000000,STEP=6}
local floor=math.floor
local MOD=2147483647
-- Integer products remain exact in LuaJIT doubles. Mix low and high words
-- nonlinearly; just multiplying a linear lattice index produces bands of
-- constant differences between adjacent seeds.
local function mix(n,k)
 n=(n*48271+k%MOD+104729)%MOD
 local a,b=n%65521,floor(n/65521)
 return (n*31991+a*b*43+a*a*137+b*b*757)%MOD
end
local function roll(n,k)return mix(mix(n,k),k+137)/MOD end
function M.seeded(n)return n and n>=M.FIRST and n<M.TAIL end
local function boundary(n,phase,epoch)
 return phase+3300*epoch+1000*(roll(mix(n,epoch),2)-.5)
end
function M.cohort(salt,x,z,layer,t,calendar695,slot695)
 local n=mix(mix(mix(mix(657,salt),x),z),layer)
 local phase=3300*roll(n,1)
 local e=floor((t-phase)/3300)
 -- Adjacent starts differ by 2300..4300 seconds. One monotonically
 -- increasing sequence gives the same age on either side of a map seam.
 -- Each sampled boundary is exact. A one-epoch correction keeps the
 -- common endpoint, avoiding a second set of hashes on every cell.
 local born,finish=boundary(n,phase,e)
 if born>t then
  e=e-1
  born,finish=boundary(n,phase,e),born
 else
  finish=boundary(n,phase,e+1)
  if finish<=t then
   e=e+1
   born,finish=finish,boundary(n,phase,e+1)
  end
 end
 -- S695. Keep the exact next boundary. Adding the lifetime back to
 -- born can round differently close to a change of cohort.
 if calendar695 then calendar695[slot695]=finish end
 local event=mix(mix(n,e),1907)
 local other=mix(mix(mix(mix(mix(3343,z),x),e),salt),layer)
 local id=M.FIRST+mix(event,3)*256+floor(256*roll(other,4))
 local seed=1+floor(1e9*roll(mix(other,event),5))
 return id,seed,born,finish-born,155+160*roll(event,6),300+360*roll(event,7),roll(event,8)
end
-- A hash is not a uniqueness guarantee. Check both the ordinary registry and
-- detached/pending material before accepting an ID. A true collision defers
-- admission rather than substituting another recipe or replacing a live owner.
function M.identities(pop)
 local taken={}
 for _,o in pairs(pop.records)do taken[o.id]=true end
 if pop._s646 then for id in pairs(pop._s646.groups) do taken[id]=true end end
 if pop._s656Paused then for id in pairs(pop._s656Paused) do taken[id]=true end end
 return taken
end
-- S665. A common slow pressure cycle modulates moisture, wind speed and
-- veering. The two shorter waves keep one forecast from simply looping.
-- All layers see the same pressure field. Air.wind adds vertical shear.
-- Use the centre of a *world* interval for forcing. Continuous relaxation
-- within each interval composes exactly when the host splits a frame.
function M.forecast665(salt,t)
 local mid=(floor(t/M.STEP)+.5)*M.STEP
 local phase=roll(salt,665)*6.283185307179586
 local phase2=roll(salt,4967)*6.283185307179586
 local p=mid/762+phase
 local q=mid/1327+phase2
 local h=.56+.17*math.sin(p)+.115*math.sin(q)+.055*math.sin(mid/334+phase2)
 local w=.415+.175*math.cos(p)+.11*math.sin(mid/421+phase2)+.06*math.cos(q)
 local bearing=(salt*48271%2147483647)/2147483647*6.283185307179586
 local turn=bearing+.65*math.sin(q)-.38*math.cos(p)
 return h,w,math.cos(turn),math.sin(turn),mid
end
-- Sample the ambient birth climate in the advecting low-air chart, rather
-- than at the later frame when an upper parcel first enters the reservoir.
-- 74 minutes span a full 4300 s life, including the previous minute edge.
local function band(t)return floor(t/60) end
function M.record(pop,arch)
 local stamp=band(pop.time)
 local history=pop._s657Air or {}
 -- The forecast and history can be independently absent in older slots.
 -- Never mix a previous forecast's conditions into a new salt's cohort.
 if #history>0 and history[#history]._ambientSalt~=(arch._ambientSalt or 570) then
  history={};pop._s657Window=nil
 end
 if #history>0 and history[#history].stamp==stamp then return end
 local a,b,c=pop.layers[1],pop.layers[2],pop.layers[3]
 local v={stamp=stamp,_ambientSalt=arch._ambientSalt or 570,
  ambientFamily=arch.ambientFamily,ambientCoverage=arch.ambientCoverage,
  ambientTarget=arch.ambientTarget or arch.ambientCoverage,humidity=arch.humidity or .55,wind=arch.wind or .3,
  _ambientPreviewFamily=arch._ambientPreviewFamily or (arch._naturalAmbientFamily and arch.ambientFamily~=arch._naturalAmbientFamily),
  dx2=(b.x-a.x)/pop.cell,dz2=(b.z-a.z)/pop.cell,dx3=(c.x-a.x)/pop.cell,dz3=(c.z-a.z)/pop.cell}
 history[#history+1]=v
 while history[1].stamp<stamp-73 do table.remove(history,1) end
 pop._s657Air=history
end
function M.airAt(pop,layer,ix,iz,born)
 local history=pop._s657Air
 local i=#history
 while i>1 and history[i].stamp>band(born) do i=i-1 end
 local a=history[i]
 local dx=layer==1 and 0 or layer==2 and a.dx2 or a.dx3
 local dz=layer==1 and 0 or layer==2 and a.dz2 or a.dz3
 return a,ix+.5+dx,iz+.5+dz
end
-- Rebuild the moisture response a late-entering parcel would have had
-- if resident since birth. The air chart, including layer shear, is sampled
-- on the same minute boundaries for resident and reconstructed parcels.
function M.target665(o,a,regional,condensate,lowMoisture)
 local layer=o.layer
 local dx=layer==1 and 0 or layer==2 and a.dx2 or a.dx3
 local dz=layer==1 and 0 or layer==2 and a.dz2 or a.dz3
 local m=lowMoisture or regional.moisture(o.ix+.5+dx,o.iz+.5+dz,a._ambientSalt)
 local humidity=math.max(0,math.min(1,a.humidity+.50*(m-.5)))
 local h=humidity+(layer==1 and .06 or layer==3 and -.07 or 0)
 return condensate.target(o.family,h)
end
function M.backfill665(pop,o,regional,condensate)
 local history=pop._s657Air
 local i=#history
 while i>1 and history[i].stamp>band(o.born) do i=i-1 end
 local t=math.max(o.born,history[i].stamp*60)
 local tau=o.opticalDepth
 local target
 -- The low deck is stationary in this air chart. Upper decks retain the
 -- true historical relative offset at each climate sample.
 local low=o.layer==1 and regional.moisture(o.ix+.5,o.iz+.5,history[i]._ambientSalt)
 for j=i,#history do
  local nextAir=history[j+1]
  local finish=nextAir and nextAir.stamp*60 or pop.time
  target=M.target665(o,history[j],regional,condensate,low)
  tau=condensate.advance(tau,target,finish-t)
  t=finish
 end
 o.opticalDepth=tau
 o._s580Target=target
 o._s580Next=(floor(pop.time/M.STEP)+1)*M.STEP
end
-- S671. Only the pressure path allocates a list. Keep the entire supply
-- window and a generous margin for steering, footprints and cast shadows.
-- Never release live contacts, observed split sources or leased material.
function M.distant671(pop,x,z)
 local pinned,rows={},{}
 if pop._s615Contact then
  for _,p in pairs(pop._s615Contact.pairs)do pinned[p.a],pinned[p.b]=true,true end
  local job=pop._s615Contact.source672
  if job then pinned[job.a],pinned[job.b]=true,true end
 end
 if pop._s646 then
  for id in pairs(pop._s646.groups)do pinned[id]=true end
  local w=pop._s646._s655Watch
  if w and w.owner then pinned[w.owner.id]=true end
 end
 if pop._s656Paused then for id in pairs(pop._s656Paused)do pinned[id]=true end end
 local protect=(16*pop.cell)^2
 for k,o in pairs(pop.records)do
  if M.seeded(o.generation) and not pinned[o.id] and not o._s656Transferred
    and not o._s646Fragmented and not o._s646Frame and o.age<o.life then
   local px,pz=pop.position(o)
   local d=(px-x)^2+(pz-z)^2
   if d>protect then rows[#rows+1]={key=k,owner=o,d=d} end
  end
 end
 table.sort(rows,function(a,b)
  if a.d==b.d then return a.owner.generation<b.owner.generation end
  return a.d<b.d
 end)
 return rows
end

-- An ID is insufficient proof. Prior settings, missing history or legacy
-- material can produce the same ID with a different physical state. Only
-- accept the identical source recipe and a trajectory within round-off.
function M.replayMatches671(o,q)
 return q and o.id==q.id and o.seed==q.seed and o.generation==q.generation
  and o.family==q.family and o.subtype==q.subtype
  and o.modifierMask==q.modifierMask and o.patternMask==q.patternMask
  and o.humidity==q.humidity and o.coverage==q.coverage and o.wind==q.wind
  and o.baseY==q.baseY and o.topY==q.topY and o.deck==q.deck
  and o.born==q.born and o.life==q.life and o.grow==q.grow and o.dissolve==q.dissolve
  and math.abs(o.age-q.age)<1e-5
  and math.abs((o.localX or 0)-(q.localX or 0))<1e-6
  and math.abs((o.localZ or 0)-(q.localZ or 0))<1e-6
  and o._s580Target==q._s580Target and o._s580Next==q._s580Next
  and math.abs(o.opticalDepth-q.opticalDepth)<1e-9
end
-- Optional, hash-bound extension only. S559/570/614 remain readable and
-- S656 continues to own committed groups. No save contents are evaluated.
local names={'stamp','_ambientSalt','ambientCoverage','ambientTarget','humidity','wind','dx2','dz2','dx3','dz3'}
local function digest(s)
 return love.data.encode('string','hex',love.data.hash('sha256',s))
end
local function number(x)return string.format('%.17g',x) end
local function owners(pop)
 local rows={}
 for _,o in pairs(pop.records) do if o.age<o.life and not o._s656Transferred then rows[#rows+1]=o end end
 table.sort(rows,function(a,b)return a.generation<b.generation end)
 return rows
end
function M.encode(pop,base,has656)
 if not pop._s657Air or not (love and love.data and love.data.hash and love.data.encode) then return nil end
 local lines={}
 for _,a in ipairs(pop._s657Air) do
  local parts={a.ambientFamily,a._ambientPreviewFamily and 1 or 0}
  for _,k in ipairs(names)do parts[#parts+1]=number(a[k]) end
  lines[#lines+1]=table.concat(parts,',')
 end
 local window={number(pop.nextSweep)}
 for _,v in ipairs(pop._s657Window or {})do
  window[#window+1]=number(v[1]);window[#window+1]=number(v[2])
 end
 local timing={}
 if not has656 then
  for _,o in ipairs(owners(pop)) do
   timing[#timing+1]=o._s580Target and (number(o._s580Target)..','..number(o._s580Next)) or '-'
  end
 end
 local body=table.concat(window,',')..'|'..table.concat(lines,';')..'|'..table.concat(timing,';')
 return '657a:'..digest(base)..':'..digest(body)..':'..body
end
local function values(s,sep,limit)
 local t={}
 for k in s:gmatch('[^'..sep..']+') do
  assert(#t<limit and #k<=512);t[#t+1]=k
 end
 return t
end
local function read(s)
 local n=tonumber(s)
 assert(n and n==n and math.abs(n)<1e12)
 return n
end
-- An accepted split can finish evaporating before its original cohort
-- expires. S656 stores a reservation with each live group. Keep only the
-- remaining vacant slots after retirement, or re-entering the window can
-- rebuild the very same parent from its discrete birth event.
local retiredFields={'ix','iz','age','life','grow','dissolve','humidity','localX','localZ'}
function M.retired665(pop,base,groups)
 local live,rows={},{}
 if groups then for _,g in pairs(groups) do
  if g._s656Reservation then live[g._s656Reservation]=true end
 end end
 local function add(o)
  if o.age>=o.life then return end
  local parts={(o._s657Reservation or M.seeded(o.generation)) and 1 or 0}
  for _,k in ipairs(retiredFields) do parts[#parts+1]=number(o[k] or 0) end
  rows[#rows+1]=table.concat(parts,',')
 end
 for _,o in pairs(pop.records)do
  if o._s656Transferred and not (groups and groups[o.id]) then add(o) end
 end
 if pop._s656Reserved then for _,o in pairs(pop._s656Reserved)do
  if not live[o] then add(o) end
 end end
 if #rows==0 then return end
 table.sort(rows)
 local body=table.concat(rows,';')
 return '665r:'..digest(base)..':'..digest(body)..':'..body
end
function M.restoreRetired665(pop,base,extra)
 assert(type(extra)=='string' and #extra<=512000 and extra:sub(1,5)=='665r:')
 if extra:sub(6,69)~=digest(base) then return end
 local body=extra:sub(136)
 assert(digest(body)==extra:sub(71,134))
 local rows=values(body,';',pop.MAX-pop.count)
 local reserved={}
 for _,row in ipairs(rows)do
  local f=values(row,',',10)
  assert(#f==10 and (f[1]=='1' or f[1]=='0'))
  local o={layer=1,family='stratocumulus',_s657Reservation=f[1]=='1'}
  for j,k in ipairs(retiredFields) do o[k]=read(f[j+1]) end
  assert(o.ix==floor(o.ix) and o.iz==floor(o.iz) and o.age>=0 and o.age<o.life
    and o.grow>=1 and o.dissolve>=1 and o.humidity>=0 and o.humidity<=1
    and o.localX^2+o.localZ^2<=pop.cell^2)
  local key='1:'..o.ix..':'..o.iz
  assert(not reserved[key] and not pop.records[key])
  reserved[key]=o
 end
 pop._s656Reserved,pop._s656Reservations=reserved,#rows
end
function M.restore(pop,base,extra,families)
 if type(extra)~='string' or #extra>140000 or extra:sub(1,5)~='657a:' or extra:sub(6,69)~=digest(base) then return false end
 local body=extra:sub(136)
 if digest(body)~=extra:sub(71,134) then return false end
 local w,h,t=body:match('^([^|]+)|([^|]+)|([^|]*)$')
 local win=values(w,',',7)
 assert(#win==1 or #win==7)
 local sweep=read(win[1])
 local window,air=nil,{}
 if #win==7 then
  window={}
  for i=1,3 do window[i]={read(win[2*i]),read(win[2*i+1])} end
 end
 for _,line in ipairs(values(h,';',74))do
  local v=values(line,',',12)
  assert(#v==12 and families[v[1]] and (v[2]=='0' or v[2]=='1'))
  local a={ambientFamily=v[1],_ambientPreviewFamily=v[2]=='1'}
  for j,k in ipairs(names)do a[k]=read(v[j+2]) end
  assert(a._ambientSalt>=0 and a._ambientSalt<1000003 and a._ambientSalt==floor(a._ambientSalt))
  assert(a.stamp==floor(a.stamp) and a.stamp>=0 and a.stamp<=band(pop.time) and
   (#air==0 or (a.stamp>air[#air].stamp and a._ambientSalt==air[1]._ambientSalt)))
  for j=3,6 do local n=a[names[j]];assert(n>=0 and n<=1) end
  air[#air+1]=a
 end
 assert(#air>0 and sweep>=0)
 local timing=values(t,';',pop.MAX)
 local list=owners(pop)
 assert(#timing==0 or #timing==#list)
 for i,line in ipairs(timing)do
  if line~='-' then
   local pair=values(line,',',2)
   local target,at=read(pair[1]),read(pair[2])
   assert(target>0 and target<=16 and at>=0 and at<=pop.time+6.00001)
   timing[i]={target,at}
  end
 end
 for i,pair in ipairs(timing)do
  if pair~='-' then list[i]._s580Target,list[i]._s580Next=pair[1],pair[2] end
 end
 pop._s657Air,pop._s657Window,pop.nextSweep=air,window,sweep
 return true
end
return M
