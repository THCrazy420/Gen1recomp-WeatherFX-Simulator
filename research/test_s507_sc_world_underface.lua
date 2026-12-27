-- S507 strictly source-only no-GPU scope regression. Native evidence is separate.
local M=assert(loadfile('lib/ScUnderfaceS507.lua'))()
local F={ 'stratus','altostratus','nimbostratus','cirrostratus',
  'stratocumulus','altocumulus','cirrocumulus','cirrus','cumulus','cumulonimbus' }
local assertions,allowed,excluded=0,0,0
local function equal(actual,expected,label)
  assertions=assertions+1
  assert(actual==expected,label..': expected '..tostring(expected)..' got '..tostring(actual))
end
local function eligible(region)
  return {family=region,n=2,members={{cx=1,cy=2,cz=3,id='persistentA'},
    {cx=6,cy=5,cz=4,id='persistentB'}},coverage=.656,optical=.303,visibility=.741,
    cx=-196.5,cy=163.5,cz=251.25,key='world:q:-7:3'}
end
for i=1,4000 do
 for _,family in ipairs(F) do
  local r=eligible(family)
  local before=r.key..':'..r.cx..':'..r.cy..':'..r.cz..':'..r.members[1].id
  local mode=family=='stratocumulus' and 5 or 3
  for trial=0,3 do
   local got=M.select(r,false,mode,true,true,trial)
   equal(got,(family=='stratocumulus' and (trial==1 or trial==2)) and trial or 0,'Sc strict genus')
   if got>0 then allowed=allowed+1 else excluded=excluded+1 end
  end
  equal(M.select(r,true,5,true,true,2),0,'front veto')
  equal(M.select(r,false,5,false,true,2),0,'3D disabled veto')
  equal(M.select(r,false,5,true,false,2),0,'physical path disabled veto')
  equal(M.select(r,false,4,true,true,2),0,'non-sc mode veto')
  r.stormOwned=true;equal(M.select(r,false,5,true,true,2),0,'storm descriptor veto');r.stormOwned=nil
  r.frontOwned=true;equal(M.select(r,false,5,true,true,2),0,'front-owned descriptor veto');r.frontOwned=nil
  r.convective=true;equal(M.select(r,false,5,true,true,2),0,'convective veto');r.convective=nil
  r.coverage=math.huge;equal(M.select(r,false,5,true,true,2),0,'invalid coverage veto');r.coverage=.656
  r.coverage=.0;equal(M.select(r,false,5,true,true,2),0,'zero coverage veto');r.coverage=.656
  r.n=3;equal(M.select(r,false,5,true,true,2),0,'member count veto');r.n=2
  equal(r.key..':'..r.cx..':'..r.cy..':'..r.cz..':'..r.members[1].id,before,'no world owner mutation')
 end
end
print('S507_SOURCE_SC_SCOPE_PASS', assertions, 'accepted',allowed,'rejected',excluded)
