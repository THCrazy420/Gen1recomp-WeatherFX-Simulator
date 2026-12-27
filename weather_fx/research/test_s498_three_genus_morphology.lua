-- Standalone S498 source test: run from an extracted private source tree with
-- original Gen1Recomp bundled LuaJIT using: luajit research/test_s498_three_genus_morphology.lua .
-- This file is a QA helper, not an autostart mod or game-facing feature.
local root=(arg and arg[1]) or '.'
local G=assert(loadfile(root..'/lib/CloudShapeGenome.lua'))(nil)
local families={'cumulus','stratocumulus','stratus','altocumulus','altostratus',
    'cirrus','cirrostratus','cirrocumulus','nimbostratus','cumulonimbus'}
local target={altostratus=true,altocumulus=true,cirrocumulus=true}
local exact,num,changed,variants=0,0,0,{}
local function one(g,f,k,on)
  return {G.remapPuff(g,f,'standard',k,.12,-.13,.21,.3,.24,.42,0,0,nil,.21,.72,.62,on)}
end
local function same(a,b)
 for i=1,6 do if a[i]~=b[i] then return false end end
 return true
end
for _,f in ipairs(families) do
 local seen={}
 for i=1,90 do
  local g=G.derive(i-46,#f*13,187)
  local signature={}
  for k=1,19 do
   local off=one(g,f,k,false);local on=one(g,f,k,true)
   local second=one(g,f,k,true)
   assert(same(on,second),'nondeterministic '..f)
   if not target[f] then assert(same(off,on),'foreign family changed '..f);exact=exact+1
   elseif not same(off,on) then changed=changed+1 end
   for j=1,6 do
    local v=on[j]
    assert(type(v)=='number' and v==v and math.abs(v)<1e6,'nonfinite morphology')
    signature[#signature+1]=string.format('%.5f',v)
   end
   num=num+1
  end
  if target[f] then
    local key=table.concat(signature,',');assert(not seen[key],'repeated phenotype '..f);seen[key]=true
  end
 end
 if target[f] then variants[f]=90 end
end
assert(exact==7*90*19)
assert(changed==3*90*19)
print('S498 source QA PASSED',num,'puff samples',exact,'foreign family exact',changed,'target family changed')
for f,n in pairs(variants) do print('S498 distinct',f,n) end
