#!/usr/bin/env python3
"""S249 private research: asymmetrical LOWER-FACE 3D dry-air valleys.

An eroding/subtractive volume only. This is NOT a new cloud parent volume:
original S244/S248 owner, weather/coverage, upper source, and independent
storm VDB assets retain sole authority. Bytes are x-fastest R16F (z,y,x).
"""
from pathlib import Path
import hashlib,json
import numpy as np
from scipy.ndimage import label

ROOT=Path(__file__).resolve().parent
OUT=ROOT/'assets/cloud_s249_undercut';OUT.mkdir(exist_ok=True,parents=True)
NX,NY,NZ=128,72,128
z,y,x=np.ogrid[-1:1:complex(NZ),-1:1:complex(NY),-1:1:complex(NX)]
X=x.astype('float32');Y=y.astype('float32');Z=z.astype('float32')

def smoother(v):
    v=np.clip(v,0,1)
    return v*v*(3-2*v)

def make(fam):
    seed=249210 if fam=='stratocumulus' else 249222
    rng=np.random.default_rng(seed)
    mask=np.zeros((NZ,NY,NX),np.float32)
    count=0
    # Dry-air channels snake between connected lower-level cloud lobes. Long,
    # uneven trenches rather than overlaid spheres or a planar stipple filter.
    # Each feature is genuinely 3D: changing Y or Z changes the cavity shape.
    nc=7 if fam=='stratocumulus' else 9
    for k in range(nc):
        axis=int(rng.integers(0,2))
        center=float(rng.uniform(-.88,.88))
        start=float(rng.uniform(-1.13,.13))
        span=float(rng.uniform(.56,1.35) if fam=='stratocumulus' else rng.uniform(.38,1.05))
        width=float(rng.uniform(.060,.110) if fam=='stratocumulus' else rng.uniform(.041,.082))
        phase=float(rng.uniform(0,6.283));curvature=float(rng.uniform(.042,.14))
        bend_freq=float(rng.uniform(3.0,7.8))
        along=X if axis==0 else Z
        across=Z if axis==0 else X
        curve=center+curvature*np.sin(bend_freq*along+phase)+.034*np.sin(along*10+phase*.43)
        distance=np.abs(across-curve)
        taper=smoother((along-start)/.15)*smoother((start+span-along)/.17)
        depth=smoother((width-distance)/(.65*width))
        # Mouths are open toward the bottom but fade inside upper material.
        cy=float(rng.uniform(-.76,-.45));vr=float(rng.uniform(.34,.58))
        vy=np.exp(-((Y-cy)/vr)**2).astype('float32')
        # Local undercut edges have small asymmetric forks, NOT random global opacity.
        feature=(depth*taper*vy).astype('float32')
        mask=np.maximum(mask,feature)
        count+=1
    # Concave lower pockets between the channels. 3D ellipsoidal hollows are
    # uneven and nested inside their channel system, never added cloud bodies.
    for k in range(12 if fam=='stratocumulus' else 17):
        cx,cz=rng.uniform(-.95,.95,size=2)
        cy=float(rng.uniform(-.83,-.43))
        sx=float(rng.uniform(.095,.22));sz=float(rng.uniform(.095,.24))
        sy=float(rng.uniform(.28,.55))
        # Smooth raised cavity interiors / ragged shoulders with deterministic axes.
        dx=(X-cx)/sx;dz=(Z-cz)/sz
        q=np.sqrt(dx*dx+dz*dz+((Y-cy)/sy)**2)
        pocket=smoother((1.10-q)/.65)*float(rng.uniform(.65,.95))
        mask=np.maximum(mask,pocket.astype('float32'))
        count+=1
    # Do not punch through full sky or affect distant unrelated clouds:
    # shader applies this mask ONLY to the existing source's occupied material,
    # and uses the SAME resulting density for view AND solar probe.
    mask=np.clip(mask,0,1).astype('float32')
    name='S249_'+fam+'_undercut_'+str(NX)+'x'+str(NY)+'x'+str(NZ)+'.r16f'
    path=OUT/name
    raw=mask.astype('<f2').tobytes(order='C')
    path.write_bytes(raw)
    bottom=mask[:,(Y[0,:,0]<=-.28),:]
    high=mask[:,(Y[0,:,0]>=.45),:]
    statistics={
      'family':fam,'size':[NX,NY,NZ],'features':count,
      'volume_fraction_gt05':float(np.mean(mask>.5)),
      'underside_fraction_gt05':float(np.mean(bottom>.5)),
      'upper_fraction_gt05':float(np.mean(high>.5)),
      'mean_intensity':float(mask.mean()),'max':float(mask.max()),
      'sha256':hashlib.sha256(raw).hexdigest(),'bytes':len(raw),'path':name,
    }
    return mask,statistics

if __name__=='__main__':
    docs=[]
    for f in ('stratocumulus','altocumulus'):
        _,d=make(f);docs.append(d);print(json.dumps(d))
    (OUT/'S249_UNDERCUT_MANIFEST.json').write_text(json.dumps({
      'disposition':'PRIVATE RESEARCH; NEVER DEFAULT; S244 UNCHANGED',
      'purpose':'visible volumetric underside and lateral lower-cloud valleys, not a new full-body envelope',
      'layout':'(z,y,x) R16F, XYZ world sample; channel mask subtractive-only',
      'assets':docs},indent=2))
