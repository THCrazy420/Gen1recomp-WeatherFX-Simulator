-- S618: bounded compact shared-material renderer. Strict isolated-pair research.
-- This is not the final mixed-sky renderer, or a lifecycle takeover.
local V=...
local D=V.require('WetShieldDepth602')
local Carrier=V.require('AmbientRayCarrier607')
local C=V.require('CloudContact615')
local M={stats={attempts=0,draws=0,claims=0,rejects=0,reasons={}}}
local function finite(x)return type(x)=='number' and x==x and math.abs(x)<math.huge end
local function vec(x,n)
 if type(x)~='table' then return false end
 for i=1,n do if not finite(x[i]) then return false end end
 return true
end
local function reject(why)
 local s=M.stats;s.rejects=s.rejects+1;s.reasons[why]=(s.reasons[why] or 0)+1;M.lastReason=why
 return false,why
end
function M.release()
 M.projection=nil
 if M.shader then pcall(M.shader.release,M.shader) end
 if M.mesh then pcall(M.mesh.release,M.mesh) end
 M.shader=nil;M.mesh=nil;M.qualityTrial=nil;M.scatterTrial=nil;M.celestialTrial=nil;M.lastReason=nil;M.last=nil;M.compileFailed=nil;M.compileError=nil
end
-- Exact descriptor identities, seeds, frame coordinates, texture revision.
-- Require the complete isolated queue. Never suppress a different owner or
-- claim two owners when only one descriptor is present.
function M.qualify(pop,regions,clouds,height,world)
 local cache=pop and pop._s617GPU;local state=pop and pop._s615Contact
 local pending
 if cache and state and state.conservative and cache.state==state and #regions==2 and #clouds==2 then
  if clouds[1]==clouds[2] then return nil,'descriptor-mismatch' end
  local a,b=clouds[1]._s559Owner,clouds[2]._s559Owner
  if a and b and a.id and b.id and a.id~=b.id then
   if a.id>b.id then a,b=b,a end
   local key=a.id..'/'..b.id
   local wanted=state.pairs[key]
   if wanted and (key~=cache.key or (cache.demand and wanted.last~=cache.rev))
      and not wanted.deferred and wanted.seedA==a.seed and wanted.seedB==b.seed then pending=key end
  end
 end
 if not pending and not (cache and state and cache.state==state and cache.tex and cache.meta and cache.key and cache.rev) then return nil,'no-current-texture' end
 local p=state.pairs[pending or cache.key]
 if p and p.deferred then return nil,'transport-deferred' end
 if not (p and (pending or p.last==cache.rev) and p.height==height and state.packed and p.a~=p.b) then return nil,'stale-material' end
 if #regions~=2 or #clouds~=2 then return nil,'mixed-or-incomplete-queue' end
 local seen,owners,frames={},{},{}
 for _,r in ipairs(regions) do
  local c=r._S136CuOwner;local o=c and c._s559Owner
  if not (o and c and not r.front and not r._detachedWispOnly and r.mode==4 and r.n==1 and r.family=='cumulus' and not seen[o.id]) then return nil,'not-two-ordinary-cumulus' end
  local seed=o.id==p.a and p.seedA or o.id==p.b and p.seedB
  if not seed or o.seed~=seed then return nil,'owner-seed-mismatch' end
  local f=C.frame(pop,o,height)
  if not f then return nil,'owner-frame-mismatch' end
  local x,z=world.toWorld(r.cx,r.cz)
  if math.max(math.abs(x-f.center[1]),math.abs(z-f.center[2]),math.abs(r.cy-f.center[3]))>.01 then return nil,'owner-frame-mismatch' end
  -- Current source geometry must use the same world box as the contact solver.
  if math.max(math.abs(math.max(82,r.halfX)-f.extent[1]),math.abs(math.max(66,r.halfZ)-f.extent[2]),math.abs(r.halfY-f.extent[3]))>.01 then return nil,'owner-extent-mismatch' end
  -- A single summed density is not yet a valid replacement for a birth,
  -- erosion or radial visibility transition. Leave original path intact.
  local fade=c._s562PhysicalFade or c.fadeAlpha
  if not finite(fade) or fade<.98 then return nil,'owner-not-fully-visible' end
  seen[o.id]=true;owners[#owners+1]=c;frames[o.id]=f
 end
 for _,c in ipairs(clouds)do if c~=owners[1] and c~=owners[2] then return nil,'descriptor-mismatch' end end
 -- Only a complete, validated alternative queue may request a slot.
 -- Await its real texture and revision before ever claiming a descriptor.
 if pending then cache.requested=pending;return nil,'pending-residency' end
 local m=cache.meta
 -- Map the current and previous transport snapshots into a comoving world
 -- frame. Between simulation revisions use actual owner centroid displacement,
 -- not camera heading, visible region ordering, or elapsed draw time.
 local fa,fb=frames[p.a],frames[p.b]
 local mean={(fa.center[1]+fb.center[1])*.5,(fa.center[3]+fb.center[3])*.5,(fa.center[2]+fb.center[2])*.5}
 local function placed(meta,reference)
  if not(vec(meta.center,3) and vec(meta.extent,3)) then return nil end
  local c={meta.center[1],meta.center[2],meta.center[3]}
  if cache.continuity and reference then for d=1,3 do c[d]=c[d]+mean[d]-reference[d] end end
  c[1],c[3]=world.toLocal(c[1],c[3]);if not vec(c,3) then return nil end
  for d=1,3 do if meta.extent[d]<=0 then return nil end end
  return c
 end
 local c=placed(m,cache.mean);if not c then return nil,'invalid-bounds' end
 local pc,pe,pt,blend=c,m.extent,cache.tex,1
 if cache.continuity and cache.prev then
  local prev=cache.prev;pc=placed(prev.meta,prev.mean);if not pc then return nil,'invalid-previous-bounds' end
  pe,pt=prev.meta.extent,prev.tex
  blend=math.max(0,math.min(1,(pop.time-p.last)/C.INTERVAL))
  -- Smoothstep eases changes while preserving linear material mass.
  blend=blend*blend*(3-2*blend)
 end
 local center,extent={},{}
 for d=1,3 do
  local lo=math.min(c[d]-m.extent[d],pc[d]-pe[d]);local hi=math.max(c[d]+m.extent[d],pc[d]+pe[d])
  center[d]=(lo+hi)*.5;extent[d]=(hi-lo)*.5
 end
 -- Renew the lease only after both descriptors and their bounds pass.
 if cache.demand then cache.requested=cache.key end
 return {texture=cache.tex,center=center,extent=extent,currentCenter=c,currentExtent=m.extent,prevTexture=pt,prevDims=cache.prev and cache.prev.meta.dims,prevCenter=pc,prevExtent=pe,blend=blend,prevRevision=cache.prev and cache.prev.rev,owners=owners,pair=p,key=cache.key,revision=cache.rev,meta=m}
end
function M.ensure(g,qualityTrial,scatterTrial,celestialTrial,projection)
 qualityTrial=qualityTrial==true;scatterTrial=qualityTrial and scatterTrial==true;celestialTrial=celestialTrial==true
 if M.qualityTrial~=qualityTrial or M.scatterTrial~=scatterTrial or M.celestialTrial~=celestialTrial or M.projection~=projection then
  M.release();M.qualityTrial=qualityTrial;M.scatterTrial=scatterTrial;M.celestialTrial=celestialTrial;M.projection=projection
 end
 if M.shader and M.mesh then return true end
 if M.compileFailed then return false end
 local ok,err=pcall(function()
  local source=assert(V.mod:read(celestialTrial and 'assets/clouds/shared_contact_629.glsl' or (scatterTrial and 'assets/clouds/shared_contact_628.glsl' or (qualityTrial and 'assets/clouds/shared_contact_626.glsl' or 'assets/clouds/shared_contact_618.glsl'))))
  M.shader=g.newShader(projection and projection.compile(source,'contact') or source)
  M.mesh=g.newMesh({{-1,-1,0,0,1,1,1,1},{1,-1,1,0,1,1,1,1},{1,1,1,1,1,1,1,1},{-1,1,0,1,1,1,1,1}},'fan','static')
 end)
 if not ok then M.release();M.qualityTrial=qualityTrial;M.scatterTrial=scatterTrial;M.celestialTrial=celestialTrial;M.compileFailed=true;M.compileError=tostring(err);return false end
 return true
end
function M.submit(g,voxel,ctx,packet,right,up,light,dir,qualityTrial,scatterTrial,celestialTrial)
 if not (ctx and packet and vec(right,3) and vec(up,3) and vec(voxel.eye,3) and vec(dir,3) and light and vec(light.directRGB,3) and vec(light.diffuseRGB,3)) then return false,'missing-render-prerequisite' end
 local l=math.sqrt(dir[1]^2+dir[2]^2+dir[3]^2);if l<1e-6 then return false,'invalid-light-direction' end
 local rect,why=Carrier.rect(voxel.vp,packet.center,packet.extent,ctx.size)
 if rect==nil then return false,why end
 -- Submit a real geometry/ray transaction even if projected bounds are
 -- outside the viewport; the exact slab test then discards all empty rays.
 if rect==false then rect={-1,-1,1,1} end
 local projection=celestialTrial and light._s666 and V.require('CloudProjectedLight666') or nil
 if projection and not projection.ready(light) then projection=nil end
 if not M.ensure(g,qualityTrial,scatterTrial,celestialTrial,projection) then
  if projection then
   projection.reject(M.compileError);M.release()
   return M.submit(g,voxel,ctx,packet,right,up,light,dir,qualityTrial,scatterTrial,celestialTrial)
  end
  return false,'compact-shader-unavailable'
 end
 local sh=M.shader
 local ok,err=pcall(function()
  sh:send('vp','row',voxel.vp);sh:send('eye',voxel.eye);sh:send('rightAxis',right);sh:send('upAxis',up);sh:send('drawRect',rect)
  sh:send('sharedDensity',packet.texture);sh:send('boxCenter',packet.center);sh:send('boxExtent',packet.extent)
  sh:send('currentCenter',packet.currentCenter or packet.center);sh:send('currentExtent',packet.currentExtent or packet.extent)
  sh:send('previousDensity',packet.prevTexture or packet.texture);sh:send('prevCenter',packet.prevCenter or packet.center);sh:send('prevExtent',packet.prevExtent or packet.extent);sh:send('materialMix',packet.blend or 1)
  if celestialTrial then
   local beams=projection and light._s666 or light
   if projection then projection.bind(sh,light) end
   sh:send('sunDir',light.sunDir);sh:send('moonDir',light.moonDir);sh:send('directRGB',beams.sunRGB);sh:send('moonRGB',beams.moonRGB);sh:send('scatterOrder',scatterTrial and 0.65 or 0)
  else sh:send('sunDir',{dir[1]/l,dir[2]/l,dir[3]/l});sh:send('directRGB',light.directRGB) end
  sh:send('diffuseRGB',light.diffuseRGB)
  -- S533 ordinary cumulus world-unit coefficient, not an SI LWC conversion.
  sh:send('extinctionScale',.0175)
  if qualityTrial or celestialTrial then
   -- Metadata texture order X/Z/Y, shader world order X/Y/Z.
   local d=packet.meta.dims;local pd=packet.prevDims or d
   local e=packet.currentExtent or packet.extent;local pe=packet.prevExtent or packet.extent
   sh:send('currentCell',{2*e[1]/d[1],2*e[2]/d[3],2*e[3]/d[2]})
   sh:send('previousCell',{2*pe[1]/pd[1],2*pe[2]/pd[3],2*pe[3]/pd[2]})
  end
 end)
 if not ok then
  if projection then
   projection.reject(err);M.release()
   return M.submit(g,voxel,ctx,packet,right,up,light,dir,qualityTrial,scatterTrial,celestialTrial)
  end
  return false,'uniform-bind-failed:'..tostring(err)
 end
 -- Separate the currently attached depth before sampling it. Match the
 -- existing S602 native clip convention; restore state even on failure.
 local pushed,submitted=false,false
 ok,err=xpcall(function()
  g.push('all');pushed=true;g.setCanvas(ctx.colour);g.setDepthMode();g.setBlendMode('alpha','alphamultiply');g.setColor(1,1,1,1)
  sh:send('sceneDepth',ctx.depth);sh:send('depthSize',ctx.size);sh:send('clipZ',ctx.z);sh:send('clipW',ctx.w)
  g.setShader(sh);g.draw(M.mesh);submitted=true
 end,function(e)return tostring(e)end)
 if pushed then local restored=pcall(g.pop);if not restored then return submitted,'state-restore-failed' end end
 -- On LÖVE versions where push/pop does not restore the attachments, use
 -- the captured authoritative binding. After a submitted draw never fall
 -- back to two independent draws in the same frame.
 local bound=g.getCanvas();local current=type(bound)=='table' and (bound[1] or bound.color);local depth=type(bound)=='table' and (bound.depthstencil or bound.depth)
 if type(current)=='table' then current=current[1] end;if type(depth)=='table' then depth=depth[1] end
 if current~=ctx.colour or depth~=ctx.depth then
  local restored=pcall(g.setCanvas,ctx.bound);if not restored then return submitted,'attachment-restore-failed' end
 end
 if not ok then return submitted,err end
 return true,'shared-volume-submitted'
end
function M.tryDraw(cin,voxel,frame,regions,clouds,pop,world,height,right,up)
 M.stats.attempts=M.stats.attempts+1;M.last=nil
 local packet,why=M.qualify(pop,regions,clouds,height,world);if not packet then return reject(why) end
 local g=love.graphics;local ctx=D.context(g,voxel);if not ctx then return reject('native-depth-unavailable') end
 local x,y,z,_,_,_,mode=cin._cloudDirectionalLight(frame)
 local L=V.require('WeatherLightingState');local light=V.require('CloudIllumination533').resolve(L.peek(),mode)
 local trial=cin._S629CelestialCloudTrial==true
 if trial then
  local E=V.require('CelestialEngine');local cel=E.state()
  light=V.require('CloudCelestial629').resolve(L.peek(),cel,E.skyBands(5),'cumulus',packet.center)
  if light then x,y,z=unpack(light.direction) end
 end
 if not light then return reject('celestial-packet-unavailable') end
 local ok,why=M.submit(g,voxel,ctx,packet,right,up,light,{x,y,z},cin._S626ResolvedIncidentTrial==true,cin._S628IndirectScatterTrial==true,trial);if not ok then return reject(why) end
 -- Same two actual region descriptors, one shared GPU submission. Commit
 -- both claims together only after the real draw; primary cards cannot double it.
 for _,c in ipairs(packet.owners)do
  cin._S136CuVolumeOwners[c]=true;cin._S137VolumetricOwners[c]=true
  if cin._s418Presentation then cin._s418Presentation.owners[c]=true;cin._s418Presentation.claims=cin._s418Presentation.claims+1 end
 end
 M.stats.draws=M.stats.draws+1;M.stats.claims=M.stats.claims+2;M.lastReason=why
 M.last={key=packet.key,revision=packet.revision,center=packet.center,extent=packet.extent,light=light,depthSize=ctx.size,massA=packet.meta.massA,massB=packet.meta.massB,blend=packet.blend,prevRevision=packet.prevRevision,fine=packet.meta.fine,weights=packet.meta.weights}
 return true
end
return M
