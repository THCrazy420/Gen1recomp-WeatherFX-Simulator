local V=...
-- Private S435 angle contract: atan2(positive rise, positive planar run)
-- used by native LuaJIT 5.1, stock Lua 5.1, and later Lua versions.
local M={}
function M.atan2(y,x)
  if type(y)~="number" or type(x)~="number" or y~=y or x~=x or
      y==math.huge or y==-math.huge or x==math.huge or x==-math.huge then return nil end
  if x>0 then return math.atan(y/x) end
  if x<0 then return math.atan(y/x)+(y>=0 and math.pi or -math.pi) end
  if y>0 then return math.pi*.5 end
  if y<0 then return -math.pi*.5 end
  return 0
end
function M.pitchDeg(rise,run)
  if run<0 then return nil end
  local v=M.atan2(rise,run)
  return v and math.deg(v)
end
return M
