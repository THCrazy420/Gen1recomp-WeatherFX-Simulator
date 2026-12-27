-- S538 experimental source QA. No artistic approval or claim of physical calibration.
local root=assert(os.getenv('WFX_S538_SOURCE_ROOT'))
local Grammar=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local A419=assert(loadfile(root..'/lib/CloudAnatomy419.lua'))({})
local A531=assert(loadfile(root..'/lib/CloudAnatomy531.lua'))({})
local G=assert(loadfile(root..'/lib/CloudVolumeGenerator414.lua'))({require=function(n)
  if n=='CloudFormationSystem413' then return Grammar end
  if n=='CloudAnatomy419' then return A419 end
  if n=='CloudAnatomy531' then return A531 end
  error('bad dependency '..tostring(n))
end})
local abs,cos,sin,pi, min,max=math.abs,math.cos,math.sin,math.pi,math.min,math.max
local count=0
local function check(v,msg) assert(v,msg);count=count+1 end
check(G._S538ShearedStratocumulusDeckTrial==false,'S538 defaults ON')
local results={}
local function measure(recipe)
  local nX,nZ,nY=22,20,24
  local mass,columns,deep=0,0,0
  local baseheights={}
  for zi=1,nZ do
    local z=-.85+1.7*(zi-.5)/nZ
    for xi=1,nX do
      local x=-.85+1.7*(xi-.5)/nX
      local bottom=nil;local colMass=0
      for yi=1,nY do
        local y=-1+2*(yi-.5)/nY
        local d=G.sample(recipe,x,y,z,0)
        check(d>=0 and d<=1 and d==d,'invalid density')
        mass=mass+d;colMass=colMass+d
        if d>.09 and not bottom then bottom=y end
      end
      if bottom and colMass>.8 then
        columns=columns+1
        baseheights[#baseheights+1]=bottom
        if bottom<-.70 then deep=deep+1 end
      end
    end
  end
  table.sort(baseheights)
  local function pct(q)
    return baseheights[max(1,min(#baseheights,math.floor((#baseheights-1)*q)+1))] or -1
  end
  local ca,sa=cos(recipe._s531Angle),sin(recipe._s531Angle)
  local along,cross=0,0
  for zi=1,17 do
    local z=-.7+1.4*(zi-.5)/17
    for xi=1,17 do
      local x=-.7+1.4*(xi-.5)/17
      local f=G.sample(recipe,x,-.58,z,0)
      along=along+abs(f-G.sample(recipe,x+.075*ca,-.58,z+.075*sa,0))
      cross=cross+abs(f-G.sample(recipe,x-.075*sa,-.58,z+.075*ca,0))
    end
  end
  return {mass=mass,columns=columns,deep=deep,p10=pct(.10),p90=pct(.90),
          along=along,cross=cross}
end
local changed=0
for seed=1,5 do
  local owner='S538:shared-cloud-owner:'..seed
  local env={humidity=.52+.07*seed,shear=.17+.11*(seed%4),convection=.43+.07*seed}
  G._S531AllGenusSourceAnatomyTrial=true
  G._S537RootedStratocumulusTrial=true
  G._S538ShearedStratocumulusDeckTrial=false
  local old=assert(G.recipe(owner,'stratocumulus',env))
  G._S538ShearedStratocumulusDeckTrial=true
  local new=assert(G.recipe(owner,'stratocumulus',env))
  check(old.hash==new.hash and old.key==new.key,'source owner or seed changed')
  check(old._s537RootedRoll and not old._s538ShearedDeck,'bad protected rollback')
  check(new._s538ShearedDeck and not new._s537RootedRoll,'old blob path not replaced')
  local before,after=measure(old),measure(new)
  check(after.mass>=before.mass*.60 and after.mass<=before.mass*1.45,'cloud bank mass unstable')
  check(after.columns>=before.columns*.75,'cloud deck lost most of its coverage')
  check(after.p10 < -.45 and after.p90>after.p10,'all bases flat or broken')
  local a=G.sample(old,.17,-.56,.21,0)
  local b=G.sample(new,.17,-.56,.21,0)
  if abs(a-b)>.002 then changed=changed+1 end
  for _,coord in ipairs({{-.1,-.6,.3},{.3,-.52,-.2},{.2,.16,.15}}) do
    check(G.sample(new,coord[1],coord[2],coord[3],.7)==
      G.sample(new,coord[1],coord[2],coord[3],.7),'non-deterministic source')
  end
  results[#results+1]={before=before,after=after}
  print(string.format('S538_SC_SEED seed=%d oldMass=%.1f newMass=%.1f oldDeep=%d newDeep=%d oldRange=%.3f newRange=%.3f windAlong=%.3f windAcross=%.3f',
    seed,before.mass,after.mass,before.deep,after.deep,before.p90-before.p10,after.p90-after.p10,after.along,after.cross))
end
check(changed>=3,'S538 source not genuinely different')
-- Every other WMO genus must be unchanged by the new switch.
for _,fam in ipairs({'cirrus','cirrocumulus','cirrostratus','altocumulus','altostratus',
                     'cumulus','stratus','nimbostratus','cumulonimbus'}) do
 for seed=1,3 do
  local owner='S538:non-Sc-family:'..fam..':'..seed
  G._S538ShearedStratocumulusDeckTrial=false
  local old=G.recipe(owner,fam,{humidity=.62,shear=.47})
  G._S538ShearedStratocumulusDeckTrial=true
  local new=G.recipe(owner,fam,{humidity=.62,shear=.47})
  check(old.hash==new.hash and old.key==new.key,'foreign WMO owner changed')
  for _,q in ipairs({{0,0,0},{.32,-.45,.31},{-.38,.3,-.24}}) do
   check(G.sample(old,q[1],q[2],q[3],0)==G.sample(new,q[1],q[2],q[3],0),
    'foreign WMO material changed '..fam)
  end
 end
end
-- The S537 source is exactly restored when this private experiment goes OFF.
G._S538ShearedStratocumulusDeckTrial=false
local old=G.recipe('S538:rollback-protected','stratocumulus',{humidity=.7})
local baseline=G.makeSlice(old,9,0,24,20,24)
G._S538ShearedStratocumulusDeckTrial=true
local curr=G.recipe('S538:rollback-protected','stratocumulus',{humidity=.7})
check(G.makeSlice(curr,9,0,24,20,24)~=baseline,'S538 texture has no changes')
G._S538ShearedStratocumulusDeckTrial=false
check(G.makeSlice(G.recipe('S538:rollback-protected','stratocumulus',{humidity=.7}),9,0,24,20,24)==baseline,
 'OFF did not restore byte-exact S537 source')
-- Ready old-source A/B pair persists until new generated source is ready.
G.WIDTH=12;G.HEIGHT=12;G.DEPTH=12;G.SLICES_PER_FRAME=4;G.MAX_OWNERS=3
G._S532AtomicRevisionHandoffTrial=true
local a,f=0,0
local catalog={unpackVolume=function(raw,w,h,d)
  check(#raw==w*h*d*2,'unexpected generated texture bytes')
  a=a+1
  return {release=function(self) if not self.released then self.released=true;f=f+1 end end}
end}
local owner='S538:immutable-world-owned-cloud'
local function ready(state)
 G._S538ShearedStratocumulusDeckTrial=state
 for frame=1,180 do
  G.nextFrame()
  local ta,tb,_,e=G.getPair(catalog,owner,'stratocumulus',{humidity=.73})
  if ta and e and e.recipe._s538ShearedDeck==state then return ta,tb,e end
 end
 error('source revision not GPU-ready: '..tostring(state))
end
local oldA,oldB,oldE=ready(false)
G._S538ShearedStratocumulusDeckTrial=true
G.nextFrame()
local interimA,interimB=G.getPair(catalog,owner,'stratocumulus',{humidity=.73})
check(interimA==oldA and interimB==oldB,'lost old-ready cloud during S538 build')
local newA,newB,newE=ready(true)
check(newE.owner==oldE.owner and newA~=oldA and newB~=oldB,'GPU revision collision')
G._S538ShearedStratocumulusDeckTrial=false
G.nextFrame()
local restoredA,restoredB=G.getPair(catalog,owner,'stratocumulus',{humidity=.73})
check(restoredA and restoredB,'S537 cloud lost during restore')
check(G.stats().maxFrameSlices<=4,'GPU frame slice cap broken')
G.releaseAll();check(a==f,'GPU volumes leaked')
print('S538_SOURCE_QA_PASS assertions',count,'gpuAllocations',a,'maxSlices',G.stats().maxFrameSlices)
