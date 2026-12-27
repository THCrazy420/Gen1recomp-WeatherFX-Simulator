local V = ...
-- S424 PRIVATE: exact-owner bridge between the persistent S420 mesoscale
-- weather descriptor, S422 world-XYZ Ns field, and the SAME S108 storm ray.
-- Not a camera owner, not a new cloud/rain simulation, not a universal overlay.
local M={}
local function finite(x) return type(x)=='number' and x==x and x>-math.huge and x<math.huge end
local function clamp(x) return math.max(0,math.min(1,tonumber(x) or 0)) end
function M.match(items,n,frontKey,observerX,observerZ,toLocal,mapId)
  if type(items)~='table' or type(frontKey)~='string' or not(finite(observerX) and finite(observerZ))
    or type(toLocal)~='function' then return nil end
  local okNs,Ns=pcall(V.require,'RegionalNsVolume422')
  if not(okNs and Ns and Ns.choose and Ns.uniforms) then return nil end
  local found=nil
  for i=1,math.min(4,tonumber(n) or #items,#items) do
    local q=items[i]
    if type(q)=='table' and finite(q.id) and finite(q.cloudSeed) and
       tostring(q.id)..':'..tostring(q.cloudSeed)==frontKey and
       q.worldOwned==true and type(q.sourceKey)=='string' and q.sourceKey~='' then
      local p=Ns.choose({q},1,observerX,observerZ)
      if p and p.sourceKey==q.sourceKey then
        local area,mat=Ns.uniforms(p)
        if area and mat then
          local x,z=toLocal(q.x,q.z,mapId)
          if finite(x) and finite(z) and finite(area[3]) and finite(area[4])
             and area[3]>=1400 and area[4]>=1700 then
            local result={sourceKey=q.sourceKey,ownerKey=frontKey,worldOwned=true,
              x=x,z=z,rx=area[3],rz=area[4],coverage=clamp(mat[1]),
              seed=mat[2],low=mat[3],high=mat[4]}
            if result.coverage>.06 and (not found or result.coverage>found.coverage) then found=result end
          end
        end
      end
    end
  end
  return found
end
function M.proxy(r,field)
  if not(field and field.worldOwned and r and r.front and r.mode==2 and
      r.key==field.ownerKey) then return nil end
  local cx,cz=tonumber(r.cx),tonumber(r.cz)
  if not(finite(cx) and finite(cz)) then return nil end
  -- World-source ellipse plus exact offset from the persistent front's proxy
  -- origin. Do not center on camera or erase Cb's narrower source AABB.
  local hx=math.min(14500, math.abs(field.x-cx)+field.rx)
  local hz=math.min(14500, math.abs(field.z-cz)+field.rz)
  r.halfX=math.max(tonumber(r.halfX) or 0,hx)
  r.halfZ=math.max(tonumber(r.halfZ) or 0,hz)
  r.radius=math.max(tonumber(r.radius) or 0,math.sqrt(hx*hx+hz*hz))
  return hx,hz
end
function M.uniforms(field)
  if not field or not field.worldOwned then return {0,0,1,1},{0,0,225,485} end
  return {field.x,field.z,field.rx,field.rz},
         {field.coverage,field.seed,field.low,field.high}
end
return M
