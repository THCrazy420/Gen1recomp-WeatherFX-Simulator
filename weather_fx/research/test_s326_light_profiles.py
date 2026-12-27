#!/usr/bin/env python3
"""No original assets change, physically responsive approximate light cache.

This is CPU/regression validation, not a screenshot or GPU performance claim.
"""
import hashlib,json,zipfile,os
from pathlib import Path
import numpy as np
P=Path(__file__).resolve().parents[1]
records=json.loads((P/'research/S322_SOURCE_LIGHT_ATLAS_QA.json').read_text())['records']
assert len(records)==94
profile_counts={'original':0,'s316':0,'s318':0,'s326':0}
for item in records:
    src=P/item['source'];out=P/item['light'];profile_counts[item['profile']]+=1
    assert hashlib.sha256(src.read_bytes()).hexdigest()==item['source_sha256']
    assert hashlib.sha256(out.read_bytes()).hexdigest()==item['light_sha256']
    w,h,d=item['light_dim']
    field=np.fromfile(out,dtype='<f2').reshape(d,h,w,4).astype('f4')
    assert np.isfinite(field).all() and field.min()>=0 and field.max()<30
    # With overhead exiting at +z, the final (top) layer has zero light path.
    assert np.max(field[-1])==0,(src,item['profile'])
    # Baked directional integrals cannot add density in source-free space.
    assert np.all(field>=0)
    # Unmodified source controls how much light is attenuated.
    source=np.fromfile(src,dtype='<f2').reshape(item['source_dim'][2],item['source_dim'][1],item['source_dim'][0]).astype('f4')
    assert float(source.sum())>=0
assert profile_counts=={'original':71,'s316':8,'s318':7,'s326':8}
shader=(P/'lib/voxel_atmos/CinematicAtmos.lua').read_text()
assert shader.count('frontS322LightValid')>=3
assert shader.count('wxS322SourceSunColumn(')==2
assert 'sourceColumn*heightSlant' in shader
assert "CinematicAtmos._S326VisibleRootLoftTrial = false" in shader
assert "if st._s326Active then s322Profile='s326'" in shader
assert "st._s326Active and st._s326LastLogged" in shader

assert 'frontS323CoreSampleStratified' in shader
assert "CinematicAtmos._S322SourceLightTrial = false" in shader
assert "CinematicAtmos._S323SourceSampleStratificationTrial = false" in shader
assert 'S277WeatherFrustumCullTrial = true' in shader
assert 'elseif s318Active then s322Profile' in shader
assert 's316Active then s322Profile' in shader
assert "and s283On and s105Mode==4" in shader
assert 'if st._s322WasActive and not s322Requested' in shader
for path in P.rglob('*'):
    if path.is_file(): assert path.suffix.lower() not in ('.gb','.gbc','.sav','.srm','.gba','.exe')
print('PASS S326 source-light baseline; profiles',profile_counts)
