#!/usr/bin/env python3
"""S316: conservative 6-neighbour VDB connectivity repair of OFF-default S315 Field8.

Preserves all S312 original 24 R16F slices byte-for-byte. Repairs ONLY short
three-dimensional tissue discontinuities; safely suppresses tiny unrooted islands
instead of inventing a wide 2D lower shelf. Connectivity checked at both optics
thresholds (0.018/0.025) against source-owned upper atlas slices.
"""
from pathlib import Path
from scipy import ndimage as ndi
import numpy as np
import hashlib, json
ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'assets/front_cb_s315_private/field_8'
OUT=ROOT/'assets/front_cb_s316_private/field_8'
OUT.mkdir(parents=True,exist_ok=True)
struct=ndi.generate_binary_structure(3,1)

def connected_stats(a, threshold):
    mask=a>threshold
    labels,n=ndi.label(mask,structure=struct)
    seed=np.unique(labels[8:][mask[8:]])
    connected=np.isin(labels,seed)&mask
    lower=mask[:8]
    return labels,connected,mask,{
      'threshold':threshold,
      'lower_voxels':int(lower.sum()),
      'rooted_voxels':int(connected[:8].sum()),
      'fraction':round(float(connected[:8].sum()/max(1,lower.sum())),7)}

def patch_short_neck(a, p, q, level):
    # Continuation of nearby positive source, not an independent lobe or noise.
    p=np.asarray(p,dtype='f4');q=np.asarray(q,dtype='f4')
    q[0]=min(6.0,q[0])  # z7 is protected exact source seam; connect under it
    d=float(np.linalg.norm(p-q))
    for u in np.linspace(0,1,max(4,int(np.ceil(d*4)))):
        c=p*(1-u)+q*u
        lo=np.maximum(np.floor(c-2.0).astype(int),0)
        hi=np.minimum(np.ceil(c+2.0).astype(int)+1,np.asarray(a.shape))
        if lo[0]>=7:continue
        hi[0]=min(hi[0],7)
        if np.any(hi<=lo):continue
        zz,yy,xx=np.ogrid[lo[0]:hi[0],lo[1]:hi[1],lo[2]:hi[2]]
        rad2=(zz-c[0])**2+(yy-c[1])**2+(xx-c[2])**2
        # Distinct lobe-continuation neck, > optical threshold for six-neighbour
        # path; tighter than a 2-pixel radius. Ends attach to source tissue.
        neck=(level+.008)*np.exp(-rad2/(2*0.85**2))
        a[lo[0]:hi[0],lo[1]:hi[1],lo[2]:hi[2]]=np.maximum(
            a[lo[0]:hi[0],lo[1]:hi[1],lo[2]:hi[2]],neck)
    # Guarantee an actual axis-connected path at the numerical test level,
    # even after float16 quantisation, without modifying the original seam.
    start=np.rint(p).astype(int);finish=np.rint(q).astype(int)
    cur=start.copy()
    for axis in (0,1,2):
        while cur[axis]!=finish[axis]:
            cur[axis]+=1 if finish[axis]>cur[axis] else -1
            if cur[0]<7:a[tuple(cur)]=max(a[tuple(cur)],level+.009)
    if cur[0]<7:a[tuple(cur)]=max(a[tuple(cur)],level+.009)

def repair(a):
    a=a.astype('f4').copy()
    upper_before=a[8:].copy()
    actions=[]
    # Highest optical threshold first: a 0.025 seam must also be nonzero in
    # the softer 0.018 contour. Then iterate the latter only for small islands.
    for threshold in (.025,.018):
        for _ in range(4):
            labels,connected,mask,initial=connected_stats(a,threshold)
            disconnected=mask[:8]&~connected[:8]
            ids,counts=np.unique(labels[:8][disconnected],return_counts=True)
            if not len(ids):break
            any_fix=False
            # EDT supplies shortest 3D path to tissue *already connected* to
            # original upper source. No global fog/card support can be invented.
            dist,nearest=ndi.distance_transform_edt(~connected,return_indices=True)
            for ident,count in sorted(zip(ids,counts),key=lambda v:-v[1]):
                pts=np.argwhere(labels[:8]==ident)
                if not len(pts):continue
                di=dist[pts[:,0],pts[:,1],pts[:,2]]
                ix=int(di.argmin()); p=pts[ix];d=float(di[ix])
                q=nearest[:,p[0],p[1],p[2]]
                # A real root is at most three voxels away; prohibit long
                # horizontal stitches that resemble artificial basal shelves.
                if count>=100 and d<=3.2:
                    patch_short_neck(a,p,q,threshold)
                    actions.append(dict(level=threshold,voxels=int(count),distance=round(d,3),
                                        method='short_source_neck',start=p.tolist(),parent=q.tolist()))
                else:
                    # Tiny detached islands are unsupported by authored 3-D
                    # material: fade below the *lower* optical cut, not into
                    # opaque spatially detached puffs.
                    a[:8][labels[:8]==ident]=np.minimum(a[:8][labels[:8]==ident],.015)
                    actions.append(dict(level=threshold,voxels=int(count),distance=round(d,3),
                                        method='discard_unrooted_crumb'))
                any_fix=True
            if not any_fix:break
    a=np.clip(a,0,1).astype('<f2')
    assert np.array_equal(a[8:],upper_before.astype('<f2'))
    assert np.array_equal(a[7],a[8])
    for t in (.018,.025):
        _,_,_,stats=connected_stats(a.astype('f4'),t)
        if stats['fraction']<.9999:
            raise AssertionError(f"unrooted at {t}: {stats}")
    assert float(np.max(a[:,[0,-1],:]))<.019
    assert float(np.max(a[:,:,[0,-1]]))<.019
    return a,actions

records=[]
for file in sorted(BASE.glob('frame_*.r16f')):
    src=np.fromfile(file,'<f2').reshape((32,192,256))
    out,actions=repair(src)
    path=OUT/file.name;path.write_bytes(out.tobytes())
    records.append(dict(frame=file.name,original_source_hash=hashlib.sha256(src[8:].tobytes()).hexdigest(),
                        preserved_upper_24=bool(np.array_equal(src[8:],out[8:])),
                        whole_s316_hash=hashlib.sha256(path.read_bytes()).hexdigest(),
                        actions=actions,threshold_stats=[connected_stats(out.astype('f4'),t)[-1] for t in (.018,.025)]))
    print(file.name,'repairs',len(actions),'rooted',[(x['threshold'],x['fraction']) for x in records[-1]['threshold_stats']])
assert len(records)==8
(ROOT/'research/S316_CONNECTED_ROOT_QA.json').write_text(json.dumps({
    'version':'S316 / 8.5.7-dev.206','off_by_default':True,'art_approved':False,
    'topology':'source-connected 3D 6-neighbour','original_24_source_layers_preserved':True,
    'frames':records},indent=2)+'\n')
