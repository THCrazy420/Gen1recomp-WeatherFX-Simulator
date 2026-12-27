-- S444 PRIVATE read-only source provenance + diagnostic effectiveness.
-- NO draw override, native image synthesis, or visual art assertion.
local M={}
local floor=math.floor
local function nonnegInt(v) return type(v)=='number' and v==v and v>=0 and v==floor(v) end
local function countOK(c)
 if type(c)~='table' then return false end
 for _,k in ipairs({'attempted','submitted','ablation','failed','empty'}) do
  if not nonnegInt(c[k]) then return false end
 end
 return c.submitted+c.ablation+c.failed+c.empty==c.attempted
end
local function liveOwners(entries,stats,family)
 if type(entries)~='table' or type(stats)~='table' or
    not nonnegInt(stats.resident) or stats.resident~=4 or
    not nonnegInt(stats.building) or stats.building~=0 then
  return nil,'resident-families-unqualified'
 end
 local keys,owners,n={}, {},0
 for key,e in pairs(entries) do
  if type(e)~='table' or e.state~='ready' or
     type(e.owner)~='string' or e.owner=='' or
     type(e.key)~='string' or e.key~=key or
     e.family~=family or
     e.textureA==nil or e.textureB==nil then
   return nil,'foreign-or-incomplete-volume-owner'
  end
  if owners[e.owner] then return nil,'duplicate-world-owner' end
  owners[e.owner]=true
  n=n+1;keys[n]=key
 end
 if n~=stats.resident then return nil,'generator-count-disagrees-with-entries' end
 table.sort(keys)
 return keys
end
function M.provenance(entries,stats,ledger,sky,weatherId,family,mode)
 if type(family)~='string' or family=='' or weatherId~='CLEAR' then
  return nil,'not-a-live-clear-sky-cirrus-test'
 end
 local keys,why=liveOwners(entries,stats,family)
 if not keys then return nil,why end
 if type(ledger)~='table' or ledger.mode~=mode or
    not nonnegInt(ledger.frame) or ledger.frame<1 or
    type(ledger.counts)~='table' or
    not (countOK(ledger.counts.generated) and
      countOK(ledger.counts.procedural) and
      countOK(ledger.counts.storm) and
      countOK(ledger.counts.other)) then
  return nil,'missing-or-invalid-live-frame-ledger'
 end
 if type(sky)~='table' or type(sky.path)~='string' or sky.path=='' then
  return nil,'missing-live-smoothsky-state'
 end
 return {ownerKeys=keys,resident=#keys,family=family,
   sourceKey='s415:'..family,weather=weatherId,
   frame=ledger.frame,mode=mode,skyPath=sky.path,
   skySourceKey=tostring(sky.s422Source or ''),
   generated=ledger.counts.generated,procedural=ledger.counts.procedural,
   storm=ledger.counts.storm,other=ledger.counts.other}
end
function M.effect(ledger,cloudMode,skyMode,sky)
 if type(ledger)~='table' or type(ledger.counts)~='table' or
    not countOK(ledger.counts.generated) or
    not countOK(ledger.counts.procedural) then
  return false,'invalid-current-draw-acknowledgements'
 end
 local g,p=ledger.counts.generated,ledger.counts.procedural
 if cloudMode=='hide-generated' or cloudMode=='hide-ordinary' then
  if g.ablation<1 or g.submitted~=0 then
   return false,'R16F-ABLATABLE-SUBMISSIONS-NOT-ISOLATED'
  end
 elseif g.submitted<1 then return false,'no-real-generated-submission'
 end
 if cloudMode=='hide-procedural' or cloudMode=='hide-ordinary' then
  if p.submitted~=0 then return false,'procedural-submission-not-suppressed' end
  if p.ablation==0 then
   return true,'UNTESTABLE_PROCEDURAL_ABSENT' -- never claim procedural-source elimination
  end
 end
 if skyMode=='host' then
  if sky.path~='host-s442-isolated' or sky.s430Single~=false then
   return false,'host-sky-ablation-not-acknowledged'
  end
 elseif skyMode=='gradient-only' and sky.s442SkyIsolation~='gradient-only' then
  return false,'gradient-only-sky-ablation-not-acknowledged'
 elseif skyMode=='regional-ns-off' and sky.s442SkyIsolation~='regional-ns-off' then
  return false,'regional-ns-sky-ablation-not-acknowledged'
 end
 return true,'ACTUALLY_SUBMITTED_OR_ABLATED'
end
return M
