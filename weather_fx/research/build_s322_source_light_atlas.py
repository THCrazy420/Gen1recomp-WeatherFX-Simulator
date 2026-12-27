#!/usr/bin/env python3
"""S322 physically source-driven directional light-opacity volumes.

Original VDB assets are NEVER changed. A directional optical-depth integral is
reconstructed offline in texture space for each authentic 3D source frame.
RGBA16F = optical column towards four upper-hemisphere diagonal directions
(+x,+z),(-x,+z),(+x,-z),(-x,-z). Runtime sun azimuth interpolates these
baked integrals; solar elevation scales their path length. This is NOT a
true angle-resolved dynamic light-cache; it is a bounded, source-registered
approximation designed for real-time cloud shaders, not a procedural overlay.
"""
from __future__ import annotations
import argparse, hashlib, json
from pathlib import Path
import numpy as np
from scipy import ndimage as ndi

ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'assets'
OUT=BASE/'front_s322_light_private'
REC=ROOT/'research/S322_SOURCE_LIGHT_ATLAS_QA.json'
SHA=lambda b:hashlib.sha256(b).hexdigest()
# Source (depth, row, column), output (depth,row,column,RGBA16F)
PROFILES={
  'original':('front_cb_vdb',128,96,24),
  's316':('front_cb_s316_private',256,192,32),
  's326':('front_cb_s326_private',256,192,32),
  's318':('front_cb_s318_private',128,96,24),
}
# Sun-facing integration offsets in source texture voxels per upward altitude
# step. Keeping all four azimuths symmetric prevents a camera-biased shading.
DIRECTIONS=((1,1),(-1,1),(1,-1),(-1,-1))

def source_to_light(a: np.ndarray) -> np.ndarray:
    assert a.ndim==3 and np.isfinite(a).all() and a.min()>=0
    z,h,w=a.shape
    assert h%2==0 and w%2==0
    reduced=a.reshape(z,h//2,2,w//2,2).mean(axis=(2,4))
    # A little prefiltering only for lighting avoids light-volume aliasing.
    # Important: this does NOT alter optical density, shape, or original art.
    reduced=ndi.gaussian_filter(reduced,(0.25,0.42,0.42),mode='nearest')
    yy,xx=np.meshgrid(np.arange(h//2,dtype='f4'),np.arange(w//2,dtype='f4'),indexing='ij')
    columns=[]
    for dx,dy in DIRECTIONS:
        col=np.zeros_like(reduced,dtype='f4')
        for level in range(z-2,-1,-1):
            # Semi-Lagrangian integral from the next slice along the upper ray.
            # 0.62 texel/slice is a documented coarse sun cone, not per-pixel
            # ray casting.  Linear interpolation conserves smooth contours.
            above=ndi.map_coordinates(col[level+1],(yy+dy*.62,xx+dx*.62),
                order=1,mode='constant',cval=0.0,prefilter=False)
            rho=ndi.map_coordinates(reduced[level+1],(yy+dy*.62,xx+dx*.62),
                order=1,mode='constant',cval=0.0,prefilter=False)
            col[level]=above+rho
        columns.append(col)
    out=np.stack(columns,axis=-1).astype('<f2')
    assert out.shape==(z,h//2,w//2,4)
    assert np.isfinite(out).all() and out.min()>=0
    return out

def build():
    receipts=[]
    n_orig=0
    for profile,(folder,w,h,d) in PROFILES.items():
        src=BASE/folder
        for fld in sorted(src.glob('field_*')):
            for frame in sorted(fld.glob('frame_*.r16f')):
                raw=frame.read_bytes()
                assert len(raw)==w*h*d*2,(profile,frame,len(raw))
                density=np.frombuffer(raw,dtype='<f2').reshape(d,h,w).astype('f4')
                light=source_to_light(density)
                dest=OUT/profile/fld.name/frame.name.replace('.r16f','.rgba16f')
                dest.parent.mkdir(parents=True,exist_ok=True)
                b=light.tobytes()
                dest.write_bytes(b)
                assert len(b)==d*(h//2)*(w//2)*8
                receipts.append(dict(profile=profile,source=str(frame.relative_to(ROOT)),
                    source_sha256=SHA(raw),light=str(dest.relative_to(ROOT)),
                    light_sha256=SHA(b),source_dim=[w,h,d],light_dim=[w//2,h//2,d],
                    min=float(light.min()),max=float(light.max()),sum=float(light.astype('f4').sum()),
                    monotone_up_violations=int(np.count_nonzero(np.diff(light.astype('f4'),axis=0)>1e-3))))
                n_orig+=(profile=='original')
    assert n_orig==71,('missing original field frames',n_orig)
    assert sum(a['profile']=='s316' for a in receipts)==8
    assert sum(a['profile']=='s326' for a in receipts)==8
    assert sum(a['profile']=='s318' for a in receipts)==7
    assert all(a['max']<=33. for a in receipts)
    result={'checkpoint':'S322','method':'four upward diagonal source optical-column integrals, RGBA16F',
        'sun_cone_texel_delta_per_vertical_slice':0.62,'screen_or_camera_dependency':False,
        'all_71_original_VDB_sources_unchanged':True,'profiles_count':{p:sum(x['profile']==p for x in receipts) for p in PROFILES},
        'records':receipts,'native_visual_approval':False}
    REC.write_text(json.dumps(result,indent=2)+'\n')
    print('PASS S322 source light atlases:',len(receipts),'source frames',sum(Path(ROOT/x['light']).stat().st_size for x in receipts),'bytes')

if __name__=='__main__':build()
