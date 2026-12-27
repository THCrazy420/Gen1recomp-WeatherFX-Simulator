#!/usr/bin/env python3
"""S321 provenance/geometry QA of ALL TEN original authored VDB families.

Read-only analysis; generate a complete baseline and warnings for actual source
anatomy (rather than inventing cloud art). The original 71 frames are never
written, cloned, resampled or silently replaced.
"""
import json, hashlib
from pathlib import Path
import numpy as np
from scipy import ndimage as ndi
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'assets/front_cb_vdb'
OUT=ROOT/'research/S321_ALL_TEN_ORIGINAL_VDB_QA.json'
fields=[]
expected={2:8,3:5,4:10,5:5,6:7,8:8,9:6,10:8,11:7,12:7}
for field,n_expected in expected.items():
    frames=sorted((SRC/f'field_{field}').glob('frame_*.r16f'))
    assert len(frames)==n_expected,(field,len(frames),n_expected)
    records=[]
    for f in frames:
        blob=f.read_bytes()
        assert len(blob)==128*96*24*2,(field,f,len(blob))
        a=np.frombuffer(blob,dtype='<f2').reshape(24,96,128).astype(np.float32)
        assert np.isfinite(a).all() and np.min(a)>=0 and np.max(a)<=1.01, f
        mask=a>.025
        labels,n=ndi.label(mask)
        if n:
            sizes=np.bincount(labels[mask],minlength=n+1)[1:]
            largest=float(sizes.max())/float(mask.sum())
        else: largest=1.0
        edge=float(max(a[:,:,0].max(),a[:,:,-1].max(),a[:,0,:].max(),a[:,-1,:].max()))
        occupied=np.nonzero(mask)
        bounds=[(int(v.min()),int(v.max())) if v.size else (0,0) for v in occupied]
        vweight=a.sum((1,2))
        mean_height=float(np.dot(np.arange(24),vweight)/max(1e-9,vweight.sum()))
        records.append({'file':f.name,'sha256':hashlib.sha256(blob).hexdigest(),
            'occupied_voxels':int(mask.sum()),'mass':round(float(a.sum()),2),
            'max_density':round(float(a.max()),6),
            'max_xy_atlas_edge':round(edge,6),'largest_component_fraction':round(largest,6),
            'source_center_height_slices':round(mean_height,4),'occupied_bounds_z_y_x':bounds})
    # This is diagnostic. Different cloud families may legitimately have multiple
    # separate pieces, soft thin plumes or precipitation gaps.
    flags=[]
    if any(x['max_xy_atlas_edge']>.025 for x in records):
        flags.append('noticeable authored-atlas edge clipping; investigate family-specific conditioning')
    if any(x['largest_component_fraction']<.3 for x in records):
        flags.append('source islands / disconnected systems; confirm intended multi-cell design')
    if any(x['occupied_voxels']<32 for x in records):
        flags.append('nearly empty authored frame; ensure valid time interpolation')
    fields.append({'field':field,'frame_count':len(frames),'frame_hashes':records,'source_warning_flags':flags})
    print('Field',field,'original frames',len(frames),'warnings',len(flags))
assert len(fields)==10 and sum(r['frame_count'] for r in fields)==71
OUT.write_text(json.dumps({'version':'S321 ten-family original VDB audit',
    'number_original_families':10,'number_original_frames':71,
    'originals_immutable':True,'release_approval':False,
    'thresholds_are_diagnostics_not_art_decisions':True,'families':fields},indent=2)+'\n')
print('PASS original source integrity/size/domain:',OUT)
