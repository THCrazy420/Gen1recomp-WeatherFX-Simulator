#!/usr/bin/env python3
"""Integrate opt-in S329 source bank and S330 optical retrieval without touching approved source."""
from pathlib import Path
p=Path(__file__).resolve().parents[1]/'lib/voxel_atmos/CinematicAtmos.lua'
s=p.read_text()
def swap(old,new,number=1):
 global s
 n=s.count(old)
 assert n==number,(old[:90],number,n)
 s=s.replace(old,new)
# Source bank trial flag remains OFF by default.
swap('CinematicAtmos._S326VisibleRootLoftTrial = false -- S326 source-rooted visible lobe bridge trial OFF',
'''CinematicAtmos._S326VisibleRootLoftTrial = false -- S326 source-rooted visible lobe bridge trial OFF
CinematicAtmos._S329RootedLobeDefinitionTrial = false -- S329 source-prescribed denser attached 3-D lobe shell, PRIVATE OFF
CinematicAtmos._S330SourceSkyTransportTrial = false -- S330 coherent source-sampled ambient & directional phase PRIVATE OFF''')
swap('        st._s326Requested=false\n        st._s326Active=false',
'''        st._s326Requested=false
        st._s326Active=false
        st._s329Requested=false
        st._s329Active=false''')
swap('''            st._s326Requested=s316Requested
              and CinematicAtmos._S326VisibleRootLoftTrial==true
            if st._s326Requested then''', '''            st._s326Requested=s316Requested
              and CinematicAtmos._S326VisibleRootLoftTrial==true
            st._s329Requested=st._s326Requested
              and CinematicAtmos._S329RootedLobeDefinitionTrial==true
            if st._s329Requested then
              if not st._s329RootedLobe then
                st._s329RootedLobe=V.require('SourceConditioningS329')
              end
              generator=st._s329RootedLobe
            elseif st._s326Requested then''')
swap('''              st._s326Active=st._s326Requested and s311Active
            end
            if st._s326Active''', '''              st._s329Active=st._s329Requested and s311Active
              st._s326Active=st._s326Requested and s311Active and not st._s329Active
            end
            if st._s329Active and st._s329LastLogged~=tostring(owner.field) then
              st._s329LastLogged=tostring(owner.field)
              print('[WX-S329-ROOT-DEFINITION] one owner source-rooted 3D lobes field='..tostring(owner.field)..' frames='..tostring(fA)..'/'..tostring(fB))
            end
            if st._s326Active''')
swap('''        st._s326WasActive=st._s326Active
        if st._s318WasActive''', '''        st._s326WasActive=st._s326Active
        if st._s329WasActive and not st._s329Active and st._s329RootedLobe
           and st._s329RootedLobe.releaseAll then
          st._s329RootedLobe.releaseAll()
        end
        st._s329WasActive=st._s329Active
        if st._s318WasActive''')
swap('''        if st._s326Active then s322Profile='s326'
        elseif s316Active''', '''        if st._s329Active then s322Profile='s329'
        elseif st._s326Active then s322Profile='s326'
        elseif s316Active''')
swap('''        if s322Requested then
          if not st._s322SourceLight then st._s322SourceLight=V.require('SourceLightingS322') end
          local lightFA''', '''        if s322Requested then
          if not st._s322SourceLight then st._s322SourceLight=V.require('SourceLightingS322') end
          -- S331: fail closed on source-profile transition; source and light
          -- never disagree even for one crossfade draw, and old textures release.
          if st._s322ResidentProfile and st._s322ResidentProfile~=s322Profile then
            st._s322SourceLight.releaseAll()
          end
          st._s322ResidentProfile=s322Profile
          local lightFA''')
swap('''          s324Bounds=st._s324OccupiedHull.get(s322Profile,owner.field,hullFA,hullFB)
''','''          if s322Profile=='s329' then
            if not st._s329SourceHull then st._s329SourceHull=V.require('S329SourceHull') end
            s324Bounds=st._s329SourceHull.get(s322Profile,owner.field,hullFA,hullFB)
          else
            s324Bounds=st._s324OccupiedHull.get(s322Profile,owner.field,hullFA,hullFB)
          end
''')
swap('''        V.safeCall(sh.send,sh,'frontS322LightValid',s322Active and 1 or 0)
''','''        V.safeCall(sh.send,sh,'frontS322LightValid',s322Active and 1 or 0)
        V.safeCall(sh.send,sh,'frontS330SourceSkyTransport',
          (s322Active and CinematicAtmos._S330SourceSkyTransportTrial==true) and 1 or 0)
''')
swap('''          st._s322LastProfile=nil
        end
        st._s322WasActive=s322Requested''', '''          st._s322LastProfile=nil
          st._s322ResidentProfile=nil
        end
        st._s322WasActive=s322Requested''')
