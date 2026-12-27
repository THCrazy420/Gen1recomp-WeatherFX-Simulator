#!/usr/bin/env python3
"""S302 read-only shader instrumentation over S301: strictly PRIVATE, OFF by default.
Records matched per-pixel, same-ray material extinction/radiance, light and view
ordering for source-conditioned storm geometry. No art, asset or source density edits.
"""
from pathlib import Path
import subprocess, json
ROOT=Path('/mnt/data/weatherfx_work')
A=ROOT/'s301_private/weather_fx'
B=ROOT/'s302_private/weather_fx'
assert A.exists() and not B.exists()
B.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(A),str(B)],check=True)
p=B/'lib/voxel_atmos/CinematicAtmos.lua'
s=p.read_text()
def replace_once(old,new):
 global s
 n=s.count(old)
 assert n==1,(n,old[:150])
 s=s.replace(old,new,1)
replace_once('  uniform float frontS288TraceMode; // G1 source-to-pixel diagnostic 0=OFF; 1=bounds 2=UVW 3=rho 4=Cb tau 5=Ns tau 6=combined',
'''  uniform float frontS288TraceMode; // G1 source-to-pixel diagnostic 0=OFF; 1=bounds 2=UVW 3=rho 4=Cb tau 5=Ns tau 6=combined
  uniform float frontS302AuditMode; // PRIVATE OFF; 1=core Ns tau+front visible, 2=Ns pre-core, 3=visible radiance, 4=sun/lighting, 5=density hit, 6=near-core tau, 7=core vs Ns observable, 8=raw lit (no tone map)''')
replace_once('CinematicAtmos._S301SourceCentroidTurretsTrial = false -- genuine source-density-centroid-aligned 3D towers, PRIVATE OFF',
'''CinematicAtmos._S301SourceCentroidTurretsTrial = false -- genuine source-density-centroid-aligned 3D towers, PRIVATE OFF
CinematicAtmos._S302AuditMode = 0 -- per-pixel TRUE production ray diagnostic, OFF, QA only''')
replace_once('''        V.safeCall(sh.send,sh,'frontS293CloudOpticsV2Trial',
          (s290On and CinematicAtmos._S293CloudOpticsV2Trial==true) and 1 or 0)''',
'''        V.safeCall(sh.send,sh,'frontS293CloudOpticsV2Trial',
          (s290On and CinematicAtmos._S293CloudOpticsV2Trial==true) and 1 or 0)
        -- No rendering alteration. Fail CLOSED unless the real S301 atlas
        -- owner is loaded, and user explicitly selects a diagnostic in QA.
        V.safeCall(sh.send,sh,'frontS302AuditMode',
          (s290On and CinematicAtmos._S301SourceCentroidTurretsTrial==true)
            and max(0,min(8,math.floor(tonumber(CinematicAtmos._S302AuditMode) or 0))) or 0)''')
replace_once('''    bool s288Audit=frontS288TraceMode>0.5 && frontNativeCbValid>0.5;
    float s288PeakRho=0.0''',
'''    bool s288Audit=frontS288TraceMode>0.5 && frontNativeCbValid>0.5;
    // S302: measure actual per-pixel material ownership along this SAME
    // ordinary view path. No extra tex fetch in any S302 diagnostic.
    bool s302Audit=frontS302AuditMode>0.5 && frontNativeCbValid>0.5;
    float s302CbTau=0.0,s302NsTau=0.0,s302VisibleCb=0.0,s302VisibleNs=0.0;
    float s302CbRadiance=0.0,s302NsRadiance=0.0,s302Sun=0.0;
    float s302FirstCoreDepth=0.0,s302PreCoreNs=0.0,s302CoreRhoPeak=0.0;
    float s302CoreHits=0.0,s302CbUnattenuated=0.0,s302CoreSegmentCount=0.0;
    float s288PeakRho=0.0''')
replace_once('''    bool e1Enabled=frontS128E1Mode>0.5 || frontS149TraceMode>0.5 || s167Audit || s288Audit;''',
'''    bool e1Enabled=frontS128E1Mode>0.5 || frontS149TraceMode>0.5 || s167Audit || s288Audit || s302Audit;''')
replace_once('''      if (s167Audit) {
          // Same XYZ, ray partition, material phase and extinction coefficient.''',
'''      if (s167Audit) {
          // Same XYZ, ray partition, material phase and extinction coefficient.''') if False else None
replace_once('''      float actualCombinedTau=nsTau+coreTau;
      if (e1Enabled)''',
'''      float actualCombinedTau=nsTau+coreTau;
      if (s302Audit) {
        // All values derive from FINAL chosen material, after A/B selection
        // and source-ownership, but BEFORE any optical-channel QA ablations.
        float nsA=1.0-exp(-min(16.0,nsTau));
        float cbA=1.0-exp(-min(16.0,coreTau));
        s302CbTau+=max(0.0,coreTau);
        s302NsTau+=max(0.0,nsTau);
        s302VisibleCb+=rayTrans*cbA;
        s302VisibleNs+=rayTrans*nsA;
        if (s302FirstCoreDepth<0.5) {
          if (coreTau>0.00001) s302FirstCoreDepth=1.0;
          else s302PreCoreNs+=nsTau;
        }
        if (inCore) s302CoreSegmentCount+=1.0;
        if (coreRho>0.004) {
          s302CoreHits+=1.0;
          s302CoreRhoPeak=max(s302CoreRhoPeak,coreRho);
        }
      }
      if (e1Enabled)''')
