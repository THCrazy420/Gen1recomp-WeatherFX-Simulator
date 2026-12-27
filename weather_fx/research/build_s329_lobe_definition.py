#!/usr/bin/env python3
"""Weather FX S329: source-rooted 3D underside definition (private experiment).

A filter of source OWNED VDB density, not invented card geometry: each edited
voxel's influence comes from original source-rooted S326 condensate in the SAME
height slice. Thin 3D roots become wider, with their source-prescribed holes,
asymmetry, and time sequence. Old upper cloud and root tips remain EXACTLY intact.
This is intentionally OFF by default and requires native visual acceptance.
"""
from __future__ import annotations
from pathlib import Path
import hashlib, json
import numpy as np
from scipy import ndimage as ndi

ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'assets/front_cb_s326_private/field_8'
OUT=ROOT/'assets/front_cb_s329_private/field_8'
RPT=ROOT/'research/S329_SOURCE_LOBE_DEFINITION_QA.json'
SHA=lambda b:hashlib.sha256(b).hexdigest()
S3=np.ones((3,3,3),dtype=np.uint8)

def anchored_fraction(a:np.ndarray, threshold:float)->float:
    near=(a[:11]>threshold)
    labels,_=ndi.label(near,structure=S3)
    roots=np.unique(labels[9][near[9]])
    roots=roots[roots>0]
    low=labels[:6][near[:6]]
    count=int(np.count_nonzero(low))
    return float(np.isin(low[low>0],roots).sum()/max(1,count))

def sculpt(a:np.ndarray)->np.ndarray:
    assert a.shape==(32,192,256)
    b=a.copy()
    # Strict high-density conservation: never expand fragments that have no
    # >=.14 source-root path to the original parent z9.
    labels,_=ndi.label(a[:11]>.14,structure=S3)
    parent=np.unique(labels[9][a[9]>.14]);parent=parent[parent>0]
    highroot=np.isin(labels,parent)
    for z in range(3,9):
        # Same-slice geometric thickening, never arbitrary new sky material.
        # No rectangular plane / 2D cloud card / independently moving voxel.
        dense=ndi.gaussian_filter(ndi.maximum_filter(a[z],size=5),sigma=0.95,mode='nearest')
        dist=ndi.distance_transform_edt(~(a[z]>.12))
        local_shell=.105*np.exp(-.30*dist*dist)
        candidate=np.minimum(.50,.95*dense+local_shell)
        eligible=ndi.binary_dilation(highroot[z],iterations=4)
        candidate=np.where(eligible,candidate,np.minimum(.139,candidate))
        b[z]=np.maximum(a[z],candidate)
    return b

records=[]
OUT.mkdir(parents=True,exist_ok=True)
for f in sorted(SRC.glob('frame_*.r16f')):
    original=f.read_bytes()
    assert len(original)==32*192*256*2
    a=np.frombuffer(original,dtype='<f2').reshape(32,192,256).astype('f4')
    b=sculpt(a)
    assert np.isfinite(b).all() and b.min()>=0 and b.max()<=max(1.,float(a.max()))
    assert b.shape==a.shape and np.array_equal(a[:3],b[:3]) and np.array_equal(a[9:],b[9:])
    assert np.all(b>=a-1e-6)
    before={str(t):anchored_fraction(a,t) for t in (.10,.12,.14)}
    after={str(t):anchored_fraction(b,t) for t in (.10,.12,.14)}
    # Source owns the shape: fill must be irregular and far from screen-wide.
    occ_before=float((a[3:9]>.12).mean())
    occ_after=float((b[3:9]>.12).mean())
    max_slice=max(float((b[z]>.12).mean()) for z in range(3,9))
    assert occ_after > occ_before*1.3,(f,occ_before,occ_after)
    assert occ_after < .17 and max_slice<.22,(f,occ_after,max_slice)
    assert after['0.12']>=.98,(f,after)
    assert after['0.1']>=.98,(f,after)
    assert min(after.values()) >= min(before.values())-.001,(f,before,after)
    raw=b.astype('<f2').tobytes()
    (OUT/f.name).write_bytes(raw)
    assert raw[:3*192*256*2]==original[:3*192*256*2]
    assert raw[9*192*256*2:]==original[9*192*256*2:]
    records.append({'frame':f.name,'source_hash':SHA(original),'new_hash':SHA(raw),
       'source_lower_tip_z0_to2_identical':True,'source_parent_z9_to31_identical':True,
       'edited_layers':[3,4,5,6,7,8],
       'mean_density_gain_z3_to8':round(float(b[3:9].sum()/max(1.,a[3:9].sum())),5),
       'visible_occupancy_before':round(occ_before,6),'visible_occupancy_after':round(occ_after,6),
       'max_visible_slice_occupancy':round(max_slice,6),
       'parent_connected_before':before,'parent_connected_after':after})
assert len(records)==8
rpt={'checkpoint':'S329','description':'original-source-owned connected lobe definition; not camera sprites or full-slab opacity',
     'original_frames_unchanged':True,'S326_frames_unchanged':True,'OFF_by_default':True,'AAA_approved':False,
     'records':records}
RPT.write_text(json.dumps(rpt,indent=2)+'\n')
print('PASS S329',len(records),'native-density volumes; mean area increase',round(sum(r['visible_occupancy_after']/r['visible_occupancy_before'] for r in records)/len(records),2),'min rooted',round(min(r['parent_connected_after']['0.12'] for r in records),5))
