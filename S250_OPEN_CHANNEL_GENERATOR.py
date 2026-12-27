#!/usr/bin/env python3
"""S250 PRIVATE: true 3D open air channels + lower-face concavities.

Zero-additive-mass anatomy: preserves every S244 weather/cloud owner and VDB.
Channels penetrate locally to create actual visible negative space between
lobes, instead of only perturbing the too-dense foreground underside.
"""
import hashlib,json
from pathlib import Path
import numpy as np
from scipy.ndimage import label
from S249_UNDERSIDE_VALLEY_GENERATOR import make as make_undercut,smoother,NX,NY,NZ
ROOT=Path(__file__).resolve().parent
OUT=ROOT/'assets/cloud_s250_channels';OUT.mkdir(parents=True,exist_ok=True)
z,y,x=np.ogrid[-1:1:complex(NZ),-1:1:complex(NY),-1:1:complex(NX)]
X=x.astype('float32');Y=y.astype('float32');Z=z.astype('float32')

def make(family):
    lower,_=make_undercut(family)
    rng=np.random.default_rng(25017 if family=='stratocumulus' else 25028)
    voids=np.zeros((NZ,NY,NX),dtype='float32')
    n=9 if family=='stratocumulus' else 11
    for k in range(n):
        axis=int(rng.integers(0,2))
        major=X if axis==0 else Z;minor=Z if axis==0 else X
        begin=float(rng.uniform(-1.18,.55))
        reach=float(rng.uniform(.57,1.30) if family=='stratocumulus' else rng.uniform(.42,1.02))
        origin=float(rng.uniform(-.89,.89))
        wave=float(rng.uniform(.04,.13))
        ylean=float(rng.uniform(-.095,.095))
        phase=float(rng.uniform(0,6.28))
        freq=float(rng.uniform(3.1,7.5))
        center=origin+wave*np.sin(major*freq+phase+Y*.36)+ylean*Y
        width=float(rng.uniform(.052,.090) if family=='stratocumulus' else rng.uniform(.040,.071))
        taper=smoother((major-begin)/.16)*smoother((begin+reach-major)/.16)
        cross=smoother((width-np.abs(minor-center))/(width*.56))
        # Through-air notch remains open through the middle of the 3D deck;
        # it is not painted on a view-facing surface or attached to camera.
        vertical=smoother((Y+1.02)/.20)*(1-smoother((Y-.74)/.22))
        channel=(cross*taper*vertical).astype('float32')
        voids=np.maximum(voids,channel)
    # Selective wider pockets open into those trenches from below. They create
    # concavity at their intersection but never new condensate/cloud bodies.
    out=np.clip(np.maximum(lower*.62,voids),0,1).astype('float32')
    dense_middle=np.asarray(out[:,(Y[0,:,0]>=-.22)&(Y[0,:,0]<.22),:])
    lower_half=np.asarray(out[:,(Y[0,:,0]<-.2),:])
    raw=out.astype('<f2').tobytes(order='C')
    name=f'S250_{family}_open_channels_{NX}x{NY}x{NZ}.r16f'
    path=OUT/name;path.write_bytes(raw)
    # Synthetic broad connected cloud is used ONLY to detect accidental total
    # removal of cloud mass; no synthetic image substitutes for native QA.
    carrier=(np.abs(Y)<.60) & ((X*X*.75+Z*Z*.75)<1.40)
    carrier=np.broadcast_to(carrier,out.shape)
    sculpt=carrier & (out <.9)
    cc,ncc=label(sculpt,structure=np.ones((3,3,3),np.uint8))
    counts=np.bincount(cc[cc>0]);largest=counts.max()/counts.sum() if len(counts) else 0
    return dict(family=family,dim=[NX,NY,NZ],sha256=hashlib.sha256(raw).hexdigest(),
       filename=name,features=n,carried_connected_fraction=float(largest),
       through_fraction_gt07=float(np.mean(dense_middle>.7)),
       under_fraction_gt07=float(np.mean(lower_half>.7)),
       mean_channel=float(out.mean()),num_connected_components=int(ncc),
       bytes=len(raw))

if __name__=='__main__':
    results=[make(f) for f in ('stratocumulus','altocumulus')]
    print(json.dumps(results,indent=2))
    (OUT/'S250_CHANNEL_MANIFEST.json').write_text(json.dumps({
      'status':'PRIVATE TEST ONLY; NEVER DEFAULT OR AAA APPROVED',
      'method':'Real 3D through-air channels and lower-face pockets using S249 source input, subtractive density only',
      'results':results},indent=2))
