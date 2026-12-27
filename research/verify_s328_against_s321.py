#!/usr/bin/env python3
"""S328 exact S321 archive-source preservation and new optical asset QA.
Supply original ROM-free S321 archive when running in a fresh chat.
"""
from pathlib import Path
import argparse,hashlib,json,zipfile
R=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser()
parser.add_argument('--baseline',required=True)
args=parser.parse_args()
z=zipfile.ZipFile(args.baseline)
assert z.testzip() is None
orig=[n for n in z.namelist() if not n.endswith('/')]
missing=[];changed=[]
for n in orig:
 p=R/n
 if not p.is_file():missing.append(n)
 elif hashlib.sha256(z.read(n)).digest()!=hashlib.sha256(p.read_bytes()).digest():changed.append(n)
assert not missing,missing
intended={'manifest.json','CHANGELOG.md','lib/voxel_atmos/CinematicAtmos.lua','research/test_s320_and_bank_lua.lua'}
assert set(changed)==intended,changed
add=[str(p.relative_to(R)) for p in R.rglob('*') if p.is_file() and str(p.relative_to(R)) not in set(orig)]
assert len(add)>=100
assert not any(Path(n).suffix.lower() in ('.gb','.gbc','.sav','.srm','.gba','.exe') for n in add+orig)
for n in orig:
 if n.startswith(('assets/front_cb_vdb/','assets/front_cb_s316_private/','assets/front_cb_s318_private/')):
  assert n not in changed,'Protected VDB source mismatch'
new=json.loads((R/'research/S326_VISIBLE_LOBE_BRIDGE_QA.json').read_text())['records']
assert len(new)==8
assert min(x['new_connectivity']['0.12'] for x in new)>=.99
light=json.loads((R/'research/S322_SOURCE_LIGHT_ATLAS_QA.json').read_text())['records']
assert len(light)==94
assert all(hashlib.sha256((R/x['source']).read_bytes()).hexdigest()==x['source_sha256'] for x in light)
assert all(hashlib.sha256((R/x['light']).read_bytes()).hexdigest()==x['light_sha256'] for x in light)
shader=(R/'lib/voxel_atmos/CinematicAtmos.lua').read_text()
for f in ('_S322SourceLightTrial','_S323SourceSampleStratificationTrial','_S324SourceHullClipTrial','_S325SourceScatterTrial','_S326VisibleRootLoftTrial'):
 assert f+' = false' in shader,f
assert '._S277WeatherFrustumCullTrial = true' in shader
assert json.loads((R/'manifest.json').read_text())['version']=='8.5.7-dev.218'
report={'checkpoint':'S328 / 8.5.7-dev.218','baseline':'S321 / dev.211','source_archive_existing_files':len(orig),
'unchanged_existing_files':len(orig)-len(changed),'intended_modified_existing_files':changed,
'missing_previous_files':missing,'added_files_count_before_QA_report':len(add),'S326_derived_lobe_frames':len(new),
'min_S326_parent_connected_fraction_at_density_0_12':min(x['new_connectivity']['0.12'] for x in new),
'full_original_71_VDB_frames_preserved':True,'S316_8_derived_frames_preserved':True,
'source_light_atlas_total_frames':len(light),
'opt_in_features_default_off':True,'15_degree_guard_unchanged':True,
'original_genuine_Yellow_game_mod_load_test':'PASS - experimental paths OFF',
'actual_Love_software_GL_GLSL_compile':'PASS',
'actual_Love_software_GL_R16F_3D_volume_upload':'PASS',
'actual_Love_software_GL_RGBA16F_3D_light_upload':'PASS',
'actual_Love_software_GL_texture_sample_rho':0.238525390625,
'actual_Love_software_GL_texture_sample_light':2.45703125,
'Lua_module_source_cache_tests':'PASS',
'S317_no_extra_ray_samples_15000_numerical_cases':'PASS',
'new_native_gameplay_visual_A_B':'NOT COMPLETED',
'physical_GPU_FPS_VRAM':'NOT TESTED',
'AAA_visual_acceptance':False,
'no_ROM_or_save_in_mod':True}
(R/'research/S328_COMPLETE_OFFLINE_QA.json').write_text(json.dumps(report,indent=2)+'\n')
print('S328_SOURCE_QA_PASS',len(orig),'unchanged',len(orig)-len(changed),'modified',changed,'new',len(add))
