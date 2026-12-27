-- S496 test: load EXACT source function text from a file installed by the
-- QA driver. No game/ROM needed. Uses its real function body, not a copy.
local source=assert(io.open(arg[1],'rb')):read('*a')
local a=assert(source:find('CinematicAtmos._S496ActiveUniformGuardTrial=false',1,true))
local b=assert(source:find('-- S494: Shader:hasUniform',a,true))
local fragment=source:sub(a,b-1)
V={safeCall=function(fn,...) return pcall(fn,...) end}
CinematicAtmos={_s495Triple={4,10,6}}
local loader=loadstring or load
assert(loader(fragment))()
local n=0
local function check(label,c) n=n+1;assert(c,label) end
local sent,probes={},{}
local sh={hasUniform=function(self,name) probes[name]=(probes[name] or 0)+1
  if name=='gone' then return false end
  return true end,send=function(self,name,value)
  sent[name]=(sent[name] or 0)+1;return 'ok-'..tostring(value) end}
-- Default OFF uses exact underlying send and never invokes hasUniform.
local ok,v=CinematicAtmos._S496SendActive(sh,'gone',1)
check('off direct send',ok and v=='ok-1' and sent.gone==1 and not probes.gone)
CinematicAtmos._S496ActiveUniformGuardTrial=true
ok,v=CinematicAtmos._S496SendActive(sh,'gone',2)
check('inactive fails closed',ok==false and v=='inactive-shader-uniform' and sent.gone==1)
ok,v=CinematicAtmos._S496SendActive(sh,'gone',3)
check('inactive cache hit',ok==false and probes.gone==1)
ok,v=CinematicAtmos._S496SendActive(sh,'live',3)
check('active send preserved',ok and v=='ok-3' and sent.live==1)
ok,v=CinematicAtmos._S496SendActive(sh,'live',4)
check('active cached',ok and v=='ok-4' and sent.live==2 and probes.live==1)
local sh2={hasUniform=function(self,name) return true end,
 send=function(self,name,value) return 'second' end}
ok,v=CinematicAtmos._S496SendActive(sh2,'gone',8)
check('per program not shared',ok and v=='second')
local shNoProbe={send=function(self,name,value)return value end}
ok,v=CinematicAtmos._S496SendActive(shNoProbe,'gone',9)
check('no probe falls back',ok and v==9)
local shFailProbe={hasUniform=function()error('driver failed')end,
 send=function(self,name,value)return value end}
ok,v=CinematicAtmos._S496SendActive(shFailProbe,'gone',10)
check('probe error falls back',ok and v==10)
local shFailSend={hasUniform=function()return true end,
 send=function()error('send failure')end}
ok,v=CinematicAtmos._S496SendActive(shFailSend,'live',11)
check('real send failure preserved',not ok and tostring(v):find('send failure'))
local st=CinematicAtmos._s496UniformStats
check('stat inactive',st.inactiveSkipped==2)
check('stat active',st.activeSends==6)
check('stat probes',st.probes==5)
check('stat hits',st.cacheHits==2)
check('stat fallbacks',st.capabilityFallbacks==2)
check('stat failures',st.realSendFailures==1)
CinematicAtmos._s495Triple=nil
ok,v=CinematicAtmos._S496SendActive(sh,'gone',12)
check('not triple baseline send',ok and v=='ok-12')
print('S496_GUARD_CONTRACT_PASS assertions='..n)
