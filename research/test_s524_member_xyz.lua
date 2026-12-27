-- S524 source-geometry diagnostic: original-member 3D condensate profile.
-- Executes under the game's genuine LuaJIT; no ROM, rendering or cloud spawn.
local M=dofile('/mnt/data/weatherfx_s524/source/lib/ScSourceAtlasS516.lua')
local calls=0
local function ok(expr,msg) assert(expr,msg);calls=calls+1 end
local function cloud(x,y,z,sx,sy,sz,a,ix,iz)
 return {cloudType='stratocumulus',cx=x,cy=y,cz=z,spanX=sx,spanY=sy,spanZ=sz,fadeAlpha=a,ix=ix,iz=iz}
end
local input={cloud(-140,180,0,195,48,150,.82,-1,0),
             cloud(170,172,-100,210,60,172,.92,1,-1),
             cloud(430,188,120,130,43,125,.73,4,1)}
local reversed={input[3],input[2],input[1]}
local function d(x,y,z,ls) return assert(M.sampleMember3D(ls or input,120,x,y,z,180)) end
ok(M._S524Member3DTrial==0,'default OFF')
ok(d(-140,180,0)>.2,'source-member centered 3D wet structure')
ok(d(4000,180,4000)<1e-9,'no invented 3D mass far from originals')
ok(d(-140,-500,0)<1e-9,'3D core bounded below authentic member surfaces')
ok(d(-140,1000,0)<1e-9,'3D core bounded above authentic member surfaces')
for x=-400,560,20 do
 for z=-260,260,20 do
  local prev=-1
  for y=120,245,5 do
   local v=d(x,y,z);local alt=d(x,y,z,reversed)
   ok(v>=0 and v<=1,'bounded reconstructed material')
   ok(math.abs(v-alt)<1e-11,'original member order independent')
   ok(math.abs(v-d(x+.01,y,z+.01))<.003,'continuous world XYZ support')
   if prev>=0 then ok(math.abs(v-prev)<.6,'no sharp vertical deck slice') end
   prev=v
  end
 end
end
local front=cloud(-140,180,0,100,40,100,.9,0,0);front._frontCloud=true
ok(d(-140,180,0,{input[1],input[2],input[3],front})==d(-140,180,0),'front excluded')
local bad=cloud(0,170,0,10,1,10,.8,0,0)
ok(M.sampleMember3D({input[1],bad},120,0,170,0,180)==nil,'invalid physical member fails closed')
ok(M.sampleMember3D(input,12,0,170,0,180)==nil,'invalid cell fails closed')
-- Quantized atlas acceptance, alpha reconstruction and world-border parity.
local function imageData(w,h)
 local data={}
 local o={w=w,h=h}
 function o:setPixel(x,y,r,g,b,a)
  assert(x>=0 and y>=0 and x<w and y<h)
  local function q(v) return math.floor(math.max(0,math.min(1,v))*255+.5)/255 end
  data[y*w+x]={q(r),q(g),q(b),q(a)}
 end
 function o:getPixel(x,y) local p=assert(data[y*w+x]);return p[1],p[2],p[3],p[4] end
 function o:getFormat() return 'rgba8' end
 function o:at(x,y) return assert(data[y*w+x]) end
 return o
end
local originalLove=love
love={image={newImageData=imageData},graphics={newImage=function(d)
 return {pixels=d,setFilter=function()end,setWrap=function()end}
end}}
local function reg(rx)
 return {rx=rx,rz=0,mode=5,front=false,family='stratocumulus',key='R'..rx,
 _S512ScSourceWorldRegion=true,
 _S515ScMemberShapeField={bounds={-1440+rx*1440,rx*1440,-720,720},mean=180}}
end
local parent={accepted=true,regions=2,originX=-1440,originZ=-720}
local shape={accepted=true,regions=2,members=3,mean=180}
local function prepare()
 local r={reg(0),reg(1)}; local report=M.prepare(input,r,120,parent,shape)
 ok(report.accepted,report.reason);return r,report
end
M._S519MemberVolumeTrial=2
M._S523MemberCoreTrial=0
M._S524Member3DTrial=0
local legacy,legacyReport=prepare()
ok(legacyReport.s524Member3DMode==0,'S524 legacy mode exactly OFF')
local oldImage=assert(legacy[1]._S516ScSourceAtlas).pixels
for y=0,32 do for x=0,32 do
 local p=oldImage:at(x,y)
 ok(p[3]==0 and p[4]==1,'legacy blue0 alpha1 unchanged')
end end
M._S523MemberCoreTrial=1
local coreOnly,coreReport=prepare()
ok(coreReport.s523MemberCoreMode==1 and coreReport.s524Member3DMode==0,'S523 mode unchanged')
for y=0,32 do for x=0,32 do
 local p=coreOnly[1]._S516ScSourceAtlas.pixels:at(x,y)
 ok(p[4]==1,'S523 alpha unchanged')
end end
M._S523MemberCoreTrial=0
M._S524Member3DTrial=1
M._S518BoundedTextureReuseTrial=1
local reconstruct,report=prepare()
ok(report.s524Member3DMode==1 and report.s523MemberCoreMode==1,'S524 uses original RGBA atlas')
ok(report.minimumPeakFraction>=.2 and report.maximumPeakFraction<=.8,'source Y centroid bounded')
ok(report.maximumCore>.2,'source wet members reach existing world atlas')
for y=0,32 do
 local left=reconstruct[1]._S516ScSourceAtlas.pixels:at(32,y)
 local right=reconstruct[2]._S516ScSourceAtlas.pixels:at(0,y)
 for channel=1,4 do ok(left[channel]==right[channel],'actual rgba8 seam parity') end
end
for y=0,32 do for x=0,32 do
 local old=coreOnly[1]._S516ScSourceAtlas.pixels:at(x,y)
 local new=reconstruct[1]._S516ScSourceAtlas.pixels:at(x,y)
 for channel=1,3 do ok(old[channel]==new[channel],'S524 leaves historical RGB source bytes intact') end
end end
local unchanged,cacheReport=prepare()
ok(cacheReport.savedBounded==2,'unchanged real RGBA source reused with bounded quantized cache')
M._S524Member3DTrial=0
local restored,restoreReport=prepare()
ok(restoreReport.s524Member3DMode==0,'recovery OFF')
for y=0,32 do for x=0,32 do
 local p=restored[1]._S516ScSourceAtlas.pixels:at(x,y)
 ok(p[3]==0 and p[4]==1,'OFF restores legacy blue0 alpha1')
end end
local f=assert(io.open('/mnt/data/weatherfx_s524/source/lib/voxel_atmos/CinematicAtmos.lua'))
local shader=f:read('*a');f:close()
ok(shader:find('CinematicAtmos._S524ScMember3DTrial=0',1,true)~=nil,'shader trial OFF by default')
ok(shader:find("CinematicAtmos._S496SendActive(sh,'s524ScMember3DTrial'",1,true)~=nil,'per draw guard exists')
ok(shader:find('rho=max(rho,sourceRho)',1,true)~=nil,'actual 3D source density, not camera mask')
ok(shader:find('sourceVertical=pow(max(0.0,1.0-shapeY*shapeY),1.4)',1,true)~=nil,'3D vertical profile')
local _,nsamp=shader:gsub('Texel%(s516ScSourceAtlas,atlasUV%)','')
ok(nsamp==1,'unchanged 1 atlas fetch')
love=originalLove
print('S524_ORIGINAL_LUAJIT_MEMBER_XYZ_ASSERTIONS',calls,'PASS')
return true
