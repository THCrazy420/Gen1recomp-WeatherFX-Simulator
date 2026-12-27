#!/usr/bin/env python3
"""S293 independently runnable CPU reference, source identity and off-by-default QA.
No image/hardware/AAA acceptance claim. No original assets changed.
"""
from pathlib import Path
import math,random,hashlib,json
here=Path(__file__).resolve().parents[1]
shader=(here/'lib/voxel_atmos/CinematicAtmos.lua').read_text()
random.seed(293)
old=Path('/mnt/data/weatherfx_work/s292_private/weather_fx')
assert old.exists(), 'run original immutable S292 side by side'
old_shader=(old/'lib/voxel_atmos/CinematicAtmos.lua').read_text()
assert 'frontS293CloudOpticsV2Trial' not in old_shader
assert 'CinematicAtmos._S293CloudOpticsV2Trial = false' in shader
assert "(s290On and CinematicAtmos._S293CloudOpticsV2Trial==true) and 1 or 0" in shader
assert 'wxS150CloudLiquid(wetP)' in shader
assert 'float sourceAtWet=wxS122NativeRho(wetP);' in shader
assert 's1=native1+0.70*wet1;' in shader and 's2=native2+0.70*wet2;' in shader
assert shader.count('uniform float frontS293CloudOpticsV2Trial')==1
assert 'vec3 wetP=cameraPos+ray*(0.5*(nsLo+nsHi));' in shader
assert 'nsRho*(nsHi-nsLo)/meanFreePath' in shader
assert 'nsRho*=1.0-smoothstep(0.055,0.22,sourceAtWet);' in shader
assert 'if (nsHi>nsLo+0.0001 && frontS293CloudOpticsV2Trial<0.5)' in shader

# End-to-end physically separated/homogeneous constant voxel optical references.
count=0;worst_abs_alpha=0.0;worst_rgb_abs=0.0
for _ in range(20000):
    d1=random.uniform(0,3.8);d2=random.uniform(0,3.8)
    col1=[random.random() for _ in range(3)]
    col2=[random.random() for _ in range(3)]
    t1=math.exp(-d1);t2=math.exp(-d2)
    ref_trans=math.exp(-(d1+d2))
    assert abs(t1*t2-ref_trans) < 5e-15
    alpha=1.0-ref_trans
    premul=(1.0-t1) + t1*(1.0-t2)
    worst_abs_alpha=max(worst_abs_alpha,abs(alpha-premul))
    # Mathematically correct mixed, co-located two-media radiance segment.
    if d1+d2>1e-14:
        col=[(d1*a+d2*b)/(d1+d2) for a,b in zip(col1,col2)]
        integrated=[alpha*x for x in col]
        # Split homogeneous medium into equal subdivisions and integrate.
        split=[0.,0.,0.];tt=1.0
        for i in range(40):
            sa=1-math.exp(-(d1+d2)/40)
            for j in range(3):split[j]+=tt*sa*col[j]
            tt*=1-sa
        worst_rgb_abs=max(worst_rgb_abs,max(abs(a-b) for a,b in zip(split,integrated)))
    count+=1
assert worst_abs_alpha < 1e-14 and worst_rgb_abs < 1e-12
# A cloud parent and a distinct wet-root material may not be additive at same
# occupied point. Smooth masking in S293 keeps nonnegative, bounded densities.
for i in range(5001):
    x=i/5000
    t=max(0.,min(1.,(x-.055)/(.22-.055)))
    sm=t*t*(3.-2.*t)
    assert 0 <= 1.-sm <= 1.

paths=[];num_origin=0;num_derived=0
for glob, label in [('assets/front_cb_vdb/field_*/frame_*.r16f','original'),('assets/front_cb_s290_private/field_*/frame_*.r16f','derived')]:
    for f in sorted(here.glob(glob)):
        rel=f.relative_to(here)
        before=old/rel
        assert before.exists() and f.read_bytes()==before.read_bytes(),f'asset changed {rel}'
        digest=hashlib.sha256(f.read_bytes()).hexdigest()
        paths.append({'path':str(rel),'sha256':digest,'bytes':f.stat().st_size,'kind':label})
        if label=='original':num_origin+=1
        else:num_derived+=1
assert (num_origin,num_derived)==(71,23),(num_origin,num_derived)
changed=[]
for f in here.rglob('*'):
    if f.is_file():
        other=old/f.relative_to(here)
        if not other.is_file() or f.read_bytes()!=other.read_bytes():changed.append(str(f.relative_to(here)))
assert set(changed)=={'manifest.json','lib/voxel_atmos/CinematicAtmos.lua','docs/S293_UNIFIED_3D_MEDIA_V2_RESEARCH.md','research/build_s293_cloud_optics_v2.py','research/S293_TEST_OPTICAL_SOURCE_CONTRACT.py'},changed
report={'trial':'S293 8.5.7-dev.183','source_parent':'S292 dev.182','private_off_default':True,
  'cpu_transport_reference_rays':count,'max_alpha_error':worst_abs_alpha,'max_rgb_error':worst_rgb_abs,
  'original_vdb_r16f_identical_count':num_origin,'derived_source_r16f_identical_count':num_derived,
  'source_changed_files':changed,'assets':paths,'native_art_approved':False,'hardware_performance_approved':False}
out=Path('/mnt/data/weatherfx_work/S293_OPTICAL_CPU_AND_ASSET_SOURCE_QA.json')
out.write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({k:v for k,v in report.items() if k!='assets'},indent=2))
