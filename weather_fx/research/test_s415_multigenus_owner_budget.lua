-- S415 production source contracts. NOT substituted for Yellow/Crystal images.
local path=assert(os.getenv('WFX_S415_SOURCE'))
local Grammar=assert(loadfile(path..'/lib/CloudFormationSystem413.lua'))({})
local Route=assert(loadfile(path..'/lib/CloudRouteContractS403.lua'))()
local stub={require=function(name)
  if name=='CloudFormationSystem413' then return Grammar end
  if name=='CloudRouteContractS403' then return Route end
  error(name)
end}
local M=assert(loadfile(path..'/lib/CloudVolumeGenerator414.lua'))(stub)
local Binding=assert(loadfile(path..'/lib/CloudVolumeBinding415.lua'))(stub)
local accepted={}
for _,family in ipairs(Grammar.FAMILIES) do
  local desc=Route.families[family]
  local r={family=family,mode=desc.mode,front=false,key=family..':s415:4:7:8',_S415StableOwner=true}
  local p,why=Binding.qualify(r,false)
  assert(p and p.family==family and p.mode==desc.mode and p.key:find(family,1,true),why)
  assert(not Binding.qualify({family=family,mode=desc.mode,key='camera-family-aggregate'},false))
  assert(not Binding.qualify({family=family,mode=desc.mode,key='detached',front=true,_S415StableOwner=true},false))
  if family=='cumulonimbus' or family=='nimbostratus' then
    assert(not Binding.qualify(r,true),'physical storms leaked into ambient front path')
  else assert(Binding.qualify(r,true)) end
  accepted[#accepted+1]=p
end
assert(#accepted==10)
M.WIDTH=8;M.HEIGHT=6;M.DEPTH=6;M.MAX_OWNERS=12;M.SLICES_PER_FRAME=4
local uploaded,freed=0,0
local cat={unpackVolume=function(data,w,h,d)
  assert(#data==w*h*d*2,'invalid generated voxels')
  uploaded=uploaded+1
  return {release=function(self) assert(not self.dead);self.dead=true;freed=freed+1 end}
end}
-- Thirteen owner population, one spare fails closed rather than thrashing.
local family='cumulus'
for i=1,12 do assert(M.getPair(cat,'ambient:cumulus:'..i,family)==nil) end
local start=M.stats()
assert(start.entries==12 and start.loads==0)
for f=1,38 do
  M.nextFrame()
  assert(M.stats().frameSlices<=4,'per-owner generation spike')
  for i=1,12 do M.getPair(cat,'ambient:cumulus:'..i,family) end
end
local s=M.stats()
assert(s.maxFrameSlices==4 and s.slices==12*2*M.DEPTH,'invalid global slice accounting')
assert(s.entries==12 and s.evictions==0,'visible owner cache thrashed')
assert(not M.getPair(cat,'ambient:cumulus:13',family),'overflow must fail closed')
assert(M.stats().evictions==0)
for i=1,180 do
  M.nextFrame()
  for k=1,12 do M.getPair(cat,'ambient:cumulus:'..k,family) end
end
local q=M.stats()
assert(q.resident==12 and q.entries==12 and q.loads==24 and q.evictions==0,
  'twelve owner visibility or buffer reuse failure')
assert(q.peakOwners==nil or q.peakOwners<=12)
for i=1,10 do
  M.nextFrame()
  for k=2,12 do M.getPair(cat,'ambient:cumulus:'..k,family) end
end
M.getPair(cat,'ambient:cumulus:13',family)
assert(M.stats().evictions==1,'culled old texture did not retire')
M.releaseAll()
assert(M.stats().entries==0 and freed>=22 and not M.enabled)
print('WFX_S415_ROUTING_GLOBAL_BUDGET_PASS',#accepted,'families',s.slices,'slices',uploaded,'uploads',freed,'releases')
