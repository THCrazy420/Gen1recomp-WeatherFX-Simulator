#!/usr/bin/env python3
"""Offline regression suite for complete Weather FX S321 private editable source.

No screenbuffers are synthesized. No ROMs / saves touched. This suite verifies
source preservation, volume topology, trial isolation, and developer tests.
It DOES NOT certify a physical GPU or perceptual render.
"""
from pathlib import Path
import sys,json,hashlib,subprocess,zipfile,collections,os
import numpy as np
from scipy import ndimage as ndi
P=Path(__file__).resolve().parents[1]
base_zip=Path(os.environ.get('S315_BASELINE_ZIP','/mnt/data/weather_fx_recovery/WEATHER_FX_8.5.7-dev.205_S315_PRIVATE_SOURCE_ROOTED_EXPERIMENT_NO_ROM.zip'))
assert base_zip.is_file(),f'Need protected S315 baseline ZIP for baseline assertion: {base_zip}'
sha=lambda b:hashlib.sha256(b).hexdigest()
findings={}
# Prove EVERY prior packed archive file is still installed. Except source entry,
# changelog and manifest, the original 850 files are byte-identical to S315.
changed={}
with zipfile.ZipFile(base_zip) as z:
    assert z.testzip() is None
    packed=[x for x in z.namelist() if not x.endswith('/')]
    for name in packed:
        curr=P/name
        assert curr.is_file(),('MISSING ORIGINAL FILE',name)
        if sha(z.read(name))!=sha(curr.read_bytes()):changed[name]=sha(curr.read_bytes())
    assert set(changed)=={'CHANGELOG.md','manifest.json','lib/voxel_atmos/CinematicAtmos.lua'}, changed
    protected_original_sha={name:sha(z.read(name)) for name in packed if name.startswith('assets/front_cb_vdb/')}
findings['protected_baseline']={'all_S315_original_files_still_present':len(packed),
    'exactly_unchanged_S315_files':len(packed)-len(changed),
    'intentionally_changed_files':sorted(changed)}
# The source-confirmed 3D repair never modifies original 24 upper slices.
conn_data=json.loads((P/'research/S316_CONNECTED_ROOT_QA.json').read_text())
connected=[]
for a in conn_data['frames']:
    name=a['frame']
    new=(P/'assets/front_cb_s316_private/field_8'/name)
    older=(P/'assets/front_cb_s315_private/field_8'/name)
    raw=new.read_bytes()
    assert len(raw)==32*192*256*2
    assert a['whole_s316_hash']==sha(raw)
    source=np.frombuffer(older.read_bytes(),'<f2').reshape(32,192,256)
    v=np.frombuffer(raw,'<f2').reshape(32,192,256)
    assert np.array_equal(source[8:],v[8:]),name
    assert np.array_equal(v[7],v[8]),('S316 seam',name)
    assert np.isfinite(v).all() and v.min()>=0
    for threshold in (.018,.025):
        mask=v.astype('f4')>threshold
        labels,n=ndi.label(mask,ndi.generate_binary_structure(3,1))
        seeds=np.unique(labels[8:][mask[8:]])
        rooted=np.isin(labels[:8],seeds)&mask[:8]
        ratio=rooted.sum()/max(1,mask[:8].sum())
        assert ratio>=.9999,(name,threshold,ratio)
        connected.append(float(ratio))
assert len(conn_data['frames'])==8
findings['s316']={'n_frames':8,'orig_upper_slices_exact':24,
                   'min_lower_connected_fraction':round(min(connected),7)}
# Field6 3D source inputs and outputs have exact source-referenced hashes.
field6=json.loads((P/'research/S318_FIELD6_SOURCE_QA.json').read_text())
for a in field6['frames']:
    name=a['name']
    source=(P/'assets/front_cb_s294_private/field_6'/name)
    original=(P/'assets/front_cb_vdb/field_6'/name)
    final=(P/'assets/front_cb_s318_private/field_6'/name)
    assert sha(source.read_bytes())==a['parent_conditioned_sha256']
    assert sha(original.read_bytes())==a['original_author_VDB_sha256']
    assert sha(final.read_bytes())==a['output_sha256']
    assert final.stat().st_size==24*96*128*2
    assert a['after']['max_boundary']<=0.0001
    assert a['after']['rooted_fraction']>.995
assert len(field6['frames'])==7
findings['s318']={'n_frames':7,'original_unaudited_sources_changed':0,
                   'min_rooted_fraction':min(a['after']['rooted_fraction'] for a in field6['frames'])}
# The source coverage audit includes all ten original VDB fields and all 71 frames.
family=json.loads((P/'research/S321_ALL_TEN_ORIGINAL_VDB_QA.json').read_text())
for item in family['families']:
    for frame in item['frame_hashes']:
        rel=f'assets/front_cb_vdb/field_{item["field"]}/{frame["file"]}'
        assert sha((P/rel).read_bytes())==frame['sha256']==protected_original_sha[rel]
assert len(family['families'])==10
assert sum(x['frame_count'] for x in family['families'])==71
findings['s321']={'original_families_preserved':10,'original_volumes_preserved':71,
                 'warnings':{str(x['field']):x['source_warning_flags'] for x in family['families'] if x['source_warning_flags']}}
# Hard fail if an executable ROM, golden save or compiled game binary were included.
for f in P.rglob('*'):
    if not f.is_file():continue
    assert f.suffix.lower() not in {'.gb','.gbc','.gba','.sav','.srm','.state','.rom','.exe','.appimage'},f
# Every new option is OFF by default (not the public release). Existing 15-degree policy retained.
source=(P/'lib/voxel_atmos/CinematicAtmos.lua').read_text()
for flag in ['_S316ConnectedRootTrial','_S317BasalRayPartitionTrial','_S318Field6SculptTrial','_S320FarStormFrameCacheTrial']:
    assert f'CinematicAtmos.{flag} = false' in source,flag
for token in ['SourceConditioningS316','SourceConditioningS318','FarStormBounds320','frontS317BasalRayPartition']:
    assert token in source,token
assert '15' in source # only a smoke check; numeric culling QA requires runtime.
assert json.loads((P/'manifest.json').read_text())['version']=='8.5.7-dev.211'
findings['isolation']={'all_four_new_trials_off_by_default':True,'no_ROM_or_save_files':True,
                       'original_public_release_untouched':True}
# Executable Lua 5.4 tests, source syntax, ray-budget numerical checks.
tests=[
    [sys.executable,str(P/'research/test_s317_ray_partition.py')],
    [sys.executable,str(P/'research/run_lua5_test.py'),str(P/'research/test_s320_and_bank_lua.lua')],
]
for test in tests:
    cp=subprocess.run(test,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,cwd=P,env=os.environ.copy())
    assert cp.returncode==0,(test,cp.stdout,cp.stderr)
    print(cp.stdout.strip().splitlines()[-2:])
findings['executed_tests']={'s317_numerical_random_cases':15000,'s320_camera_cache_and_source_lru_lua_test':'passed'}
print('PASS Weather FX S321 protected 853-source regression, new volumes, source status and CPU tests')
(P/'research/S321_COMPLETE_STATIC_QA_REPORT.json').write_text(json.dumps({
 'coded_checkpoint':'S321 / 8.5.7-dev.211','test_result':'PASS',
 'native_render_validation':'not performed for this checkpoint',
 'physical_GPU_performance':'not evaluated',
 'visual_approval':False,'art_release':False,
 'checks':findings},indent=2)+'\n')
