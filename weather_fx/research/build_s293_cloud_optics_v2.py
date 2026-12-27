from pathlib import Path
import shutil, subprocess, json, hashlib
root=Path('/mnt/data/weatherfx_work')
src=root/'s292_private/weather_fx'; dst=root/'s293_private/weather_fx'
assert src.is_dir() and not dst.exists()
dst.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(src),str(dst)],check=True)
p=dst/'lib/voxel_atmos/CinematicAtmos.lua'
s=p.read_text()
def one(a,b):
 global s
 n=s.count(a)
 if n!=1: raise Exception(f'unexpected occurrences={n} for {a[:120]!r}')
 s=s.replace(a,b,1)
one('''  uniform float frontS292SourceOwnedMaterialTrial; // 3D local medium/material ownership, PRIVATE''','''  uniform float frontS292SourceOwnedMaterialTrial; // 3D local medium/material ownership, PRIVATE
  uniform float frontS293CloudOpticsV2Trial; // S293: ONE physical 3D wet-root+VDB transport, PRIVATE''')
one('''      // S292: the old wide procedural rain shield and the new authored Cb''','''      // S293 CloudMaterialV2: replace the non-3D legacy Ns sheet in the
      // *entire same-owner ray*, not only where the Cb currently has a hit.
      // The parent StormCell's actual world-space rooted condensate owns wet
      // cloud below/downshear of its VDB Cb. This prevents an unrelated
      // screen-wide layer in front from erasing connected VDB anatomy.
      // Extinction is integrated over the true physical intersected interval;
      // there is NO post colour/alpha gain or camera-attached material.
      // The source/travel-root remain separate *media* until local overlap,
      // where both liquid descriptions represent the same droplets.
      if (frontS293CloudOpticsV2Trial>0.5) {
        nsTau=0.0;nsRho=0.0;
        if (nsHi>nsLo+0.0001) {
          vec3 wetP=cameraPos+ray*(0.5*(nsLo+nsHi));
          nsRho=max(0.0,wxS150CloudLiquid(wetP));
          float sourceAtWet=wxS122NativeRho(wetP);
          // One physically owned condensate, no summation of doubled water.
          nsRho*=1.0-smoothstep(0.055,0.22,sourceAtWet);
          nsTau=min(10.0,nsRho*(nsHi-nsLo)/meanFreePath*
                      frontS106ExtinctionGain*0.70);
          nsSampleY=clamp((wetP.y-frontLowBase)/lowSpan,0.0,1.0);
        }
      }
      // S292: the old wide procedural rain shield and the new authored Cb''')
# old Ns is sampled first; new optical material applies after Ns and Cb - audit still needs honest optical accounting.
one('''      float actualCombinedTau=nsTau+coreTau;''','''      // S293 readouts reflect ACTUAL physically combined media, not the
      // replaced legacy shield's precomputed integral.
      if (frontS293CloudOpticsV2Trial>0.5 && e1Enabled) {
        nsRawTauSum=max(0.0,nsRawTauSum-nsRawTauSum)+nsTau;
        coreRawTauSum=max(0.0,coreRawTauSum);
      }
      float actualCombinedTau=nsTau+coreTau;''')
# Make lighting sample same medium as view, avoids sun shadow from old prototype.
one('''          // S164 causal optical experiment. Same S162 world XYZ, texture,''','''          // S293 CloudOpticsV2: exactly the same voxel-native Cb and wet
          // StormCell condensate at SUN-ray sample points. Neither S94 nor
          // the unrelated broad procedural Ns sheet is used to cast shadow.
          if (frontS293CloudOpticsV2Trial>0.5) {
            float native1=wxS122NativeRho(lightP1);
            float native2=wxS122NativeRho(lightP2);
            float wet1=wxS150CloudLiquid(lightP1)*
                         (1.0-smoothstep(0.055,0.22,native1));
            float wet2=wxS150CloudLiquid(lightP2)*
                         (1.0-smoothstep(0.055,0.22,native2));
            s1=native1+0.70*wet1;
            s2=native2+0.70*wet2;
          }
          // S164 causal optical experiment. Same S162 world XYZ, texture,''')
# sun if S164 same density trial overwritten precedence, for S293 flag will be false during native.
# nsColor temperature and lighting allow sun opacity to control radiance of separated wet/root Ns with same sample; no brute brightness.
one('''      vec3 coreColor=cloudCool;
      if (coreTau>0.0001) {''','''      if (frontS293CloudOpticsV2Trial>0.5 && nsTau>0.0001) {
        // Actual daylight accessibility in the root/shield: use existing
        // parent sun direction and the SAME 3D wet material sampled by view.
        vec3 wetP=cameraPos+ray*(0.5*(nsLo+nsHi));
        float sunReach=max(24.0,meanFreePath*0.65);
        vec3 sunP=wetP+sunDir*sunReach;
        float sNative=wxS122NativeRho(sunP);
        float sWet=wxS150CloudLiquid(sunP)*
          (1.0-smoothstep(0.055,0.22,sNative));
        float wetLight=exp(-min(8.0,(sNative+0.70*sWet)*
                          sunReach/meanFreePath*frontS106ExtinctionGain));
        float wetPhase=0.74+0.26*max(0.0,dot(ray,sunDir));
        float wetSun=clamp(directStrength*wetLight*wetPhase,0.0,1.0);
        nsColor=mix(cloudCool,cloudWarm,0.17+0.71*wetSun)*
                (0.53+0.44*wetSun);
      }
      vec3 coreColor=cloudCool;
      if (coreTau>0.0001) {''')
