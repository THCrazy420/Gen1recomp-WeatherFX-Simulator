-- S648: isolated-group visual qualification, NOT general mixed-sky ownership.
-- All live parts are composited in one ordered Beer integral. No per-fragment
-- alpha sorting, no duplicate parent, no camera-driven motion or identity.
local V=...
local Depth=V.require('WetShieldDepth602')
local Carrier=V.require('AmbientRayCarrier607')
local Celestial=V.require('CloudCelestial629')
local Dual=V.require('CloudDualCelestial632')
local M={_S654OpticalTransferTrial=false,MAX_PARTS=4,stats={attempts=0,draws=0,claims=0,retiredDraws=0,mixedDraws=0,rejected=0,reasons={}}}
local min,max,abs=math.min,math.max,math.abs
local function finite(v)return type(v)=='number' and v==v and abs(v)<math.huge end
local function vec(v)return type(v)=='table' and finite(v[1]) and finite(v[2]) and finite(v[3]) end
local function reject(why)M.stats.rejected=M.stats.rejected+1;M.stats.reasons[why]=(M.stats.reasons[why] or 0)+1;M.lastReason=why;return false,why end
function M.release()
 M.projection=nil
 if M.transferShader then pcall(M.transferShader.release,M.transferShader) end
 M.transferShader=nil;M.retry654=nil;M.error654=nil
 if M.shader then pcall(M.shader.release,M.shader) end
 if M.mesh then pcall(M.mesh.release,M.mesh) end
 M.shader=nil;M.mesh=nil;M.compileError=nil;M.last=nil;M.lastReason=nil
end
function M.reset(pop)
 M.release()
 if pop and pop._s646 then for _,g in pairs(pop._s646.groups)do g._s648Presented=nil end end
