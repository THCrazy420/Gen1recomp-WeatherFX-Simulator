-- S511 source-authored Stratocumulus physical 3D roll-height review gate.
-- This checks authentic ownership; it cannot create/modify weather populations.
local V=...
local source=V.require('ScOccupiedBaseS509')
local M={}
function M.mode(r,front,mode,volumes,physical,trial)
 if trial~=1 and trial~=2 then return 0 end
 if source.mode(r,front,mode,volumes,physical,2)~=2 then return 0 end
 return trial
end
return M
