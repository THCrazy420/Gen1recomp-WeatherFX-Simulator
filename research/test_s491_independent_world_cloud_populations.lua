-- Weather FX S491 source/regime validation using the actual bundled LuaJIT.
-- Tests true independent world-cell occupancy, not framebuffer art.
local root=assert(arg and arg[1],'source root required')
local registry={}
local V={}
function V.require(name)
  if registry[name] then return registry[name] end
  local f,err=loadfile(root..'/lib/'..name..'.lua');assert(f,err)
  local m=f(V);registry[name]=m;return m
end
local M=V.require('CloudCohortPresence491')
local P=V.require('CloudCohortPlan490')
local N=0
for _,r in ipairs({'low','mid','high'}) do
  assert(M.weight(1,2,r,17,0)==0 and M.weight(1,2,r,17,-5)==0)
  assert(M.weight(1,2,r,17,0/0)==0 or M.weight(1,2,r,17,0/0)~=M.weight(1,2,r,17,0/0)) -- no cloud on invalid amount
  assert(M.worldIdentity(21,-11,r,71)==M.worldIdentity(21,-11,r,71))
  assert(M.worldIdentity(21,-11,r,71)~=M.worldIdentity(21,-11,r,72))
  assert(M.worldIdentity(21,-11,r,71)~=M.worldIdentity(22,-11,r,71))
  local histogram={0,0,0,0}
  for ix=-23,23 do for iz=-23,23 do
    local prev=0
    for j,amt in ipairs({.02,.06,.12,.21}) do
      local w=M.weight(ix,iz,r,119,amt)
      assert(w>=0 and w<=1 and w==w,'out-of-range density fraction')
      assert(w+1e-8>=prev,'cloud vanished as director planned more of same family')
      assert(w==M.weight(ix,iz,r,119,amt),'non-reproducible world identity')
      if w>.01 then histogram[j]=histogram[j]+1 end
      prev=w;N=N+1
    end
  end end
  assert(histogram[1]>0 and histogram[1]<histogram[2]
    and histogram[2]<histogram[3] and histogram[3]<histogram[4],
    'intended cover does not control actual independent cloud count')
  assert(histogram[4]<47*47 and histogram[4]>histogram[1]*3)
  print('S491_INDEPENDENT_COHORT_COUNT',r,unpack(histogram))
end
assert(M.weight(2,3,'nimbostratus',6,.21)==0)
assert(M.weight(2,3,'cumulonimbus',6,.21)==0)
assert(M.worldIdentity(2,3,'storm',6)==nil)
-- The existing core-primary condensation cell is gated by a different world
-- hash (salt230). Verify that independently occupied high cells can exist
-- *even where that primary weather layer has no cloud at all*.
local function fract(x)return x-math.floor(x) end
local function primaryGate(ix,iz)
 return fract(math.sin(ix*127.1+iz*311.7+230*74.7)*43758.5453123)
end
local independent=0
for ix=-24,24 do for iz=-24,24 do
 if primaryGate(ix,iz)<.85 and M.weight(ix,iz,'high',789,.12)>.95 then
   independent=independent+1
 end
end end
assert(independent>=40,'high clouds were still conditioned on the primary cloud gate')
-- Real director planner still owns intent. Sparse/clear=no cohort and storm
-- cells cannot be silently assigned to fair-weather ambient generator.
local clear,one,two,protected=0,0,0,0
for serial=1,2048 do
 local humidity=(serial%89)/88; local wind=(serial%53)/52
 local p=P.plan(serial,'cumulus',((serial*29)%85)/100,humidity,wind)
 if p.count==0 then clear=clear+1 elseif p.count==1 then one=one+1 else two=two+1 end
 for _,q in ipairs(p.layers) do
   assert(q.family~='nimbostratus' and q.family~='cumulonimbus')
   assert(M.weight(10,10,q.role,q.seed,0)==0)
   protected=protected+1
 end
end
assert(P.plan(42,'cirrus',0,.8,.3).count==0)
assert(P.plan(42,'cumulonimbus',.8,.9,.3).count==0)
assert(P.plan(42,'nimbostratus',.8,.9,.3).count==0)
assert(one>0 and two>0 and protected>0)
print(string.format('S491_SOURCE_QA_PASS samples=%d independent_high_in_primary_gaps=%d no_extra=%d one_extra=%d two_extra=%d',N,independent,clear,one,two))
print('S491_STATUS INTENT_AND_WORLD_CELL_SOURCE_ONLY_NO_NATIVE_VISIBLE_CLOUD_APPROVAL')
