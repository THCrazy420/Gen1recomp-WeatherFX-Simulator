-- S502 ROM-free source contract. Executes exact S502 source function block,
-- never an imitation. Verify no cloud/director changes are needed to enable it.
local fh=assert(io.open(assert(arg[1]),'rb'));local source=fh:read('*a');fh:close()
local a=assert(source:find('CinematicAtmos._S496ActiveUniformGuardTrial=false',1,true))
local b=assert(source:find('function CinematicAtmos._S494BindShared',a,true))
local fragment=source:sub(a,b-1)
V={safeCall=function(fn,...) return pcall(fn,...) end}
CinematicAtmos={}
assert((loadstring or load)(fragment))()
local n=0
local function check(name,c) n=n+1;assert(c,'S502 '..name) end
local visits={} -- exact shader-local cache keyed by shader identity
local function shader(label,exists)
 local sh={}
 function sh:hasUniform(k)
  visits[label..':'..k]=(visits[label..':'..k] or 0)+1
  if k=='queryError' then error('query crashed') end
  return k~='pruned'
 end
 function sh:send(k,v)
  if k=='sendError' then error('send crashed') end
  return tostring(label)..':'..tostring(k)..'='..tostring(v)
 end
 return sh
end
local sh1=shader('one')
-- OFF must preserve legacy sends, even on a specialized one-mode shader.
CinematicAtmos._residentStratiformVolumeState={_s493Mode=6}
local ok,result=CinematicAtmos._S496SendActive(sh1,'pruned',1)
check('off direct send',ok and result=='one:pruned=1' and not visits['one:pruned'])
CinematicAtmos._S496ActiveUniformGuardTrial=true
ok,result=CinematicAtmos._S496SendActive(sh1,'pruned',2)
check('1 program pruned fails closed',not ok and result=='inactive-shader-uniform')
check('1 program real probe',visits['one:pruned']==1)
ok,result=CinematicAtmos._S496SendActive(sh1,'pruned',3)
check('1 program cached',not ok and visits['one:pruned']==1)
ok,result=CinematicAtmos._S496SendActive(sh1,'retained',4)
check('1 program live send',ok and result=='one:retained=4')
ok,result=CinematicAtmos._S496SendActive(sh1,'retained',5)
check('1 program live cached',ok and visits['one:retained']==1)
-- Switch specialization mode by two-family path; each real shader is separate.
CinematicAtmos._residentStratiformVolumeState={}
CinematicAtmos._s494PairA=8
local sh2=shader('two')
ok,result=CinematicAtmos._S496SendActive(sh2,'pruned',6)
check('2 program pruned fails closed',not ok and result=='inactive-shader-uniform')
ok,result=CinematicAtmos._S496SendActive(sh2,'retained',7)
check('2 program live binding',ok and result=='two:retained=7')
ok,result=CinematicAtmos._S494SendActive(sh2,'pruned',8)
check('2 program shared binding fails closed',not ok and result=='inactive-shader-uniform' and visits['two:pruned']==1)
-- The source S494 helper must never turn absent uniforms into fake success.
local sh3=shader('three')
CinematicAtmos._s494PairA=nil
CinematicAtmos._s495Triple={4,10,6}
ok,result=CinematicAtmos._S496SendActive(sh3,'pruned',9)
check('3 program pruned fails closed',not ok and result=='inactive-shader-uniform')
ok,result=CinematicAtmos._S494SendActive(sh3,'retained',10)
check('3 program shared send succeeds',ok and result=='three:retained=10')
-- After specialization ends, guard is bypassed without lingering cache effects.
CinematicAtmos._s495Triple=nil
CinematicAtmos._residentStratiformVolumeState={}
ok,result=CinematicAtmos._S496SendActive(sh1,'pruned',11)
check('un-specialized return direct',ok and result=='one:pruned=11')
-- Guard off also bypasses activity probing regardless of program count.
CinematicAtmos._s494PairA=7
CinematicAtmos._S496ActiveUniformGuardTrial=false
ok,result=CinematicAtmos._S496SendActive(sh2,'pruned',12)
check('guard opt out',ok and result=='two:pruned=12')
CinematicAtmos._S496ActiveUniformGuardTrial=true
local noProbe={send=function(_,n,v)return n..':'..v end}
ok,result=CinematicAtmos._S496SendActive(noProbe,'anything',13)
check('missing hasUniform fail open to original send',ok and result=='anything:13')
local throwing=shader('throw')
ok,result=CinematicAtmos._S496SendActive(throwing,'queryError',14)
check('probe exception original send',ok and result=='throw:queryError=14')
ok,result=CinematicAtmos._S496SendActive(throwing,'sendError',15)
check('real send failure retained',not ok and tostring(result):find('send crashed'))
check('counters',CinematicAtmos._s496UniformStats.inactiveSkipped==5 and
    CinematicAtmos._s496UniformStats.probes>=6 and
    CinematicAtmos._s496UniformStats.cacheHits>=3 and
    CinematicAtmos._s496UniformStats.realSendFailures==1)
print('S502_PROGRAM_MATRIX_PASS assertions='..n)
