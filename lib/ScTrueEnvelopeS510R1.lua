-- S510R1 review-only: strict source-valid selector, calls S509 true world-owner gate.
local V=...
local old=V.require('ScOccupiedBaseS509')
local M={}
function M.select(r,front,mode,s137,physical,shape,probe)
  local qualified=old.mode(r,front,mode,s137,physical,2)==2
  if not qualified then return 0,0 end
  local a=(shape==1 or shape==2) and shape or 0
  local b=(probe==1 or probe==2 or probe==3) and probe or 0
  return a,b
end
return M
