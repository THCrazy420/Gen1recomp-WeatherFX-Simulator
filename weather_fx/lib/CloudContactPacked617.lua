-- S617: immutable compact R16F density reads, X/Z/Y physical axes.
-- No generation, full lattice decoding, camera-dependent position or GPU work.
local M={}
local min,max,floor=math.min,math.max,math.floor
local function finite(v)return type(v)=='number' and v==v and math.abs(v)<math.huge end
-- S697. Each finite unsigned half has a ten-bit fraction. Hoist the
-- exact binary scale per exponent instead of exponentiating per voxel.
local scales,offsets={[0]=2^-24},{[0]=0}
for e=1,30 do scales[e]=2^(e-25);offsets[e]=(1-e)*1024 end
function M.decode(lo,hi)
 if not lo or not hi then return nil end
 local n=lo+256*hi
 if n<0 or n>=31744 then return nil end
 local e=floor(n/1024)
 return (n+offsets[e])*scales[e]
end
function M.encode(v)
 if not finite(v) or v<0 or v>65504 then return nil end
 if v<2^-14 then return floor(v*2^24+.5) end
 local e=floor(math.log(v)/math.log(2));local m=floor((v/2^e-1)*1024+.5)
 if m>=1024 then e=e+1;m=0 end
 return (e+15)*1024+m
end
function M.valid(raw,dims)
 if type(raw)~='string' or type(dims)~='table' then return false end
 local n=1;for d=1,3 do local v=dims[d];if not finite(v) or v<1 or v~=floor(v) or v>256 then return false end;n=n*v end
 return #raw==n*2
end
local function axis(u,n)
 local p=max(0,min(n-1,u*n-.5));local a=floor(p);return a,min(n-1,a+1),p-a
end
function M.sample(raw,d,u,v,w)
 if not finite(u) or not finite(v) or not finite(w) or min(u,v,w)<0 or max(u,v,w)>1 then return 0 end
 local x0,x1,fx=axis(u,d[1]);local z0,z1,fz=axis(v,d[2]);local y0,y1,fy=axis(w,d[3]);local val=0
 for i=0,1 do for j=0,1 do for k=0,1 do
  local x=i==0 and x0 or x1;local z=j==0 and z0 or z1;local y=k==0 and y0 or y1
  local n=2*((y*d[2]+z)*d[1]+x)+1;local rho=M.decode(raw:byte(n,n+1));if rho==nil then return nil end
  val=val+rho*(i==0 and 1-fx or fx)*(j==0 and 1-fz or fz)*(k==0 and 1-fy or fy)
 end end end
 return val
end
return M
