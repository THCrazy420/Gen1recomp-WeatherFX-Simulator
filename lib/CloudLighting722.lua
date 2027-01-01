-- Verified, generated, normal-transport layers only. A previously linked
-- dual-light shader can render its simpler variants without compiling a
-- second copy of the same density field during a live settings change.
local V=...
local M={}
local function swap(s,old,new)
  local a,b=s:find(old,1,true)
  assert(a and not s:find(old,b+1,true),'unexpected generated lighting layout: '..old)
  return s:sub(1,a-1)..new..s:sub(b+1)
end

-- Capture the original single-source transfer from the verified receiver.
-- It reads the current spectral uniforms, including the night source.
function M.single(s)
  local a=s:find('          float mu=clamp(dot(-ray,lightDir),-1.0,1.0);\n          if(s533IncidentTransportTrial>',1,true)
  local b=a and s:find('        }\n        s216Radiance+=s216Trans*a*lightColor;',a,true)
  if b and b-a<1800 then return s:sub(a,b-1) end
end

local declarations=[[
uniform vec3 s533DirectRGB;
uniform int wxBodies722;
uniform int wxTaps722;
uniform bool wxSmooth722;
uniform bool wxResolved722;
uniform bool wxStride722;
]]
function M.compile(s,solo,resolved,remnant)
  -- If jitter was selected at startup, S534 has already pruned the
  -- zero probe. Restore the guarded range budget on this copy only.
  if s:find('float jA=fract(rayPhase+fi*0.61803398875)-0.5;',1,true) then
    s=assert(V.require('CloudDualCelestial632').continuous669(s,false))
    if not s:find('s533OpticalProbe',1,true) then
      local mark='uniform float frontRaySteps;'
      s=swap(s,mark,mark..'\n  const float s533OpticalProbe = 0.0;')
    end
    s=V.require('CloudRange687').compile(s,true)
  end
  assert(solo and s:find('const float s533OpticalProbe = 0.0;',1,true) and
    not s:find('uniform vec3 s533DirectRGB;',1,true) and
    not s:find('wxPass695',1,true) and not s:find('tau696',1,true))
  -- Share a compiled program across the 48-step threshold. Keep the
  -- original midpoint and reuse rules when the adaptive option is active.
  -- Without reuse every beam starts at wp, including the single beam.
  s=assert(V.require('CloudLightStride696').compile(s))
  s=swap(s,'if(fi>=end696 || fi!=previous696+1.0) {',
    'if(!wxStride722 || fi>=end696 || fi!=previous696+1.0) {\n          vec3 sample696=wp;\n          if(wxStride722) {')
  s=swap(s,'vec3 sample696=wp+ray*offset696;', 'sample696=wp+ray*offset696;\n          }')
  local entry='uniform vec3 s632SunDir;'
  s=swap(s,entry,declarations..entry)
  -- Smooth dual uses midpoint sampling and the 90% range floor. Jittered
  -- dual uses full steps. Single-source transport uses its own 31.25% floor.
  s=swap(s,'if(wxRange687>0.5 &&','if((wxSmooth722 || wxBodies722==1) && wxRange687>0.5 &&')
  s=swap(s,'marchSteps*0.90','marchSteps*(wxBodies722==1?.3125:.90)')
  s=swap(s,'float jA=0.0;', 'float jA=wxSmooth722?0.0:fract(rayPhase+fi*0.61803398875)-0.5;')
  -- Dynamic bounds keep the driver from inlining the entire water field
  -- for each of the nine probes. Only the count of active lights varies.
  s=swap(s,'body632<3;','body632<wxBodies722;')
  s=swap(s,'if(max(rgb632.r,max(rgb632.g,rgb632.b))<=0.0) continue;', [[if(wxBodies722==1) dir632=lightDir;
          else if(max(rgb632.r,max(rgb632.g,rgb632.b))<=0.0) continue;]])
  if resolved then
    s=swap(s,'float step642=span642/taps692;',[[if(!wxResolved722) taps692=3.;
          float step642=wxResolved722?span642/taps692:shadowStep;]])
    s=swap(s,'tap632<12;','tap632<wxTaps722;')
    s=swap(s,'float(tap632)+.5*width692','float(tap632)+(wxResolved722?.5*width692:1.)')
    s=swap(s,'sigma*step642*width692;', 'sigma*step642*(wxResolved722?width692:1.26);')
  else
    s=swap(s,'tap632<=3;', 'tap632<=wxTaps722;')
  end
  s=swap(s,'float sunTau=tau632.x;',
    'float sunTau=wxBodies722==1?sigma*shadowStep*(su1+su2+su3)*1.26:tau632.x;')
  local marker='float g632=(volumeMode>2.5'
  s=swap(s,marker,'if(wxBodies722==1){\n'..solo..'          } else {\n          '..marker)
  local finish='lightColor=clamp(direct632+diffuse632,vec3(0.0),vec3(1.25));'
  s=swap(s,finish,finish..'\n          }')
  -- The resident uniform already selects original erosion (w=1),
  -- remnant evaporation (w=2) or the plain field (w=0). Preserve all
  -- three so a settings change can keep the same linked density shader.
  if remnant then
    assert(s:find('if (s417AmbientDissipation.w>1.5) {',1,true) and
           s:find('} else if (s417AmbientDissipation.w>0.5) {',1,true) and
           s:find('} else if (s417AmbientDissipation.x>0.0001) {',1,true))
  end
  return s
end

function M.bind(v,solo,resolved,smooth,stride)
  local state=solo and 0 or (resolved and 3 or 1)+(smooth and 1 or 0)+(stride and 4 or 0)
  if v.state722==state then return end
  local sh=v.shader
  v.state722=nil
  sh:send('wxBodies722',solo and 1 or 3)
  sh:send('wxTaps722',resolved and 12 or 3)
  sh:send('wxSmooth722',not solo and not not smooth)
  sh:send('wxStride722',not solo and not not stride)
  if v.sc642 then sh:send('wxResolved722',not not resolved) end
  v.state722=state
end
return M
