#!/usr/bin/env python3
"""PRIVATE S172: preserve S171 3D density; encode wet/ice PHASE separately.

The immutable original 71 frames are NOT parsed/written here. Re-execute the
S171 deterministic source generator in memory, assert its derived volume is
byte-for-byte identical to archived S171, and downsample a conservative
material fraction to a separate low-res 3D r16f texture. Phase never creates
cloud alpha/geometry by itself: visible material requires S171 density.
"""
from pathlib import Path
import hashlib,json,runpy,numpy as np
from scipy.ndimage import gaussian_filter
R=Path(__file__).resolve().parents[1]
CARRIER=R/'assets/front_cb_s171_private/field8_towers_sheared_ice_anvil.r16f'
PHASE=R/'assets/front_cb_s172_private/field8_ice_phase_56x56x60.r16f'
MET=R/'research/S172_FIELD8_PHASE_METRICS.json'
VDB=R/'assets/front_cb_vdb'
orig={str(p.relative_to(R)):hashlib.sha256(p.read_bytes()).hexdigest()
      for p in VDB.glob('field_*/frame_*.r16f')}
assert len(orig)==71, len(orig)
hash_carrier=hashlib.sha256(CARRIER.read_bytes()).hexdigest()
# S171 exposes distinct wet and ice arrays before their maximum composition.
state=runpy.run_path(str(R/'research/build_s171_field8_anvil_and_towers.py'))
assert hashlib.sha256(CARRIER.read_bytes()).hexdigest()==hash_carrier,'S171 composite unexpectedly changed'
wet=np.asarray(state['wet'],dtype=np.float32)
ice=np.asarray(state['ice'],dtype=np.float32)
shape=np.asarray(state['shape'],dtype=np.float32)
assert wet.shape==ice.shape==shape.shape==(120,112,112)
zz=np.arange(120,dtype=np.float32)[:,None,None]
def sm(a,b,x):
  t=np.clip((x-a)/(b-a),0,1)
  return t*t*(3-2*t)
# Classify source material independently of total density. Use fractional
# ice dominance, not Y alone, so an overshooting wet turret above the anvil
# does not become a solid ice cap. Never classify empty space as a cloud.
phase=ice/(ice+wet+.045)
phase*=sm(67,92,zz)*sm(.04,.18,shape)
phase=np.clip(phase,0,1)
# Coarse material field, avoiding category edge aliasing and texture waste.
# Box average over exact 2x2x2 source blocks yields 60x56x56 texels.
phase=gaussian_filter(phase,sigma=(.65,.80,.80))
low=phase.reshape(60,2,56,2,56,2).mean(axis=(1,3,5)).astype(np.float32)
assert low.shape==(60,56,56)
assert float(np.max(low))>.48 and float(np.sum(low>.35))>400, 'ice signal absent'
assert float(np.mean(low[:24]))<.0002,'ice material bled into basal cloud'
assert np.isfinite(low).all() and low.min()>=0 and low.max()<=1
PHASE.parent.mkdir(parents=True,exist_ok=True)
low.astype('<f2').tofile(PHASE)
assert PHASE.stat().st_size==60*56*56*2
assert {str(p.relative_to(R)):hashlib.sha256(p.read_bytes()).hexdigest()
      for p in VDB.glob('field_*/frame_*.r16f')}==orig
metrics={'status':'S172 PRIVATE, OFF, visual approval NOT claimed',
 'carrier_sha256_unchanged':hash_carrier,'phase_sha256':hashlib.sha256(PHASE.read_bytes()).hexdigest(),
 'phase_dims_zyx':[60,56,56],'phase_bytes':PHASE.stat().st_size,
 'phase_max':float(np.max(low)),'phase_mean':float(np.mean(low)),
 'phase_fraction_gt_0p35':float(np.mean(low>.35)),'phase_nonzero_upper_voxels':int(np.sum(low[40:]>.35)),
 'phase_basement_mean':float(np.mean(low[:24])),
 'original_vdb_count_hash_unchanged':len(orig),
 'note':'Supplemental volumetric material fraction, not a cloud-density source or second cloud owner.'}
MET.write_text(json.dumps(metrics,indent=2)+'\n')
print(json.dumps(metrics,indent=2))
