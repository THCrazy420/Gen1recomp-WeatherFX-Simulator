-- S516 source atlas QA. Runs under the original Gen1Recomp LuaJIT library.
-- The Love image implementation below records real atlas texel values, never
-- synthesizes game screenshots or claims native GPU success.
local root=assert(os.getenv('WFX_TEST_STAGE'))
local S513=assert(loadfile(root..'/lib/ScMemberBaseS513.lua'))()
local S514=assert(loadfile(root..'/lib/ScMemberLatticeS514.lua'))()
local S515=assert(loadfile(root..'/lib/ScMemberShapeS515.lua'))()
local S516=assert(loadfile(root..'/lib/ScSourceAtlasS516.lua'))()
local checks,created=0,0
local function chk(v,msg) checks=checks+1; assert(v,msg or 'test failure') end
love={image={},graphics={}}
function love.image.newImageData(w,h)
 local data={w=w,h=h,v={}}
 function data:setPixel(x,y,r,g,b,a)
  self.v[y*self.w+x+1]={r,g,b,a}
 end
 function data:getPixel(x,y)
  return unpack(self.v[y*self.w+x+1])
 end
 return data
end
function love.graphics.newImage(data)
 created=created+1
 local img={data=data}
 function img:setFilter(a,b) self.filter=a..b end
 function img:setWrap(a,b) self.wrap=a..b end
 return img
