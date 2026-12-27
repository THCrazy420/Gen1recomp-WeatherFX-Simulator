-- S510R1 independent guard regression
local root=assert(os.getenv('WFX_TEST_STAGE'))
local s509=assert(loadfile(root..'/lib/ScOccupiedBaseS509.lua'))()
local V={require=function(name) assert(name=='ScOccupiedBaseS509');return s509 end}
local s510=assert(loadfile(root..'/lib/ScTrueEnvelopeS510R1.lua'))(V)
local r={family='stratocumulus',n=2,members={{id=1},{id=2}},
 cx=100,cy=200,cz=300,minY=100,maxY=300,coverage=.56,visibility=1,optical=.5}
local tested=0
for k=1,450 do
 for shape=0,3 do
  for probe=0,4 do
   local a,b=s510.select(r,false,5,true,true,shape,probe)
   assert(a==(shape<3 and shape or 0));assert(b==(probe<4 and probe or 0));tested=tested+2
   assert(select(1,s510.select(r,true,5,true,true,shape,probe))==0)
   assert(select(1,s510.select(r,false,5,true,false,shape,probe))==0)
   assert(select(1,s510.select(r,false,3,true,true,shape,probe))==0)
   tested=tested+3
  end
 end
end
print('S510R1_SC_WORLD_OWNER_GUARD_ASSERTIONS',tested)
