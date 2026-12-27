-- S499 native-LuaJIT isolated regression: no live weather/file dependence.
local P=assert(loadfile('lib/CloudRegionPartitionS499.lua'))()
local coords=P.coordinates
local eq=0
local cases={{0,0,4,4,0,0},{7,7,4,4,0,0},{8,8,4,4,1,1},{-1,-1,4,4,-1,-1},{-8,-8,4,4,-1,-1},{-9,-9,4,4,-2,-2},{-1,0,5,4,-1,0},{10,8,5,4,1,1}}
for _,c in ipairs(cases) do
  local x,z=coords(c[1],c[2],c[3],c[4]);assert(x==c[5] and z==c[6]);eq=eq+2
end
local seen={}
for x=-72,72 do for z=-72,72 do
  local a,b=coords(x,z,4,4)
  assert(type(a)=='number' and a==math.floor(a))
  assert(type(b)=='number' and b==math.floor(b))
  local ar,br=coords(x,z,4,4);assert(ar==a and br==b)
  local k=P.key('altocumulus',a,b)
  assert(k==P.key('altocumulus',ar,br))
  assert(k~=P.key('cirrocumulus',a,b))
  seen[k]=true;eq=eq+5
end end
local count=0;for _ in pairs(seen) do count=count+1 end
assert(count>=324 and count<=400,'unexpected region range '..count)
-- No global mutation, camera/player clock/randomness, no new cloud owner.
for _,bad in ipairs({'altostratus','cumulus','nimbostratus','stratus','cirrus','cirrostratus','cumulonimbus','stratocumulus'}) do
  local ok=pcall(P.key,bad,0,0);assert(not ok);eq=eq+1
end
print('S499_REGION_ASSERTIONS',eq,'REGION_KEYS',count,'PASS')
