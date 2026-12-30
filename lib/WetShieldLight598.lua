-- R04/R18: private ordinary wet material, scoped to the verified software
-- receiver. Single-scattering plus bounded zenith diffuse proxy, NOT full
-- multiple scattering or calibrated SI radiometry. Same scalar density
-- and world-unit extinction on both view and light rays. No palette repaint.
local M={}
local function replace(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s,mode,opt)
 if mode~=12 and mode~=13 then return nil end
 s=opt.compile(s,10)
 if not s then return nil end
 s=replace(s,'    float s594RawColumn=0.0;',[[    float s594RawColumn=0.0;
    float s598T=1.0,s598SunWeight=0.0,s598SkyWeight=0.0,s598Weight=0.0;
    vec3 s598Radiance=vec3(0.0);]])
 if not s then return nil end
 local marker='        if (s594Eligible) s594RawColumn += clippedShieldShare*shieldSegDt;'
 s=replace(s,marker,marker..[[
        if (s594Eligible && clippedShieldShare>0.000001) {
          // Exactly the original jittered view sample, or the actual clipped
          // midpoint used by the legacy boundary segment resample above.
          vec3 p598=shieldSegDt<segDt*.985 ? cameraPos+ray*shieldMidT : wpA;
          float sigma598=.032*max(0.0,volumeOpacity);
          vec3 light598=normalize(frontS96LightDir+vec3(.0000001));
          vec3 e598=max(volumeExtent,vec3(.001));
          vec3 q598=clamp((p598-volumeCenter)/e598,vec3(-1.0),vec3(1.0));
          vec3 v598=light598/e598;
          vec3 ex598=(vec3(1.0)-sign(v598)*q598)/max(abs(v598),vec3(1e-8));
          float sunSpan598=max(0.0,min(ex598.x,min(ex598.y,ex598.z)));
          if(light598.y>0.000001) sunSpan598=min(sunSpan598,max(0.0,(shieldLayerTop-p598.y)/light598.y));
          if(light598.y<-.000001) sunSpan598=min(sunSpan598,max(0.0,(shieldLayerBase-p598.y)/light598.y));
          float skySpan598=max(0.0,min(shieldLayerTop,volumeCenter.y+e598.y)-p598.y);
          // Three direct and two zenith midpoint taps; one loop/call site,
          // same scalar densityAt as view. The zenith ray is only a diffuse
          // sky approximation, not hemispheric or inter-cloud transport.
          float directColumn598=0.0,skyColumn598=0.0;
          for(int j598=0;j598<5;j598++) {
            bool solar598=j598<3;
            float seg598=solar598 ? sunSpan598/3.0 : skySpan598/2.0;
            float u598=(solar598 ? float(j598)+.5 : float(j598-3)+.5)*seg598;
            vec3 lp598=p598+(solar598 ? light598 : vec3(0.0,1.0,0.0))*u598;
            if(seg598>0.00001) {
              float t598=0.0;
              float rho598=max(0.0,densityAt(lp598,t598)-max(0.0,t598));
              if(solar598) directColumn598+=rho598*seg598;
              else skyColumn598+=rho598*seg598;
            }
          }
          float sunT598=exp(-min(80.0,sigma598*directColumn598));
          float skyT598=exp(-min(80.0,sigma598*skyColumn598));
          // Inherited S533 liquid phase approximation and diffuse-scatter
          // closure; no additional sky colour or arbitrary brightness ramp.
          float mu598=clamp(dot(ray,light598),-1.0,1.0);
          float g598=.38;
          float hg598=(1.0-g598*g598)/pow(max(.04,1.0+g598*g598-2.0*g598*mu598),1.5);
          float side598=(1.0-g598*g598)/pow(1.0+g598*g598,1.5);
          float phase598=clamp(.28+.72*hg598/max(side598,.01),.24,2.4);
          vec3 lightC598=s533DirectRGB*sunT598*phase598+s533DiffuseRGB*(skyT598+.18*(1.0-skyT598));
          float stepA598=1.0-exp(-min(80.0,sigma598*clippedShieldShare*shieldSegDt));
          float w598=s598T*stepA598;
          s598Radiance+=w598*lightC598;
          s598SunWeight+=w598*sunT598;s598SkyWeight+=w598*skyT598;s598Weight+=w598;
          s598T*=1.0-stepA598;
        }
]])
 if not s then return nil end
 local last='    return vec4(wxS241WeatherTone(outC,shadeH,frontVolume*nim),accA)*color;'
 if mode==13 then
  return replace(s,last,[[    if (s594Eligible) return vec4(clamp(1.0-s598T,0.0,.9),s598SunWeight/max(0.000001,s598Weight),s598SkyWeight/max(0.000001,s598Weight),1.0);
]]..last)
 end
 return replace(s,last,[[    if (s594Eligible && s598Weight>0.000001) {
      vec3 integrated598=s598Radiance/max(.000001,s598Weight);
      // Roll off exposed rims once after integration. A common linear
      // scale keeps the illuminant's hue when one channel exceeds white.
      // Unit slope at the knee, no lift to deep shadow or moonlight.
      float peak713=max(integrated598.r,max(integrated598.g,integrated598.b));
      if (peak713>.68) {
        float excess713=peak713-.68;
        integrated598*=(.68+.32*excess713/(.32+excess713))/peak713;
      }
#ifndef LOVE_GAMMA_CORRECT
      integrated598=linearToGammaPrecise(max(integrated598,vec3(0.0)));
#endif
      // Keep the same S597 view alpha (including its historical .9 cap),
      // avoid regrading the already physical incident RGB through S241.
      return vec4(integrated598,accA)*color;
    }
]]..last)
end
return M
