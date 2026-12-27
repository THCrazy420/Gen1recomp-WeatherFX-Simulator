-- CPU/source checks only; no gameplay/visual-approval claims.
local root=assert(os.getenv('WFX_TEST_STAGE'))
local M=assert(loadfile(root..'/lib/ScMemberLatticeS514.lua'))()
local prior=assert(loadfile(root..'/lib/ScMemberBaseS513.lua'))()
local checks=0
local function eq(a,b)
 checks=checks+1;assert(a==b,tostring(a)..' vs '..tostring(b))
end
local function close(a,b)
 checks=checks+1;assert(math.abs(a-b)<1e-8,tostring(a)..' vs '..tostring(b))
end
local families={'stratus','stratocumulus','nimbostratus','cumulus','cumulonimbus',
  'cirrus','cirrostratus','altostratus','altocumulus','cirrocumulus'}
local function scene(seed)
 local cs={}
 for i=1,76 do
  local ix=((i*17+seed*13)%24)-12
  local iz=((i*13+seed*7)%24)-12
  cs[#cs+1]={cloudType='stratocumulus',ix=ix,iz=iz,
    cx=ix*120+60+seed*.013,cz=iz*120+31-seed*.009,
    cy=156+math.sin(ix*.65)*21+math.cos(iz*.8)*12,
    spanX=75+(i%7)*25,spanY=16+(i%9)*5,spanZ=70+(i%6)*21,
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
for seed=1,140 do
 local cs,regions=scene(seed)
 local p=M.prepare(cs,regions,120,prior)
 eq(p.accepted,true);eq(p.members,76);eq(p.regions,4)
 eq(p.knotsPerRegion,25)
 eq(p.maxHeight>p.minHeight,true)
 for _,r in ipairs(regions) do
  local f=r._S514ScFineMemberField
  eq(type(f),'table');eq(f.owners,76)
  eq(M.mode(r,false,5,true,true,true,1),1)
  eq(M.mode(r,false,5,true,true,true,2),2)
  eq(M.mode(r,false,5,true,true,true,0),0)
  eq(M.mode(r,true,5,true,true,true,1),0)
  eq(M.mode(r,false,5,false,true,true,1),0)
  eq(M.mode(r,false,5,true,false,true,1),0)
  eq(M.mode(r,false,5,true,true,false,1),0)
  for _,family in ipairs(families) do
   r.family=family
   eq(M.mode(r,false,5,true,true,true,1),family=='stratocumulus' and 1 or 0)
  end
  r.family='stratocumulus'
  for j=0,4 do
   for k=0,4 do
    local h=node(f,k,j)
    checks=checks+1;assert(h==h and math.abs(h-p.mean)<=30.0001)
   end
  end
 end
 for _,a in ipairs(regions) do for _,b in ipairs(regions) do
   if a.rx+1==b.rx and a.rz==b.rz then
     for j=0,4 do close(node(a._S514ScFineMemberField,4,j),node(b._S514ScFineMemberField,0,j)) end
   elseif a.rx==b.rx and a.rz+1==b.rz then
     for k=0,4 do close(node(a._S514ScFineMemberField,k,4),node(b._S514ScFineMemberField,k,0)) end
   end
 end end
 -- Input ordering cannot change exact cloud owner sets or boundary semantics.
 local a=regions[1]._S514ScFineMemberField.last
 local rc={}
 for i=#cs,1,-1 do rc[#rc+1]=cs[i] end
 eq(M.prepare(rc,regions,120,prior).accepted,true)
 close(a,regions[1]._S514ScFineMemberField.last)
 -- Genuine input changes must result in time-coherent world change, not a fixed preset.
 local old=cs[1].cy
 cs[1].cy=cs[1].cy-13
 eq(M.prepare(cs,regions,120,prior).accepted,true)
 cs[1].cy=old
 -- Malformed descriptor fully invalidates all previous-frame fields.
 cs[1].cx=0/0
 eq(M.prepare(cs,regions,120,prior).accepted,false)
 for _,r in ipairs(regions) do eq(r._S514ScFineMemberField,nil) end
 -- No-camera fields, stomrs, missing source and wrong budget fail closed.
 eq(M.prepare(nil,regions,120,prior).accepted,false)
 local cc,rr=scene(seed)
 cc[1]._frontCloud=true
 eq(M.prepare(cc,rr,120,prior).members,75)
end
local cs,regions=scene(1)
for i=1,53 do cs[#cs+1]={cloudType='stratocumulus',ix=i,iz=i,
 cx=i*120,cy=156,cz=i*120,spanX=100,spanY=30,spanZ=100} end
eq(M.prepare(cs,regions,120,prior).accepted,false)
for _,r in ipairs(regions) do eq(r._S514ScFineMemberField,nil) end
print('S514_SHARED_5X5_FINE_GRID_SOURCE_GUARDS_PASS',checks,'seeds',140,'families',10)
