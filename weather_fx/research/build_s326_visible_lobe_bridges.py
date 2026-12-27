#!/usr/bin/env python3
"""Derive storm-rooted, visibly connected Field8 under-cloud geometry.

NOT procedural random noise: original S316 3D lower lobes retain their authored
voxels; source upper VDB tissue owns the attachment sites. Nearest-source
morphology lofts the appendages across three nearly transparent missing layers.
Original 71 VDB source files and all S316 frames remain byte-identical.
This writes OFF-by-default derived S326 source only and requires visual review.
"""
import hashlib,json
from pathlib import Path
import numpy as np
from scipy import ndimage as ndi
ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'assets/front_cb_s316_private/field_8'
OUT=ROOT/'assets/front_cb_s326_private/field_8'
REPORT=ROOT/'research/S326_VISIBLE_LOBE_BRIDGE_QA.json'
OUT.mkdir(parents=True,exist_ok=True)
S=np.ones((3,3,3),dtype=np.int8)
recs=[]
def loft(a):
    b=a.copy()
    lower=a[5];upper=a[9]   # original cloud parent is **unchanged** at z9+
    sy,sx=np.where(lower>.09)
    assert len(sy)>0
    parent_mask=upper>.12
    assert parent_mask.any()
    near=ndi.distance_transform_edt(~parent_mask,return_indices=True)[1]
    py,px=near[0,sy,sx],near[1,sy,sx]
    lower_conf=lower[sy,sx]
    parent_conf=upper[py,px]
    distance=ndi.distance_transform_edt(~(lower>=.065))
    for z in (6,7,8):
        t=(z-5.)/4.
        # A parent-attached tubular loft. Each lower source voxel selects
        # its nearest actual upper density voxel -- no detached sky spheres.
        cy=np.clip(np.rint((1.-t)*sy+t*py).astype(np.int32),0,lower.shape[0]-1)
        cx=np.clip(np.rint((1.-t)*sx+t*px).astype(np.int32),0,lower.shape[1]-1)
        line=np.zeros_like(lower)
        weights=(.85*(1.-t)*lower_conf+.65*t*parent_conf+.10).astype('f4')
        np.maximum.at(line,(cy,cx),weights)
        line=ndi.gaussian_filter(ndi.maximum_filter(line,size=5),sigma=.8)
        # Loft uses exact source surface masks; no screen space, time noise,
        # 2D billboards, synthetic full-cloud wash, or camera position.
        l=ndi.gaussian_filter(lower,sigma=1.2+1.1*t)
        u=ndi.gaussian_filter(upper,sigma=1.9-.6*t)
        gate=.20+.80*np.exp(-(distance/(11.+7.*t))**2)
        b[z]=np.maximum(a[z],np.maximum(line,(1.-t)*l+t*u*gate))
    assert np.array_equal(a[:6],b[:6])
    assert np.array_equal(a[9:],b[9:])
    return b

def connectivity(a,threshold):
    mask=a[:11]>threshold
    labels,n=ndi.label(mask,structure=S)
    high_labels=np.unique(labels[9][mask[9]])
    high_labels=high_labels[high_labels>0]
    low_labels=labels[:6][mask[:6]]
    return float(np.isin(low_labels,high_labels).sum()/max(1,len(low_labels))),n
for path in sorted(BASE.glob('*.r16f')):
    raw=path.read_bytes();assert len(raw)==256*192*32*2
    a=np.frombuffer(raw,dtype='<f2').reshape(32,192,256).astype(np.float32)
    b=loft(a)
    original_u=b[9:].copy().astype('<f2')
    assert original_u.tobytes()==raw[9*192*256*2:]
    assert float(b.max())<2.0 and float(b.min())>=0.0 and np.isfinite(b).all()
    before={str(t):connectivity(a,t)[0] for t in (.10,.12,.14)}
    after={str(t):connectivity(b,t)[0] for t in (.10,.12,.14)}
    assert after['0.1']>=.99,(path,after)
    assert after['0.12']>=.99,(path,after)
    assert all(after[k]>=before[k]-0.001 for k in before)
    # S316 geometry remains untouched; S326 new bank owns the altered
    # seam slices 6/7/8, including copied original bottom slab slice 8.
    dest=OUT/path.name
    output=b.astype('<f2').tobytes()
    dest.write_bytes(output)
    recs.append({'frame':path.name,'source_sha256':hashlib.sha256(raw).hexdigest(),
                 'derived_sha256':hashlib.sha256(output).hexdigest(),
                 'upper_frames_z9_to31_bit_identical':True,
                 'lower_3d_lobes_z0_to5_bit_identical':True,
                 'remodeled_seam_slices':[6,7,8],
                 'previous_connectivity':before,'new_connectivity':after,
                 'percentage_above_point_one_by_seam_slice':[round(float((b[z]>.10).mean())*100,2) for z in [6,7,8]]})
assert len(recs)==8
REPORT.write_text(json.dumps({'checkpoint':'S326','trial_enabled_by_default':False,
    'root_method':'geodesic nearest-parent 3D source-determined loft',
    'original_VDB_and_S316_banks_unchanged':True,
    'source_upper_z9_to31_bit_identical':True,
    'visually_approved':False,'records':recs},indent=2)+'\n')
print('PASS S326 8 source-rooted lobe bridges; .10 min rooted',min(r['new_connectivity']['0.1'] for r in recs),'.12 min rooted',min(r['new_connectivity']['0.12'] for r in recs))
