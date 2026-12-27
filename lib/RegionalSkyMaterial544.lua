-- S544 private diffuse illumination of a generated atmospheric Stratocumulus bank.
-- The cache stores upper-hemisphere directional transmittance in a world grid.
local M={}
local function replace(source,anchor,substitution)
  local first,last=source:find(anchor,1,true)
  assert(first and not source:find(anchor,last+1,true),'S544 shader anchor: '..anchor)
  return source:sub(1,first-1)..substitution..source:sub(last+1)
end
function M.compile(source)
  source=replace(source,'  uniform float s533IncidentTransportTrial;',[=[  uniform float s533IncidentTransportTrial;
  uniform float s544CacheBound;
  uniform VolumeImage s544SkyField;
  uniform vec3 s544Origin;
  uniform vec3 s544Spacing;
  uniform vec3 s544Dimensions;]=])
  return replace(source,'          vec3 singleScatter=s533DirectRGB*sunT*phase;',[=[          float s544OriginalAccess=diffuseAccess;
          vec3 s544Uv=vec3(0.0);
          float s544Used=0.0;
          if(s544CacheBound>0.5 && volumeMode>4.5 && volumeMode<5.5) {
            vec3 node=(wpA-s544Origin)/s544Spacing;
            if(all(greaterThanEqual(node,vec3(0.0))) &&
               all(lessThanEqual(node,s544Dimensions-vec3(1.0))) &&
               sigma>=0.0112699 && sigma<=0.0161001) {
              // Source slices are horizontal XZ planes. Sample centers, not texel edges.
              s544Uv=((node+vec3(0.5))/s544Dimensions).xzy;
              vec4 light=Texel(s544SkyField,s544Uv);
              float interval=clamp((sigma-0.01127)*(3.0/0.00483),0.0,3.0);
              diffuseAccess=interval<1.0 ? mix(light.r,light.g,interval) :
                 (interval<2.0 ? mix(light.g,light.b,interval-1.0) : mix(light.b,light.a,interval-2.0));
              s544Used=1.0;
            }
          }
          vec3 singleScatter=s533DirectRGB*sunT*phase;]=])
end
function M.trace(source)
  source=replace(source,'              if(s539Col==13) s539Sample=vec4(su1,su2,su3,shadowStep);',[=[              if(s539Col==13) s539Sample=vec4(su1,su2,su3,shadowStep);
              if(s539Col==15) s539Sample=vec4(s544Uv,s544OriginalAccess);
              if(s539Col==16) s539Sample=vec4(diffuseAccess,s544Used,sigma,s544CacheBound);]=])
  return replace(source,'      if (s539Col==14) return vec4(s539PreSc,0.0);',[=[      if (s539Col==14) return vec4(s539PreSc,0.0);
      if (s539Col==16) return vec4(0.0,0.0,0.0,s544CacheBound);]=])
end

-- Collect exact live R16F handles by world owner, before culling. A distinct
-- generation being built by S532 makes the whole field ineligible during handoff.
function M.collect(cin,gen,descriptors,frame,liveFronts,requireModule)
  if not gen or not gen.entries or not descriptors then return nil end
  local list,byName={},{}
  local binding=requireModule('CloudVolumeBinding415')
  for _,r in ipairs(descriptors) do
    if r.family=='stratocumulus' then
      local selected=binding.qualify(r,liveFronts)
      if selected then
        if byName[selected.key] and byName[selected.key]~=r then return nil end
        byName[selected.key]=r
      end
    end
  end
  -- A prewarm selection is a commitment to a physical source. Hold the old
  -- diffuse approximation if a selected tile is absent, staging or ambiguous.
  -- Unselected descriptors without resident volumes have no packed density.
  for _,selected in ipairs(cin._s439Selected or {}) do
    if selected.family=='stratocumulus' then
      local entry=gen.peek(selected.key,selected.family)
      if not byName[selected.key] or not entry or entry.state~='ready' or
          gen.entries[entry.key]~=entry or not entry.textureA or not entry.textureB then
        return nil
      end
    end
  end
  for _,entry in pairs(gen.entries) do
    if entry.family=='stratocumulus' and byName[entry.owner] then
      if entry.state~='ready' or not entry.recipe or not entry.recipe._s542Anchored or
          not entry.textureA or not entry.textureB or gen.peek(entry.owner,entry.family)~=entry then
        return nil
      end
      local owner={entry=entry,center={},extent={},mix=.18,envelope={1,0},shape={1,1,0,0},
        dissolve={0,0,0,0},feather=cin._S440GeneratedSourceBoundaryTrial==2 and 2 or 0}
      cin._S541Place(entry.recipe._s541Tile,frame,owner.center,owner.extent)
      if cin._S416AmbientLifecycleTrial==true then
        local region=byName[entry.owner]
        if not region then return nil end
        local controls=requireModule('CloudPopulationEvolution416').controls(region,entry.recipe)
        if controls and controls.sourceOwner==entry.recipe.key then
          owner.mix=controls.mix
          owner.envelope={controls.opacity,controls.erosion}
          if cin._S417AmbientMorphodynamicsTrial==true then
            local motion=requireModule('CloudMorphodynamics417').controls(entry.recipe,controls)
            if motion and motion.sourceOwner==entry.recipe.key then
              owner.shape=motion.shape
              owner.dissolve=motion.dissolve
            end
          end
        end
      end
      list[#list+1]=owner
    end
  end
  if #list==0 then return nil end
  table.sort(list,function(a,b) return a.entry.owner<b.entry.owner end)
  return list
end
function M.bind(send,sh,field,entry)
  if not field or not field.ownerEntries[entry] then return false end
  return send(sh,'s544SkyField',field.texture) and send(sh,'s544Origin',field.origin) and
    send(sh,'s544Spacing',field.spacing) and send(sh,'s544Dimensions',field.dims) and
    send(sh,'s544CacheBound',1) or false
end
return M
