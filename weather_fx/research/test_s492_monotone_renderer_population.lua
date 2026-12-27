-- S492: actual Weather FX S491 cloud presence and S490 Director planners,
-- plus the new world-stratified candidate membership rule. No fake pixels.
local root=assert(arg and arg[1],'Weather FX mod source root required')
local registry, V = {}, {}
function V.require(name)
  if registry[name] then return registry[name] end
  local f,err=loadfile(root..'/lib/'..name..'.lua');assert(f,err)
  local m=f(V);registry[name]=m;return m
end
local S=V.require('CloudCohortSelection492')
local P=V.require('CloudCohortPresence491')
local Plan=V.require('CloudCohortPlan490')
local roles={'low','mid','high'}
local amounts={0,.01,.02,.04,.06,.08,.12,.16,.21}
-- Authored scenario grid; no camera or player data.
for _,role in ipairs(roles) do
  assert(S.admit(0,0,'storm',19)==false)
  local macroTests=0
  for seed=1,48 do
    for mx=-6,6 do for mz=-6,6 do
      local owners=0
      for dx=0,2 do for dz=0,2 do
        local ix,iz=mx*3+dx,mz*3+dz
        if S.admit(ix,iz,role,seed) then owners=owners+1 end
      end end
      assert(owners==1,'not exactly one stable owner per world macro-cell')
      macroTests=macroTests+1
    end end
  end
  local sums={0,0,0,0,0,0,0,0,0}
  local originalOwners={}
  local comparisons=0
  for seed=1,96 do
    for bx=-2,2 do for bz=-2,2 do
      local previous={}
      for ai,amt in ipairs(amounts) do
        local current={}
        local count=0
        for ix=bx*4-6,bx*4+6 do
          for iz=bz*4-6,bz*4+6 do
            if S.admit(ix,iz,role,seed) and P.weight(ix,iz,role,seed,amt)>.01 then
              local id=P.worldIdentity(ix,iz,role,seed)
              current[id]=true;count=count+1
            end
          end
        end
        assert(count<=S.maximumForRadius(6,6),'overbudget cloud set')
        for id in pairs(previous) do
          assert(current[id], 'selected world cloud evicted when only amount grew: '..tostring(id))
        end
        previous=current
        sums[ai]=sums[ai]+count
        comparisons=comparisons+1
      end
    end end
  end
  assert(sums[1]==0 and sums[#amounts]>sums[5]*1.5, 'not responding to requested partial coverage')
  assert(sums[#amounts]>sums[2] and sums[2]>0, 'low/high amounts no range')
  print('S492_MACRO_WORLD_OWNER_PASS',role,'macro_groups',macroTests,'one_per_3x3=true',
    'independent_seed=true')
  local tableText={}
  for i,amt in ipairs(amounts) do tableText[#tableText+1]=string.format('%.2f=%.2f',amt,sums[i]/(96*25)) end
  print('S492_WORLD_CLOUD_POPULATION',role,table.concat(tableText,','))
  print('S492_MONOTONE_OWNER_SET_PASS',role,'states',comparisons,'no_birth_rollbacks',0)
end
-- Upper bound proof across changing square centres: any admitted donor in
-- bounded viewport is drawn, without top-K ordering / occupant evictions.
for side=0,9 do for depth=0,9 do
 for ox=-5,5 do for oz=-5,5 do
   local count=0
   for ix=ox-side,ox+side do for iz=oz-depth,oz+depth do
      if S.admit(ix,iz,'high',19) then count=count+1 end
   end end
   assert(count<=S.maximumForRadius(side,depth),'macro bound underestimated')
 end end
end end
assert(Plan.plan(41,'cumulonimbus',.8,.9,.2).count==0)
assert(Plan.plan(41,'nimbostratus',.8,.9,.2).count==0)
assert(Plan.plan(41,'cirrus',0,.8,.2).count==0)
print('S492_SOURCE_QA_PASS no_synthetic_cloud_pictures_or_approval')
