from pathlib import Path
import json,shutil,subprocess
r=Path('/mnt/data/weatherfx_work');src=r/'s291_private/weather_fx';dst=r/'s292_private/weather_fx'
assert src.exists() and not dst.exists();dst.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(src),str(dst)],check=True)
p=dst/'lib/voxel_atmos/CinematicAtmos.lua';s=p.read_text()
def sub(a,b):
 global s
 n=s.count(a);assert n==1,(n,a[:125]);s=s.replace(a,b,1)
sub('''  uniform float frontS291WorldFootprintTrial; // source-relative weather footprint + ray allocation, PRIVATE''','''  uniform float frontS291WorldFootprintTrial; // source-relative weather footprint + ray allocation, PRIVATE
  uniform float frontS292SourceOwnedMaterialTrial; // 3D local medium/material ownership, PRIVATE''')
sub('''    float conditioned=max(0.0,original-cut*(1.0-0.86*attached));
    // S124 private negative control''','''    float conditioned=max(0.0,original-cut*(1.0-0.86*attached));
    // S124 private negative control''')
sub('''    if (frontS122NativeTrial>2.5 || frontS289SourceMode>0.5) conditioned=original;
    // S283''','''    if (frontS122NativeTrial>2.5 || frontS289SourceMode>0.5) conditioned=original;
    // S292 source is a FINITE authored 3D atlas, not a hard-sided fog box.
    // The last few voxels taper into true empty space instead of stepping
    // from any positive source directly to zero at rectangular UV boundaries.
    // This only touches the PRIVATE derived field, never original assets.
    if (frontS292SourceOwnedMaterialTrial>0.5) {
      float edgeX=smoothstep(0.0,0.048,min(uv.x,1.0-uv.x));
      float edgeZ=smoothstep(0.0,0.061,min(uv.y,1.0-uv.y));
      float edgeY=smoothstep(0.0,0.069,min(uv.z,1.0-uv.z));
      conditioned*=edgeX*edgeZ*edgeY;
    }
    // S283''')
sub('''      // E1 ablations exclude optical CONTRIBUTION only; geometry, clipping,
      // sample locations, density and light input remain unchanged.''','''      // S292: the old wide procedural rain shield and the new authored Cb
      // body can both report condensate at exactly the SAME x/y/z. That
      // artificially counts two materials for the same liquid support and
      // washes the 3D core into a flat Ns band. Use the registered 3D volume
      // to assign local optical ownership ONLY in actual overlap; the distant
      // Ns cloud remains unchanged, and all other families/modes are untouched.
      // This is not a global reduction in cloud opacity.
      if (frontS292SourceOwnedMaterialTrial>0.5 && inCore &&
          nsTau>0.0001 && nsHi>nsLo+0.0001) {
        vec3 nsWorldP=cameraPos+ray*(0.5*(nsLo+nsHi));
        float authoredAtNs=wxS122NativeRho(nsWorldP);
        float cbOwns=clamp(smoothstep(0.025,0.18,authoredAtNs),0.0,1.0);
        nsTau*=1.0-cbOwns;
      }
      // E1 ablations exclude optical CONTRIBUTION only; geometry, clipping,
      // sample locations, density and light input remain unchanged.''')
sub('''      premul+=rayTrans*sampleA*(nsColor*nsFrac+coreColor*sourceFrac);
      rayTrans*=1.0-sampleA;''','''      if (frontS292SourceOwnedMaterialTrial>0.5 &&
          inCore && nsTau>0.00001 && coreTau>0.00001) {
        // Single front-to-back Beer-Lambert ray: when the Ns contribution
        // lies earlier/later along this finite path bin, don't light both
        // as homogeneous mixed media at the EXACT same depth. Existing
        // homogeneous mixed solution remains for overlapping midpoint bins.
        float nsCenter=0.5*(nsLo+nsHi);
        float coreCenter=0.5*(segLo+segHi);
        float nsA=1.0-exp(-min(16.0,nsTau));
        float cbA=1.0-exp(-min(16.0,coreTau));
        vec3 localSource;
        if (nsCenter<coreCenter-0.001)
          localSource=nsColor*nsA+coreColor*(1.0-nsA)*cbA;
        else if (nsCenter>coreCenter+0.001)
          localSource=coreColor*cbA+nsColor*(1.0-cbA)*nsA;
        else localSource=sampleA*(nsColor*nsFrac+coreColor*sourceFrac);
        premul+=rayTrans*localSource;
      } else {
        premul+=rayTrans*sampleA*(nsColor*nsFrac+coreColor*sourceFrac);
      }
      rayTrans*=1.0-sampleA;''')
sub('''CinematicAtmos._S291StormFootprintTrial = false -- PRIVATE, source-relative 3D footprint and sample partition''','''CinematicAtmos._S291StormFootprintTrial = false -- PRIVATE, source-relative 3D footprint and sample partition
CinematicAtmos._S292SourceOwnedMediumTrial = false -- PRIVATE: 3D atlas boundary + same-ray source/Ns material ownership''')
sub('''        V.safeCall(sh.send,sh,'frontS291WorldFootprintTrial',
          (s290On and CinematicAtmos._S291StormFootprintTrial==true) and 1 or 0)
        V.safeCall(sh.send,sh,'frontS105Mode',s105Mode)''','''        V.safeCall(sh.send,sh,'frontS291WorldFootprintTrial',
          (s290On and CinematicAtmos._S291StormFootprintTrial==true) and 1 or 0)
        V.safeCall(sh.send,sh,'frontS292SourceOwnedMaterialTrial',
          (s290On and CinematicAtmos._S292SourceOwnedMediumTrial==true) and 1 or 0)
        V.safeCall(sh.send,sh,'frontS105Mode',s105Mode)''')
