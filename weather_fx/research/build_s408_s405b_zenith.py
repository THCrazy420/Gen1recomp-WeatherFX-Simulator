#!/usr/bin/env python3
"""Rebuild only S408 private zenith atlases from unchanged S405b source."""
from pathlib import Path
import numpy as np,hashlib,json
from build_s337_true_zenith import vertical_zenith
ROOT=Path(__file__).resolve().parents[1]
report=json.loads((ROOT/'research/S408_S405B_SOURCE_ZENITH_MANIFEST.json').read_text())
for item in report['frames']:
 density=(ROOT/item['density']).read_bytes()
 assert hashlib.sha256(density).hexdigest()==item['density_sha256']
 a=np.frombuffer(density,dtype='<f2').reshape(24,96,128).astype('f4')
 b=vertical_zenith(a).tobytes()
 assert hashlib.sha256(b).hexdigest()==item['zenith_sha256']
 dest=ROOT/item['zenith'];dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(b)
print('S408 matched zenith source reconstruction PASS',len(report['frames']))
