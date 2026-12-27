
local s=assert(loadfile('/mnt/data/wfx506/source/lib/ScPhysicalPathS506.lua'))()
local count=0
local function ck(condition,desc) count=count+1;assert(condition,'S506 '..desc) end
local base={family='stratocumulus',n=2,members={{id='one'},{id='two'}},coverage=.656,optical=.303,visibility=.741,worldOwnerID='immutable:sc',cx=151.2,cy=163.3,cz=-220.4}
local function mode(v,front,idx,active,trial,manual)return s.select(v,front,idx,active,trial,manual)end
ck(s.eligible(base,false,5,true),'real ambient stratocumulus eligible')
ck(mode(base,false,5,true,false,0)==0,'disabled trial is exact OFF')
ck(mode(base,false,5,true,true,0)==1,'enabled uses S258 alpha-only')
ck(mode(base,false,5,true,true,2)==2,'explicit manual RGB override preserved')
ck(mode(base,false,5,true,true,3)==3,'explicit manual combined override preserved')
ck(mode(base,false,5,true,true,-5)==1,'negative manual clamp and trial')
ck(mode(base,false,5,false,true,0)==0,'no volume prevents activation')
for _,family in ipairs({'cirrus','cirrostratus','cirrocumulus','altostratus','altocumulus','nimbostratus','stratus','cumulus','cumulonimbus'}) do
  local t={};for k,v in pairs(base)do t[k]=v end;t.family=family
  for i=1,7 do
    ck(mode(t,false,5,true,true,0)==0,'protected other family '..family)
  end
end
for _,modeNum in ipairs({0,1,2,3,4,6,7,8,9,10})do
 ck(mode(base,false,modeNum,true,true,0)==0,'protected other shader mode '..modeNum)
end
ck(mode(base,true,5,true,true,0)==0,'front route unaffected')
for _,prop in ipairs({'stormOwned','frontOwned','convective'})do
 local t={};for k,v in pairs(base)do t[k]=v end;t[prop]=true
 ck(mode(t,false,5,true,true,0)==0,'protected '..prop)
end
for _,field in ipairs({'coverage','optical','visibility'})do
 for _,value in ipairs({0,-1,math.huge,-math.huge,0/0,'not-a-number'})do
  local t={};for k,v in pairs(base)do t[k]=v end;t[field]=value
  ck(mode(t,false,5,true,true,0)==0,field..' rejects invalid')
 end
end
for _,n in ipairs({0,1,3,math.huge,-1})do
 local t={};for k,v in pairs(base)do t[k]=v end;t.n=n
 ck(mode(t,false,5,true,true,0)==0,'member count match')
end
for lat=-160,160,16 do
 for lon=-144,144,16 do
  local t={};for k,v in pairs(base)do t[k]=v end;t.cx=lat*71.77;t.cz=lon*93.41
  t.n=2;t.members={{id=tostring(lat)..':'..tostring(lon)..':1'},{id=tostring(lat)..':'..tostring(lon)..':2'}}
  local previousX,previousZ,one,two=t.cx,t.cz,t.members[1].id,t.members[2].id
  ck(mode(t,false,5,true,true,0)==1,'all signed world tiles')
  ck(t.cx==previousX and t.cz==previousZ and t.members[1].id==one and t.members[2].id==two,'source immutable')
 end
end
print('S506_REGRESSION_PASS_ASSERTIONS',count)