end
local function scene(seed)
 local cs={}
 for i=1,76 do
  local ix=((i*17+seed*13)%24)-12
  local iz=((i*13+seed*7)%24)-12
  cs[#cs+1]={cloudType='stratocumulus',ix=ix,iz=iz,
    cx=ix*120+60+seed*.013,cz=iz*120+31-seed*.009,
    cy=163.5+math.sin(ix*.21+seed*.01)*1.2+math.cos(iz*.19)*1.5,
    spanX=75+(i%7)*25,spanY=22+(i%9)*4,spanZ=70+(i%6)*21,
    fadeAlpha=.4+(i%4)*.13,opticalDepth=.4}
 end
 local regs={}
 for rx=-1,0 do for rz=-1,0 do
  local members={}
  for _,c in ipairs(cs) do
   if math.floor(c.ix/12)==rx and math.floor(c.iz/12)==rz then members[#members+1]=c end
  end
  regs[#regs+1]={key='stratocumulus:'..rx..':'..rz,
    family='stratocumulus',mode=5,rx=rx,rz=rz,front=false,
    _S512ScSourceWorldRegion=true,members=members,n=#members}
 end end
 return cs,regs
end
local function sample5(f,u,v)
 local ix=math.min(3,math.floor(u*4));local iz=math.min(3,math.floor(v*4))
 local tx=u*4-ix;local tz=v*4-iz
 local function node(x,z)
   if x==4 then return z==4 and f.last or f.edge[z+1] end
   return f.rows[z+1][x+1]
 end
 local a=node(ix,iz)*(1-tx)+node(ix+1,iz)*tx
 local b=node(ix,iz+1)*(1-tx)+node(ix+1,iz+1)*tx
 return a*(1-tz)+b*tz
end
local function sample33(img,u,v,mean)
 local x=math.min(31,math.floor(u*32));local z=math.min(31,math.floor(v*32))
 local tx=u*32-x;local tz=v*32-z
 local d=img.data
 local function n(xx,zz)
  local r=d:getPixel(xx,zz)
  return (r-.5)*96+mean
 end
 local a=n(x,z)*(1-tx)+n(x+1,z)*tx
 local b=n(x,z+1)*(1-tx)+n(x+1,z+1)*tx
 return a*(1-tz)+b*tz
end
local err5,err33,used=0,0,0
for seed=1,6 do
 S516.reset()
 local clouds,regs=scene(seed)
 local p=S514.prepare(clouds,regs,120,S513)
 local f=S515.prepare(clouds,regs,120,p)
 chk(p.accepted and f.accepted)
 local cpuStart=os.clock()
 local report=S516.prepare(clouds,regs,120,p,f)
 print('S516_ATLAS_CPU_BUILD_SECONDS',seed,string.format('%.3f',os.clock()-cpuStart))
 chk(report.accepted and report.regions==4 and report.grid==33 and report.pitch==45)
 chk(report.built==4 and report.cached==0 and report.amplitude>=0)
 local images={}
 for _,r in ipairs(regs) do
  chk(S516.mode(r,false,5,true,true,true,1,S515)==5)
  chk(S516.mode(r,false,5,true,true,true,2,S515)==6)
  chk(S516.mode(r,true,5,true,true,true,2,S515)==0)
  chk(S516.mode(r,false,5,true,true,true,0,S515)==0)
  chk(S516.mode(r,false,6,true,true,true,2,S515)==0)
  chk(S516.mode(r,false,5,false,true,true,2,S515)==0)
  chk(S516.mode(r,false,5,true,false,true,2,S515)==0)
  chk(S516.mode(r,false,5,true,true,false,2,S515)==0)
  images[r.key]=r._S516ScSourceAtlas
  chk(images[r.key].data.w==33 and images[r.key].data.h==33)
  chk(images[r.key].filter=='linearlinear')
  local b=r._S515ScMemberShapeField.bounds
  for z=0,32 do for x=0,32 do
   local expected=S516.sampleHeight(clouds,120,
      p.originX+(r.rx*12+x*12/32)*120,
      p.originZ+(r.rz*12+z*12/32)*120,f.mean)
   local recorded=images[r.key].data:getPixel(x,z)
   chk(math.abs(expected-((recorded-.5)*96+f.mean))<1e-7)
  end end
  for j=1,12 do
   local u=(j*.61803398875)%1;local v=(j*.41421356237)%1
   local x=b[1]+(b[2]-b[1])*u;local z=b[3]+(b[4]-b[3])*v
   local actual=S516.sampleHeight(clouds,120,x,z,f.mean)
   err5=err5+(actual-sample5(r._S515ScMemberShapeField,u,v))^2
   err33=err33+(actual-sample33(images[r.key],u,v,f.mean))^2
   used=used+1
  end
 end
 for _,a in ipairs(regs) do for _,b in ipairs(regs) do
  if a.rx+1==b.rx and a.rz==b.rz then
   for z=0,32 do
    local av=a._S516ScSourceAtlas.data:getPixel(32,z)
    local bv=b._S516ScSourceAtlas.data:getPixel(0,z)
    chk(av==bv,'east-west original source discontinuity')
   end
  elseif a.rx==b.rx and a.rz+1==b.rz then
   for x=0,32 do
    local av=a._S516ScSourceAtlas.data:getPixel(x,32)
    local bv=b._S516ScSourceAtlas.data:getPixel(x,0)
    chk(av==bv,'north-south original source discontinuity')
   end
  end
 end end
 local cached=S516.prepare(clouds,regs,120,p,f)
 chk(cached.accepted and cached.built==0 and cached.cached==4)
 for _,r in ipairs(regs) do chk(images[r.key]==r._S516ScSourceAtlas) end
 -- Permuting source members cannot invalidate an otherwise identical atlas.
 local reverse={};for i=#clouds,1,-1 do reverse[#reverse+1]=clouds[i] end
 local cachedRev=S516.prepare(reverse,regs,120,p,f)
 chk(cachedRev.accepted and cachedRev.built==0 and cachedRev.cached==4)
 -- Invalid original source must clear ALL currently visible GPU atlas handles.
 clouds[1].cx=0/0
 local bad=S516.prepare(clouds,regs,120,p,f)
 chk(not bad.accepted)
 for _,r in ipairs(regs) do chk(r._S516ScSourceAtlas==nil) end
 clouds[1].cx=0
 chk(not S516.prepare(nil,regs,120,p,f).accepted)
 for _,r in ipairs(regs) do chk(r._S516ScSourceAtlas==nil) end
end
-- All other WMO families and all front/storm ownership are not eligible.
do
 local clouds,regs=scene(100)
 local plan=S514.prepare(clouds,regs,120,S513)
 local shape=S515.prepare(clouds,regs,120,plan)
 chk(plan.accepted and shape.accepted)
 local families={'cirrus','cirrocumulus','cirrostratus','altocumulus',
  'altostratus','nimbostratus','stratus','cumulus','cumulonimbus'}
 for _,family in ipairs(families) do
   local orig=clouds[1].cloudType;clouds[1].cloudType=family
   local report=S516.prepare(clouds,regs,120,plan,shape)
   chk(not report.accepted,'non-Sc family must not reuse Sc atlas: '..family)
   for _,r in ipairs(regs) do chk(r._S516ScSourceAtlas==nil) end
   clouds[1].cloudType=orig
 end
 for _,key in ipairs({'_frontCloud','_s490CohortRole','_s490CohortRegime'}) do
   clouds[1][key]=(key=='_frontCloud') and true or 'embedded-storm'
   local report=S516.prepare(clouds,regs,120,plan,shape)
   chk(not report.accepted,'front or storm descriptor must fail closed: '..key)
   for _,r in ipairs(regs) do chk(r._S516ScSourceAtlas==nil) end
   clouds[1][key]=nil
 end
 S516.reset()
 local origNew=love.graphics.newImage
 love.graphics.newImage=function() error('injected GPU failure') end
 local report=S516.prepare(clouds,regs,120,plan,shape)
 chk(not report.accepted and report.reason=='atlas-upload-failed')
 for _,r in ipairs(regs) do chk(r._S516ScSourceAtlas==nil) end
 love.graphics.newImage=origNew
 chk(S516.prepare(clouds,regs,120,plan,shape).accepted)
end
local rms5=math.sqrt(err5/used)
local rms33=math.sqrt(err33/used)
chk(rms33<rms5*.58,'33x33 detail failed to improve vs S515 5x5')
print('S516_SOURCE_ATLAS_PASS',checks,'scenes',6,'texAlloc',created,
 'S515_5x5_RMSE',string.format('%.3f',rms5),
 'S516_33x33_RMSE',string.format('%.3f',rms33),
 'relative',string.format('%.3f',rms33/rms5))
