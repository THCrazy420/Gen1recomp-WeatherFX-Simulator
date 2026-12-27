#!/usr/bin/env python3
"""S314: 3D source-conditioned heterogeneous low-cloud groups; OFF by default.

NOT a CFD solver or AAA art, and never changes user original VDB data. A diagnosis-
driven alternative to S312's largely constant falloff below the original base.
The local downward reach and lateral shape derive from uneven original VDB
condensate peaks, not a column-wise bottom-height clipping operation.
"""
from pathlib import Path
import hashlib, json
import numpy as np
from scipy import ndimage as ndi
R=Path(__file__).resolve().parents[1]
IND=R/'assets/front_cb_s312_private/field_8'
OUT=R/'assets/front_cb_s314_private/field_8'
OUT.mkdir(parents=True,exist_ok=True)
YY,XX=np.mgrid[:192,:256]

def roots(upper):
    m=ndi.gaussian_filter(np.max(upper[0:7].astype('f4'),axis=0),sigma=(4.1,4.8),mode='constant')
    spots=np.argwhere((m >= ndi.maximum_filter(m, size=37, mode='constant')-1e-6)&(m>0.095))
    cand=sorted(((float(m[y,x]),int(x),int(y)) for y,x in spots),key=lambda k:-k[0])
    out=[]
    for strength,x,y in cand:
      if not (24<x<229 and 23<y<170):continue
      if any((x-xx)**2+(y-yy)**2<33**2 for _,xx,yy in out):continue
      out.append((strength,x,y))
      if len(out)==6:break
    assert len(out)>=3,out
    return out

def generate(a):
    assert a.shape==(32,192,256)
    out=a.copy()
    original=out[8:].astype('f4')
    base=original[0]
    source=ndi.gaussian_filter(np.maximum(0,0.32*original[0]+0.38*original[1]+0.30*original[2]),sigma=0.65,mode='constant')
    root_data=roots(original)
    support=ndi.gaussian_filter(np.max(original[0:7],axis=0),sigma=1.8,mode='constant')
    gate=np.clip((support-0.008)/0.086,0,1)
    gate=gate*gate*(3-2*gate)
    groups=[]
    for rank,(peak,x,y) in enumerate(root_data):
        ax=15+7*(rank%3)+8*min(1.0,peak/0.34)
        ay=11+3*((rank*2)%4)+9*min(1.0,peak/0.34)
        angle=0.12*(x-128)/100 +0.45*(y-96)/90 + rank*0.23
        co,si=np.cos(angle),np.sin(angle)
        dx,dy=XX-x,YY-y
        u= co*dx+si*dy
        v=-si*dx+co*dy
        broad=np.exp(-.70*((u/ax)**2+(v/ay)**2)).astype('f4')
        depthReach=[6.6,4.5,5.5,3.5,6.0,4.2][rank]*(.86+.34*min(1.0,peak/.35))
        groups.append((broad,depthReach,x,y,rank,peak))
    for z in range(8):
        depth=7-z
        if z==7:
            out[z]=a[8]   # provable seam equivalence
            continue
        if z==0:
            out[z]=0  # full vertical boundary fade
            continue
        # A source-preserving attachment field, but NOT one horizontal
        # base-density layer repeated through a whole vertical prism.
        mass=np.zeros((192,256),dtype='f4')
        for broad,reach,cx,cy,rank,peak in groups:
            # A continuous tilted 3-D trajectory, NOT a repeated XY stripe.
            xdrift=((cx-128)/128.0*1.10 + .32*np.sin(rank*1.7)) * depth
            ydrift=((cy-96)/96.0*.95 + .20*np.cos(rank*1.3)) * depth
            # Each lower altitude borrows a DIFFERENT real source-VDB
            # altitude, preserving 3D tissue/cavities instead of one XY
            # pattern replicated through z (the S307 stripe failure).
            sliceIndex=min(6,max(0,int(round(depth*.85+rank*.29))))
            source3d=np.maximum(.30*source+.70*original[sliceIndex],0)
            shiftFactor=1.0+0.16*depth
            moved=ndi.shift(source3d,shift=(ydrift*shiftFactor,xdrift*shiftFactor),order=1,mode='constant',prefilter=False)
            # Weak material at foot of shallow secondary cells, large ragged
            # lower cloud pockets under mature source-dense updraft cells.
            vertical=np.exp(-.80*(depth/reach)**2)
            # A bent ellipsoidal source fragment, contoured by the ORIGINAL
            # density source above; varying x/y layout and down-depth travel.
            group=np.clip(moved*1.28,0,1)*broad*vertical
            mass=np.maximum(mass,group)
        # At z6 all source-rooted cloudlets attach to the EXACT z7 original.
        # Connected field quickly falls off at depth to expose isolated ragged
        # hanging fragments in lower layers; never a per-column clip/stripe.
        near=np.exp(-.78*depth*depth)
        baseConnection=base*near
        # Optical parent material remains the same, no shader opacity gain.
        # Smooth 3-D descending/returning envelope; the strongest accessory
        # mass sits several voxels BELOW, not directly at the original seam.
        # Prevent the one-slice 4x density seam exposed by the first offline
        # version of this experiment.
        volumetric=.60*np.sin(np.pi*depth/7.0)**1.6
        val=np.maximum(baseConnection,mass*volumetric)*gate
        out[z]=np.clip(val,0,1)
    b=out.astype('<f2')
    assert np.array_equal(b[8:],a[8:])
    assert np.array_equal(b[7],a[8])
    assert float(b[0].max())==0
    outer=float(max(b[:,:,0].max(),b[:,:,-1].max(),b[:,0,:].max(),b[:,-1,:].max()))
    assert outer<.018,outer
    for z in range(1,7):assert np.all(b[z][gate<1e-6] <.001)
    return b,root_data,{'max_boundary_density':outer,'original_24_slices_unchanged':True,
                        'source_join_max_abs_error':float(np.max(np.abs(b[7].astype('f4')-b[8].astype('f4')))),
                        'lower_layer_mass':[round(float(b[z].astype('f4').sum()),2) for z in range(8)]}

ledger=[]
for p in sorted(IND.glob('frame_*.r16f')):
    a=np.fromfile(p,'<f2').reshape(32,192,256)
    b,roots_data,metrics=generate(a)
    dest=OUT/p.name;dest.write_bytes(b.tobytes())
    assert len(dest.read_bytes())==32*192*256*2
    ledger.append({'name':p.name,'S312_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),
                   'S314_sha256':hashlib.sha256(dest.read_bytes()).hexdigest(),
                   'roots':roots_data,**metrics})
    print(p.name,'old',int(a[:8].astype('f4').sum()),'new',int(b[:8].astype('f4').sum()),'pannus',metrics['lower_layer_mass'])
(R/'research/S314_SOURCE_ROOTED_PANNUS_LEDGER.json').write_text(json.dumps({'version':'S314','not_approved':True,'base':'S313','fields':ledger},indent=2))
