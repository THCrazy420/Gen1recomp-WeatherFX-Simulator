-- Attach a same-shader, floating-point readback solely to native Sc QA.
-- Returning the untouched shader for every other family keeps the default
-- compiled GLSL and its uniform budget identical to S538.
local M={}
local function once(source, anchor, replacement)
  local a,b=source:find(anchor,1,true)
  assert(a and not source:find(anchor,b+1,true),'S539 source anchor missing or ambiguous: '..anchor)
  return source:sub(1,a-1)..replacement..source:sub(b+1)
end
function M.compile(source)
  if not source:find('#define WX_S16_SOURCE_VOLUME 1',1,true) or
     not source:find('const float volumeMode = 5.0;',1,true) then return source end
  source=once(source,[=[  varying vec3 vProxyWorld;]=],[=[  uniform float s539TraceMode;
  varying vec3 vProxyWorld;]=])
  source=once(source,[=[    return vp*vec4(p,1.0);]=],[=[    if (s539TraceMode==2.0) return vec4(vertex_position.xy,0.0,1.0);
    return vp*vec4(p,1.0);]=])
  source=once(source,[=[  uniform float s535PhysicalRayAuditMode;]=],[=[
  uniform vec3 s539FrozenRay;
  uniform vec3 s539TextureGrid;
  // Written by the actual view density call, before the shadow path can reuse it.
  bool s539Eye=false;
  int s539Col=0;
  vec4 s539Filter=vec4(0.0),s539Support=vec4(0.0),s539UVW=vec4(0.0);
  vec3 s539Index=vec3(-1.0);
  float s539Life=0.0;

  uniform float s535PhysicalRayAuditMode;]=])
  source=once(source,[=[      float genuine=mix(Texel(frontNativeCbA,vec3(sourceUv.x,sourceUv.z,sourceUv.y)).r,
                        Texel(frontNativeCbB,vec3(sourceUv.x,sourceUv.z,sourceUv.y)).r,frontNativeCbMix);]=],[=[      vec3 s539UV=sourceUv.xzy;
      float s539A=Texel(frontNativeCbA,s539UV).r;
      float s539B=Texel(frontNativeCbB,s539UV).r;
      float genuine=mix(s539A,s539B,frontNativeCbMix);
      if (s539Eye) {
        s539UVW=vec4(s539UV,1.0);
        s539Filter=vec4(s539A,s539B,frontNativeCbMix,genuine);
        s539Index=clamp(floor(s539UV*s539TextureGrid),vec3(0.0),s539TextureGrid-1.0);
        // Read the closest stored source voxel at its exact texel center.
        // The ordinary A/B filter values above still drive the actual density.
        if (s539Col==5) {
          vec3 point=(s539Index+0.5)/s539TextureGrid;
          s539Support.xy=vec2(Texel(frontNativeCbA,point).r,Texel(frontNativeCbB,point).r);
        }
      }]=])
  source=once(source,[=[      // Actual holes are carved from the SAME 3D source density after age 0.73.]=],[=[      if(s539Eye) s539Support.z=genuine;
      // Actual holes are carved from the SAME 3D source density after age 0.73.]=])
  source=once(source,[=[      // The shader samples the SAME bound source volume for all weather ages;]=],[=[      if(s539Eye) s539Support.w=genuine;
      // The shader samples the SAME bound source volume for all weather ages;]=])
  source=once(source,[=[      return sourceRho;]=],[=[      if(s539Eye) s539Life=sourceRho;
      return sourceRho;]=])
  source=once(source,[=[    vec3 ray=normalize(vProxyWorld-cameraPos);]=],[=[    vec3 ray=normalize(vProxyWorld-cameraPos);
    if (s539TraceMode==2.0) ray=s539FrozenRay;]=])
  source=once(source,[=[    // S89: world-owned deep convective core is sub-kilometre within a multi-]=],[=[    // Mode 1 verifies actual captured proxy coverage and intersection.
    if (s539TraceMode==1.0) return vec4(ray,539.0);
    // S89: world-owned deep convective core is sub-kilometre within a multi-]=])
  source=once(source,[=[    float s526FinalSourceSum=0.0; // S526 legacy post-envelope sum]=],[=[    bool s539Atlas=s539TraceMode==2.0;
    s539Col=int(floor(sc.x));
    int s539Row=int(floor(sc.y));
    vec4 s539Sample=vec4(0.0);
    float s539TauSum=0.0,s539RawColumn=0.0,s539RhoColumn=0.0;
    float s539PeakRaw=0.0,s539PeakRho=0.0;
    vec3 s539DirectSum=vec3(0.0),s539DiffuseSum=vec3(0.0),s539MultiSum=vec3(0.0);
    float s526FinalSourceSum=0.0; // S526 legacy post-envelope sum]=])
  source=once(source,[=[      float dA=densityAt(wpA,towerDA,s528StageA);]=],[=[      s539Eye=s539Atlas;
      if(s539Eye) {
        s539Filter=vec4(0.0,0.0,frontNativeCbMix,0.0);
        s539Support=vec4(0.0);
        s539UVW=vec4(0.0); s539Index=vec3(-1.0); s539Life=0.0;
      }
      float dA=densityAt(wpA,towerDA,s528StageA);]=])
  source=once(source,[=[      float dA=densityAt(wpA,towerDA,s528StageA);]=],[=[      float dA=densityAt(wpA,towerDA,s528StageA);
      s539Eye=false;]=])
  source=once(source,[=[      // Same jittered eye-ray sample used for actual Beer alpha and colour.]=],[=[      bool s539Record=s539Atlas && s539Row==i+1;
      if (s539Atlas) {
        s539RawColumn+=s539Filter.w*segDt;
        s539RhoColumn+=d*segDt;
        s539PeakRaw=max(s539PeakRaw,s539Filter.w);
        s539PeakRho=max(s539PeakRho,d);
      }
      if (s539Record) {
        if (s539Col==0) s539Sample=vec4(fi,tCenter,tA,jA);
        if (s539Col==1) s539Sample=vec4(wpA,segDt);
        if (s539Col==2) s539Sample=vec4(segLo,segHi,macroPotential,tA-tCenter);
        if (s539Col==3) s539Sample=s539UVW;
        if (s539Col==4) s539Sample=s539Filter;
        if (s539Col==5) s539Sample=s539Support;
        if (s539Col==6) s539Sample=vec4(s539Life,dA,d,d>0.004 ? 1.0 : 0.0);
        if (s539Col==7) s539Sample=vec4(0.0,0.0,0.0,s216Trans);
        if (s539Col==8) s539Sample=vec4(s216Trans,0.0,0.0,0.0);
        if (s539Col==14) s539Sample=vec4(s539Index,539.0);
      }
      // Same jittered eye-ray sample used for actual Beer alpha and colour.]=])
  source=once(source,[=[          lightColor=clamp(singleScatter+diffuseScatter+multipleScatter,
                           vec3(0.0),vec3(1.25));]=],[=[          lightColor=clamp(singleScatter+diffuseScatter+multipleScatter,
                           vec3(0.0),vec3(1.25));
          if (s539Atlas) {
            float weight=s216Trans*a;
            s539TauSum+=tau;
            s539DirectSum+=weight*singleScatter;
            s539DiffuseSum+=weight*diffuseScatter;
            s539MultiSum+=weight*multipleScatter;
            if (s539Record) {
              if(s539Col==7) s539Sample=vec4(sigma,tau,a,s216Trans);
              if(s539Col==8) s539Sample=vec4(s216Trans*(1.0-a),sunTau,sunT,phase);
              if(s539Col==9) s539Sample=vec4(singleScatter,0.0);
              if(s539Col==10) s539Sample=vec4(diffuseScatter,0.0);
              if(s539Col==11) s539Sample=vec4(multipleScatter,0.0);
              if(s539Col==12) s539Sample=vec4(lightColor,diffuseAccess);
              if(s539Col==13) s539Sample=vec4(su1,su2,su3,shadowStep);
            }
          }]=])
  source=once(source,[=[    if (opticalSum<=0.002 && towerOpticalSum<=0.002 && s105CoreAlpha<=0.002) discard;]=],[=[    bool s539Empty=opticalSum<=0.002 && towerOpticalSum<=0.002 && s105CoreAlpha<=0.002;
    if (s539Empty && !s539Atlas) discard;]=])
  source=once(source,[=[    if (accA<=0.002 && s105CoreAlpha<=0.002) discard;]=],[=[    s539Empty=s539Empty || (accA<=0.002 && s105CoreAlpha<=0.002);
    if (s539Empty && !s539Atlas) discard;]=])
  source=once(source,[=[    // S142A Sc only: gently recover sampled 3D top/bottom light contrast.]=],[=[    float s539Gain=1.0;
    vec3 s539PreSc=outC;
    // S142A Sc only: gently recover sampled 3D top/bottom light contrast.]=])
  source=once(source,[=[      outC*=scLightGain;]=],[=[      outC*=scLightGain;
      s539Gain=scLightGain;]=])
  source=once(source,[=[    // S535: same-eye-ray material audit is deliberately rendered opaque.]=],[=[    // Write raw IEEE float components to the private QA target. Production
    // blending, exposure, and displayed color use the original beauty return.
    if (s539Atlas) {
      if (s539Row>0) return s539Sample;
      if (s539Col==0) return vec4(ray,539.0);
      if (s539Col==1) return vec4(enter,exitT,pathLen,rayPhase);
      if (s539Col==2) return vec4(s236ExecutedViewSteps,marchSteps,nearWarp,volumeOpacity);
      if (s539Col==3) return vec4(s539TauSum,s216Trans,familyAlphaCap,s539Empty?0.0:accA);
      if (s539Col==4) return vec4(s216Radiance,s539Gain);
      if (s539Col==5) {
        vec3 rgb=s534NoDoubleWeatherToneTrial>0.5 ? outC : wxS241WeatherTone(outC,shadeH,frontVolume*nim);
        return s539Empty ? vec4(0.0) : vec4(rgb,accA)*color;
      }
      if (s539Col==6) return vec4(s539DirectSum,0.0);
      if (s539Col==7) return vec4(s539DiffuseSum,0.0);
      if (s539Col==8) return vec4(s539MultiSum,0.0);
      if (s539Col==9) return vec4(s539RawColumn,s539RhoColumn,s539PeakRaw,s539PeakRho);
      if (s539Col==10) return vec4(frontS96LightDir,directStrength);
      if (s539Col==11) return color;
      if (s539Col==12) return vec4(s533DirectRGB,s534NoDoubleWeatherToneTrial);
      if (s539Col==13) return vec4(s533DiffuseRGB,frontNativeCbMix);
      if (s539Col==14) return vec4(s539PreSc,0.0);
      return vec4(0.0);
    }
    // S535: same-eye-ray material audit is deliberately rendered opaque.]=])
  return source
end
return M