end
function M.qualify(pop,regions,clouds,world,mixed,selectedID)
 local state=pop and pop._s646;local cache=pop and pop._s647GPU
 if not (state and cache and cache.state==state) then return nil,'no-staged-state' end
 local id,group
 if selectedID and mixed then id=selectedID;group=state.groups[id]
 else id,group=next(state.groups);if id and next(state.groups,id) then return nil,'not-one-group' end end
 if not group then return nil,'no-group' end
 if group.family~='stratocumulus' or not finite(group.sourceSigma) or group.sourceSigma<=0 then return nil,'invalid-source-optics' end
 local packets=cache:packets(state,id)
 if not packets or #packets>M.MAX_PARTS or #packets<1 then return nil,'incomplete-or-over-budget-group' end
 local owner
 for _,o in pairs(pop.records)do if o.id==id then owner=o;break end end
 local c,r
 if mixed then
  -- Scope: the existing ordinary ambient queue only. Preserve its order;
  -- severe fronts / independent storm passes are not yet joint optical fields.
  for _,rr in ipairs(regions)do if rr.front or rr._detachedWispOnly then return nil,'unsupported-mixed-front' end end
 end
 if owner then
  if group._s651Pending and group._s652Anchor and not V.require('CloudFragment646').pendingCurrent(group,pop,owner) then return nil,'stale-pending-material' end
  if owner.seed~=group.seed or not owner._s646Fragmented or (not group._s651Committed and (not owner._s646Frame or owner._s646Frame.key~=group.source)) then return nil,'owner-seed-source-mismatch' end
  if not (group._s648Presented or group._s651Committed) and (not finite(group.splitTime) or pop.time-group.splitTime>12) then return nil,'first-handoff-too-old' end
  if not mixed then
   if #regions~=1 or #clouds~=1 then return nil,'mixed-or-incomplete-parent-queue' end
   r,c=regions[1],clouds[1]
  else
   -- Find the original descriptor, not a guessed ID or family-wide claim.
   for _,cc in ipairs(clouds)do if cc._s559Owner==owner then if c then return nil,'duplicate-parent-descriptor' end;c=cc end end
   for _,rr in ipairs(regions)do
    for _,cc in ipairs(rr.members or {})do if cc._s559Owner==owner then
     if r then return nil,'duplicate-parent-region' end;r=rr
    end end
   end
   if c and not r or r and not c then return nil,'incomplete-parent-queue' end
   -- Offscreen/culled parent may disappear from the draw queue, never from
   -- simulation. Only an already presented group can use its detached slot.
   if not c and not (group._s648Presented or group._s651Committed) then return nil,'unpresented-offscreen-group' end
  end
  if c and not (r and r._s640ScOwner and r.n==1 and not r.front and not r._detachedWispOnly and r.family==group.family and r.members and r.members[1]==c and c._s559Owner==owner) then return nil,'parent-descriptor-mismatch' end
 else
  if not (group._s648Presented or group._s651Committed) then return nil,'unpresented-retired-group' end
  if not mixed and (#regions~=0 or #clouds~=0) then return nil,'mixed-retired-queue' end
 end
 local lo,hi={math.huge,math.huge,math.huge},{-math.huge,-math.huge,-math.huge}
 local parts={};local seen={}
 for i,p in ipairs(packets)do
  if type(p.id)~='string' or seen[p.id] or not p.texture or not vec(p.center) or not vec(p.extent) or not vec(p.dims) or not finite(p.opacity) or p.opacity<0 or p.opacity>1 or (p.edgeLoss~=nil and (not finite(p.edgeLoss) or p.edgeLoss<0 or p.edgeLoss>1)) then return nil,'invalid-packet' end
  seen[p.id]=true
  local ok,typ=pcall(p.texture.getTextureType,p.texture);if not ok or typ~='volume' then return nil,'invalid-volume' end
  local x,z=world.toLocal(p.center[1],p.center[3]);local center={x,p.center[2],z}
  if not vec(center) then return nil,'invalid-world-transform' end
  for j=1,3 do if p.extent[j]<=0 or p.dims[j]<1 then return nil,'invalid-support' end;lo[j]=min(lo[j],center[j]-p.extent[j]);hi[j]=max(hi[j],center[j]+p.extent[j]) end
  local e,d=p.extent,p.dims
  parts[i]={texture=p.texture,center=center,extent=e,cell={2*e[1]/d[1],2*e[2]/d[3],2*e[3]/d[2]},weight=p.opacity,edgeLoss=p.edgeLoss or 0}
 end
 local center,extent={},{}
 for j=1,3 do center[j]=(lo[j]+hi[j])*.5;extent[j]=(hi[j]-lo[j])*.5 end
 local p={parts=parts,center=center,extent=extent,sigma=group.sourceSigma,group=group,state=state,owner=c,id=id,region=r,mixed=mixed==true,retired=owner==nil,otherRegions=#regions-(r and 1 or 0)}
 if group._s654 then
  local ok,why=V.require('CloudFragmentOptics654').prepare(p,cache,world)
  if not ok then return nil,why end
 end
 return p
end
function M.ensure(g,projection)
 if M.projection~=projection then M.release();M.projection=projection end
 if M.shader and M.mesh then return true end
 if M.compileError then return false end
 local ok,err=pcall(function()
  local source=assert(V.mod:read('assets/clouds/fragment_group_648.glsl'))
  M.shader=g.newShader(projection and projection.compile(source,'fragment') or source)
  M.mesh=g.newMesh({{-1,-1,0,0,1,1,1,1},{1,-1,1,0,1,1,1,1},{1,1,1,1,1,1,1,1},{-1,1,0,1,1,1,1,1}},'fan','static')
 end)
 if not ok then M.release();M.compileError=tostring(err);return false end
 return true
end
function M.submit(g,voxel,ctx,p,right,up,light,cin)
 if not (ctx and p and vec(right) and vec(up) and vec(voxel.eye) and Dual.valid(light)) then return false,'missing-render-prerequisite' end
 local rect=Carrier.rect(voxel.vp,p.center,p.extent,ctx.size)
 if rect==nil then return false,'invalid-projection' end
 -- A pending owner must never transfer through an empty offscreen submit.
 -- Committed groups remain in simulation even when the frustum excludes them.
 if p.group and ((p.group._s651Pending and p.group._s652Anchor) or p.transfer) then
  local m,c,e=voxel.vp,p.center,p.extent
  local wmax=m[13]*c[1]+m[14]*c[2]+m[15]*c[3]+m[16]+abs(m[13])*e[1]+abs(m[14])*e[2]+abs(m[15])*e[3]
  if rect==false or wmax<=.001 then
   return false,p.group._s651Committed and 'committed-offscreen' or 'pending-offscreen'
  end
 end
 -- A complete group outside the frustum is not material retirement. Submit
 -- its conservative carrier; actual ray/box tests reject empty rays.
 if rect==false then rect={-1,-1,1,1} end
 local projection=light._s666 and V.require('CloudProjectedLight666')
 if projection and not projection.ready(light) then projection=nil end
 if not M.ensure(g,projection) then
  if projection then
   projection.reject(M.compileError);M.release()
   return M.submit(g,voxel,ctx,p,right,up,light,cin)
  end
  return false,'compile-failed:'..tostring(M.compileError)
 end
 local sh=M.shader
 local optical=p.transfer and V.require('CloudFragmentOptics654')
 if optical then
  local smooth=Dual._S669BContinuousRaysTrial==true
  if M.smooth669~=smooth then
   if M.transferShader then pcall(M.transferShader.release,M.transferShader) end
   M.smooth669=smooth
   M.transferShader=nil;M.retry654=nil;M.error654=nil
  end
  if not M.transferShader then
   if M.retry654 and M.stats.attempts<M.retry654 then return false,'transfer-retry-backoff' end
   local function compileTransfer(continuous)
    local source=optical.compile(cin._residentStratiformVolumeShaderSource)
    if continuous then source=assert(Dual.continuous669(source,true),'S669B transfer phase anchor rejected') end
    return g.newShader(projection and projection.compile(source,'transfer') or source)
   end
   local ok,program=pcall(compileTransfer,smooth)
   if smooth and not ok then
    M.last669BFailure=tostring(program)
    ok,program=pcall(compileTransfer,false)
   end
   if not ok then
    if projection then
     projection.reject(program);M.release()
     return M.submit(g,voxel,ctx,p,right,up,light,cin)
    end
    M.error654=tostring(program);M.retry654=M.stats.attempts+32
    return false,'transfer-compile-failed:'..M.error654
   end
   M.transferShader=program;M.error654=nil;M.retry654=nil
  end
  sh=M.transferShader
 end
 local centers,extents,cells,weights,edges={},{},{},{},{}
 local ok,err=pcall(function()
  for i=1,M.MAX_PARTS do local c=p.parts[i] or p.parts[1];centers[i]=c.center;extents[i]=c.extent;cells[i]=c.cell;weights[i]=p.parts[i] and c.weight or 0;edges[i]=p.parts[i] and (c.edgeLoss or 0) or 0;sh:send('density'..(i-1),c.texture) end
  sh:send('centers',unpack(centers));sh:send('extents',unpack(extents));sh:send('cells',unpack(cells))
  if optical then optical.bind(sh,p) end
  sh:send('weights',weights);sh:send('edgeLosses',edges)
  sh:send('vp','row',voxel.vp);sh:send('eye',voxel.eye);sh:send('rightAxis',right);sh:send('upAxis',up);sh:send('drawRect',rect)
  local beams=projection and light._s666 or light
  if projection then projection.bind(sh,light) end
  sh:send('sunDir',light.sunDir);sh:send('moonDir',light.moonDir);sh:send('directRGB',beams.sunRGB);sh:send('moonRGB',beams.moonRGB);sh:send('diffuseRGB',light.diffuseRGB);sh:send('extinctionScale',p.sigma)
 end)
 if not ok and projection then
  projection.reject(err);M.release()
  return M.submit(g,voxel,ctx,p,right,up,light,cin)
 end
 if not ok then return false,'uniform-bind-failed:'..tostring(err) end
 local pushed,submitted=false,false
 ok,err=xpcall(function()
  g.push('all');pushed=true;g.setCanvas(ctx.colour);g.setDepthMode();g.setBlendMode('alpha','alphamultiply');g.setColor(1,1,1,1)
  sh:send('sceneDepth',ctx.depth);sh:send('depthSize',ctx.size);sh:send('clipZ',ctx.z);sh:send('clipW',ctx.w)
  g.setShader(sh);g.draw(M.mesh);submitted=true
 end,function(e)return tostring(e)end)
 local restored=true;if pushed then restored=pcall(g.pop) end
 local bound=g.getCanvas();local c=type(bound)=='table' and (bound[1] or bound.color);local d=type(bound)=='table' and (bound.depthstencil or bound.depth)
 if type(c)=='table' then c=c[1] end;if type(d)=='table' then d=d[1] end
 if c~=ctx.colour or d~=ctx.depth then restored=pcall(g.setCanvas,ctx.bound) and restored end
 -- A successful draw must be claimed even if cleanup reports an error;
 -- rendering the parent after that would double the material.
 if not restored then return submitted,'state-restore-failed' end
 if not ok then return submitted,tostring(err) end
 if optical then optical.submits=optical.submits+1;return true,'matched-fragment-volume-submitted' end
 return true,'fragment-volume-submitted'
end
-- The queue plan is transient. For a live parent, replace precisely its
-- existing slot. For a previously presented detached group, choose a depth
-- slot without changing the relative order of any original region. The
-- inter-owner alpha approximation remains the existing renderer's limitation.
function M.plan(pop,regions,clouds,world,eye)
 if not vec(eye) then return nil,'invalid-eye' end
 local p,why=M.qualify(pop,regions,clouds,world,true);if not p then return nil,why end
 if p.region then return {packet=p,region=p.region} end
 local function distance(x,y,z)return (x-eye[1])^2+(y-eye[2])^2+(z-eye[3])^2 end
 local d=distance(unpack(p.center));local at=#regions+1
 for i,r in ipairs(regions)do
  if finite(r.cx) and finite(r.cy) and finite(r.cz) and distance(r.cx,r.cy,r.cz)<d then at=i;break end
 end
 local marker={_s649FragmentOnly=true,key='fragment:'..p.id,n=0}
 return {packet=p,region=marker,insertAt=at}
end
-- S650: qualify independently before changing the ordinary queue. A missing,
-- incomplete or stale group cannot veto a second, fully ready group. Preserve
-- original order exactly, then insert detached groups by conservative centre
-- distance (inter-owner radiance ordering remains approximate).
function M.planMany(pop,regions,clouds,world,eye)
 if not vec(eye) then return nil,'invalid-eye' end
 local state=pop and pop._s646
 if not state then return nil,'no-staged-state' end
 if not next(state.groups) then return nil,'no-qualified-groups',{} end
 local ids={};for id in pairs(state.groups)do ids[#ids+1]=id end;table.sort(ids)
 local plans,detached,reasons={}, {}, {};local count=0
 local function dist(x,y,z)return (x-eye[1])^2+(y-eye[2])^2+(z-eye[3])^2 end
 for _,id in ipairs(ids)do
  local p,why=M.qualify(pop,regions,clouds,world,true,id)
  if p then
   if p.region and plans[p.region] then reasons[id]='duplicate-slot'
   elseif p.region then plans[p.region]=p;count=count+1
   else detached[#detached+1]={p=p,d=dist(unpack(p.center))};count=count+1 end
  else reasons[id]=why end
 end
 table.sort(detached,function(a,b)if a.d==b.d then return a.p.id<b.p.id end;return a.d>b.d end)
 for _,v in ipairs(detached)do
  local marker={_s649FragmentOnly=true,key='fragment:'..v.p.id,n=0,cx=v.p.center[1],cy=v.p.center[2],cz=v.p.center[3]}
  local at=#regions+1
  for i,r in ipairs(regions)do if finite(r.cx) and finite(r.cy) and finite(r.cz) and dist(r.cx,r.cy,r.cz)<v.d then at=i;break end end
  plans[marker]=v.p;table.insert(regions,at,marker)
 end
 if count==0 then return nil,'no-qualified-groups',reasons end
 return {byRegion=plans,count=count,reasons=reasons}
end
-- Empty ordinary queue: independent previously presented groups remain
-- drawable; no ordinary shader has to compile just to keep remnants alive.
function M.drawManyEmpty(cin,voxel,regions,clouds,pop,world,right,up)
 if #regions~=0 then return false end
 local plan,why=M.planMany(pop,regions,clouds,world,voxel.eye)
 M.lastPlanReason=why
 if not plan then return false end
 local drawn=0
 for _,r in ipairs(regions)do if M.drawPrepared(cin,voxel,plan.byRegion[r],right,up) then drawn=drawn+1 end end
 return drawn>0,drawn
end
function M.drawPrepared(cin,voxel,p,right,up)
 M.stats.attempts=M.stats.attempts+1;M.last=nil
 local g=love.graphics;local ctx=Depth.context(g,voxel);if not ctx then return reject('native-depth-unavailable') end
 local E=V.require('CelestialEngine');local light=Celestial.resolve(V.require('WeatherLightingState').peek(),E.state(),E.skyBands(5),p.group.family,p.center,'generated')
 if not light then return reject('celestial-packet-unavailable') end
 local ok,result=M.submit(g,voxel,ctx,p,right,up,light,cin)
 if not ok and result=='committed-offscreen' then
  M.stats.culled=(M.stats.culled or 0)+1;M.lastReason=result
  return false,result
 end
 if not ok and p.transfer and p.group._s651Committed then
  -- Keep a complete staged group visible if the specialized program fails.
  -- Never issue this fallback for a pending transfer or an acknowledged draw.
  M.stats.transferFallbacks=(M.stats.transferFallbacks or 0)+1
  M.lastTransferFailure=result;p.transfer=nil
  ok,result=M.submit(g,voxel,ctx,p,right,up,light,cin)
 end
 if not ok then return reject(result) end
 if p.owner then
  cin._S136CuVolumeOwners[p.owner]=true;cin._S137VolumetricOwners[p.owner]=true
  if cin._s418Presentation then cin._s418Presentation.owners[p.owner]=true;cin._s418Presentation.claims=cin._s418Presentation.claims+1 end
  M.stats.claims=M.stats.claims+1
 elseif p.retired then M.stats.retiredDraws=M.stats.retiredDraws+1 end
 if p.mixed then M.stats.mixedDraws=M.stats.mixedDraws+1 end
 if p.group._s651Pending then V.require('CloudFragment646').commit(p.state,p.group) end
 p.group._s648Presented=true;M.stats.draws=M.stats.draws+1;M.lastReason=result
 M.last={id=p.id,transfer=p.transfer,parts=#p.parts,parent=p.owner~=nil,retired=p.retired,mixed=p.mixed,otherRegions=p.otherRegions,sigma=p.sigma,depthSize=ctx.size,center=p.center,extent=p.extent}
 return true
end
function M.tryDraw(cin,voxel,regions,clouds,pop,world,right,up)
 local p,why=M.qualify(pop,regions,clouds,world);if not p then M.stats.attempts=M.stats.attempts+1;M.last=nil;return reject(why) end
 return M.drawPrepared(cin,voxel,p,right,up)
end
return M
