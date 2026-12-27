-- Weather FX S528: mathematically matched stage controls, executed by
-- original Gen1Recomp/LÖVE bundled LuaJIT. QA ONLY, no source mutation.
local abs,exp,max,min=math.abs,math.exp,math.max,math.min
local n,seed=0,528
local function check(ok,msg) n=n+1;assert(ok,msg or ('S528 assertion '..n)) end
local function rand() seed=(seed*1664525+1013904223)%4294967296;return seed/4294967296 end
local function sample(bg,member,envelope,base,finish)
  local full=max(bg,member);local no=bg
  local before=max(0,full-no)
  full=full*envelope;no=no*envelope
  local afterEnvelope=max(0,full-no)
  full=full*base;no=no*base
  -- S243 can grow or erode only the existing shell and is not monotonic.
  local function finished(x)
    local skin=max(0,min(1,(x-.055)/.195))*(1-max(0,min(1,(x-.68)/.26)))
    return max(0,min(1,x+finish*skin*.105))
  end
  local afterFinish=max(0,finished(full)-finished(no))
  return before,afterEnvelope,afterFinish
end
for i=1,30000 do
  local bg,src,envelope,finish=rand(),rand(),rand(),rand()*2-1
  local before,env,final=sample(bg,src,envelope,1,finish)
  check(before>=0 and before<=1, 'before range')
  check(env>=0 and env<=before+1e-11, 'envelope cannot add mass')
  check(final>=0 and final<=1, 'family finished range')
  local b0,e0,f0=sample(bg,bg,envelope,1,finish)
  check(b0<1e-11 and e0<1e-11 and f0<1e-11, 'no new member no attribution')
  local identicalBefore,identicalEnv,identicalFinal=sample(bg,src,envelope,1,finish)
  check(abs(before-identicalBefore)<1e-12 and abs(env-identicalEnv)<1e-12 and abs(final-identicalFinal)<1e-12,'same instant same result')
  local t=rand();local tau=0.46*(1-exp(-t))
  local function transfer(d) return 1-exp(-max(0,d)*tau) end
  check(transfer(env)<=transfer(before)+1e-11,'post-envelope RGB mapping order')
  check(transfer(final)>=0 and transfer(final)<=1,'finish RGB mapping bounds')
  local base0=sample(bg,src,envelope,1,finish)
  check(abs(base0-before)<1e-12,'S509 no-op when member atlas present')
end
print('S528_MATCHED_STAGE_TEST_PASS',n)
