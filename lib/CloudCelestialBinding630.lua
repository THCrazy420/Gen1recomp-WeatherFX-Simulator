-- Owner-scoped spectral binding. The caller owns the material-mode selector,
-- and must restore the original direction if ANY later binding fails.
local M={}
local function vector(v,signed)
 if type(v)~='table' then return false end
 for i=1,3 do
  local x=v[i];if type(x)~='number' or x~=x or math.abs(x)==math.huge or (not signed and x<0) then return false end
 end
 return true
end
function M.restore(send,shader,direction)
 if not vector(direction,true) then return false end
 if shader and type(shader.hasUniform)=='function' then
  local ok,present=pcall(shader.hasUniform,shader,'frontS96LightDir');if ok and present==false then return true end
 end
 return send(shader,'frontS96LightDir',direction)==true
end
function M.bind(send,shader,p)
 if type(p)~='table' or not vector(p.direction,true) or not vector(p.directRGB,false) or not vector(p.diffuseRGB,false) then return false end
 if send(shader,'frontS96LightDir',p.direction)~=true then return false end
 if send(shader,'s533DirectRGB',p.directRGB)~=true then return false end
 return send(shader,'s533DiffuseRGB',p.diffuseRGB)==true
end
return M
