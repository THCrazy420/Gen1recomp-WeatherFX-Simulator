-- Generated-volume light transport only. S533 integrates linear radiance;
-- unlike the organized storm material, the original path skipped the display
-- transfer on non-gamma-correct hosts. S545 corrected the phase convention
-- only for its sculpted Sc bank. Use the same convention for every generated
-- genus, independently of source anatomy, without changing Beer alpha.
local V=...
local M={}
local function replace(s,a,b)
  local i,j=s:find(a,1,true)
  assert(i and not s:find(a,j+1,true),'S571 unexpected source anchor: '..a)
  return s:sub(1,i-1)..b..s:sub(j+1)
end
-- S671. Keep the optical surface attached to the same expanding and
-- shearing volume as the condensate. A contact grid samples the CPU
-- source directly, so suspend the fine interpolation while it can draw.
function M.detail671()
  if not (V and V.require) then return false end
  local gen=V.require('CloudVolumeGenerator414')
  if not gen or gen._S671BoundaryTrial~=true or gen._S668CloudAnatomyTrial~=true or gen._S658SeededCondensateTrial~=true then return false end
  local contact=V.require('AmbientPopulation559')
  return not (contact and contact._S615ContactTransportTrial)
end
local function detailSource(s,dynamic)
  -- DensityAt is used on the view ray and each solar, lunar and sky ray.
  -- Three coupled oblique bands avoid a repeated axis-aligned stamp.
  -- The birth phase and material age are shared by all four directions.
  local anchor='      float genuine=mix(Texel(frontNativeCbA,vec3(sourceUv.x,sourceUv.z,sourceUv.y)).r,'
  if not s:find(anchor,1,true) then return s end
  local endFetch='Texel(frontNativeCbB,vec3(sourceUv.x,sourceUv.z,sourceUv.y)).r,frontNativeCbMix);'
  if not s:find(endFetch,1,true) then return s end
  local start=s
  s=replace(s,anchor,[[      // S671 source-local boundary detail. Corrugate in the evolving
      // source frame, never in screen space. Nested oblique ridges keep
      // curvature on the upper surface and a quiet condensation base.
      // S673. Evaluate cloud-scale folds and subcell entrainment on the
      // same source as the ray probes. Each field follows the two ages.
      float mixing673=0.,amount673=0.;
      if (abs(volumeMode-4.0)<.25 || abs(volumeMode-6.0)<.25) {
        float deck673=abs(volumeMode-5.)<.25?1.:0.;
        float layer673=abs(volumeMode-4.)<.25?0.:1.;
        vec3 q672=(sourceUv-.5)*mix(vec3(9.56,5.46,8.81),vec3(10.7,3.7,9.6),layer673)
          +s417AmbientDissipation.z*vec3(.23,-.13,.42)
          +frontNativeCbMix*vec3(.066,-.114,.084);
        vec3 a672=q672+.54*q672.zxy-.27*q672.yzx;
        vec3 u672=abs(fract(.49*q672.yzx-.27*q672.zxy)*2.-1.);
        u672=u672*u672*(3.-2.*u672)-.5;
        vec3 v672=abs(fract(a672+.68*u672.yzx-.29*u672)*2.-1.);
        v672=v672*v672*(3.-2.*v672)-.5;
        vec3 w672=abs(fract(1.87*q672-1.27*q672.zxy+.59*v672.zxy+.69*u672)*2.-1.)-.5;
        vec3 f672=.40*v672+.25*w672+.50*u672+.20*v672.zxy;
        vec3 bd672=min(sourceUv,vec3(1.)-sourceUv);
        float edge672=smoothstep(.035,.137,min(bd672.x,min(bd672.y,bd672.z)));
        float cap672=smoothstep(.14,.53,sourceUv.y);
        amount673=edge672*(1.-.19*layer673-.18*deck673);
        sourceUv+=amount673*vec3(.052,.024+.070*cap672+.037*layer673,.050)*f672;
        mixing673=dot(u672,vec3(.49,-.46,.59))+dot(v672,vec3(.42,.46,-.33))
          +dot(w672,vec3(-.17,.28,.25));
      }
]]..anchor)
  s=replace(s,endFetch,endFetch..[[
      // Protect the saturated interior. On a dilute edge the local
      // entrained fraction varies more strongly. Zero stays zero.
      float mantle673=1.-clamp(genuine,0.,1.);
      float change673=1.45*mixing673+.55*(smoothstep(.03,.26,genuine)-.49);
      genuine*=1.+mantle673*clamp(amount673*change673,-.92,.94);
]])
  if dynamic then
    -- Only the culled, verified Cu/Ac thermal or resolved Sc variant is
    -- eligible. No new sampler and no change to the reflection receiver.
    local marker='uniform float frontRaySteps;'
    local selector='if (abs(volumeMode-4.0)<.25 || abs(volumeMode-6.0)<.25) {'
    local i,j=s:find(selector,1,true)
    if not i or s:find(selector,j+1,true) or not s:find(marker,1,true) then return start end
    s=s:sub(1,i-1)..'if (wxEdge688>0.5) {'..s:sub(j+1)
    s=replace(s,marker,marker..'\n  uniform float wxEdge688;')
  end
  return s
end
function M.liveEdge688(source)
  return detailSource(source,true)
