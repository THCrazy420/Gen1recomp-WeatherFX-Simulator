#!/usr/bin/env python3
"""S247 private morphological test: reproducible actual 3D lobe/valley structure.

Source geometry, not an image sharpen/opacity patch or a deformation of prior smooth
volumes.  S244/S246 assets remain unchanged; S247 volumes are QA-only until native
Yellow/Crystal visual acceptance.  Run from any cwd; output relative to script.
"""
from pathlib import Path
import json, hashlib
import numpy as np
from scipy.ndimage import zoom, gaussian_filter, label

ROOT=Path(__file__).resolve().parent
OUT=ROOT/'assets/cloud_s247_relief';OUT.mkdir(parents=True,exist_ok=True)
NX,NY,NZ=128,72,128
z,y,x=np.ogrid[-1:1:complex(NZ), -1:1:complex(NY), -1:1:complex(NX)]
X=x.astype('float32');Y=y.astype('float32');Z=z.astype('float32')

def smooth(lo,hi,v):
    a=np.clip((v-lo)/(hi-lo),0,1)
    return a*a*(3-2*a)

def randnoise(seed,coarse,blur=.75):
    rng=np.random.default_rng(seed)
    a=rng.normal(size=coarse).astype('float32')
    if blur: a=gaussian_filter(a,blur,mode='reflect')
    interp=zoom(a,((NZ-1)/(coarse[0]-1),(NY-1)/(coarse[1]-1),(NX-1)/(coarse[2]-1)),order=3,mode='reflect',prefilter=True)
    interp=interp[:NZ,:NY,:NX].astype('float32')
    interp-=interp.mean();interp/=max(.0001,interp.std())
    return np.clip(interp,-2.2,2.2)

