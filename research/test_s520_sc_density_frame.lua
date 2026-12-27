-- S520 private pure source tests. LuaJIT loadfile available in original host.
local f=assert(loadfile('lib/ScDensityFrameS520.lua'))
local M=f()
local region={family='stratocumulus',members={{},{}},n=2,minY=125,maxY=190,
              cy=155,coverage=.65,optical=.7,visibility=.9}
local function choose(r,mode,trial,first,second,dep,at,occ)
 return M.select(r or region,false,mode or 5,true,true,dep or 2,at or 2,occ or 2,
                 trial,first or 32,second or 58)
end
local checked=0
local function eq(a,b) assert(a==b,tostring(a)..' != '..tostring(b));checked=checked+1 end
local h,on=choose(nil,5,1);eq(on,true);eq(h,32)
for _,m in ipairs({0,2,3,4,6,7,8,9,10}) do local a,b=choose(nil,m,1);eq(a,0);eq(b,false) end
for _,t in ipairs({0,2,3,-1}) do local a,b=choose(nil,5,t);eq(a,0);eq(b,false) end
for _,x in ipairs({nil}) do end
for _,def in ipairs({{family='altocumulus'}, {family='stratocumulus',stormOwned=true},
 {family='stratocumulus',frontOwned=true},{family='stratocumulus',convective=true}}) do
 local r={};for k,v in pairs(region) do r[k]=v end;for k,v in pairs(def) do r[k]=v end
 local a,b=choose(r,5,1);eq(a,0);eq(b,false)
end
for _,v in ipairs({12,32,58,1/0,-1/0,0/0}) do
 local a,b=choose(nil,5,1,v,v);eq(a,0);eq(b,false)
end
for _,d in ipairs({0,3}) do local a,b=choose(nil,5,1,32,58,d);eq(a,0);eq(b,false) end
for _,a in ipairs({0,3}) do local aa,bb=choose(nil,5,1,32,58,2,a);eq(aa,0);eq(bb,false) end
for _,o in ipairs({0,3}) do local aa,bb=choose(nil,5,1,32,58,2,2,o);eq(aa,0);eq(bb,false) end
local a,b=M.select(region,false,5,true,true,2,2,2,1,32,58);eq(a,32);eq(b,true)
local a2,b2=M.select(region,false,5,false,true,2,2,2,1,32,58);eq(a2,0);eq(b2,false)
local a3,b3=M.select(region,false,5,true,false,2,2,2,1,32,58);eq(a3,0);eq(b3,false)
local a4,b4=M.select(region,true,5,true,true,2,2,2,1,32,58);eq(a4,0);eq(b4,false)
print('S520_SOURCE_CHECKS_PASS',checked)
