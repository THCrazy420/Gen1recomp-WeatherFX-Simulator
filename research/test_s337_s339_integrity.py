#!/usr/bin/env python3
"""No screenshots or performance conclusions: source-integrity, angle continuity,
real optical volume comparisons and default-off regression for S337-S339.
"""
from pathlib import Path
import hashlib,zipfile,json,math
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
PREV=Path('/mnt/data/WEATHER_FX_8.5.7-dev.226_S336_PRIVATE_SOURCE_OPTICS_EDITABLE_NO_ROM.zip')
sha=lambda b:hashlib.sha256(b).hexdigest()
manifest=json.loads((ROOT/'research/S337_ZENITH_GEOMETRY_MANIFEST.json').read_text())
assert manifest['frame_count']==102
for record in manifest['records']:
 src=ROOT/record['frame']; zen=ROOT/record['zenith']
 assert sha(src.read_bytes())==record['source_sha256']
 assert sha(zen.read_bytes())==record['zenith_sha256']
 assert record['top_zero']
 assert zen.stat().st_size==record['bytes']
with zipfile.ZipFile(PREV) as archive:
 assert archive.testzip() is None
 original=[name for name in archive.namelist() if not name.endswith('/')]
 changed=[]
 for name in original:
  p=ROOT/name;assert p.is_file(),name
  if sha(archive.read(name))!=sha(p.read_bytes()): changed.append(name)
assert sorted(changed)==['CHANGELOG.md','lib/voxel_atmos/CinematicAtmos.lua','manifest.json'],changed
lua=(ROOT/'lib/voxel_atmos/CinematicAtmos.lua').read_text()
for flag in ['_S337VerticalSunVolumeTrial','_S338AngularSolarTransportTrial','_S339ZenithSkyAccessTrial']:
 assert lua.count('CinematicAtmos.'+flag+' = false')==1
for unif in ['frontS337ZenithValid','frontS338AngularSolarTransport','frontS339ZenithSkyAccess']:
 assert lua.count('uniform float '+unif+';')==1
 assert "V.safeCall(sh.send,sh,'"+unif+"'" in lua
# Smooth angular interpolation has exactly zero slope at both boundaries;
# overhead yields exactly the physically integrated vertical source column.
def smoothstep(lo,hi,x):
 t=max(0.,min(1.,(x-lo)/(hi-lo)))
 return t*t*(3.-2.*t)
def transport(diagonal,vertical,h):
 old=diagonal*min(3.2,max(.60,.70710678/max(.17,h)))
 factor=smoothstep(.54,.9,h)
 return old*(1-factor)+(vertical/max(.64,h))*factor
rng=np.random.default_rng(337)
max_jump=0.;overhead_error=0.
for _ in range(2500):
 diag=float(rng.uniform(0,30));vertical=float(rng.uniform(0,30));
 assert transport(diag,vertical,.54)==diag*min(3.2,max(.60,.70710678/.54))
 overhead_error=max(overhead_error,abs(transport(diag,vertical,1.)-vertical))
 prev=transport(diag,vertical,.3)
 for h in np.linspace(.3,1,500):
  nextval=transport(diag,vertical,float(h))
  assert 0<=nextval<=100 and math.isfinite(nextval)
  max_jump=max(max_jump,abs(nextval-prev));prev=nextval
assert overhead_error<1e-10
# Comparison: zenith column differs measurably from legacy diagonal at noon,
# so this is not an inert shader switch. This is not art approval.
src=ROOT/'assets/front_cb_s329_private/field_8/frame_144.r16f'
zpath=ROOT/'assets/front_s337_zenith_private/s329/field_8/frame_144.r16f'
lightpath=ROOT/'assets/front_s322_light_private/s329/field_8/frame_144.rgba16f'
source=np.fromfile(src,dtype='<f2').reshape(32,192,256)
zen=np.fromfile(zpath,dtype='<f2').reshape(32,96,128).astype('f4')
light=np.fromfile(lightpath,dtype='<f2').reshape(32,96,128,4).astype('f4')
occupied=source[:,::2,::2]>.06
assert occupied.sum()>1000
legacy=np.mean(light,axis=-1)*.70710678
depth_difference=np.abs(zen-legacy)
metrics={'occupied_samples':int(occupied.sum()),
 'mean_zenith_column':float(zen[occupied].mean()),
 'mean_legacy_noon_diagonal':float(legacy[occupied].mean()),
 'percent_occupied_gt_0_4_depth_delta':float(np.mean(depth_difference[occupied]>.4)*100),
 'average_absolute_delta':float(np.mean(depth_difference[occupied])),
 'max_angle_step_sampled':max_jump,'overhead_exactness_error':overhead_error}
assert metrics['percent_occupied_gt_0_4_depth_delta']>5,metrics
new=[str(p.relative_to(ROOT)) for p in ROOT.rglob('*') if p.is_file()]
for name in new:
 assert Path(name).suffix.lower() not in ('.gb','.gbc','.gba','.sav','.srm','.appimage','.exe','.dll'),name
result={'checkpoint':'S340 (S337-S339 art research, S340 QA)',
 'integrity':{'all_previous_files':len(original),'altered_existing_files':changed,
 'new_zenith_frames':manifest['frame_count'],'new_zenith_bytes':manifest['total_bytes'],
 'sha256_frames_pass':True,'unmodified_previous_cloud_densities':True,
 'opt_in_default_off':True},'geometry':'unchanged',
 'measured_source_optical_comparison':metrics,
 'full_gameplay_visual_approval':False,'physical_gpu_performance':'not tested',
 'source_no_ROM':True}
(ROOT/'research/S340_ENGINEERING_AND_SOURCE_QA.json').write_text(json.dumps(result,indent=2)+'\n')
print('PASS S337-S340 source integrity',len(original),'preserved,',manifest['frame_count'],'new zenith frames')
print('SOURCE NOON DEPTH DELTA',json.dumps(metrics))
