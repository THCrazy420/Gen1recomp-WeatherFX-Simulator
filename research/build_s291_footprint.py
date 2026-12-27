from pathlib import Path
import shutil,json,subprocess
r=Path('/mnt/data/weatherfx_work')
src=r/'s290_private/weather_fx';dst=r/'s291_private/weather_fx'
assert not dst.exists()
dst.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(src),str(dst)],check=True)
p=dst/'lib/voxel_atmos/CinematicAtmos.lua';s=p.read_text()
def sub(a,b):
 global s
 n=s.count(a);assert n==1,(n,a[:130]);s=s.replace(a,b,1)
sub('''  uniform float frontS289SourceMode;''','''  uniform float frontS289SourceMode;
  uniform float frontS291WorldFootprintTrial; // source-relative weather footprint + ray allocation, PRIVATE''')
sub('''      float pitch=(1.80*max(90.0,frontS88Core.z))
        /max(frontNativeDimensions.x,frontNativeDimensions.z);''','''      // S291: source-owned 3D footprint aligns better with the actual
      // precipitation region. Its XYZ coordinates, StormCell ID and UV
      // registration remain WORLD anchored; this is not a billboard scale.
      float sourceFootprint=frontS291WorldFootprintTrial>0.5 ? 2.8 : 1.80;
      float pitch=(sourceFootprint*max(90.0,frontS88Core.z))
        /max(frontNativeDimensions.x,frontNativeDimensions.z);''')
sub('''      float pitch=1.8*cr/max(frontNativeDimensions.x,frontNativeDimensions.z);''','''      // S291 matches world-to-source UVW scale above exactly, preserving
      // the fully enclosed conservative Cb ray prism when world rotated.
      float sourceFootprint=frontS291WorldFootprintTrial>0.5 ? 2.8 : 1.8;
      float pitch=sourceFootprint*cr/max(frontNativeDimensions.x,frontNativeDimensions.z);''')
sub('''    float rayTrans=1.0;
    vec3 premul=vec3(0.0);''','''    // S291: redistribute the EXISTING <=32 near/core/far ray taps when
    // 3D condensate uses a calibrated storm-sized source footprint. Cb
    // receives 24 core taps rather than 16, without changing total count.
    // The near/far Ns intervals still integrate their finite weighted
    // physical layer thickness with four samples each.
    if (frontS291WorldFootprintTrial>0.5 && hasCore &&
        orderedBudget>=31.5 && orderedBudget<=32.5) {
      nearN=coreLo>enter+0.0001 ? 4.0 : 0.0;
      farN=exitT>coreHi+0.0001 ? 4.0 : 0.0;
      coreN=orderedBudget-nearN-farN;
    }
    float rayTrans=1.0;
    vec3 premul=vec3(0.0);''')
sub('''CinematicAtmos._S290SourceConditionedTrial = false -- PRIVATE; exact S289 when OFF''','''CinematicAtmos._S290SourceConditionedTrial = false -- PRIVATE; exact S289 when OFF
CinematicAtmos._S291StormFootprintTrial = false -- PRIVATE, source-relative 3D footprint and sample partition''')
sub('''        V.safeCall(sh.send,sh,'frontS105Mode',s105Mode)''','''        -- S291 only when a REAL derived source volume has been bound.
        -- Reset every draw to prevent shader uniform state leaking to
        -- unrelated cloud families/owners or after trial OFF.
        V.safeCall(sh.send,sh,'frontS291WorldFootprintTrial',
          (s290On and CinematicAtmos._S291StormFootprintTrial==true) and 1 or 0)
        V.safeCall(sh.send,sh,'frontS105Mode',s105Mode)''')
