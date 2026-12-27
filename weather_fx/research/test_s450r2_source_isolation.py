#!/usr/bin/env python3
"""Private read-only S450R2 source isolation/rollback contract.
Usage: python research/test_s450r2_source_isolation.py <full-S446-parent.zip> <extracted-S450R2-dir>
"""
import hashlib,json,sys,zipfile
from pathlib import Path
base=Path(sys.argv[1]);root=Path(sys.argv[2]);
assert base.is_file() and root.is_dir()
changed={'lib/voxel_atmos/CinematicAtmos.lua','manifest.json'}
with zipfile.ZipFile(base) as zin:
    names=set(zin.namelist())
    assert len(names)==1534
    assert all((root/n).is_file() for n in names)
    bad=[]
    for n in sorted(names-changed):
        if hashlib.sha256(zin.read(n)).digest()!=hashlib.sha256((root/n).read_bytes()).digest():bad.append(n)
    assert not bad, 'inherited source altered: '+repr(bad[:20])
    orig=zin.read('lib/voxel_atmos/CinematicAtmos.lua').decode()
cur=(root/'lib/voxel_atmos/CinematicAtmos.lua').read_text()
assert cur.count('uniform float s450CirrusSourceFilamentTrial;')==1
assert cur.count('CinematicAtmos._S450CirrusSourceFilamentTrial = false')==1
assert cur.count("'s450CirrusSourceFilamentTrial'")==1
assert cur.count('if (wispy>0.5 && frontVolume<0.5 && s415AmbientGeneratedValid<0.5')==1
assert 's450CirrusSourceFilamentTrial>0.5' in cur
assert 'span=mix(span,roundSupport,.70);' in cur
assert 's450CirrusSourceFilamentTrial' not in orig
assert 's415AmbientGeneratedValid<0.5' in cur
assert 'S450R2: condition ONLY the outer physical support boundary' in cur
assert 'rho*edge-recession*rho' not in cur
assert cur.count('float densityAt(vec3 wp, out float towerMaterialDensity)')==1
assert 'CinematicAtmos._S446LowMaterialCardFallbackTrial = false' in cur
assert 'S450R2' in (root/'manifest.json').read_text()
print(json.dumps({'status':'PASS','inherited_source_byte_identical':len(names-changed),
                  'modified_existing':sorted(changed),'all_ten_family_paths_inherited':True,
                  'source_only_shader_trial_off_default':True,'voxel_renderer_lighting_shared_density':True}))
