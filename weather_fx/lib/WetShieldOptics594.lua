-- S594/S595: scoped derivative of the actual S593 ordinary wet shield ray.
-- Private software receiver only. No modification to the legacy full shader.
local M={}
local function replace(source,a,b)
 local i,j=source:find(a,1,true)
 if not i or source:find(a,j+1,true) then return nil end
 return source:sub(1,i-1)..b..source:sub(j+1)
end
function M.compile(source,mode)
 if type(source)~='string' or (mode~=7 and mode~=8 and mode~=9 and mode~=10 and mode~=11) then return nil end
 if source:find('s594RawColumn',1,true) then return nil end
 source=replace(source,'    float shieldOpticalDepth=0.0;',[[    float shieldOpticalDepth=0.0;
    float s594RawColumn=0.0;
    bool s594Eligible=frontVolume>0.5 && nim>0.5 &&
      frontConvective<=0.01 && frontS88Core.w<0.5;]])
 if not source then return nil end
 source=replace(source,'        shieldOpticalDepth += clippedShieldShare*shieldWeightedLengthNorm*2.42;',[[        shieldOpticalDepth += clippedShieldShare*shieldWeightedLengthNorm*2.42;
        if (s594Eligible) s594RawColumn += clippedShieldShare*shieldSegDt;]])
 if not source then return nil end
 local a='    if (opticalSum<=0.002 && towerOpticalSum<=0.002 && s105CoreAlpha<=0.002) discard;'
 if mode==8 then
  return replace(source,a,[[    // Actual sampled density path, legacy and alternative Beer alpha.
    if (s594Eligible) {
      float oldA=clamp(1.0-exp(-(shieldOpticalDepth+towerOpticalSum)*volumeOpacity*0.46),0.0,0.90);
      float worldDepth=s594RawColumn*2.42/max(1.0,densityScale);
      float newA=clamp(1.0-exp(-(worldDepth+towerOpticalSum)*volumeOpacity*0.46),0.0,0.90);
      return vec4(s594RawColumn,oldA,newA,1.0);
    }
]]..a)
 elseif mode==11 then
  return replace(source,a,[[    // S597 diagnostic: exactly the same sampled column, two transfer laws.
    if (s594Eligible) {
      float oldA=clamp(1.0-exp(-s594RawColumn*2.42/max(1.0,densityScale)*volumeOpacity*0.46),0.0,0.90);
      float materialA=clamp(1.0-exp(-s594RawColumn*0.032*max(0.0,volumeOpacity)),0.0,0.90);
      return vec4(s594RawColumn,oldA,materialA,1.0);
    }
]]..a)
 elseif mode==9 then
  return replace(source,a,[[    if (s594Eligible) return vec4(pathLen,max(0.0,shieldTraceHi-shieldTraceLo),shieldOpticalDepth,1.0);
]]..a)
 elseif mode==10 then
  -- S597: reuse S580's common game-unit condensate extinction convention
  -- while retaining the existing material/visibility/lifecycle envelope.
  -- This is an experimental calibration, not SI or a measured LWC value.
  -- No density geometry, sampling, noise wavelength or brightness changes.
  return replace(source,a,[[    if (s594Eligible) shieldOpticalDepth=s594RawColumn*0.032/0.46;
    if (opticalSum<=0.002 && towerOpticalSum<=0.002 && s105CoreAlpha<=0.002 &&
        !(s594Eligible && shieldOpticalDepth>0.002)) discard;]])
 else
  return replace(source,a,[[    // Same density, same short-path coefficient, no entry-distance taper.
    if (s594Eligible) shieldOpticalDepth=s594RawColumn*2.42/max(1.0,densityScale);
    if (opticalSum<=0.002 && towerOpticalSum<=0.002 && s105CoreAlpha<=0.002 &&
        !(s594Eligible && shieldOpticalDepth>0.002)) discard;]])
 end
end
return M
