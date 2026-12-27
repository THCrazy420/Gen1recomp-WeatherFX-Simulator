local V=...
-- Weather FX S430 PRIVATE source-presentation arbitration. This is not a
-- weather simulator, an alpha modifier, or a camera-bound sky patch.
-- Because the sky background draws BEFORE the physical front on each scene
-- frame, a source-qualified physical S108 draw grants only the NEXT sky draw
-- permission to skip the duplicated S422 Ns density. The original blue hour,
-- sunset, storm grade and sky directional light remain unchanged.
local M={}
local function finite(x) return type(x)=='number' and x==x and x>-math.huge and x<math.huge end
local function close(a,b,ratio,absTol)
  return finite(a) and finite(b) and math.abs(a-b)<=math.max(absTol,math.max(math.abs(a),math.abs(b))*ratio)
end
function M.qualified(candidate,ticket,skySerial,flags)
  if not (type(candidate)=='table' and candidate.worldOwned==true and
    type(ticket)=='table' and ticket.worldOwned==true and
    type(flags)=='table' and flags.s424==true and flags.s425==true and
    flags.s426==true and flags.s427==true and flags.s429==true and
    type(candidate.sourceKey)=='string' and #candidate.sourceKey>0 and
    candidate.sourceKey==ticket.sourceKey and
    type(ticket.ownerKey)=='string' and #ticket.ownerKey>0 and
    ticket.field==8 and ticket.originalVdb==true and
    ticket.renderer=='S108-ordered-Field8' and ticket.mode==2 and
    finite(skySerial) and skySerial>=1 and
    finite(ticket.skyDrawSerial) and ticket.skyDrawSerial==skySerial and
    finite(candidate.coverage) and candidate.coverage>.06 and candidate.coverage<=1 and
    finite(candidate.rx) and candidate.rx>=1400 and
    finite(candidate.rz) and candidate.rz>=1700 and
    finite(ticket.low) and finite(ticket.high) and
    close(ticket.low,225,0,0.00001) and close(ticket.high,485,0,0.00001)) then return false end
  -- Both uniforms are sourced from the IDENTICAL S422 regional descriptor.
  -- Do not suppress the sky for an unrelated front, map, source frame,
  -- stale storm/radius, partial-cloud transition, or wrong VDB owner.
  return close(candidate.coverage,ticket.coverage,0.02,0.015) and
    close(candidate.rx,ticket.rx,0.004,1.0) and
    close(candidate.rz,ticket.rz,0.004,1.0)
end
return M
