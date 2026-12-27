-- Weather FX S530: original LuaJIT source-authoritative 3D cloud test.
-- S529 baseline and public Weather FX remain untouched; ALL new modes OFF.
local root=assert(os.getenv('WFX_S530_SOURCE_ROOT'))
local m=assert(loadfile(root..'/lib/ScSourceAuthorityS530.lua'))()
local shader=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua','rb')):read('*a')
local n=0
local function test(a,msg) n=n+1;assert(a,msg) end
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
local function smooth(a,b,x)local t=clamp((x-a)/(b-a),0,1);return t*t*(3-2*t)end
local function glsl_ref(rho,b,y,lo,hi,body,slab,mode)
 local sy=(y-lo)/math.max(12,hi-lo)
 local support=smooth(.08,.72,b)
 local within=smooth(-.06,.16,sy)*(1-smooth(.72,1.03,sy))
 local a=support*within*(mode==1 and .67 or .86)
 local target=math.max(rho*.55,body*slab*(mode==1 and .46 or .64))
 return rho+(target-rho)*a
end
local function present(s) return shader:find(s,1,true)~=nil end
test(m._S530ScSourceAuthorityTrial==0,'CPU OFF')
test(present('CinematicAtmos._S530ScSourceAuthorityTrial=0'),'game OFF')
test(present("_S496SendActive(sh,'s530ScSourceAuthorityTrial'"),'game uniform owner guarded')
test(present('s529ScConnectedReliefTrial<0.5'),'no trial stacking')
test(present('s530ScSourceAuthorityTrial<0.5'),'old S529 isolation')
test(present('rho=mix(rho,memberTarget,authority);'),'shader physical transfer')
test(present('rho=max(rho,sourceRho);'),'S529 exact backwards fallback')
test(present('!s527StageLossOn &&'),'attribution unaffected')
test(present('(tonumber(CinematicAtmos._S519ScMemberVolumeTrial) or 0)>0'),'gated source envelope')
local _,taps=shader:gsub('Texel%(s516ScSourceAtlas,atlasUV%)','')
test(taps==1,'no extra source atlas samples')
local a=assert(shader:find('// S530 PRIVATE: the final Sc shape',1,true))
local b=assert(shader:find('// S519: 3D condensate occupancy',a,true))
test(a<b,'single world XYZ eye/sun density path')
local rhoSet={0,.01,.07,.13,.28,.52,.7,1}
for _,rho in ipairs(rhoSet) do
 for ib=0,50 do local wet=ib/50
  for iy=-10,110,5 do
   local y=130+iy*.7
   for _,body in ipairs({0,.15,.38,.72,1}) do
    for _,slab in ipairs({0,.2,.75,1}) do
     for mode=1,2 do
      local v=m.transfer(rho,wet,y,130,200,body,slab,mode)
      local exp=glsl_ref(rho,wet,y,130,200,body,slab,mode)
      test(v and math.abs(v-exp)<1e-12,'shader parity')
      test(v>=rho*.55-1e-12,'never tear original continuous deck below lower safety bound')
      test(v>=0 and v<=math.max(rho,mode==1 and .46 or .64)+1e-12,'bounded extinction')
      if wet==0 then test(v==rho,'no out-of-member holes') end
     end
    end
   end
  end
 end
end
for _,rho in ipairs(rhoSet) do
 test(m.transfer(rho,1,10,130,200,1,1,2)==rho,'outside physical member envelope unchanged')
 test(m.transfer(rho,0,160,130,200,1,1,2)==rho,'zero support unchanged')
 test(m.transfer(rho,1,350,130,200,1,1,1)==rho,'above physical source unchanged')
end
for _,args in ipairs({{1,.4,100,130,131,.4,.4,1},{1,-1,150,130,200,1,1,1},
 {1,1.1,150,130,200,1,1,1},{0/0,.5,150,130,200,1,1,1},
 {1,.5,150,130,200,1,1,3},{1,.5,150,130,200,1,2,2}}) do
 test(m.transfer(unpack(args))==nil,'invalid input closed')
end
-- Per-source XYZ continuity: interpolated atlas input and physical depth
-- cannot cause new hard seams across actual shared XZ edge knots.
for i=0,100 do
 local wet=i*.01
 for iy=0,50 do
  local y=128+iy*1.4
  local v=m.transfer(.65,wet,y,130,200,.54,.9,2)
  local vx=m.transfer(.65,math.min(1,wet+.0001),y+.0001,130,200,.54,.9,2)
  test(math.abs(v-vx)<.0008,'source continuity')
 end
end
print('S530_SOURCE_AUTHORITY_TEST_PASS',n,'LuaJIT mathematical/source assertions')
