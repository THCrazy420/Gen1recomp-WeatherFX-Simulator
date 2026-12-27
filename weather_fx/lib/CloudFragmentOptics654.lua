-- S654: ordinary Sc only. Build one small specialization from the actual
-- S417/S644 source, S632/S642 transport and the S648 group texture contract.
-- No shader, texture, camera or light packet belongs to a simulation record.
local V=...
local M={SECONDS=V.require('CloudFragmentMaterial647').BRIDGE_SECONDS,receipts=0,submits=0}
local min,max,abs=math.min,math.max,math.abs
local function finite(n)return type(n)=='number' and n==n and abs(n)<math.huge end
-- S142 uses the active light, which can differ from either S632 beam.
-- Copy only the two scalars needed during the short optical transition.
-- The source vector belongs to the renderer and is reused on the next draw.
local function contrast691(strength,dir)
 if not finite(strength) or strength<=0 or type(dir)~='table' then return 0,1 end
 local x,y,z=dir[1],dir[2],dir[3]
 if not finite(x) or not finite(y) or not finite(z) then return 0,1 end
 x,y,z=x+.00001,y+.00001,z+.00001
 local length=math.sqrt(x*x+y*y+z*z)
 if not finite(length) or length<=0 then return 0,1 end
 return min(1,strength),max(.24,y/length)
end

local independent={'s509ScOccupiedBaseTrial','s246FamilySourceEnabled','s247FamilyReliefEnabled',
    's249UnderfaceEnabled','s243FamilyFinishMode','s484SourceIntervalValid','s463CiColumnOpticsTrial',
    's535PhysicalRayAuditMode','s236ViewStepTraceMode','s533OpticalProbe'}
local function val(u,k)return u[k] and u[k][1] end
-- Called only at the end of an actual resident submission. A culled proxy,
-- rejected variant or fallback without all four transforms cannot qualify.
function M.ack(frame,entry,rec)
 if not frame or not frame.receipt or not entry or entry.key~=frame.key or entry.owner~=frame.owner then return false end
 frame.optics=nil
 local u=rec.uniforms
 local e,r=val(u,'s416AmbientLifecycleEnvelope'),frame.receipt
 local d,s=val(u,'s417AmbientDissipation'),val(u,'s417AmbientLifecycleShape')
 if val(u,'volumeMode')~=5 or val(u,'frontVolume')~=0 or val(u,'s415AmbientGeneratedValid')~=1 or
    val(u,'s533IncidentTransportTrial')~=4 or not e or not finite(e[1]) or e[1]<=0 or e[2]~=0 or not d or not s or
    d[4]~=2 or d[1]~=r.erosion or d[2]~=r.rough or d[3]~=r.phase or
    val(u,'frontNativeCbMix')~=r.mix or val(u,'frontNativeCbA')~=entry.textureA or
    val(u,'frontNativeCbB')~=entry.textureB or not entry.textureA or not entry.textureB or
    val(u,'s534NoDoubleWeatherToneTrial')~=1 or val(u,'s228AllCloudSunShading')~=1 or
    val(u,'s440GeneratedBoundaryFeather')~=(frame.feather and 1 or 0) then return false end
 for i=1,4 do if s[i]~=r.shape[i] then return false end end
 -- These independent material experiments are not represented by S646.
 for _,k in ipairs(independent)do
  if (val(u,k) or 0)~=0 then return false end
 end
 local tau,ref=val(u,'s463CiSourceTargetTau'),val(u,'s463CiWorldColumnReference')
 local phase=val(u,'volumePhase')
 if not finite(tau) or tau<=0 or not finite(ref) or ref<=0 or not finite(phase) then return false end
 local steps=val(u,'s236AllCloudRaySteps') or 0
 if steps==0 then steps=val(u,'s228AllCloudRay24')==1 and 24 or 12 end
 local scale=e[1]/max(.00001,1-r.erosion)
 if not finite(scale) or scale<=0 or scale>1.001 or not finite(steps) or steps<12 or steps>128 or steps%1~=0 then return false end
 frame.optics={scale=scale,sigma=tau/max(.001,ref),rayPhase=phase,steps=steps,exact=val(u,'s482ExactWorldRaySlabTrial')==1}
 frame.optics.strength691,frame.optics.vertical691=contrast691(val(u,'directStrength'),val(u,'frontS96LightDir'))
 M.receipts=M.receipts+1
 return true
end

-- The packed pair is immutable, shared on the CPU until the short transfer
-- ends. Crops own the ledger. The original pair is a reconstruction basis,
-- never a second condensate reservoir or a second color draw.
function M.capture(g,f,a,b,d,center)
 g._s654={a=a,b=b,dims={d[1],d[2],d[3]},center=center,extent=f.extent,feather=f.feather}
 M.refresh(g,f)
