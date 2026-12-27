-- S329 immutable source-geometry swept hulls; no camera dependence.
local frames={
  [48]={1.0000000,1.0000000,0.0000000,0.8750000},
  [72]={1.0000000,1.0000000,0.0000000,1.0000000},
  [96]={1.0000000,1.0000000,0.0000000,1.0000000},
  [120]={1.0000000,1.0000000,0.0000000,1.0000000},
  [144]={1.0000000,1.0000000,0.0000000,1.0000000},
  [168]={1.0000000,1.0000000,0.0000000,1.0000000},
  [192]={1.0000000,1.0000000,0.0000000,1.0000000},
  [216]={1.0000000,1.0000000,0.0000000,1.0000000},
}
local M={}
function M.get(profile,field,a,b)
  if profile~="s329" or field~=8 then return nil end
  local x,y=frames[a],frames[b]
  if not x or not y then return nil end
  return {math.max(x[1],y[1]),math.max(x[2],y[2]),math.min(x[3],y[3]),math.max(x[4],y[4])}
end
return M
