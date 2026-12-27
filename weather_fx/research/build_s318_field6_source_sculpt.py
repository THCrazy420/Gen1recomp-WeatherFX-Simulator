#!/usr/bin/env python3
"""S318: optional coherent Field-6 3D source repair, no original VDB edits.

Existing S294 Field6 128x96x24 conditioned VDB is the input, not a generic
cloud template. Soften undersampled hairline spikes, give authored condensate
short horizontal lobe coherence, taper atlas edge clipping while preserving
independently rooted young cells. Previous source stays byte-identical.
"""
from pathlib import Path
import numpy as np
from scipy import ndimage as ndi
from hashlib import sha256
import json
R=Path(__file__).resolve().parents[1]
SRC=R/'assets/front_cb_s294_private/field_6'
ORIGINAL=R/'assets/front_cb_vdb/field_6'
OUT=R/'assets/front_cb_s318_private/field_6';OUT.mkdir(parents=True,exist_ok=True)
Z,Y,X=np.ogrid[0:24,0:96,0:128]

def ss(t):
 t=np.clip(t,0,1);return t*t*(3-2*t)

def make(src):
 orig=src.astype('f4')
 # Filament-thin towers collapse in repeated 32-tap view integration;
 # transport local authored density within each *actual* 3-D source cell.
 # No camera-facing sprites and no new density outside parent support.
 near=ndi.gaussian_filter(orig,sigma=(.56,.95,1.05),mode='constant')
 regional=ndi.gaussian_filter(orig,sigma=(1.3,2.6,2.8),mode='constant')
 # The high-level material needs real 3D neighbour support; isolated needle
 # samples lose weight without disturbing broad original VDB lobes.
 island=ss((regional-.004)/.027)
 reinforced=orig*.30+near*.70
 upperInfluence=ss((Z-8.)/8.)
 out=reinforced*(1.-upperInfluence*.52*(1.-island))
 # At the authored XY atlas perimeter the old Field6 produced hard rectangular
 # slabs. Fade only within five voxels, *inside* the existing bounded source.
 edge=np.minimum.reduce(np.broadcast_arrays(X,127-X,Y,95-Y))
 edgeProfile=ss((edge-.2)/5.4)
 out*=edgeProfile
 # Protect the 3D basal contact: a donor's connected lower tissue is never
 # artificially erased by top-specific unsupported filament treatment.
 lower=ss((6.-Z)/4.)
 out=np.maximum(out,orig*.85*lower*edgeProfile)
 # All 24 original slice positions and original frame timing remain unchanged.
 out=np.clip(out,0.,1.)
 return out.astype('<f2')

def metrics(a):
 a=a.astype('f4')
 labs,n=ndi.label(a>.025,structure=ndi.generate_binary_structure(3,1))
 seeds=np.unique(labs[:5][a[:5]>.025]);rooted=np.isin(labs,seeds)&(labs>0)
 occupied=a>.025
 return {'sum_density':round(float(a.sum()),2),
         'max_boundary':round(float(max(a[:,:,0].max(),a[:,:,-1].max(),a[:,0,:].max(),a[:,-1,:].max())),6),
         'rooted_fraction':round(float((rooted&occupied).sum()/max(1,occupied.sum())),6),
         'components':int(n),'occupied':int(occupied.sum()),
         'vertical_density_mean':[round(float(x),4) for x in np.sum(a,axis=(1,2))]}
frames=[]
for f in sorted(SRC.glob('frame_*.r16f')):
 a=np.fromfile(f,'<f2').reshape(24,96,128)
 b=make(a)
 path=OUT/f.name;path.write_bytes(b.tobytes())
 before,after=metrics(a),metrics(b)
 assert before['max_boundary']>.025 and after['max_boundary']<=.0001, (f,before,after)
 assert .52*before['sum_density']<after['sum_density']<1.35*before['sum_density']
 assert after['rooted_fraction']>.995
 assert np.isfinite(b).all() and b.min()>=0
 assert np.any(b!=a)
 orig=(ORIGINAL/f.name)
 frames.append({'name':f.name,'original_author_VDB_sha256':sha256(orig.read_bytes()).hexdigest(),
                'parent_conditioned_sha256':sha256(f.read_bytes()).hexdigest(),
                'output_sha256':sha256(path.read_bytes()).hexdigest(),
                'before':before,'after':after})
 print(f.name,'rooted',after['rooted_fraction'],'boundary',before['max_boundary'],'->',after['max_boundary'],
       'mass',before['sum_density'],'->',after['sum_density'])
assert len(frames)==7
(R/'research/S318_FIELD6_SOURCE_QA.json').write_text(json.dumps({
 'version':'S318 / 8.5.7-dev.208','visual_approved':False,'experimental_off_default':True,
 'source_originals_preserved':True,'frames':frames},indent=2)+'\n')