end
function M.refresh(g,f)
 local t,o,r=g._s654,f.optics,f.receipt
 t.scale,t.steps,t.rayPhase,t.exact=o.scale,o.steps,o.rayPhase,o.exact
 t.strength691,t.vertical691=o.strength691,o.vertical691
 t.shape,t.phase,t.rough,t.erosion,t.mix=r.shape,r.phase,r.rough,r.erosion,r.mix
 g.sourceSigma=o.sigma
end
function M.prepare(p,cache,world)
 local g=p.group
 local t=g._s654
 local x,z=world.toLocal(t.center[1],t.center[3])
 if not finite(x) or not finite(z) then return false,'invalid-source-chart' end
 local f=min(1,max(0,g.age/M.SECONDS))
 p.transfer=f*f*(3-2*f)
 p.original={x,t.center[2],z}
 if p.transfer<1 then
  p.a,p.b=cache:bridge(p.state,p.id)
  if not (p.a and p.b) then return false,'incomplete-transfer-pair' end
 end
 -- Keep registration and quadrature independent of the number of crops.
 -- At t=0 only the original box contributes. Grow the integration bounds
 -- only if advected child support begins leaving that box.
 for j=1,3 do
  local l,h=p.original[j]-t.extent[j],p.original[j]+t.extent[j]
  local a,b=p.center[j]-p.extent[j],p.center[j]+p.extent[j]
  -- Guard texels may extend one cell past the source. Introduce that
  -- padding gradually, preserving the parent grid exactly at age zero.
  if f>0 and (a<l or b>h) then
   l,h=l+p.transfer*min(0,a-l),h+p.transfer*max(0,b-h)
   p.center[j],p.extent[j]=(l+h)*.5,(h-l)*.5
  else
   p.center[j],p.extent[j]=p.original[j],t.extent[j]
  end
 end
 return true
end

local function section(s,first,last)
 local i=assert(s:find(first,1,true),first)
 local j=assert(s:find(last,i+#first,true),last)
 return s:sub(i,j-1)
end
function M.compile(source)
 -- Anchor failures reject only this candidate. Never silently construct
 -- a different density or celestial approximation after a parent edit.
 local common=assert(V.mod:read('assets/clouds/fragment_group_648.glsl'))
 common=common:sub(1,assert(common:find('float phaseFor(',1,true))-1)
 local noise=section(source,'  float wxHash21(vec2 p)', '  // S229: 3 orthogonal')
 local material=section(source,'      // Same existing 3D ray marcher','      // This fixed 3D R16F sampler')
 material=assert(V.require('CloudDecay608').compile(material))
 material=assert(V.require('CloudRemnant644').compile(material))
 local s=assert(V.require('CloudRadiance571').compile('#define WX_S16_SOURCE_VOLUME 1\n'..source))
 s=assert(V.require('CloudDualCelestial632').compile(s,'ambient',0))
 s=assert(V.require('ScIncident642').compile(s))
 local tau=section(s,'        vec3 tau632=vec3(0.0);','        float sunTau=tau632.x;')
 local light=section(s,'          // S632: sum distinct attenuated','        }\n        s216Radiance+=')
 local body=assert(V.mod:read('assets/clouds/fragment_transfer_654.glsl'))
 local parts={NOISE=noise,MATERIAL=material,TAU=tau,LIGHT=light}
 body=body:gsub('@([A-Z]+)@',function(k)return assert(parts[k])end)
 return common..body
end
local contrastInput691={0,1}
function M.bind(sh,p)
 local t=p.group._s654
 sh:send('volumeCenter',p.center);sh:send('volumeExtent',p.extent)
 sh:send('originalCenter',p.original);sh:send('originalExtent',t.extent)
 sh:send('frontNativeCbA',p.a or p.parts[1].texture);sh:send('frontNativeCbB',p.b or p.parts[1].texture)
 sh:send('frontNativeCbMix',t.mix);sh:send('s417AmbientLifecycleShape',t.shape)
 sh:send('s417AmbientDissipation',{t.erosion,t.rough,t.phase,2})
 sh:send('s416AmbientLifecycleEnvelope',{t.scale*max(.00001,1-t.erosion),0})
 sh:send('s440GeneratedBoundaryFeather',t.feather and 1 or 0)
 -- A midpoint transfer can eliminate the phase uniform. Keep the receipt
 -- and saved phase for the legacy variant and any live fallback.
 if sh:hasUniform('volumePhase') then sh:send('volumePhase',t.rayPhase) end
 sh:send('marchSteps',t.steps)
 sh:send('exactSlab',t.exact);sh:send('childScale',t.scale);sh:send('transfer',p.transfer)
 -- A restored S656 group has no transient light receipt. Always clear the
 -- previous group's gain in that case, at full transfer, or in darkness.
 if sh:hasUniform('parentContrast691') then
  local a,b=t.strength691,t.vertical691
  if p.transfer>=1 or not finite(a) or not finite(b) or a<=0 or b<.24 or b>1 then a,b=0,1 end
  contrastInput691[1],contrastInput691[2]=min(1,a),b
  sh:send('parentContrast691',contrastInput691)
 end
end
return M
