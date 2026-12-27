-- S439 PRIVATE / OFF unless the renderer opts in. No weather, camera or
-- cloud owner is created here: select existing stable *world* regions, register
-- their original 3-D recipe before frustum culling and finish textures under
-- the original GLOBAL S414 four-slice/frame and S439 one-pair/frame budgets.
local M = {MAX_SELECTED=12, MAX_UPLOAD_PAIRS=1, _S462WorldOwnerViewPriorityTrial=false,
  selected=0, queued=0,
  attemptedUploads=0, completedUploads=0, frame=0, lastKeys={}}
local huge=math.huge
local function finite(v,d)
  return type(v)=='number' and v==v and v>-1e12 and v<1e12 and v or d
end
local function sortNear(a,b)
  if a.distance~=b.distance then return a.distance<b.distance end
  return a.key<b.key
end
-- S462 PRIVATE: prioritize GPU residency of EXISTING physical cloud owners
-- when their true 3D AABBs are within a broad camera-frustum guard. This does
-- NOT generate/move a cloud toward the eye; weather formation, fixed world
-- identity, source texture data and the actual 3D draw are untouched.
-- A wide 75-degree guard plus conservative AABB radius prewarms clouds before
-- they enter the main view instead of popping at the camera edge.
-- Disabled by default: without a valid focus exactly the old nearest order.
local function viewPriority(region,eye,focus)
  local ex,ey,ez=finite(eye[1],0),finite(eye[2],0),finite(eye[3],0)
  local fx,fy,fz=finite(focus[1],ex)-ex,finite(focus[2],ey)-ey,finite(focus[3],ez)-ez
  local mag=math.sqrt(fx*fx+fy*fy+fz*fz)
  if mag<0.0001 then return 0 end
  fx,fy,fz=fx/mag,fy/mag,fz/mag
  local cx,cy,cz=finite(region.cx,0),finite(region.cy,0),finite(region.cz,0)
  local dx,dy,dz=cx-ex,cy-ey,cz-ez
  local along=dx*fx+dy*fy+dz*fz
  local hx=math.max(80,math.min(1180,finite(region.halfX,90)))
  local hz=math.max(66,math.min(920,finite(region.halfZ,66)))
  local hy=math.max(14,math.min(220,(finite(region.maxY,cy+50)-finite(region.minY,cy-50))*.56))
  local radius=math.sqrt(hx*hx+hz*hz+hy*hy)*1.10
  if along+radius<0 then return 0 end
  -- True vector relative to gaze, ignoring the depth coordinate. Bounding
  -- sphere tests are conservative and work even at straight-up pitch.
  local d2=dx*dx+dy*dy+dz*dz
  local lateral=math.sqrt(math.max(0,d2-along*along))
  local edge=math.max(0,lateral-radius)
  local depth=math.max(0,along)
  if edge>math.max(100,depth*1.70) then return 0 end
  if edge>math.max(65,depth*0.90) then return 1 end
  return 2
