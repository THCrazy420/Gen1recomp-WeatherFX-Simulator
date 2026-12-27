-- S543 optical experiment. This module is loaded only for its native Sc
-- program variant. The unmodified S542 renderer remains the default compiler input.
local M={}
local function replace(s,anchor,value)
  local a,b=s:find(anchor,1,true)
  assert(a and not s:find(anchor,b+1,true),'S543 shader anchor: '..anchor)
  return s:sub(1,a-1)..value..s:sub(b+1)
end
function M.compile(s)
  local a=assert(s:find([=[      // Same existing 3D ray marcher, world-space owner AABB and UV axes.]=],1,true))
  local _,b=s:find([=[      return sourceRho;]=],a,true)
  assert(b and not s:find([=[      return sourceRho;]=],b+1,true))
  local density=s:sub(a,b)
  s=s:sub(1,a-1)..'      return wxGeneratedOwnerDensity(q,true);'..s:sub(b+1)
  local densityFunction=[=[#ifdef WX_S16_SOURCE_VOLUME
  // The eye, solar shadow and private diffuse sky paths use the same packed
  // age pair, UV mapping, lifecycle envelope, boundary feather and erosion.
  float wxGeneratedOwnerDensity(vec3 q,bool wxAllowEyeCapture) {
]=]..density..[=[

  }
  vec3 wxS543SkyDirection(int slot) {
    if(slot==0) return vec3(0.9774158794,0.2113248654,0.0000000000);
    if(slot==1) return vec3(-0.4887079397,0.2113248654,0.8464669816);
    if(slot==2) return vec3(-0.4887079397,0.2113248654,-0.8464669816);
    if(slot==3) return vec3(0.3074050797,0.7886751346,0.5324412165);
    if(slot==4) return vec3(-0.6148101594,0.7886751346,0.0000000000);
    return vec3(0.3074050797,0.7886751346,-0.5324412165);
  }
  // Four midpoint samples through the resident volume's actual world box.
  // A point outside this owner's field adds no extinction. Other owners
  // are measured separately against the multi-volume offline reference.
  float wxS543SkyTransmission(vec3 wp,vec3 direction,float sigma) {
    vec3 face = mix(volumeCenter-volumeExtent,volumeCenter+volumeExtent,step(vec3(0.0),direction));
    vec3 distanceToFace = (face-wp)/max(abs(direction),vec3(0.000001))*sign(direction);
    float endT=max(0.0,min(distanceToFace.y,
      min(abs(direction.x)<1e-6 ? 1e20 : distanceToFace.x,
          abs(direction.z)<1e-6 ? 1e20 : distanceToFace.z)));
    float stepLength=endT*0.25;
    float column=0.0;
    int midpointCount=int(s543DirectionalSkyVisibility*4.0);
    for(int sampleIndex=0;sampleIndex<midpointCount;sampleIndex++) {
      vec3 location=wp+direction*((float(sampleIndex)+0.5)*stepLength);
      column+=wxGeneratedOwnerDensity((location-volumeCenter)/max(volumeExtent,vec3(0.001)),false);
    }
    return exp(-sigma*stepLength*column);
  }
#endif
]=]
  local original='  float wxS243OriginalDensityAt(vec3 wp, out float towerMaterialDensity) {'
  s=replace(s,original,densityFunction..original)
  s=replace(s,[=[  uniform float s533IncidentTransportTrial;]=],[=[  uniform float s533IncidentTransportTrial;
  uniform float s543DirectionalSkyVisibility;]=])
  s=replace(s,[=[          vec3 singleScatter=s533DirectRGB*sunT*phase;]=],[=[          // Equal-solid-angle hemispherical mean of an isotropic incident sky.
          // Two Gauss-Legendre zenith cosines and two staggered azimuth triplets.
          float legacyDiffuseAccess=diffuseAccess;
          vec3 skyLow=vec3(0.0),skyHigh=vec3(0.0);
          if (s543DirectionalSkyVisibility>0.5 && volumeMode>4.5 && volumeMode<5.5) {
            // One runtime-bounded loop keeps compilers from materializing a
            // separate copy of the generated density and lifecycle code per direction.
            int directionCount=int(s543DirectionalSkyVisibility*6.0);
            for(int i=0;i<directionCount;i++) {
              vec3 direction=wxS543SkyDirection(i);
              float transmission=wxS543SkyTransmission(wpA,direction,sigma);
              if(i<3) skyLow[i]=transmission;
              else skyHigh[i-3]=transmission;
            }
            diffuseAccess=(dot(skyLow,vec3(1.0))+dot(skyHigh,vec3(1.0)))/6.0;
          }
          vec3 singleScatter=s533DirectRGB*sunT*phase;]=])
  return s
end
function M.trace(s)
  s=replace(s,[=[if (s539Eye) {
        s539UVW]=],[=[if (wxAllowEyeCapture && s539Eye) {
        s539UVW]=])
  s=replace(s,[=[if(s539Eye) s539Support.z=genuine]=],[=[if(wxAllowEyeCapture && s539Eye) s539Support.z=genuine]=])
  s=replace(s,[=[if(s539Eye) s539Support.w=genuine]=],[=[if(wxAllowEyeCapture && s539Eye) s539Support.w=genuine]=])
  s=replace(s,[=[if(s539Eye) s539Life=sourceRho]=],[=[if(wxAllowEyeCapture && s539Eye) s539Life=sourceRho]=])
  s=replace(s,[=[              if(s539Col==13) s539Sample=vec4(su1,su2,su3,shadowStep);]=],[=[              if(s539Col==13) s539Sample=vec4(su1,su2,su3,shadowStep);
              if(s539Col==15) s539Sample=vec4(skyLow,legacyDiffuseAccess);
              if(s539Col==16) s539Sample=vec4(skyHigh,s543DirectionalSkyVisibility);]=])
  s=replace(s,[=[      if (s539Col==14) return vec4(s539PreSc,0.0);]=],[=[      if (s539Col==14) return vec4(s539PreSc,0.0);
      if (s539Col==16) return vec4(0.0,0.0,0.0,s543DirectionalSkyVisibility);]=])
  return s
end
return M
