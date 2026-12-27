-- S511 strict multi-genus shader selector and source-stability regression.
local root=assert(os.getenv('WFX_TEST_STAGE'))
local old=assert(loadfile(root..'/lib/ScOccupiedBaseS509.lua'))()
local V={require=function(n) assert(n=='ScOccupiedBaseS509');return old end}
local roll=assert(loadfile(root..'/lib/ScWorldRollS511.lua'))(V)
local names={'stratocumulus','stratus','altocumulus','cirrocumulus','cirrus',
  'cirrostratus','altostratus','nimbostratus','cumulus','cumulonimbus'}
local tests,passed=0,0
local function eq(a,b) tests=tests+1;assert(a==b,tostring(a)..' should '..tostring(b)) end
for ix=1,650 do
 for _,family in ipairs(names) do
  local r={family=family,cx=1000+ix*317,cy=178+ix%7,cz=-3000-ix*103,
   minY=139,maxY=197,coverage=.58,visibility=.75,optical=.33,n=4,
   members={{id='a'..ix},{id='b'..ix},{id='c'..ix},{id='d'..ix}}}
  local ids=r.members[1].id..r.members[4].id
  for trial=0,3 do
   local expected=(family=='stratocumulus' and trial==1 or family=='stratocumulus' and trial==2) and trial or 0
   eq(roll.mode(r,false,5,true,true,trial),expected)
   eq(roll.mode(r,true,5,true,true,trial),0)
   eq(roll.mode(r,false,8,true,true,trial),0)
   eq(roll.mode(r,false,5,false,true,trial),0)
   eq(roll.mode(r,false,5,true,false,trial),0)
  end
  r.frontOwned=true;eq(roll.mode(r,false,5,true,true,2),0);r.frontOwned=nil
  r.stormOwned=true;eq(roll.mode(r,false,5,true,true,2),0);r.stormOwned=nil
  r.convective=true;eq(roll.mode(r,false,5,true,true,2),0);r.convective=nil
  r.minY=0;eq(roll.mode(r,false,5,true,true,2),0);r.minY=139
  r.maxY=math.huge;eq(roll.mode(r,false,5,true,true,2),0);r.maxY=197
  r.members[4]=nil;eq(roll.mode(r,false,5,true,true,2),0)
  eq(r.members[1].id..'d'..ix,ids)
 end
end
local f=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua','rb'))
local s=f:read('*a');f:close()
local loc=assert(s:find('if (s511ScWorldRollTrial>0.5',1,true))
local shstart=assert(s:find('float wxS243OriginalDensityAt',1,true))
local core=assert(s:find('float core=1.0-smoothstep',shstart,true))
local oldCore=assert(s:find('if (s510ScTrueEnvelopeTrial>0.5',shstart,true))
assert(shstart<loc and loc<core and core<oldCore)
assert(s:find('s511VerticalRelief=amp*rollField*lowerInterior;',loc,true))
assert(s:find('y+=s511VerticalRelief;',loc,true))
assert(s:find('lower-=s511VerticalRelief;',loc,true))
assert(s:find("_S496SendActive(sh,'s511ScWorldRollTrial'",1,true))
assert(s:find("_S511ScWorldRollMode(r,front,mode,s137Active)>0 and 0 or CinematicAtmos._S510ScCausalSelection",1,true))
assert(s:find('_S511ScWorldRollMode(r,front,mode,s137Active)>0 or (CinematicAtmos._S510ScCausalSelection',1,true))
assert(s:find('_S511ScWorldRollTrial=0',1,true))
print('S511_STRICT_WORLD_SOURCE_SELECTOR_PASS',tests,'CLOUD_REGIONS',650*10)
