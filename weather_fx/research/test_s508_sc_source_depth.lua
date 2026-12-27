-- S508 source-only test: world-owned Sc support, no source or shader edits.
local M=assert(loadfile('lib/ScSourceDepthS508.lua'))()
local genera={'cirrus','cirrostratus','cirrocumulus','altocumulus','altostratus','nimbostratus','stratocumulus','stratus','cumulus','cumulonimbus'}
local assertions,positives=0,0
local function eq(g,w,msg)
 assertions=assertions+1;assert(g==w,msg..' got '..tostring(g)..' expected '..tostring(w))
end
local function region(family,ix)
 local ids={}
 for i=1,8 do ids[i]={id='owner:'..ix..':'..i,cy=163,spanY=18} end
 return {family=family, n=8,members=ids, key=family..':'..ix, cx=ix*120,cy=163.5,cz=-ix*90,
   minY=135.269,maxY=192.901,coverage=.656,optical=.303,visibility=.741}
end
for ix=-1000,1000 do
 for _,family in ipairs(genera) do
  local r=region(family,ix)
  local original=r.key..':'..r.cx..':'..r.cy..':'..r.cz..':'..r.members[1].id..':'..r.minY..':'..r.maxY
  local base=32.274
  local off,changed=M.bounds(r,false,5,true,true,0,base);eq(off,base,'off no change');eq(changed,false,'off flag')
  local a,ok1=M.bounds(r,false,5,true,true,1,base)
  local b,ok2=M.bounds(r,false,5,true,true,2,base)
  if family=='stratocumulus' then
   eq(ok1,true,'genuine Sc eligible gentle');eq(ok2,true,'strong')
   eq(a>base,true,'gentle grows');eq(b>a,true,'strong grows more')
   eq(b<=110,true,'clamp max');eq(b<=r.cy-25,true,'world floor')
   positives=positives+1
  else
   eq(a,base,'other genus untouched');eq(b,base,'other genus strong unchanged')
   eq(ok1,false,'other genus not eligible')
  end
  local q,g=M.bounds(r,true,5,true,true,2,base);eq(q,base,'front retained');eq(g,false,'front invalid')
  q,g=M.bounds(r,false,5,false,true,2,base);eq(q,base,'disabled volume')
  q,g=M.bounds(r,false,5,true,false,2,base);eq(q,base,'physical veto')
  q,g=M.bounds(r,false,4,true,true,2,base);eq(q,base,'non Sc mode')
  r.stormOwned=true;q,g=M.bounds(r,false,5,true,true,2,base);eq(q,base,'storm veto');r.stormOwned=nil
  r.minY=0;q,g=M.bounds(r,false,5,true,true,2,base);eq(q,base,'near ground veto');r.minY=135.269
  r.maxY=math.huge;q,g=M.bounds(r,false,5,true,true,2,base);eq(q,base,'nonfinite bounds');r.maxY=192.901
  r.members[1].id=r.members[1].id -- explicit owner untouched
  eq(r.key..':'..r.cx..':'..r.cy..':'..r.cz..':'..r.members[1].id..':'..r.minY..':'..r.maxY,original,'no source mutation')
 end
end
print('S508_SOURCE_DEPTH_QA_PASS',assertions,'Sc accepted',positives)
