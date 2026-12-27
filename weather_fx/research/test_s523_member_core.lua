-- Original-member blue-channel field, strict OFF parity, world-space tests.
local M=dofile('/mnt/data/weatherfx_s523/source/lib/ScSourceAtlasS516.lua')
local function m(x,y,z,sx,sy,sz,a,ix,iz)
 return {cloudType='stratocumulus',cx=x,cy=y,cz=z,spanX=sx,spanY=sy,spanZ=sz,
 fadeAlpha=a,ix=ix,iz=iz}
end
local cloud={m(0,180,0,210,48,150,.8,0,0),m(360,174,200,90,32,120,.72,3,2),m(-390,189,-140,144,35,95,.94,-3,-1)}
local copy={cloud[3],cloud[1],cloud[2]}
local n=0
local function check(c,msg) assert(c,msg);n=n+1 end
local at0=assert(M.sampleMemberCore(cloud,120,0,0))
local far=assert(M.sampleMemberCore(cloud,120,1900,2600))
check(at0>.6,'source member core should be significant')
check(far<1e-12,'there must be no source core far from real members')
for x=-520,520,13 do
 for z=-340,340,13 do
  local v=assert(M.sampleMemberCore(cloud,120,x,z))
  local w=assert(M.sampleMemberCore(copy,120,x,z))
  check(v>=0 and v<=1,'finite bounded member occupancy')
  check(v==w,'member order independent in world coordinates')
  local eps=assert(M.sampleMemberCore(cloud,120,x+.01,z+.01))
  check(math.abs(v-eps)<.002,'support continuous across original world atlas cells')
 end
end
local filtered={cloud[1],cloud[2],cloud[3],m(0,190,0,100,40,120,.9,0,0)}
filtered[4]._frontCloud=true
check(M.sampleMemberCore(filtered,120,0,0)==at0,'front excluded')
check(M.sampleMemberCore(cloud,10,0,0)==nil,'invalid cell rejects')
local bad={cloud[1],m(0,190,0,100,40,120,.9,0,0)};bad[2].spanY=1
check(M.sampleMemberCore(bad,120,0,0)==nil,'invalid original member rejects')
-- The shader's S523 OFF branch remains S522's exact original expression.
local f=assert(io.open('/mnt/data/weatherfx_s523/source/lib/voxel_atmos/CinematicAtmos.lua'))
local src=f:read('*a');f:close()
check(src:find('CinematicAtmos._S523ScMemberCoreTrial=0',1,true)~=nil,'trial OFF')
check(src:find('s523ScMemberCoreTrial>0.5',1,true)~=nil,'opt in only')
check(src:find('float memberWet=smoothstep',1,true)~=nil,'authentic member support')
check(src:find('lowerOnly*=smoothstep',1,true)~=nil,'ray box pre-fade')
check(src:find("(tonumber(CinematicAtmos._S523ScMemberCoreTrial) or 0)<=2",1,true)~=nil,'trial bounds')
print('S523_REAL_MEMBER_SOURCE_TEST_PASS',n)
return true
