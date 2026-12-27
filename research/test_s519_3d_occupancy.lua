-- Weather FX S519 private ORIGINAL member-occupied Sc 3D atlas tests.
-- A CPU ImageData quantization model is used; this is NOT native OpenGL evidence.
local BASE=os.getenv('WFX_S519_ROOT') or '.'
local ROOT=BASE..'/lib/'
local M=dofile(ROOT..'ScSourceAtlasS516.lua')
local OLD=dofile(BASE..'/research/reference_S518_ScSourceAtlasS516.lua')
local imgs=0
local failGPU=false
local function imageData(w,h)
 local rgba={}
 return {getFormat=function() return 'rgba8' end,
  setPixel=function(self,x,y,r,g,b,a)
   assert(x>=0 and x<w and y>=0 and y<h)
   local function quant(v) return math.floor(math.max(0,math.min(1,v))*255+.5) end
   rgba[y*w+x+1]={quant(r),quant(g),quant(b),quant(a)}
  end,
  getPixel=function(self,x,y)
   local q=assert(rgba[y*w+x+1]);return q[1]/255,q[2]/255,q[3]/255,q[4]/255
  end,
  read=function()return rgba end}
end
love={image={newImageData=imageData},graphics={newImage=function(data)
 if failGPU then error('injected device failure') end
 imgs=imgs+1
 local raw=data:read();local copy={}
 for i=1,#raw do copy[i]={unpack(raw[i])} end
 return {pixels=copy,setFilter=function()end,setWrap=function()end}
end}}
local count=0
local function check(ok,reason)
 if not ok then error(reason or 'FAILED') end
 count=count+1
end
local function scene()
 local members={}
 for i=1,22 do
  members[i]={cloudType='stratocumulus',ix=i-9,iz=(i%7)-4,
   cx=-420+i*126,cy=158+math.sin(i*.65)*5,cz=170+(i%5)*225,
   spanX=110+(i%4)*23,spanY=37+(i%6)*7,spanZ=122+(i%3)*27,fadeAlpha=.75}
 end
 local r={}
 for ix=0,1 do
  r[ix+1]={family='stratocumulus',mode=5,front=false,rx=ix,rz=0,
   key='stratocumulus:test:'..ix,_S512ScSourceWorldRegion=true,
   _S515ScMemberShapeField={bounds={ix*1440,(ix+1)*1440,0,1440},mean=148}}
 end
 return members,r,{accepted=true,regions=2,originX=0,originZ=0},
  {accepted=true,regions=2,members=22,mean=148}
end
local clouds,r,parent,shape=scene()
M.reset();M._S518BoundedTextureReuseTrial=1;M._S519MemberVolumeTrial=0
local legacy=M.prepare(clouds,r,120,parent,shape)
check(legacy.accepted and legacy.built==2 and legacy.s519MemberVolumeMode==0,'legacy S518 initial')
local rOld={}
for i,v in ipairs(r)do
 rOld[i]={family=v.family,mode=v.mode,front=v.front,rx=v.rx,rz=v.rz,key=v.key,
 _S512ScSourceWorldRegion=true,_S515ScMemberShapeField=v._S515ScMemberShapeField}
end
OLD._S518BoundedTextureReuseTrial=1;OLD.reset()
local orig=OLD.prepare(clouds,rOld,120,parent,shape)
check(orig.accepted and orig.built==2,'original S518 accepted')
for k=1,2 do
 for i=1,33*33 do
  for j=1,4 do check(r[k]._S516ScSourceAtlas.pixels[i][j]==rOld[k]._S516ScSourceAtlas.pixels[i][j],
  'legacy GPU rgba8 changed') end
 end
end
M.reset();M._S519MemberVolumeTrial=2
local w=M.prepare(clouds,r,120,parent,shape)
check(w.accepted and w.built==2 and w.s519MemberVolumeMode==2,'S519 strong prepared')
check(w.maximumRoof>w.minimumRoof and w.minimumRoof>w.minimum-25,'real volume roof report')
check(w.sampledChannels=='red-lower+green-upper','two physical surfaces')
local uniqRed,uniqGreen={},{}
for i=1,33*33 do
 local red=r[1]._S516ScSourceAtlas.pixels[i][1]
 local green=r[1]._S516ScSourceAtlas.pixels[i][2]
 uniqRed[red]=true;uniqGreen[green]=true
 local lower=148+(red/255-.5)*96
 local upper=148+(green/255-.5)*192
 check(upper>lower+8,'physical 3D height invalid at '..i)
 -- Boundary lattice is world anchored: region 0 right edge = region 1 left.
 if i%33==0 then
   local rr=r[2]._S516ScSourceAtlas.pixels[i-32]
   check(red==rr[1] and green==rr[2], 'world seam not byte exact '..i)
 end
end
local function tally(t)local n=0;for _ in pairs(t) do n=n+1 end;return n end
check(tally(uniqRed)>4 and tally(uniqGreen)>4,'3D source field collapsed')
local initGPU=imgs
local again=M.prepare(clouds,r,120,parent,shape)
check(again.accepted and again.built==0 and again.savedBounded==2,
  'same S519 source must reuse exact uploaded GPU atlas')
check(imgs==initGPU,'S519 exact reuse caused unexpected upload')
-- Mutate a single real member's centre. Unlike old rounded source signature,
-- green and red actual quantized textures are recomputed and compared.
clouds[9].cy=clouds[9].cy+.015
local small=M.prepare(clouds,r,120,parent,shape)
check(small.accepted and small.maxReusedTexelDelta8bit<=1,
 'small original source movement exceeded GPU reuse precision')
clouds[9].cy=clouds[9].cy+25
local big=M.prepare(clouds,r,120,parent,shape)
check(big.accepted and big.built>0,'large original source change wrongly reused GPU atlas')
-- A renderer error must never leave an old GPU image attached to regions.
M.reset();failGPU=true
local invalid=M.prepare(clouds,r,120,parent,shape)
check(not invalid.accepted and invalid.reason=='atlas-upload-failed', 'GPU failure fail closed')
check(r[1]._S516ScSourceAtlas==nil and r[2]._S516ScSourceAtlas==nil,'stale GPU images survived failure')
failGPU=false
-- Family and front guards.
local fake={cloudType='altocumulus',ix=1,iz=2,cx=0,cy=150,cz=0,spanX=100,spanY=30,spanZ=100}
local sample=M.sampleHeight({fake},120,0,0,150)
check(sample==nil,'other WMO family entered Sc atlas')
clouds[1].cy=0/0
local no=M.prepare(clouds,r,120,parent,shape)
check(not no.accepted and no.reason=='malformed-source-member','invalid real owner source not rejected')
print('S519_REAL_LUAJIT_SOURCE_TEST',count,'ASSERTIONS_PASS','RED_UNIQUE',tally(uniqRed),'GREEN_UNIQUE',tally(uniqGreen),
 'S519_VOLUME_ROOF_RANGE',w.minimumRoof,w.maximumRoof,'UPLOADS',imgs)
