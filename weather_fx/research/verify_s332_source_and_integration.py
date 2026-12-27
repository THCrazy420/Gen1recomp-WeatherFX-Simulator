#!/usr/bin/env python3
"""Complete ROM-free, no-screenshot independent S332 source integrity report."""
from pathlib import Path
import hashlib,json,re
import numpy as np
P=Path(__file__).resolve().parents[1]
BASE=P.parent/'S326'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
files_old={str(p.relative_to(BASE)):p for p in BASE.rglob('*') if p.is_file()}
files_new={str(p.relative_to(P)):p for p in P.rglob('*') if p.is_file()}
missing=set(files_old)-set(files_new)
assert not missing,missing
changed=[k for k in files_old if sha(files_old[k])!=sha(files_new[k])]
allowed={'manifest.json','CHANGELOG.md','lib/voxel_atmos/CinematicAtmos.lua','lib/SourceLightingS322.lua'}
assert set(changed)==allowed,(set(changed),allowed)
for folder in ('assets/front_cb_vdb','assets/front_cb_vdb_hi48','assets/front_cb_s326_private',
               'assets/front_cb_s316_private','assets/front_cb_s318_private'):
 ks=[k for k in files_old if k.startswith(folder+'/')]
 assert ks and all(sha(files_new[k])==sha(files_old[k]) for k in ks),folder
original=[k for k in files_old if k.startswith('assets/front_cb_vdb/field_') and k.endswith('.r16f')]
assert len(original)==71
lab=json.loads((P/'research/S329_SOURCE_LOBE_DEFINITION_QA.json').read_text())
assert len(lab['records'])==8
assert min(r['parent_connected_after']['0.12'] for r in lab['records'])>.998
assert min(r['visible_occupancy_after']/r['visible_occupancy_before'] for r in lab['records'])>1.35
assert max(r['max_visible_slice_occupancy'] for r in lab['records'])<.22
lights=json.loads((P/'research/S329_LIGHT_AND_HULL_QA.json').read_text())
assert len(lights['records'])==8
for rec in lights['records']:
 frame=rec['frame']
 source=P/('assets/front_cb_s329_private/field_8/frame_%03d.r16f'%frame)
 light=P/('assets/front_s322_light_private/s329/field_8/frame_%03d.rgba16f'%frame)
 assert sha(source)==rec['density_sha256'] and sha(light)==rec['light_sha256']
 assert source.stat().st_size==256*192*32*2
 assert light.stat().st_size==128*96*32*8
 arr=np.fromfile(light,dtype='<f2').reshape(32,96,128,4)
 assert float(arr.max())<40 and float(arr.min())>=0 and float(np.max(arr[-1]))==0
 assert len(rec['bounds'])==4
for nm in ['yellow','crystal']:
 log=(P/'research'/('S332_%s_NATIVE_VOLUME_UPLOAD.log'%nm)).read_text()
 assert 'S332_NATIVE_ACTUAL_SOURCE_LIGHT_AND_RELEASE_PASS\t'+nm in log
 assert 'weather_fx 8.5.7-dev.222' in log
assert 'S331_NATIVE_GLSL_PASS' in (P/'research/S332_GPU_SHADER_SOURCE_QA.log').read_text()
assert 'S331_NATIVE_REAL_VOLUME_GPU_QA_PASS' in (P/'research/S332_GPU_SHADER_SOURCE_QA.log').read_text()
shader=(P/'lib/voxel_atmos/CinematicAtmos.lua').read_text()
for f in ['_S329RootedLobeDefinitionTrial','_S330SourceSkyTransportTrial','_S332ExactSunsetRayTrial']:
 assert f'CinematicAtmos.{f} = false' in shader
assert 'frontS330SourceSkyTransport' in shader
assert 'frontS332ExactSunsetRay' in shader
assert 's322Profile=\'s329\'' in shader
assert 'S277WeatherFrustumCullTrial = true' in shader
assert 'st._s322SourceLight.releaseAll()' in shader
assert json.loads((P/'manifest.json').read_text())['version']=='8.5.7-dev.222'
for p in files_new.values():
 assert p.suffix.lower() not in ('.gb','.gbc','.gba','.sav','.srm','.exe','.dll','.AppImage'.lower()),p
report={
 'checkpoint':'S332 / 8.5.7-dev.222',
 'prior': 'S328 / 8.5.7-dev.218',
 'baseline_existing_files':len(files_old),'baseline_unchanged':len(files_old)-len(changed),
 'only_modified_existing':sorted(changed),'added_files_count':len(set(files_new)-set(files_old)),
 'all_original_71_VDB_frames_byte_identical':True,
 'S326_8_derived_lobe_frames_byte_identical':True,
 'S329_new_3D_lobe_frames':8,'S329_new_3D_source_light_frames':8,
 'S329_lower_visible_coverage_gain_mean':round(sum(r['visible_occupancy_after']/r['visible_occupancy_before'] for r in lab['records'])/len(lab['records']),4),
 'minimum_parent_connectivity_at_density_0_12':min(r['parent_connected_after']['0.12'] for r in lab['records']),
 'relative_optical_phase_and_ambient':'S330 optional; VDB source transport only; shader compiles',
 'real_Yellow_native_3D_volume_light_upload_and_release':'PASS',
 'real_Crystal_native_3D_volume_light_upload_and_release':'PASS',
 'real_love_RGBA16F_R16F_shader_and_sample':'PASS',
 'source_cache_negative_reload':'PASS Lua regression',
 'source_sample_ray_budget':'S317 15000 cases PASS',
 'original_15_degree_cull':'UNCHANGED',
 'opt_in_enabled_by_default':False,
 'no_ROMS_or_saves':True,
 'full_native_gameplay_cloud_scene_Visual_A_B':'NOT RUN',
 'physical_GPU_FPS_VRAM':'NOT RUN',
 'visually_AAA_approved':False,
 'public_release_unchanged':True
}
(P/'research/S332_COMPLETE_INTEGRITY_QA.json').write_text(json.dumps(report,indent=2)+'\n')
print('PASS S332',len(files_new),'files;',len(changed),'modified existing;',len(set(files_new)-set(files_old)),'new; min-root',report['minimum_parent_connectivity_at_density_0_12'])
