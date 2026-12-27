-- S537 PRIVATE/OFF physical-source-only verification. NO beauty/art approval.
-- Run under original Gen1Recomp 0.3.20 LuaJIT. Real R16F sampling, no cards.
local root=assert(os.getenv('WFX_S537_SOURCE_ROOT'))
local Grammar=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local A419=assert(loadfile(root..'/lib/CloudAnatomy419.lua'))({})
local A531=assert(loadfile(root..'/lib/CloudAnatomy531.lua'))({})
local V={require=function(n)
  if n=='CloudFormationSystem413' then return Grammar end
  if n=='CloudAnatomy419' then return A419 end
  if n=='CloudAnatomy531' then return A531 end
  error('unexpected dependency '..tostring(n))
end}
local G=assert(loadfile(root..'/lib/CloudVolumeGenerator414.lua'))(V)
local checked=0
local function chk(x,msg) assert(x,msg); checked=checked+1 end
chk(G._S537RootedStratocumulusTrial==false,'S537 must be OFF by default')
local families={'cirrus','cirrocumulus','cirrostratus','altocumulus','altostratus',
 'cumulus','stratocumulus','stratus','nimbostratus','cumulonimbus'}
local report={}
local function metric(recipe)
  -- Sampling at REAL 24-slice height centres, not an ideal infinite field.
  local basal,total,occ,lowerColumn,upperColumn={},0,0,0,0
  local nx,nz,ny=28,24,24
  for zi=1,nz do
    local z=-.92+1.84*(zi-.5)/nz
    for xi=1,nx do
      local x=-.92+1.84*(xi-.5)/nx
      local bottom=nil;local roof=nil;local columnMass=0
      for yi=1,ny do
        local y=-1+2*(yi-.5)/ny
        local d=G.sample(recipe,x,y,z,0)
        chk(d>=0 and d<=1 and d==d,'nonfinite density or out of range')
        columnMass=columnMass+d
        total=total+d
        if d>.08 then
          if not bottom then bottom=y end
          roof=y
          occ=occ+1
        end
      end
      if bottom and columnMass>.80 then
        basal[#basal+1]=bottom
        if bottom<-.65 then lowerColumn=lowerColumn+1 end
        if roof>.1 then upperColumn=upperColumn+1 end
      end
    end
  end
  table.sort(basal)
  local function quant(q)
    if #basal==0 then return 0 end
    return basal[math.max(1,math.min(#basal,math.floor((#basal-1)*q)+1))]
  end
  return {samples=nx*nz*ny,mass=total,occupied=occ,columns=#basal,
    p10=quant(.1),p50=quant(.5),p90=quant(.9),deep=lowerColumn,roof=upperColumn}
end
local slopeGain=0
local variant=0
for seed=1,5 do
 local key='S537:original-world:sc:'..seed
 local env={humidity=.48+.085*seed,shear=.15+.12*(seed%4),convection=.46+.07*seed}
 G._S531AllGenusSourceAnatomyTrial=true
 G._S537RootedStratocumulusTrial=false
 local old=assert(G.recipe(key,'stratocumulus',env))
 G._S537RootedStratocumulusTrial=true
 local trial=assert(G.recipe(key,'stratocumulus',env))
 chk(old.hash==trial.hash and old.key==trial.key,'persistent world id changed')
 chk(old._s537RootedRoll==false and trial._s537RootedRoll==true,'source gate not scoped')
 local oldM,newM=metric(old),metric(trial)
 local sampleChange=0
 for _,q in ipairs({{-.65,-.55,.05},{.2,-.61,-.25},{.1,-.48,.28},{-.3,-.3,.1},{.55,-.67,.23}}) do
  local a=G.sample(old,q[1],q[2],q[3],0)
  local b=G.sample(trial,q[1],q[2],q[3],0)
  sampleChange=sampleChange+math.abs(a-b)
  chk(b==G.sample(trial,q[1],q[2],q[3],0),'non-deterministic rooted 3D source')
 end
 local deepOld=oldM.deep;local deepNew=newM.deep
 slopeGain=slopeGain+math.max(0,(newM.p90-newM.p10)-(oldM.p90-oldM.p10))
 variant=variant+(sampleChange>0.01 and 1 or 0)
 chk(newM.mass>=oldM.mass*.65,'source destroyed connected wet bank')
 chk(newM.columns>=oldM.columns*.75,'source destroyed spatial bank coverage')
 chk(newM.occupied>0 and newM.occupied<newM.samples*.75,'degenerate 3-D source')
 chk(deepNew>=deepOld,'experimental undersides did not extend downward')
 report[#report+1]={seed=seed,legacy=oldM,trial=newM,sourceDelta=sampleChange}
 print(string.format('S537_SC_SOURCE seed=%d legacyMass=%.2f trialMass=%.2f originalBase10=%.3f originalBase90=%.3f trialBase10=%.3f trialBase90=%.3f originalDeep=%d trialDeep=%d',
  seed,oldM.mass,newM.mass,oldM.p10,oldM.p90,newM.p10,newM.p90,deepOld,deepNew))
end
chk(variant>=3,'insufficient distinct source geometry changes')
-- Every other genus remains bit-for-bit identical with S537 toggled ON.
for _,fam in ipairs(families) do
 for seed=1,2 do
  local key='S537:no-foreign-genus-change:'..fam..':'..seed
  G._S531AllGenusSourceAnatomyTrial=true
  G._S537RootedStratocumulusTrial=false
  local original=assert(G.recipe(key,fam,{humidity=.68}))
  G._S537RootedStratocumulusTrial=true
  local changed=assert(G.recipe(key,fam,{humidity=.68}))
  chk(original.hash==changed.hash and original.key==changed.key,'owner identity changed')
  for _,coord in ipairs({{0,0,0},{.25,-.45,.13},{-.55,.33,-.12},{.39,.5,.49}}) do
   local a,b=G.sample(original,coord[1],coord[2],coord[3],0),G.sample(changed,coord[1],coord[2],coord[3],0)
   if fam~='stratocumulus' then chk(a==b,'foreign genus affected: '..fam) end
  end
 end
end
-- Turning the trial off must restore the exact S531 R16F samples.
G._S531AllGenusSourceAnatomyTrial=true;G._S537RootedStratocumulusTrial=false
local p=assert(G.recipe('S537:restorable-source','stratocumulus',{humidity=.7}))
local baseline=G.makeSlice(p,9,0,24,20,24)
G._S537RootedStratocumulusTrial=true
local q=assert(G.recipe('S537:restorable-source','stratocumulus',{humidity=.7}))
chk(G.makeSlice(q,9,0,24,20,24)~=baseline,'same source bytes after 3D change')
G._S537RootedStratocumulusTrial=false
local again=assert(G.recipe('S537:restorable-source','stratocumulus',{humidity=.7}))
chk(G.makeSlice(again,9,0,24,20,24)==baseline,'S531 original R16F not restored')
-- Actual S532 atomic GPU-pair handoff and cap, with reduced test dimensions.
G.WIDTH=12;G.HEIGHT=12;G.DEPTH=12;G.SLICES_PER_FRAME=4;G.MAX_OWNERS=3
G._S532AtomicRevisionHandoffTrial=true
local alloc,free=0,0
local catalog={unpackVolume=function(raw,w,h,d)
 chk(#raw==w*h*d*2,'bad R16F source byte count')
 alloc=alloc+1
 return {release=function(self) if not self.released then self.released=true;free=free+1 end end}
end}
local key='S537:atomic-world-owned-roll'
local function ready(mode)
 G._S531AllGenusSourceAnatomyTrial=true
 G._S537RootedStratocumulusTrial=mode
 for i=1,130 do
  G.nextFrame()
  local a,b,_,e=G.getPair(catalog,key,'stratocumulus',{humidity=.71})
  if a and e and e.recipe._s537RootedRoll==mode then return a,b,e end
 end
 error('S537 revision never ready')
end
local oldA,oldB,oldE=ready(false)
G._S537RootedStratocumulusTrial=true
G.nextFrame();local prevA,prevB,_,prevE=G.getPair(catalog,key,'stratocumulus',{humidity=.71})
chk(prevA==oldA and prevB==oldB and prevE==oldE,'ready texture lost while S537 building')
local newA,newB,newE=ready(true)
chk(newA~=oldA and newB~=oldB and newE.owner==oldE.owner,'source revision reused same textures')
G._S537RootedStratocumulusTrial=false
G.nextFrame();local restoreA,restoreB=G.getPair(catalog,key,'stratocumulus',{humidity=.71})
chk(restoreA~=nil and restoreB~=nil,'atomic rollback to previous recipe lost cloud')
chk(G.stats().maxFrameSlices<=4,'four-slices-per-frame global budget violated')
G.releaseAll();chk(free==alloc,'R16F GPU pair leaked')
print('WFX_S537_ROOTED_SC_SOURCE_QA_PASS assertions',checked,'scVariations',variant,
  'gpuTextures',alloc,'maxSlices',G.stats().maxFrameSlices,'nativePixelProof',false)
