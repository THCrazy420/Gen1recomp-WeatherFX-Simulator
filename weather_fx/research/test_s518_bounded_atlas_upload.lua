-- S518 private source-level cache test (fake software ImageData; no native GPU/art approval)
local IMG_COUNT=0
local function imgData(w,h)
  local px={}
  return {getFormat=function()return 'rgba8'end,
     setPixel=function(self,x,y,r,g,b,a)
       assert(x>=0 and y>=0 and x<w and y<h)
       px[y*w+x+1]=math.floor(math.max(0,math.min(1,r))*255+.5)
     end,
     getPixel=function(self,x,y)
       return px[y*w+x+1]/255,0,0,1
     end,
     read=function() return px end
   }
end
love={image={newImageData=imgData}, graphics={newImage=function(data)
   IMG_COUNT=IMG_COUNT+1;local p=data:read();local copy={};for i=1,#p do copy[i]=p[i] end
   return {bytes=copy,setFilter=function()end,setWrap=function()end}
end}}
local M=dofile('/mnt/data/wfx_s518_work/lib/ScSourceAtlasS516.lua')
local o=dofile('/mnt/data/wfx_s517_work/lib/ScSourceAtlasS516.lua')
local function world()
  local clouds={}
  for i=1,8 do
    clouds[i]={cloudType='stratocumulus',ix=i,iz=i, cx=60+(i-1)*380,cy=155+(i%3)*2.5,cz=120+(i%2)*220,spanX=160+(i%3)*40,spanY=55+(i%4)*5,spanZ=145,fadeAlpha=.8}
  end
  local regions={}
  for i=0,1 do
    regions[i+1]={family='stratocumulus',mode=5,front=false,rx=i,rz=0,key='sc:'..i,
      _S512ScSourceWorldRegion=true,
      _S515ScMemberShapeField={bounds={i*1440,(i+1)*1440,0,1440},mean=150}}
  end
  return clouds,regions,{accepted=true,regions=2,originX=0,originZ=0},{accepted=true,regions=2,mean=150,members=8}
end
local pass=0
local function check(cond,text)assert(cond,text);pass=pass+1 end
local c,r,p,s=world();M.reset();M._S518BoundedTextureReuseTrial=0
local a=M.prepare(c,r,120,p,s);check(a.accepted and a.built==2,'initial full build')
local b=M.prepare(c,r,120,p,s);check(b.accepted and b.cached==2 and b.built==0,'exact signature cache')
check(r[1]._S516ScSourceAtlas~=nil and r[2]._S516ScSourceAtlas~=nil,'images owner')
local baselineSrc=r[1]._S516ScSourceAtlas.bytes
local uploadsOriginal=IMG_COUNT
-- New S518 mode must leave entire legacy output bit-identical when OFF.
local c0,r0,p0,s0=world();o.reset()
local a0=o.prepare(c0,r0,120,p0,s0)
check(a0.accepted,'legacy report')
local oldSrc=r0[1]._S516ScSourceAtlas.bytes
check(#oldSrc==#baselineSrc,'texel lengths')
for i=1,#oldSrc do check(oldSrc[i]==baselineSrc[i],'legacy bit-parity '..i) end
M.reset();M._S518BoundedTextureReuseTrial=1
local c1,r1,p1,s1=world();local first=M.prepare(c1,r1,120,p1,s1)
check(first.accepted and first.built==2 and first.savedBounded==0,'first complete upload')
local uploadedFirst=IMG_COUNT
local same=M.prepare(c1,r1,120,p1,s1)
check(same.accepted and same.cached==2 and same.built==0,'exact cache unchanged')
local errors={}
for i=1,8 do
 local original=c1[i].fadeAlpha
 c1[i].fadeAlpha=original+.026
end
local near=M.prepare(c1,r1,120,p1,s1)
check(near.accepted,'minor fade accepted')
print('S518_BOUNDED_REAL_MINI_SCENE','near built',near.built,'saved',near.savedBounded,'cached',near.cached,'maxLSB',near.maxReusedTexelDelta8bit,'total_images',IMG_COUNT)
check(near.built+near.savedBounded==2,'all regions accounted for')
check(near.maxReusedTexelDelta8bit<=1,'strict one LSB bound')
local oldUploaded=r1[1]._S516ScSourceAtlas
c1[1].cy=c1[1].cy+22
local far=M.prepare(c1,r1,120,p1,s1)
check(far.accepted,'large source change accepted')
check(far.built>0,'significant source changes update GPU image')
print('S518_BOUNDED_REAL_MINI_SCENE','far built',far.built,'saved',far.savedBounded,'cached',far.cached,'maxLSB',far.maxReusedTexelDelta8bit)
c1[1].cy=0/0
local rejected=M.prepare(c1,r1,120,p1,s1)
check(rejected.accepted==false,'nan member rejected')
check(r1[1]._S516ScSourceAtlas==nil and r1[2]._S516ScSourceAtlas==nil,'fail-closed no stale shader atlas')
print('S518_BOUNDED_PRIVATE_TEST',pass,'ASSERTIONS_PASS','IMAGE_UPLOAD_COUNT',IMG_COUNT)