def make(family):
    rng=np.random.default_rng(24702 if family=='stratocumulus' else 24721)
    # union of many unequal, asymmetrically positioned 3D masses, not ellipses
    # extruded from XZ nor camera-facing cloud cards. Normalized support is a
    # signed-distance surrogate; only the final edge receives fine erosion.
    sdf=np.full((NZ,NY,NX),-12.,dtype='float32')
    lobes=[];voids=[]
    if family=='stratocumulus':
        # Connected quasi-horizontal rolls with varied curve and width, rising
        # independent turrets; no repeating spheres or uniform flat roof.
        for band in range(3):
            zb=(-.70,.01,.65)[band]
            for k in range(7):
                cx=-.88+k*.295+rng.uniform(-.10,.10)
                cz=zb+.16*np.sin(2.0*cx+band*1.7)+rng.uniform(-.10,.10)
                cy=-.22+rng.uniform(-.19,.16)+(.11 if band==1 else 0)
                sx=rng.uniform(.30,.44);sy=rng.uniform(.27,.43);sz=rng.uniform(.26,.42)
                lobes.append((cx,cy,cz,sx,sy,sz,rng.uniform(-.5,.5)))
                # Attached secondary cells; not their own disconnected billboards.
                for c in range(2):
                    dx=rng.uniform(-.17,.17);dz=rng.uniform(-.16,.16)
                    lobes.append((cx+dx,cy+sy*.59+rng.uniform(.01,.12),cz+dz,
                       rng.uniform(.13,.24),rng.uniform(.17,.25),rng.uniform(.13,.23),rng.uniform(-.7,.7)))
            # air cuts between connected roll crowns; channels open vertically.
            for k in range(4):
                cx=-.70+k*.43+rng.uniform(-.08,.08)
                cz=zb+rng.uniform(-.15,.15)
                voids.append((cx,.62,cz,rng.uniform(.14,.21),rng.uniform(.36,.47),rng.uniform(.16,.24)))
        for k in range(24):
            base=lobes[rng.integers(0,len(lobes))]
            bx,by,bz,rx,ry,rz,_=base
            lobes.append((bx+rng.uniform(-rx*.50,rx*.50),by+ry*.70+rng.uniform(-.04,.10),bz+rng.uniform(-rz*.50,rz*.50),
              rng.uniform(.075,.145),rng.uniform(.095,.18),rng.uniform(.07,.15),rng.uniform(-.8,.8)))
    else:
        # Three staggered broken mid-level bands. Cells overlap within patches,
        # but intervening air channels remain where the meteorology warrants.
        for band in range(3):
            b=-.65+band*.64
            for k in range(6):
                cx=-.88+k*.35+rng.uniform(-.085,.085)
                cz=b+.12*np.sin(cx*2.7+band)+rng.uniform(-.11,.11)
                cy=-.17+rng.uniform(-.16,.14)
                sx=rng.uniform(.22,.34);sy=rng.uniform(.19,.34);sz=rng.uniform(.17,.32)
                lobes.append((cx,cy,cz,sx,sy,sz,rng.uniform(-.8,.8)))
                for c in range(3):
                    lobes.append((cx+rng.uniform(-sx*.65,sx*.65),cy+sy*.49+rng.uniform(-.07,.08),cz+rng.uniform(-sz*.60,sz*.60),
                    rng.uniform(.10,.17),rng.uniform(.12,.21),rng.uniform(.11,.18),rng.uniform(-1.,1.)))
        for k in range(25):
            bx,by,bz,rx,ry,rz,_=lobes[rng.integers(0,len(lobes))]
            lobes.append((bx+rng.uniform(-rx*.4,rx*.4),by+ry*.75,bz+rng.uniform(-rz*.4,rz*.4),
             rng.uniform(.063,.11),rng.uniform(.075,.13),rng.uniform(.06,.12),rng.uniform(-1.,1.)))
        for band in range(2):
            zslot=-.33+band*.65
            for k in range(4):
                voids.append((-.65+k*.40,.47,zslot,rng.uniform(.12,.17),rng.uniform(.29,.39),rng.uniform(.11,.18)))
    for cx,cy,cz,sx,sy,sz,angle in lobes:
        cc=np.cos(angle);ss=np.sin(angle)
        dx=X-cx;dz=Z-cz
        dxr=(cc*dx+ss*dz)/sx
        dzr=(-ss*dx+cc*dz)/sz
        # raised shoulders are different heights even on a single parent roll.
        dist=np.sqrt(dxr*dxr+((Y-cy)/sy)**2+dzr*dzr)
        sdf=np.maximum(sdf,(1-dist)*min(sx,sy,sz)*1.85)
    # Subtract purposeful open-topped dry-air valleys; cannot hollow all of the
    # connected wet lower layer or erase actual large cloud footprints.
    for cx,cy,cz,sx,sy,sz in voids:
        dist=np.sqrt(((X-cx)/sx)**2+((Y-cy)/sy)**2+((Z-cz)/sz)**2)
        cut=(1-dist)*min(sx,sy,sz)*1.3
        # Smooth carve limited to upper cloud portions.
        sdf=np.minimum(sdf,np.where(Y>-.08,-cut,sdf))
    # Three genuinely volumetric frequency bands, with fractional domain warp.
    macro=randnoise(24751+(family=='altocumulus'),(6,5,6),.8)
    meso=randnoise(24761+(family=='altocumulus'),(14,9,14),.8)
    micro=randnoise(24771+(family=='altocumulus'),(32,19,32),.7)
    # Curvature-contingent erosion. Preserve cloud interiors; no arbitrary
    # global noise gain and no extra lobe spawned without the parent body.
    signed=sdf+(.018 if family=='stratocumulus' else .014)*macro + .011*meso + .004*micro
    rho=smooth(-.043,.070,signed).astype('float32')
    # Lower liquid water carrier exists only inside existing 3D support, not
    # as an unbounded or rectangular flat slab. Thin enough to leave valleys.
    root=(.10 if family=='stratocumulus' else .06)*smooth(-.73,-.47,Y)*(1-smooth(-.25,.03,Y))
    root_support=smooth(-.035,.095,sdf+.007*macro)
    rho=np.maximum(rho,root*root_support)
    # Cloud optical density extends into the body, protected against eroding
    # all the way through a connected larger support.
    rho=np.clip(rho*.96,0,1)
    active=rho>.085
    cc,n=label(active,structure=np.ones((3,3,3),dtype=int))
    counts=np.bincount(cc[cc>0].ravel())
    largest=(counts.max()/counts.sum()) if len(counts) else 0
    name=f'S247_{family}_lobes_valleys_{NX}x{NY}x{NZ}.r16f'
    path=OUT/name
    path.write_bytes(rho.astype('<f2').tobytes(order='C'))
    return rho,dict(family=family,shape=[NX,NY,NZ],bytes=path.stat().st_size,sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
        mean_density=round(float(rho.mean()),5),occupancy_0085=round(float(active.mean()),5),components=int(n),
        largest_connected_fraction=round(float(largest),5),lobe_count=len(lobes),carved_valleys=len(voids),file=name)

metrics=[]
if __name__=='__main__':
  for fam in ['stratocumulus','altocumulus']:
    rho,m=make(fam);print(json.dumps(m));metrics.append(m)
  doc={'status':'S247 RESEARCH ONLY; OFF DEFAULT; NOT VISUALLY APPROVED',
       'format':'R16F x-fastest, then y, then z; normalized [-1,+1] XYZ',
       'method':'3D union of unequal parent/child ellipsoidal lobe SDFs plus open-to-air carved valleys; world-XYZ macro/meso/micro erosions constrained to contours',
       'sources':metrics}
  (OUT/'S247_RELIEF_MANIFEST.json').write_text(json.dumps(doc,indent=2))
