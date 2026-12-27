-- Private trial. Conservative world-space proxy, not a new density source.
local M={}
local function finite(v) return type(v)=='number' and v==v and math.abs(v)<math.huge end
function M.expand(r,cy,hy,enabled,conflict,front,mode)
 if enabled~=true or conflict or not front or mode~=2 or r._detachedWispOnly or r.convective==true or (tonumber(r.convective) or 0)~=0 or (tonumber(r.coreW) or 0)>.001 or r._s424PhysicalNs or not r._s592Frame or r._s592SourceKey==nil or r.key~=r._s592Frame.key or r._s592SourceKey~=r._s592Frame.sourceKey then return hy end
 local base,top=tonumber(r.lowBase),tonumber(r.lowTop)
 if not (finite(base) and finite(top) and top>base and finite(cy) and finite(hy) and hy>0) then return hy end
 -- Same explicit ordinary-shield base/top used by effect() and densityAt().
 local span=math.max(8,top-base)
 local low,high=base-span*.08,top+span*1.10
 return math.max(hy,math.abs(low-cy),math.abs(high-cy)),low,high
end
return M
