local mod=assert(loadfile('lib/ScOccupiedBaseS509.lua'))()
local genera={'cirrus','cirrostratus','cirrocumulus','altocumulus','altostratus','nimbostratus','stratocumulus','stratus','cumulus','cumulonimbus'}
local n=0
local function eq(a,b) n=n+1;assert(a==b, tostring(a)..' expected '..tostring(b)) end
local function make(genus,shift)
 local r={family=genus, cx=shift*110,cy=163.5,cz=-shift*90,minY=135,maxY=193,
       coverage=.656,visibility=.81,optical=.34,n=5,members={}}
 for k=1,5 do r.members[k]={id='cloud-'..shift..'-'..k,cx=r.cx+k,cy=r.cy,cz=r.cz-k} end
 return r
end
-- Selectors should not modify source descriptors; rejected families or fronts
-- cannot accidentally consume a stale shader uniform from the prior draw.
for ix=-900,900 do for _,g in ipairs(genera) do
 local r=make(g,ix);local orig=r.cx..':'..r.cz..':'..r.members[1].id
 eq(mod.mode(r,false,5,true,true,0),0)
 local a=mod.mode(r,false,5,true,true,1)
 local b=mod.mode(r,false,5,true,true,2)
 if g=='stratocumulus' then eq(a,1);eq(b,2) else eq(a,0);eq(b,0) end
 eq(mod.mode(r,true,5,true,true,2),0)
 eq(mod.mode(r,false,5,false,true,2),0)
 eq(mod.mode(r,false,5,true,false,2),0)
 eq(mod.mode(r,false,4,true,true,2),0)
 r.stormOwned=true;eq(mod.mode(r,false,5,true,true,2),0);r.stormOwned=nil
 r.maxY=math.huge;eq(mod.mode(r,false,5,true,true,2),0);r.maxY=193
 r.coverage=0;eq(mod.mode(r,false,5,true,true,2),0);r.coverage=.656
 eq(r.cx..':'..r.cz..':'..r.members[1].id,orig)
end end
-- SOURCE-REACHABILITY PROOF: S509 is inside densityAt, after actual mode-5
-- source and before the existing final family shader finish; previous S507
-- is in sheet path after mode-5 source already returned.
local p=assert(io.open('lib/voxel_atmos/CinematicAtmos.lua','rb'));local s=p:read('*a');p:close()
local start=assert(s:find('float densityAt(vec3 wp',1,true))
local trial=assert(s:find('if (s509ScOccupiedBaseTrial>0.5',start,true))
local early=assert(s:find('if (s243FamilyFinishMode<0.5',start,true))
local old=assert(s:find('if (s507ScUnderfaceReliefTrial>0.5',1,true))
local mode5=assert(s:find('if (volumeMode>4.5 && volumeMode<8.5',1,true))
assert(mode5<old and old<start and start<trial and trial<early)
assert(s:find('rho*=lowerOcc;',trial,true));assert(s:find("_S509ScOccupiedBaseMode(r,front,mode,s137Active)",1,true))
print('S509_REACHABLE_SOURCE_SELECTOR_PASS',n,'source path correct, no source mutation')