p.write_text(s)
m=dst/'manifest.json';j=json.loads(m.read_text());j['version']='8.5.7-dev.181';j['name']='Weather FX S291 — original-source 3D weather footprint and ray allocation PRIVATE';j['description']='Private OFF-by-default storm-owning reconstructed R16F source, physically rescaled world-footprint trial and ray-resolution redistribution. Unapproved art.';m.write_text(json.dumps(j,indent=2)+'\n')
(dst/'docs/S291_STORM_SOURCE_FOOTPRINT_PRIVATE.md').write_text('''# S291 / 8.5.7-dev.181 — world-anchored source footprint and sample distribution

S290 source-conditioned original 3D VDB frames are unchanged. S291 introduces\n`CinematicAtmos._S291StormFootprintTrial=false` and gates it behind real\n`_S290SourceConditionedTrial` + `_S289SourceRecoveryMode=2`. In-game defaults\nunchanged. Opt-in maps the authored source with one isotropic pitch 2.8*r\ninstead of 1.8*r, scaled against source world storm-core radius and the owned\nwet front, not the camera or viewport. AABB/slab intersections use that SAME\nscale plus existing yaw/shear margins. S291 budgets 24 source-core samples\nand 4/4 shield intervals (32 total) instead of 16/8/8 where both side\nintervals are present, no additional cloud passes or shader samplers. Sun\nprobes reuse the same transformed VDB original samples. Other fields, 2D,\nordinary 3D, Sky, water, precipitation, camera, and StormCell owner untouched.\n
This is not physical-world-unit calibrated or an AAA art approval. Must\ninspect original native multi-angle Yellow/Crystal source vs final images;\nrevert if the source becomes a giant fog rectangle, slips out of its rain\nfootprint or causes source/shield flicker. CPU benchmark and real GPU QA pending.\n'''.replace('\\n','\n'))
research=dst/'research';shutil.copy(__file__,research/'build_s291_footprint.py')
print('S291 files',sum(1 for x in dst.rglob('*') if x.is_file()))
qa=r/'native_runtime/qa'
for game,variant,need in [('crystal','field2',2),('yellow','field8',8),('yellow','field6',6)]:
 original=(qa/f'qa_s290_{variant}.lua').read_text()
 # Exact scenes and source frames; preserve _S290 source unchanged as negative control
 original=original.replace(f'_S290_{"FIELD"+str(need)}_',f'_S291_{"FIELD"+str(need)}_')
 # Replace S290 names, and insert S291 trial between S290 derived and debug.
 anchor=" frame('DERIVED_SIDE',55,.09)\n frame('DERIVED_UP',20,.38)"
 assert original.count(anchor)==1
 original=original.replace(anchor,''' frame('DERIVED_SIDE',55,.09)
 frame('DERIVED_UP',20,.38)
 -- S291: compare the two wholly 3D world-owned structures under SAME source,\n -- lighting, field animation, cloud cover, weather footprint and camera.\n Cin._S291StormFootprintTrial=true;wait(8)
 frame('S291_WIDER_FRONT',0,-.085)
 frame('S291_WIDER_SIDE',55,.09)
 frame('S291_WIDER_UP',20,.38)
 frame('S291_WIDER_LEFT',-22,-.085)
 frame('S291_WIDER_RIGHT',22,-.085)
 Cin._S291StormFootprintTrial=false;wait(6)
 frame('S291_TRIAL_OFF',0,-.085)''',1)
 original=original.replace(f'\'S290_NATIVE_PASS\'',f'\'S291_NATIVE_PASS\'')
 original=original.replace('Cin._S290SourceConditionedTrial=false','Cin._S291StormFootprintTrial=false\n Cin._S290SourceConditionedTrial=false')
 target=qa/f'qa_s291_{variant}.lua';target.write_text(original)
 prof=r/f'native_runtime/runtime_data/weatherfx-s291-{variant}'
 assert not prof.exists()
 origin=r/f'native_runtime/runtime_data/weatherfx-s290-{variant}'
 subprocess.run(['cp','-a','--reflink=auto',str(origin),str(prof)],check=True)
 mod=prof/'mods/weather_fx';shutil.rmtree(mod);subprocess.run(['cp','-a','--reflink=auto',str(dst),str(mod)],check=True)
 for old in prof.glob('*S290*png'):old.unlink()
 driver=r/f'native_runtime/run_s291_{variant}.sh'
 driver.write_text(f'''#!/usr/bin/env bash
set -euo pipefail
ROOT={r}
EXE="$ROOT/native_fixtures/squashfs-root"
NATIVE="$ROOT/native_runtime"
cd "$EXE"
set +e
APPDIR="$EXE" XDG_DATA_HOME="$NATIVE/runtime_data" \\
 POKEPORT_VERSION="{game}" POKEPORT_IDENTITY="weatherfx-s291-{variant}" \\
 POKEPORT_DRIVER="$NATIVE/qa/qa_s291_{variant}.lua" POKEPORT_BACKGROUND=1 \\
 LIBGL_ALWAYS_SOFTWARE=1 SDL_AUDIODRIVER=dummy ALSOFT_DRIVERS=null \\
 timeout -k 15 420 xvfb-run -a ./AppRun > "$NATIVE/logs/s291_{variant}.log" 2>&1
RC=$?
echo "$RC" > "$NATIVE/logs/s291_{variant}.exit"
echo S291_NATIVE_EXIT_{variant}_$RC
exit "$RC"
''');driver.chmod(0o755)
 print('S291 qa',game,variant)
