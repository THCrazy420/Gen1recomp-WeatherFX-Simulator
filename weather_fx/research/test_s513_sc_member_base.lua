-- S513 pure source-math continuity/ownership tests; no rendered-pixel claims.
local root=assert(os.getenv('WFX_TEST_STAGE'))
local M=assert(loadfile(root..'/lib/ScMemberBaseS513.lua'))()
local families={'stratus','stratocumulus','nimbostratus','cumulus','cumulonimbus','cirrus','cirrostratus','altostratus','altocumulus','cirrocumulus'}
local checks=0
local function eq(a,b)
 checks=checks+1
 assert(a==b,tostring(a)..' versus '..tostring(b))
end
local function close(a,b)
 checks=checks+1
 assert(math.abs(a-b)<1e-9,('seam mismatch %.12f %.12f'):format(a,b))
end
local function scene(seed)
 local c={}
 for i=1,76 do
  local ix=((i*17+seed*13)%24)-12
  local iz=((i*13+seed*7)%24)-12
  c[i]={cloudType='stratocumulus',ix=ix,iz=iz,
    cx=ix*120+60+seed*.013,cz=iz*120+31-seed*.009,
    cy=154+math.sin(ix*.65)*11+math.cos(iz*.55)*8,
    spanX=80+(i%7)*19,spanY=20+(i%9)*3,spanZ=80+(i%6)*21,
    fadeAlpha=.45+(i%4)*.13,opticalDepth=.4}
 end
 local r={}
 for x=-1,0 do for z=-1,0 do
  local members={}
  for _,v in ipairs(c) do
   if math.floor(v.ix/12)==x and math.floor(v.iz/12)==z then members[#members+1]=v end
  end
  r[#r+1]={family='stratocumulus',mode=5,rx=x,rz=z,
    _S512ScSourceWorldRegion=true,front=false,members=members,n=#members}
 end end
 return c,r
end
for seed=1,400 do
 local c,r=scene(seed)
 local p=M.prepare(c,r,120)
 eq(p.accepted,true);eq(p.members,76);eq(p.regions,4)
 for _,v in ipairs(r) do
  local f=v._S513ScBaseField
  eq(type(f),'table');eq(f.sourceMembers,76);eq(M.mode(v,false,5,true,true,true,2),2)
  eq(M.mode(v,false,5,true,true,true,1),1)
  for _,family in ipairs(families) do
   if family~='stratocumulus' then
    v.family=family;eq(M.mode(v,false,5,true,true,true,1),0)
   end
  end
  v.family='stratocumulus'
  eq(M.mode(v,true,5,true,true,true,1),0)
  eq(M.mode(v,false,5,false,true,true,1),0)
  eq(M.mode(v,false,5,true,false,true,1),0)
  eq(M.mode(v,false,5,true,true,false,1),0)
  eq(M.mode(v,false,5,true,true,true,0),0)
 end
 -- Corner mapping is [SW,NW,SE,NE]; neighbors MUST share exact knots.
 for _,a in ipairs(r) do
  for _,b in ipairs(r) do
   if a.rx+1==b.rx and a.rz==b.rz then
    close(a._S513ScBaseField.heights[3],b._S513ScBaseField.heights[1])
    close(a._S513ScBaseField.heights[4],b._S513ScBaseField.heights[2])
    close(a._S513ScBaseField.bounds[2],b._S513ScBaseField.bounds[1])
   elseif a.rx==b.rx and a.rz+1==b.rz then
    close(a._S513ScBaseField.heights[2],b._S513ScBaseField.heights[1])
    close(a._S513ScBaseField.heights[4],b._S513ScBaseField.heights[3])
    close(a._S513ScBaseField.bounds[4],b._S513ScBaseField.bounds[3])
   end
  end
 end
 -- Translation and maturation change heights but cannot rename sources.
 local original=r[1]._S513ScBaseField.bounds[1]
 for _,v in ipairs(c) do v.cx=v.cx+12;v.cz=v.cz-4 end
 local q=M.prepare(c,r,120)
 eq(q.accepted,true)
 close(r[1]._S513ScBaseField.bounds[1],original+12)
 -- Invalid source data MUST fail closed for the whole frame.
 local old=c[1].cx;c[1].cx=0/0
 eq(M.prepare(c,r,120).accepted,false)
 c[1].cx=old
 -- Stale fields must never survive invalid source input.
 for _,v in ipairs(r) do eq(v._S513ScBaseField,nil) end
end
local x,r=scene(1)
for i=1,53 do x[#x+1]={cloudType='stratocumulus',ix=i,iz=i,
 cx=i*120,cy=160,cz=i*120,spanX=100,spanY=28,spanZ=100} end
eq(M.prepare(x,r,120).reason,'owner-budget')
local y,r2=scene(1)
y[4]._frontCloud=true
local p=M.prepare(y,r2,120)
eq(p.accepted,true)
eq(p.members,75)
print('S513_SC_MEMBER_HEIGHT_FIELD_GUARDS_PASS',checks,'seeds',400,'WMO_families',10)
