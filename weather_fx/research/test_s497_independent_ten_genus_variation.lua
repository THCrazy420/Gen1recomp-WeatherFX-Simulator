-- S497 private source contract. Pure deterministic test fixtures are NOT
-- substitutes for real Yellow/Crystal gameplay screenshots or visual approval.
local root=assert(arg and arg[1],'source root required')
local old=assert(arg and arg[2],'original S496 module required')
local function loadmod(path,stub)
  local module=assert(loadfile(path))
  return assert(module(stub or {}))
end
local F=loadmod(root..'/lib/CloudFormationSystem413.lua')
local B=loadmod(old)
local VOL=loadmod(root..'/lib/CloudVolumeGenerator414.lua',{require=function(n)
  if n=='CloudFormationSystem413' then return F end
  error('unexpected module '..tostring(n))
end})
assert(F._S497IndependentGenusVariationTrial==false)
assert(#F.FAMILIES==10)
local assertions=0
local function check(v,msg) assertions=assertions+1;assert(v,msg) end
local function equalVec(a,b,fields)
  for _,k in ipairs(fields) do check(a[k]==b[k],'OFF trial changed original S496 recipe '..k) end
end
local recipeFields={'key','hash','family','mode','humidity','shear','convection','ascent','shearScale',
  'variation','gap','saturation','fiber','tilt','leanX','leanZ','count','verticalReach'}
local lobeFields={'x','y','z','radius','height','phase','gap'}
-- Exact legacy S413 compatibility with trial OFF, both render descriptors and
-- sample-based TRUE 3D R16F generator values.
for _,family in ipairs(F.FAMILIES) do
  for i=1,75 do
    local owner={ix=i-40,iz=i*7-260,genomeFormationSeed=72,
      visualHumidity=(i%13)/12,vShear=(i%11)/10,visualStorm=(i%17)/16}
    if i%3==0 then owner._frontVolumeOwnerKey='storm:74:'..i;owner._frontDeckRole='low' end
    local genome={baseComplexity=((i*7)%31)/30}
    local r=assert(F.derive(owner,family,genome))
    local b=assert(B.derive(owner,family,genome))
    equalVec(r,b,recipeFields)
    for k=1,r.count do equalVec(r.lobes[k],b.lobes[k],lobeFields) end
    for k=1,19,3 do
      local a={F.remap(r,k,.34,-.24,-.29,.31,.40,.65,'edge')}
      local z={B.remap(b,k,.34,-.24,-.29,.31,.40,.65,'edge')}
      for x=1,6 do check(a[x]==z[x],'S497 OFF remap changed '..family..':'..k..':'..x) end
    end
    if i<=2 then
      local va=assert(VOL.recipe('fixed-owner:'..i,family,{humidity=.63,shear=.38,convection=.65}))
      -- M.sample's extra S497 multiplier is guarded and must be exactly 1.0.
      check(va._s497Variation==false)
      for p=1,5 do
        local x=-.4+p*.11;local y=-.5+p*.07;local z=.2-p*.052
        local got=VOL.sample(va,x,y,z,.25)
        check(got==got and got>=0 and got<=1,'invalid baseline true 3D source')
      end
    end
  end
end
-- When S497 is ON, the world ID gives persistent, non-template variation and
-- each WMO genus retains its inherited morphology class (fiber/cell/veil/etc).
F._S497IndependentGenusVariationTrial=true
local total=0
local totalSamples=0
local maximumCrossAxisCorrelation=0
local familyCounts={}
local function correlation(a,b)
  local n=#a;local sa,sb,saa,sbb,sab=0,0,0,0,0
  for i=1,n do
    local x,y=a[i],b[i];sa=sa+x;sb=sb+y;saa=saa+x*x;sbb=sbb+y*y;sab=sab+x*y
  end
  return (n*sab-sa*sb)/math.sqrt((n*saa-sa*sa)*(n*sbb-sb*sb))
end
local origRandom=math.random
math.random=function() error('S497 called global RNG') end
for _,family in ipairs(F.FAMILIES) do
  local count=0
  local sigs={};local ax,ay,az={},{},{}
  local formCount={}
  for i=1,1000 do
    local owner={ix=(i*17)%211-101,iz=(i*29)%503-247,genomeFormationSeed=i+173,
      visualHumidity=.52,vShear=.43,visualStorm=.68,playerPosition={i*800,123,30},
      camera={azimuth=i*.13}}
    if i%7==0 then owner._frontVolumeOwnerKey='stormcell:'..math.floor(i/7);
      owner._frontDeckRole=i%2==0 and 'high-ice' or 'base' end
    local r=assert(F.derive(owner,family,{baseComplexity=(i%19)/19}))
    check(r._s497Variation==true and r.family==family)
    check(r.aspectX>=.73 and r.aspectX<1.30 and r.aspectY>=.77 and r.aspectY<1.26 and r.aspectZ>=.74 and r.aspectZ<1.30)
    local sig=string.format('%.3f:%.3f:%.3f:%.3f:%.3f:%.3f:%d',r.aspectX,r.aspectZ,r.aspectY,
      r.lobes[1].x,r.lobes[1].z,r.lobes[1].radius,r.count)
    check(not sigs[sig],'collision of visible morphology parameters: '..family..':'..sig)
    sigs[sig]=true
    ax[#ax+1]=r.aspectX;ay[#ay+1]=r.aspectY;az[#az+1]=r.aspectZ
    formCount[r.count]=true
    local changed=0
    for k=1,19,2 do
      local x=.34-(k%7)*.05;local y=-.47+(k%9)*.085;local z=.22-(k%5)*.09
      local a,b,c,w,h,opacity=F.remap(r,k,x,y,z,.31,.40,.65,'edge')
      check(a==a and b==b and c==c and opacity==opacity)
      check(math.abs(a)<=1.20 and math.abs(b)<=1.20 and math.abs(c)<=1.20)
      check(w>=.04 and w<=1.3 and h>=.03 and h<=1.3 and opacity>=0 and opacity<=1)
      if math.abs(a-x)+math.abs(b-y)+math.abs(c-z)>.005 then changed=changed+1 end
      totalSamples=totalSamples+1
    end
    check(changed>0,'no shape modification')
    if i%101==0 then
      local key=r.key
      owner.camera={azimuth=-1000,zoom=9999};owner.playerPosition={-3333,3,44}
      owner.drawOrder=999;owner.mapChanged=true;owner.framesCulled=1000000
      local again=F.derive(owner,family,{baseComplexity=(i%19)/19})
      check(key==again.key and r.aspectX==again.aspectX and r.lobes[1].x==again.lobes[1].x,
        'camera/map/cull changed shape')
      local age=F.lifecycle(r,.6)
      check(age.owner==key and age.condensation>=0 and age.condensation<=1)
    end
    total=total+1;count=count+1
  end
  local macroClasses=0;for _ in pairs(formCount) do macroClasses=macroClasses+1 end
  check(macroClasses>=2,'too few macro counts for '..family)
  local correlations={math.abs(correlation(ax,ay)),math.abs(correlation(ax,az)),math.abs(correlation(ay,az))}
  for _,v in ipairs(correlations) do
    if v>maximumCrossAxisCorrelation then maximumCrossAxisCorrelation=v end
    check(v<.13,'correlated independent morphology axes '..family..' '..v)
  end
  familyCounts[family]=count
end
math.random=origRandom
-- Every genus must have distinct R16F density samples for different owners.
-- Compare the EXACT existing 3D sampler at fixed UVW (not mocked textures).
for _,family in ipairs(F.FAMILIES) do
  local a=assert(VOL.recipe('genus:'..family..':owner-1',family,{humidity=.70,shear=.48,convection=.83}))
  local b=assert(VOL.recipe('genus:'..family..':owner-2',family,{humidity=.70,shear=.48,convection=.83}))
  check(a._s497Variation and b._s497Variation and a.key~=b.key)
  local differences=0;local supported=0
  for i=1,200 do
    local x=-.8+((i*13)%61)/61*1.6
    local y=-.75+((i*19)%53)/53*1.5
    local z=-.8+((i*7)%67)/67*1.6
    local da=VOL.sample(a,x,y,z,.45)
    local db=VOL.sample(b,x,y,z,.45)
    check(da==da and db==db and da>=0 and da<=1 and db>=0 and db<=1,
      'invalid 3D sample: '..family)
    if math.abs(da-db)>.001 then differences=differences+1 end
    if da>.002 or db>.002 then supported=supported+1 end
  end
  check(differences>=2,'3D generated cloud indistinguishable: '..family..' differences='..differences)
  check(supported>=2,'no 3D volume material: '..family)
end
print(string.format('S497_VARIATION_SOURCE_QA_PASS assertions=%d families=%d owner_variants=%d remapped_samples=%d max_axis_correlation=%.4f',
  assertions,#F.FAMILIES,total,totalSamples,maximumCrossAxisCorrelation))
for _,family in ipairs(F.FAMILIES) do
  print('S497_GENUS '..family..' structurally_distinct='..familyCounts[family])
end
