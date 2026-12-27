-- CPU source-eligibility/continuity regression, not a native art approval.
local root=assert(os.getenv('WFX_TEST_STAGE'))
local S515=assert(loadfile(root..'/lib/ScMemberShapeS515.lua'))()
local S514=assert(loadfile(root..'/lib/ScMemberLatticeS514.lua'))()
local S513=assert(loadfile(root..'/lib/ScMemberBaseS513.lua'))()
local checks,amplitudes=0,{}
local function check(v,msg)
 checks=checks+1;assert(v,msg or 'condition failed')
end
local function close(a,b,eps)
 checks=checks+1;assert(math.abs(a-b)<(eps or 1e-8),tostring(a)..' vs '..tostring(b))
end
local function scene(seed)
 local cs={}
 for i=1,76 do
  local ix=((i*17+seed*13)%24)-12
  local iz=((i*13+seed*7)%24)-12
  cs[#cs+1]={cloudType='stratocumulus',ix=ix,iz=iz,
    cx=ix*120+60+seed*.013,cz=iz*120+31-seed*.009,
    cy=163.5+math.sin(ix*.21+seed*.01)*1.2+math.cos(iz*.19)*1.5,
    spanX=75+(i%7)*25,spanY=22+(i%9)*4,spanZ=70+(i%6)*21,
    fadeAlpha=.4+(i%4)*.13,opticalDepth=.4}
 end
 local regs={}
 for rx=-1,0 do for rz=-1,0 do
  local members={}
  for _,c in ipairs(cs) do
   if math.floor(c.ix/12)==rx and math.floor(c.iz/12)==rz then members[#members+1]=c end
  end
  regs[#regs+1]={family='stratocumulus',mode=5,rx=rx,rz=rz,front=false,
    _S512ScSourceWorldRegion=true,members=members,n=#members}
 end end
 return cs,regs
end
local function node(f,k,j)
 if k==4 then return j==4 and f.last or f.edge[j+1] end
 return f.rows[j+1][k+1]
end
local oldMin,newMin=1e10,1e10
for seed=1,180 do
 local clouds,regions=scene(seed)
 local parent=S514.prepare(clouds,regions,120,S513)
 check(parent.accepted==true,'S514 baseline preflight failed')
 local plan=S515.prepare(clouds,regions,120,parent)
 check(plan.accepted==true,'S515 source shape rejected '..tostring(plan.reason))
 check(plan.members==76 and plan.regions==4 and plan.knotsWorld==81)
 check(plan.amplitude>=0 and plan.amplitude<75)
 oldMin=math.min(oldMin,parent.amplitude)
 newMin=math.min(newMin,plan.amplitude)
 amplitudes[#amplitudes+1]=plan.amplitude
 for _,r in ipairs(regions) do
  local f=r._S515ScMemberShapeField
  check(type(f)=='table' and f.resolution==5 and f.owners==76)
  check(S515.mode(r,false,5,true,true,true,0)==0)
  check(S515.mode(r,false,5,true,true,true,1)==3)
  check(S515.mode(r,false,5,true,true,true,2)==4)
  check(S515.mode(r,true,5,true,true,true,2)==0)
  check(S515.mode(r,false,5,false,true,true,2)==0)
  check(S515.mode(r,false,5,true,false,true,2)==0)
  check(S515.mode(r,false,5,true,true,false,2)==0)
  for j=0,4 do for k=0,4 do
   local h=node(f,k,j)
   check(h==h and math.abs(h-f.mean)<65,'node bound')
  end end
  r.family='stratus';check(S515.mode(r,false,5,true,true,true,1)==0)
  r.family='stratocumulus'
 end
 for _,a in ipairs(regions) do for _,b in ipairs(regions) do
  local fa,fb=a._S515ScMemberShapeField,b._S515ScMemberShapeField
  if a.rx+1==b.rx and a.rz==b.rz then
   for j=0,4 do close(node(fa,4,j),node(fb,0,j)) end
  elseif a.rx==b.rx and a.rz+1==b.rz then
   for k=0,4 do close(node(fa,k,4),node(fb,k,0)) end
  end
 end end
 -- Source position, not camera orientation, determines the same node.
 local original=regions[1]._S515ScMemberShapeField.last
 local reversed={}
 for i=#clouds,1,-1 do reversed[#reversed+1]=clouds[i] end
 local p2=S514.prepare(reversed,regions,120,S513)
 check(S515.prepare(reversed,regions,120,p2).accepted)
 close(original,regions[1]._S515ScMemberShapeField.last,1e-7)
 -- Changed original physical height changes the field; no preset templates.
 local old=clouds[1].spanY
 clouds[1].spanY=old+18
 check(S515.prepare(clouds,regions,120,S514.prepare(clouds,regions,120,S513)).accepted)
 clouds[1].spanY=old
 -- A stale descriptor MUST remove every previous accepted field.
 clouds[1].cx=0/0
 local bad=S514.prepare(clouds,regions,120,S513)
 check(S515.prepare(clouds,regions,120,bad).accepted==false)
 for _,r in ipairs(regions) do check(r._S515ScMemberShapeField==nil) end
 check(S515.prepare(nil,regions,120,parent).accepted==false)
 for _,r in ipairs(regions) do check(r._S515ScMemberShapeField==nil) end
end
local avg=0
for _,v in ipairs(amplitudes) do avg=avg+v end
avg=avg/#amplitudes
check(avg>7,'S515 shape field still too flat to test')
-- None of the other nine WMO genera may inherit an Sc research selector.
local cs,rs=scene(17)
local original=cs[1].cloudType
local genera={'stratus','cumulus','nimbostratus','cumulonimbus','altocumulus',
  'altostratus','cirrocumulus','cirrus','cirrostratus'}
for _,family in ipairs(genera) do
 cs[1].cloudType=family
 local parent=S514.prepare(cs,rs,120,S513)
 if parent.accepted then
  local p=S515.prepare(cs,rs,120,parent)
  check(p.accepted==true)
  check(p.members==parent.members)
  for _,r in ipairs(rs) do check(S515.mode(r,false,5,true,true,true,2)<=4) end
 else
  local p=S515.prepare(cs,rs,120,parent)
  check(p.accepted==false)
 end
end
cs[1].cloudType=original
print('S515_REAL_MEMBER_FOOTPRINT_SOURCE_PASS',checks,'scenes',180,
  'meanHeightAmplitude',string.format('%.3f',avg),
  'minHeightAmplitude',string.format('%.3f',newMin),
  'S514MinAmplitude',string.format('%.3f',oldMin))