replace_once('''      if ((frontS292SourceOwnedMaterialTrial>0.5 || frontS293CloudOpticsV2Trial>0.5) &&
          inCore && nsTau>0.00001 && coreTau>0.00001)''',
'''      if (s302Audit) {
        s302CbRadiance+=rayTrans*sampleA*sourceFrac*dot(coreColor,vec3(.2126,.7152,.0722));
        s302NsRadiance+=rayTrans*sampleA*nsFrac*dot(nsColor,vec3(.2126,.7152,.0722));
        s302Sun+=coreTau*dot(coreColor,vec3(.2126,.7152,.0722));
        s302CbUnattenuated+=sampleA*sourceFrac;
      }
      if ((frontS292SourceOwnedMaterialTrial>0.5 || frontS293CloudOpticsV2Trial>0.5) &&
          inCore && nsTau>0.00001 && coreTau>0.00001)''')
replace_once('''    if (s288Audit) {
      // G1 false colour:''',
'''    if (s302Audit) {
      // 0 = truly no optical material.  RGB values normalized independently
      // for measurable per-pixel image-space comparisons, NOT lux or art.
      float cbA=1.0-exp(-min(16.0,s302CbTau));
      float nsA=1.0-exp(-min(16.0,s302NsTau));
      float mode=frontS302AuditMode;
      if (mode<1.5)
        outColor=vec3(cbA,nsA,clamp(s302VisibleCb,0.0,1.0));
      else if (mode<2.5)
        outColor=vec3(1.0-exp(-min(16.0,s302PreCoreNs)),
           s302FirstCoreDepth,clamp(s302VisibleNs,0.0,1.0));
      else if (mode<3.5)
        outColor=vec3(clamp(s302CbRadiance,0.0,1.0),
           clamp(s302NsRadiance,0.0,1.0),clamp(s302CbRadiance+s302NsRadiance,0.0,1.0));
      else if (mode<4.5)
        outColor=vec3(clamp(s302Sun/max(s302CbTau,0.00001),0.0,1.0),
           clamp(s302CbRadiance/max(s302VisibleCb,0.00001),0.0,1.0),cbA);
      else if (mode<5.5)
        outColor=vec3(clamp(s302CoreRhoPeak*3.0,0.0,1.0),
           clamp(s302CoreHits/max(1.0,s302CoreSegmentCount)*4.0,0.0,1.0),cbA);
      else if (mode<6.5)
        outColor=vec3(clamp(s302CbUnattenuated,0.0,1.0),
           clamp(s302VisibleCb,0.0,1.0),clamp(s302PreCoreNs*0.25,0.0,1.0));
      else if (mode<7.5)
        outColor=vec3(clamp(s302VisibleCb,0.0,1.0),
           clamp(s302VisibleNs,0.0,1.0),clamp(s302VisibleCb/max(0.00001,s302VisibleNs+s302VisibleCb),0.0,1.0));
      else outColor=clamp(premul/max(0.00001,1.0-rayTrans),vec3(0.0),vec3(1.0));
      outAlpha=0.985;
      return;
    }
    if (s288Audit) {
      // G1 false colour:''')
replace_once('''        if (frontS288TraceMode>0.5) return vec4(rgb,alpha)*color;''',
'''        if (frontS288TraceMode>0.5 || frontS302AuditMode>0.5) return vec4(rgb,alpha)*color;''')
p.write_text(s)
m=B/'manifest.json';j=json.loads(m.read_text());j.update(version='8.5.7-dev.192',name='Weather FX S302 — source-to-final-ray optical forensics PRIVATE',description='S301 art preserved exactly; private zero-default per-ray Ns/Cb optical and lit-contribution traces, no changes to public or regular cloud rendering; not AAA-approved.');m.write_text(json.dumps(j,indent=2)+'\n')
(B/'docs/S302_SOURCE_TO_PIXEL_OPTICAL_FORENSICS.md').write_text('''# S302 optical forensic — NOT an art upgrade

Read-only, exactly matched S301 production ray diagnostic. _S302AuditMode 0 by default.
8 modes show actual Cb/Ns optical alphas, Ns-before-Cb, emitted radiance, source lighting, core density, pre/post occlusion and raw original shader colour. Diagnostic outputs bypass ONLY the weather colour remapping, not material extinction; no additional texture sample or change to original R16F frames. Diagnostic mode disables transmittance early out so every finite segment is measured, and must NOT be used for performance comparisons. All data are image-space relative channels, not physical lux. No other mod settings affected. QA compares matched original Yellow+Crystal screen pixels and validates source ownership and OFF/restored state.
''')
(B/'research/build_s302_optical_forensics.py').write_text(Path(__file__).read_text())
print('S302 files',sum(x.is_file() for x in B.rglob('*')))