end
-- Nonuniform midpoint segments cover the entire cloud along the beam.
-- Spend more samples close to the scattering point. Integrate extinction
-- in world units, including the segment between that point and the first tap.
local function incident671(s)
  local anchor='        if (s533IncidentTransportTrial>4.5 && s415AmbientGeneratedValid>0.5 &&'
  return replace(s,anchor,[[        if (s533IncidentTransportTrial>0.5 && s415AmbientGeneratedValid>0.5 && frontVolume<0.5 &&
            (abs(volumeMode-4.0)<.25 || abs(volumeMode-6.0)<.25)) {
          vec3 e671=max(volumeExtent,vec3(.001));
          vec3 x671=clamp((wp-volumeCenter)/e671,vec3(-1.0),vec3(1.0));
          vec3 v671=lightDir/e671;
          vec3 ex671=(vec3(1.0)-sign(v671)*x671)/max(abs(v671),vec3(1e-8));
          float len671=max(0.0,min(ex671.x,min(ex671.y,ex671.z)));
          float prev671=0.0;
          int n673=s236AllCloudRaySteps>=48.?7:(s236AllCloudRaySteps>=32.?5:4);
          for (int i671=1;i671<=7;i671++) {
            if(i671>n673) break;
            float hi671=float(i671)/float(n673);
            hi671=hi671*(.36+.64*hi671);
            float d671=densityAt(wp+lightDir*(.5*len671*(prev671+hi671)),tmp);
            sunTau+=max(0.0,d671)*sigma*(len671*(hi671-prev671));
            prev671=hi671;
          }
        } else ]]..anchor)
end
function M.compile(s,skip671)
  if not s:find('uniform float s533IncidentTransportTrial;',1,true) or
      not s:find('#define WX_S16_SOURCE_VOLUME 1',1,true) then return s end
  if not skip671 and M.detail671() then s=detailSource(s) end
  local phase='float mu=clamp(dot(-ray,lightDir),-1.0,1.0);\n          '
  local legacy=phase..'if(s533IncidentTransportTrial>1.5) mu=-mu;\n          float g=(volumeMode'
  if s:find(legacy,1,true) then
    s=replace(s,legacy,phase..'if(s533IncidentTransportTrial>1.5) mu=-mu;\n          float g=(volumeMode')
    -- The S545 program already flips for modes 2, 3, 4. No second flip.
  else
    s=replace(s,phase..'float g=(volumeMode',phase..'if(s533IncidentTransportTrial>2.5) mu=-mu;\n          float g=(volumeMode')
  end
  -- S588: mode 5 is the opt-in generated Ac light-transport experiment.
  -- Preserve the original branch for all other materials and mode 4.
  s=replace(s,[[        float su1=densityAt(wp+lightDir*shadowStep,tmp);
        float su2=densityAt(wp+lightDir*shadowStep*2.0,tmp);
        float su3=densityAt(wp+lightDir*shadowStep*3.0,tmp);
        float sunTau=sigma*shadowStep*(su1+su2+su3)*1.26;]],[[        float su1=0.0,su2=0.0,su3=0.0;
        float sunTau=0.0;
        if (s533IncidentTransportTrial>4.5 && s415AmbientGeneratedValid>0.5 &&
            frontVolume<0.5 && volumeMode>5.5 && volumeMode<6.5) {
          // Integrate within the actual world box toward the real Sun/Moon.
          // Nonuniform midpoint quadrature resolves the near field while
          // still covering the full remaining source. No brightness gain.
          vec3 e=max(volumeExtent,vec3(.001));
          vec3 q=(wp-volumeCenter)/e;
          vec3 v=lightDir/e;
          vec3 exitDist=(vec3(1.0)-sign(v)*q)/max(abs(v),vec3(1e-8));
          float span=max(0.0,min(exitDist.x,min(exitDist.y,exitDist.z)));
          su1=densityAt(wp+lightDir*(span*.06),tmp);
          su2=densityAt(wp+lightDir*(span*.22),tmp);
          su3=densityAt(wp+lightDir*(span*.47),tmp);
          float su4=densityAt(wp+lightDir*(span*.81),tmp);
          sunTau=sigma*span*(.12*su1+.20*su2+.30*su3+.38*su4);
        } else {
          su1=densityAt(wp+lightDir*shadowStep,tmp);
          su2=densityAt(wp+lightDir*shadowStep*2.0,tmp);
          su3=densityAt(wp+lightDir*shadowStep*3.0,tmp);
          sunTau=sigma*shadowStep*(su1+su2+su3)*1.26;
        }]])
  -- S589 QA: preserve raw forensic modes 1-3 exactly. Mode 4 displays
  -- final Beer alpha as a white coverage overlay, with its real blend weight.
  -- Mode 5 leaves beauty compositing intact but neutralizes directional
  -- phase for causal inspection only; never enable as a production setting.
  s=replace(s,'frontVolume<0.5 && s533OpticalProbe>0.5) {',
    'frontVolume<0.5 && s533OpticalProbe>0.5 && s533OpticalProbe<4.5) {')
  s=replace(s,'return vec4(clamp(s533DiffuseRGB,vec3(0.0),vec3(1.0)),1.0);',[[if (s533OpticalProbe<3.5)
        return vec4(clamp(s533DiffuseRGB,vec3(0.0),vec3(1.0)),1.0);
      return vec4(vec3(1.0),clamp(accA,0.0,1.0))*color;]])
  s=replace(s,'float phase=clamp(0.28+0.72*hg/max(side,0.01),0.24,2.4);',[[float phase=clamp(0.28+0.72*hg/max(side,0.01),0.24,2.4);
          if (s533OpticalProbe>4.5 && s533OpticalProbe<5.5) phase=1.0;]])
  if s:find('S671 source-local',1,true) then s=incident671(s) end
  return replace(s,'return vec4(outC,accA)*color;',[[{
#ifndef LOVE_GAMMA_CORRECT
      // One display transfer, after unpremultiplying the integrated radiance.
      // Mode 3 isolates phase; mode 4 adds the same transfer as S553 storms.
      if(s533IncidentTransportTrial>3.5)
        outC=linearToGammaPrecise(max(outC,vec3(0.0)));
#endif
      return vec4(outC,accA)*color;
    }]])
end
return M