# existing S292 local order for S293 relies combinedTau and srcFrac; but when S293 active, ensure physically aligned media ordered by bin if offset
one('''      if (frontS292SourceOwnedMaterialTrial>0.5 &&
          inCore && nsTau>0.00001 && coreTau>0.00001) {''','''      if ((frontS292SourceOwnedMaterialTrial>0.5 || frontS293CloudOpticsV2Trial>0.5) &&
          inCore && nsTau>0.00001 && coreTau>0.00001) {''')
one('''CinematicAtmos._S292SourceOwnedMediumTrial = false -- PRIVATE: 3D atlas boundary + same-ray source/Ns material ownership''','''CinematicAtmos._S292SourceOwnedMediumTrial = false -- PRIVATE: 3D atlas boundary + same-ray source/Ns material ownership
CinematicAtmos._S293CloudOpticsV2Trial = false -- PRIVATE: true world-space wet-root+VDB same-ray Beer/light''')
one('''        V.safeCall(sh.send,sh,'frontS292SourceOwnedMaterialTrial',
          (s290On and CinematicAtmos._S292SourceOwnedMediumTrial==true) and 1 or 0)
        V.safeCall(sh.send,sh,'frontS105Mode',s105Mode)''','''        V.safeCall(sh.send,sh,'frontS292SourceOwnedMaterialTrial',
          (s290On and CinematicAtmos._S292SourceOwnedMediumTrial==true) and 1 or 0)
        -- Fail closed unless original source owner and the independently
        -- reconstructed VDB 3D material are both actually loaded.
        V.safeCall(sh.send,sh,'frontS293CloudOpticsV2Trial',
          (s290On and CinematicAtmos._S293CloudOpticsV2Trial==true) and 1 or 0)
        V.safeCall(sh.send,sh,'frontS105Mode',s105Mode)''')
p.write_text(s)
m=dst/'manifest.json';j=json.loads(m.read_text());j['version']='8.5.7-dev.183';j['name']='Weather FX S293 — CloudMaterialV2 + CloudOpticsV2 3D research PRIVATE';j['description']='OFF-default unified 3D original-source Cb + StormCell rooted wet condensate Beer-Lambert transport; true matched sun probe, A/B with S292. No cloud art promotion.';m.write_text(json.dumps(j,indent=2)+'\n')
(dst/'docs/S293_UNIFIED_3D_MEDIA_V2_RESEARCH.md').write_text('''# S293 / 8.5.7-dev.183 — actual 3D cloud materials (PRIVATE)

Problem: S290/291/292 preserve more unique original VDB material but co-march still
integrates an unrelated screen-wide procedural Ns sky sheet, hiding distinct
Cumulonimbus voxel masses. No alpha/brightness/numeric opacity tweak can fix
an incorrect material owner in front of the storm.

This is a separate OFF-by-default `CinematicAtmos._S293CloudOpticsV2Trial`.
It is gated behind a live StormCell's valid source field, actual derived S290
VDB 3D material, and the already scoped S283-289 true same-ray path. No cloud
other than that particular owner, no 2D mode, precipitation, weather priority,
or save is altered. It replaces diffuse Ns *within that very same storm ray*
with true 3D wet condensate rooted to StormCell's real feeder, main updraft
and downwind precipitation branch. Derived source Cb remains independently
animated 3D R16F with the original Field ID. Co-located Cb droplets suppress
only duplicated wet-root opacity, still receiving a physically ordered
front-to-back Beer-Lambert combined extinction. Sun-light density samples
come from exactly the same source + root media at the same world XYZ.
The old Ns sheet remains precisely unchanged for non-participating scenes.

Code tests: stock flag false at boot, shader uniform reset each draw, source
frames SHA identical, source loading fallback safe. Visual veto: if wet root
becomes absent below source, narrow columns, hard outside boundaries,
black/shining interior, material seam or loss of cloud silhouette, do NOT
promote this private trial. Full native Yellow+Crystal multi-angle and real
hardware GPU performance must be completed before opt-in in player settings.
''')
(dst/'research/build_s293_cloud_optics_v2.py').write_text(Path(__file__).read_text())
print('S293 built',sum(x.is_file() for x in dst.rglob('*')))
