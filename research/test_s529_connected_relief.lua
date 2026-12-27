-- S529 Weather FX: original bundled Gen1Recomp LuaJIT source/geometry test.
-- Physically bounded source-member valley relief, OFF default, no new clouds.
local ROOT=os.getenv('WFX_S529_SOURCE_ROOT') or '/mnt/data/weatherfx_s529/work'
local mod=assert(loadfile(ROOT..'/lib/ScConnectedReliefS529.lua'))()
local source=assert(io.open(ROOT..'/lib/voxel_atmos/CinematicAtmos.lua','rb')):read('*a')
local checks=0
local function test(condition,why) checks=checks+1; assert(condition,why) end
local function clamp(v,a,b)return math.max(a,math.min(b,v)) end
local function smooth(a,b,v)local t=clamp((v-a)/(b-a),0,1);return t*t*(3-2*t) end
local function reference(b,y,lo,hi,trial)
 local t=(y-lo)/math.max(12,hi-lo)
 local saddle=smooth(.065,.22,b)*(1-smooth(.43,.78,b))
 local band=smooth(-.075,.095,t)*(1-smooth(.34,.59,t))
 local cut=clamp((trial==1 and .26 or .43)*saddle*band,0,.43)
 return 1-cut
end
test(mod._S529ScConnectedReliefTrial==0,'OFF default')
test(source:find('CinematicAtmos._S529ScConnectedReliefTrial=0',1,true)~=nil,'original game OFF')
test(source:find("_S496SendActive(sh,'s529ScConnectedReliefTrial'",1,true)~=nil,'draw guard')
test(source:find('s529ScConnectedReliefTrial>0.5',1,true)~=nil,'shader trial')
test(source:find('rho*=1.0-carve;',1,true)~=nil,'no added density')
test(source:find('s524ScMember3DTrial>0.5 && s514ScFineMode>6.5',1,true)~=nil,'physical member prerequisite')
test(source:find('(tonumber(CinematicAtmos._S528ScMatchedStagesProbeTrial) or 0)==0',1,true)~=nil,'probe exclusivity')
local _,fetches=source:gsub('Texel%(s516ScSourceAtlas,atlasUV%)','')
test(fetches==1,'no extra atlas lookup')
local a=assert(source:find('// S529: restore locally rounded',1,true))
local b=assert(source:find('// S519: 3D condensate occupancy must respect',a,true))
test(a<b,'carve before physical envelope only')
for b=0,100 do
 local core=b/100
 for p=-20,140 do
  local norm=p/100
  local y=135+(190-135)*norm
  for strength=1,2 do
   local factor=mod.factor(core,y,135,190,strength)
   test(factor~=nil and factor>=.57 and factor<=1,'cannot open empty sky or amplify cloud')
   test(math.abs(factor-reference(core,y,135,190,strength))<1e-11,'GLSL formula parity')
   test(mod.factor(core,y,135,190,0)==1,'exact OFF')
  end
 end
end
for _,core in ipairs({0,0.015,0.04,0.9,1}) do
 for _,y in ipairs({90,120,138,146,170,190,240}) do
  test(mod.factor(core,y,135,190,2)>.97,'unchanged outside real member saddles')
 end
end
for _,norm in ipairs({-.4,-.15,.7,.85,1.2}) do
 test(mod.factor(.30,135+55*norm,135,190,2)>.99,'no blanket-wide cut')
end
test(mod.factor(.29,135+55*.22,135,190,1)<.83,'gentle local relief observable')
test(mod.factor(.29,135+55*.22,135,190,2)<.72,'strong local relief observable')
for c=0,1,.01 do
 for p=-.10,.65,.01 do
  local y=120+p*80
  local f=mod.factor(c,y,120,200,2)
  local fx=mod.factor(math.min(1,c+.0001),y+.0001,120,200,2)
  test(math.abs(f-fx)<.001,'continuous world-XYZ field')
 end
end
for _,args in ipairs({{.4,40,150,155,2},{.5,40,math.huge,230,1},{-1,40,120,180,1},{1.1,40,120,180,2},{.2,40,120,180,4}}) do
 test(mod.factor(unpack(args))==nil,'invalid value fails closed')
end
print('S529_ORIGINAL_LUAJIT_CONNECTED_RELIEF_ASSERTIONS',checks,'PASS')