swap('''(s310Active and (s316Active or st._s326Active) and CinematicAtmos._S317BasalRayPartitionTrial==true)''','''(s310Active and (s316Active or st._s326Active or st._s329Active)
            and CinematicAtmos._S317BasalRayPartitionTrial==true)''')
# shader uniform, source cache extension, phase and diffuse sky.
swap('''  uniform float frontS322LightValid;
''','''  uniform float frontS322LightValid;
  uniform float frontS330SourceSkyTransport;
''')
swap('''  float wxS322SourceSunColumn(vec3 wp, vec3 direction) {
''','''  vec2 wxS330SourceLightColumns(vec3 wp, vec3 direction) {
''')
swap('''      return 0.0;
    vec4 cols=mix(Texel(frontS322LightA,uv),Texel(frontS322LightB,uv),frontNativeCbMix);''','''      return vec2(0.0);
    vec4 cols=mix(Texel(frontS322LightA,uv),Texel(frontS322LightB,uv),frontNativeCbMix);''')
swap('''    return sourceColumn*heightSlant;
  }
  // S295 material support''', '''    // Source-derived sky aperture comes from the same four upward VDB
    // paths; no added texture, no additional render pass, no new owner.
    float skyColumn=max(0.0,dot(cols,vec4(0.25)));
    return vec2(sourceColumn*heightSlant,skyColumn);
  }
  float wxS322SourceSunColumn(vec3 wp, vec3 direction) {
    return wxS330SourceLightColumns(wp,direction).x;
  }
  // S295 material support''')
swap('''        float sunOpticalTau=0.0;
        float lightProbeNear=0.0;''','''        float sunOpticalTau=0.0;
        float ambientSourceColumn=0.0;
        float lightProbeNear=0.0;''')
swap('''            sunOpticalTau=min(9.0,0.47*wxS322SourceSunColumn(coreP,sunDir)*
              frontS106ExtinctionGain*frontS296NativeExtinctionCalibration);''','''            vec2 sourceLight=wxS330SourceLightColumns(coreP,sunDir);
            ambientSourceColumn=sourceLight.y;
            sunOpticalTau=min(9.0,0.47*sourceLight.x*
              frontS106ExtinctionGain*frontS296NativeExtinctionCalibration);''')
swap('''        float phase=0.75+0.25*max(0.0,dot(ray,sunDir));
        float sunlight=clamp(directStrength*sunTrans*phase,0.0,1.0);''','''        float phase=0.75+0.25*max(0.0,dot(ray,sunDir));
        if (frontS330SourceSkyTransport>0.5 && frontS322LightValid>0.5) {
          // S330: normalized bounded two-lobe Henyey-Greenstein: physically
          // directional droplet/ice scattering, rather than an ad-hoc
          // camera-facing diffuse brightness gain. Scattering stays bounded.
          float mu=clamp(dot(ray,sunDir),-0.98,0.98);
          float g1=0.46,g2=-0.23;
          float d1=max(0.06,1.0+g1*g1-2.0*g1*mu);
          float d2=max(0.06,1.0+g2*g2-2.0*g2*mu);
          float f=(1.0-g1*g1)*inversesqrt(d1)/d1;
          float b=(1.0-g2*g2)*inversesqrt(d2)/d2;
          phase=clamp(0.63+0.15*f+0.16*b,0.63,1.18);
        }
        float sunlight=clamp(directStrength*sunTrans*phase,0.0,1.0);''',1)
swap('''        coreColor*=0.53+0.46*sunlight;
        // S325:''','''        coreColor*=0.53+0.46*sunlight;
        // S330: source-space diffuse sky visibility follows actual cloud
        // interiors and overhangs, never scene gamma or camera altitude.
        // Opposite-direction VDB columns approximate sky access; heavy roots
        // are darker while exposed lobe edges retain coherent skylight.
        if (frontS330SourceSkyTransport>0.5 && frontS322LightValid>0.5) {
          float skyDepth=min(8.0,0.24*ambientSourceColumn*
            frontS106ExtinctionGain*frontS296NativeExtinctionCalibration);
          float skyOpen=exp(-skyDepth);
          vec3 ambient=cloudCool*(0.28+0.34*skyOpen);
          float direct=clamp(0.82*sunlight,0.0,0.82);
          coreColor=mix(ambient,cloudWarm*(0.58+0.42*sunlight),direct);
        }
        // S325:''')
p.write_text(s)
print('PASS source/shader opt-in integration S329-S331,',len(s),'bytes')