end
function M.select(regions,eye,binding,frontTier,capacity,focus)
  if type(regions)~='table' or not(binding and binding.qualify) then return {} end
  local cap=math.max(0,math.min(M.MAX_SELECTED,math.floor(tonumber(capacity) or M.MAX_SELECTED)))
  if cap==0 then return {} end
  local ex=finite(eye and eye[1],0);local ez=finite(eye and eye[3],0)
  local byKey={};local all={}
  for i=1,#regions do
    local r=regions[i]
    -- Qualification rejects storm-owned Ns/Cb, impostor aggregates and
    -- detached fragments. Prewarm cannot bypass the original S415 contract.
    local chosen=binding.qualify(r,frontTier)
    if chosen then
      local cx=finite(r.cx,0);local cz=finite(r.cz,0)
      local dx=cx-ex;local dz=cz-ez
      local d=dx*dx+dz*dz
      local id=chosen.key
      local item={key=id,family=chosen.family,mode=chosen.mode,distance=d,
        env={humidity=finite(r.coverage,.65),
          convection=finite(r.optical,.5),shear=finite(r.drift,.32),
          halfX=math.max(82,math.min(1180,finite(r.halfX,finite(r.radius,90)))),
          halfZ=math.max(66,math.min(920,finite(r.halfZ,finite(r.radius,90)*.64)))}}
      if M._S462WorldOwnerViewPriorityTrial==true and focus and eye then
        item.s462Frustum=viewPriority(r,eye,focus)
        -- Per-family distance-ordered fallback remains available even if no
        -- owner currently intersects the wide projected view guard.
        -- No cloud moves and no GPU work is added by the scoring itself.
        -- Keep the physical distance intact; tier before distance is
        -- essential so a close cloud behind the observer cannot starve all
        -- of the visible existing clouds when capacity is very tight.
      end
      local older=byKey[id]
      if not older then byKey[id]=item;all[#all+1]=item
      elseif sortNear(item,older) then
        -- Same source may be expressed by several regions; never duplicate
        -- the owner or generate two textures for one cloud.
        older.distance=item.distance;older.env=item.env
      end
    end
  end
  if M._S462WorldOwnerViewPriorityTrial==true and focus and eye then
    table.sort(all,function(a,b)
      if a.s462Frustum~=b.s462Frustum then return a.s462Frustum>b.s462Frustum end
      return sortNear(a,b)
    end)
  else table.sort(all,sortNear) end
  local selected,seenFam,seenKey={}, {}, {}
  -- Reserve one nearby source per genus first, so a populous Cu group cannot
  -- starve e.g. cirrus or the mid-level deck while others prewarm.
  for i=1,#all do local item=all[i]
    if not seenFam[item.family] and #selected<cap then
      selected[#selected+1]=item;seenFam[item.family]=true;seenKey[item.key]=true
    end
  end
  for i=1,#all do local item=all[i]
    if #selected>=cap then break end
    if not seenKey[item.key] then selected[#selected+1]=item;seenKey[item.key]=true end
  end
  return selected
end
function M.register(generator,selection)
  if not(generator and generator.register) then return 0 end
  M.frame=M.frame+1;M.selected=#selection;M.queued=0
  local keys={}
  for i=1,#selection do
    local item=selection[i]
    local entry=generator.register(item.key,item.family,item.env)
    if entry then M.queued=M.queued+1;keys[#keys+1]=item.key end
  end
  M.lastKeys=keys
  return M.queued
end
function M.upload(generator,catalog,selection)
  if not(generator and generator.getPair and generator.register and
    catalog and catalog.unpackVolume) then return 0 end
  -- The generator's S439 upload cap also guards on-screen getPair calls,
  -- including when an owner becomes visible in the SAME frame.
  local completed=0
  for i=1,#selection do
    if completed>=M.MAX_UPLOAD_PAIRS or
        (generator._s439UploadBudgetActive and generator._s439UploadsFrame>=1) then break end
    local item=selection[i]
    -- Never request texture uploads for a still-partial voxel pair.
    local entry=generator.peek and generator.peek(item.key,item.family)
    if entry and not entry._s561Compact and entry.state=='building' and type(entry.phase)=='number' and entry.phase>2
        and (not entry.retryAt or generator.frame>=entry.retryAt) then
      M.attemptedUploads=M.attemptedUploads+1
      local ta,tb=generator.getPair(catalog,item.key,item.family,item.env)
      -- S532 may return the old visible textures during a failed handoff.
      -- Only charge a completion to the requested revision once it is ready.
      if ta and tb and entry.state=='ready' then
        completed=completed+1;M.completedUploads=M.completedUploads+1
      end
    end
  end
  return completed
end
function M.stats()
  return {frames=M.frame,selected=M.selected,queued=M.queued,
    attemptedUploads=M.attemptedUploads,completedUploads=M.completedUploads}
end
return M