p.write_text(s)
m=dst/'manifest.json';j=json.loads(m.read_text());j['version']='8.5.7-dev.182';j['name']='Weather FX S292 — VDB source-owned same-ray optical material PRIVATE';j['description']='OFF default finite authored VDB geometry boundary and same-ray source/Nimbostratus optical ownership trial, S291 retained separately.';m.write_text(json.dumps(j,indent=2)+'\n')
(dst/'docs/S292_VDB_SAME_RAY_SOURCE_OWNERSHIP.md').write_text('''# S292 / 8.5.7-dev.182 -- Material ownership + nonrectangular atlas boundary

The S290 original-source-conditioned 23 unique animated 3D atlas frames and
S291 source-world transform/ray interval stay intact. S292 adds an independent
OFF-by-default private toggle `_S292SourceOwnedMediumTrial`. Only the true
source-owned Cb/Fronts ray path can engage it. A smooth finite-UVW termination
corrects the physically artificial rectangular edge of an atlas that still
contains positive source material at its outer boundary; the originals remain
byte-identical. In the combined Ns + Cb view march, the registered SAME-XYZ Cb
sample owns local condensate when a prior procedural Ns sheet claims the same
material twice. The shield remains on the distant front, outside the actual 3D
Cb core, and ordinary Nimbostratus, 2D, 3D, sky and precipitation are unchanged.
Ns/Cb optical transport uses correct per-bin order when physical sample depths
differ; it retains the pre-existing homogeneous medium solution when both are
co-located. This is a mechanistic dual-material renderer experiment, not a
post-processing brightness filter. It spends one additional original VDB
sample in the finite overlapping Ns/Cb region. GPU perf not yet approved.

Visual veto: any missing rain shield, hard rectangles, source slipping when
rotating, time discontinuity, visibly worse skyline, or scene overdarkening.
Nothing is default/public until original host Yellow+Crystal user signoff.
''')
shutil.copy(__file__,dst/'research/build_s292_material_order.py')
print('S292 code ready files',sum(1 for f in dst.rglob('*') if f.is_file()))
qa=r/'native_runtime/qa'
for game,variant,need in [('crystal','field2',2),('yellow','field8',8)]:
 orig=(qa/f'qa_s291_{variant}.lua').read_text()
 # Compare S290 + S291 + S292 matched in the very same native scene.
 orig=orig.replace(f'_S291_{"FIELD"+str(need)}_',f'_S292_{"FIELD"+str(need)}_')
 anchor=" frame('S291_WIDER_RIGHT',22,-.085)"
 assert orig.count(anchor)==1
 orig=orig.replace(anchor,''' frame('S291_WIDER_RIGHT',22,-.085)
 -- S292 same material + UV boundary experiment. S291 still ON as geometry reference.
 Cin._S292SourceOwnedMediumTrial=true;wait(6)
 frame('S292_OWNED_FRONT',0,-.085)
 frame('S292_OWNED_SIDE',55,.09)
 frame('S292_OWNED_UP',20,.38)
 frame('S292_OWNED_LEFT',-22,-.085)
 frame('S292_OWNED_RIGHT',22,-.085)
 Cin._S292SourceOwnedMediumTrial=false;wait(4)
 frame('S292_RESTORED_TO_S291',0,-.085)''',1)
 orig=orig.replace("'S291_NATIVE_PASS'","'S292_NATIVE_PASS'")
 orig=orig.replace('Cin._S291StormFootprintTrial=false','Cin._S292SourceOwnedMediumTrial=false\n Cin._S291StormFootprintTrial=false')
 out=qa/f'qa_s292_{variant}.lua';out.write_text(orig)
 prof=r/f'native_runtime/runtime_data/weatherfx-s292-{variant}'
 assert not prof.exists()
 srcprof=r/f'native_runtime/runtime_data/weatherfx-s291-{variant}'
 subprocess.run(['cp','-a','--reflink=auto',str(srcprof),str(prof)],check=True)
 mod=prof/'mods/weather_fx';shutil.rmtree(mod);subprocess.run(['cp','-a','--reflink=auto',str(dst),str(mod)],check=True)
 for old in prof.glob('*S291*png'):old.unlink()
 sh=r/f'native_runtime/run_s292_{variant}.sh'
 sh.write_text(f'''#!/usr/bin/env bash
set -euo pipefail
ROOT={r}
EXE="$ROOT/native_fixtures/squashfs-root"
NATIVE="$ROOT/native_runtime"
cd "$EXE"
set +e
APPDIR="$EXE" XDG_DATA_HOME="$NATIVE/runtime_data" \\
 POKEPORT_VERSION="{game}" POKEPORT_IDENTITY="weatherfx-s292-{variant}" \\
 POKEPORT_DRIVER="$NATIVE/qa/qa_s292_{variant}.lua" POKEPORT_BACKGROUND=1 \\
 LIBGL_ALWAYS_SOFTWARE=1 SDL_AUDIODRIVER=dummy ALSOFT_DRIVERS=null \\
 timeout -k 15 500 xvfb-run -a ./AppRun > "$NATIVE/logs/s292_{variant}.log" 2>&1
RC=$?
echo "$RC" > "$NATIVE/logs/s292_{variant}.exit"
echo S292_NATIVE_EXIT_{variant}_$RC
exit "$RC"
''');sh.chmod(0o755)
 print('S292 qa ready',variant)
