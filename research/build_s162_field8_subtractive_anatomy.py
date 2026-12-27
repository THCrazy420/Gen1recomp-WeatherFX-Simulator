#!/usr/bin/env python3
"""S162 PRIVATE WMO-informed, source-conditioned subtractive Field8 anatomy.

OFFLINE geometry only. A real 112x112x120, true 3D density field, with no
camera or procedural movement at runtime. The original Field8/S113/VDB files
are neither mutated nor redistributed as source replacements. The resulting
atlas is a NON-APPROVED isolated candidate whose identity comes from the
source-located updraft anchors and original microstructure.

References: WMO Cloud Atlas Cb capillatus/incus; Guerrilla Nubis authoring;
SideFX Houdini Cloud Shape from Line/Billowy/Wispy and density profiles.
This does not perform CFD and does not synthesize independent weather cells.
"""
from __future__ import annotations
import hashlib, json
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter, maximum_filter, label

ROOT=Path(__file__).resolve().parent.parent
SRC=ROOT/'assets/front_cc0_cloudpack_s113/field8_cc0_reauthored_wmo_cb_connected.r16f'
OUT=ROOT/'assets/front_cb_s162_private/field8_subtractive_updraft_incusp.r16f'
METRICS=ROOT/'research/S162_FIELD8_SUBTRACTIVE_SOURCE_METRICS.json'
W=H=112; D=120

def soft(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)

def arr_bytes(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

s=np.fromfile(SRC,dtype='<f2').astype(np.float32).reshape((D,H,W))
assert s.shape==(120,112,112) and np.isfinite(s).all() and s.min()>=0 and s.max()<=1
src_hash=arr_bytes(SRC)
# These are the actual coherent S113 source roots, not independent locations
# chosen relative to the viewer, storm center offset or rainfall position.
base=gaussian_filter(np.mean(s[17:47],axis=0),sigma=5.0)
peaks=maximum_filter(base,size=19)
poss=sorted(np.argwhere((peaks==base)&(base>0.095)),key=lambda yx:-base[tuple(yx)])
roots=[]
for py,px in poss:
    if all((float(px)-r[0])**2+(float(py)-r[1])**2>16**2 for r in roots):
        roots.append((float(px),float(py),float(base[py,px])))
    if len(roots)>=4:break
if len(roots)<4:raise RuntimeError('Not enough actual updraft root columns for Field8: art must be redesigned')
# Field8-specific WMO storm grammar; DO NOT apply to another original VDB
# without independently determining its roots, width, altitude and shears.
# 0: dominant soaring tower; 1 and 2: growing lobe trains; 3: developing flank.
heights=[(20,109,7.9,13.4,1.00),(18,79,7.3,11.7,.74),
         (18,91,8.4,12.7,.86),(19,68,7.4,11.0,.65)]
zz,yy,xx=np.ogrid[:D,:H,:W]
zz=zz.astype(np.float32);yy=yy.astype(np.float32);xx=xx.astype(np.float32)
# Three-dimensional *authored shape* bounded by the original roots:
# updraft spines, varied overhanging cauliflower turrets and asymmetric caps.
sculpt=np.zeros((D,H,W),dtype=np.float32)
rng=np.random.default_rng(8088123)
# Band-limited, fully spatial 3D *shape displacement* (NOT camera noise).
macro=gaussian_filter(rng.normal(size=s.shape).astype('float32'),sigma=(3.5,3.7,3.6))
macro=macro/max(1.e-5,float(macro.std()))
meso=gaussian_filter(rng.normal(size=s.shape).astype('float32'),sigma=(1.6,1.9,1.8))
meso=meso/max(1.e-5,float(meso.std()))
shapeRough=np.clip(1+.145*macro+.065*meso,.70,1.36)
individual=[]
for i,((x0,y0,st),(z0,z1,r0,rpeak,strength)) in enumerate(zip(roots,heights)):
    # Source-rooted west-to-east wind shear; variations retain independent cells.
    xdrift=(13.0+2.3*i)*((zz-z0)/max(1.,z1-z0))**2
    ydrift=(-7.0+2.6*i)*((zz-z0)/max(1.,z1-z0))**2
    spineX=x0+xdrift+2.0*np.sin(zz*(.102+.006*i)+i*1.15)
    spineY=y0+ydrift+1.6*np.sin(zz*.117+i*2.2)
    zvar=soft(z0-5,z0+9,zz)*(1-soft(z1-6,z1+5,zz))
    width=r0+(rpeak-r0)*soft(z0+9,z1-19,zz)
    # Physically recognizable bulges and constrictions from distinct rising
    # thermal packets, not evenly extruded cylinders.
    width*=.89+.24*np.cos(.14*zz+i*.9)+.11*np.cos(.37*zz+i*2.1)
    ring=((xx-spineX)/np.maximum(4.0,width))**2+((yy-spineY)/np.maximum(4.0,width*(.80+.07*i)))**2
    support=zvar*(1-soft(.52,1.20,np.sqrt(ring)*shapeRough))
    local=np.array(support,dtype=np.float32,copy=True)
    # Billowing lobes along distinct 3D paths. The penumbra-shaped lobe edge
    # is not a stack of camera-facing cards or repeated same-width cylinders.
    zcs=np.arange(z0+12,z1+1,10.0+(i%2))
    for j,zc in enumerate(zcs):
        h=(zc-z0)/max(1,z1-z0)
        theta=(j*2.35 + i*1.23)
        cx=x0+(13.0+2.3*i)*h*h+np.cos(theta)*(5.0+4.5*h)+2.5*np.sin(zc*.102+i)
        cy=y0+(-7+2.6*i)*h*h+np.sin(theta)*(5.0+3.5*h)
        # Three axes vary independently, broad side-on lobes with a slender
        # upper overhang, not round balls glued to a straight stem.
        rx=(12.0+7*h)*(0.81+0.26*np.sin(j*1.71+i))
        ry=(9.8+7*h)*(0.82+0.23*np.cos(j*1.48+i))
        rz=7.0+3.7*(j%3)/2
        ell=((xx-cx)/rx)**2+((yy-cy)/ry)**2+((zz-zc)/rz)**2
        local=np.maximum(local,1-soft(.46,1.20,np.sqrt(ell)*shapeRough))
        # Secondary billow buds cling to the surface of the original spine.
        # Sub-billows vary in all three axes and are a non-GPU authored volume.
        for k in range(3):
            angle=theta+k*2.10+(i%2)*.22
            bx=cx+np.cos(angle)*rx*.72
            by=cy+np.sin(angle)*ry*.73
            bz=zc+(k-1)*3.25
            rr=(4.0+4.3*h)*(0.85+0.11*k)
            bud=((xx-bx)/rr)**2+((yy-by)/(rr*.87))**2+((zz-bz)/(rr*.8))**2
            local=np.maximum(local,.89*(1-soft(.40,1.19,np.sqrt(bud)*shapeRough)))
    sculpt=np.maximum(sculpt,local*strength)
    individual.append({'root_xyz':[round(x0,3),round(y0,3),z0],
       's113_base_density':round(st,5),'top_index':z1,'lobes':len(zcs)})
# Lateral ice anvil - attached to dominant upper column, NOT a separate
# 2D plane. Crosswinds create finite-height, variable-bottom, ragged-edged
# ice with a sheared fibrous fringe at the far downwind end.
x0,y0,_=roots[0]
ax=x0+21.0; ay=y0-7.0
xrel=xx-ax; yrel=yy-ay
# Source and shear define where the anvil grows. Positive x is downwind.
rad=np.sqrt((xrel/40.0)**2+(yrel/29.0)**2)
anvilFoot=1-soft(.61,1.16,rad*shapeRough)
# Strong downwind ice shoulder, while the upstream edge attaches to the
# taller root instead of being a perfectly symmetric flying saucer.
anvilFoot*=soft(-41.,-20.0,xrel) * (1.0-soft(28.,38.,xrel))
upperCore=gaussian_filter(s[80:111].mean(axis=0),sigma=4.5)
upperCore=upperCore/max(1e-5,float(upperCore.max()))
# The undersurface slopes and curves, with real 6-13 voxel thickness; no
# single horizontal clip surface, plate mesh or independent volume owner.
midZ=98.0-0.096*xrel+2.9*np.sin(yrel*.17+xrel*.045)
thick=7.2+3.5*(1-soft(.55,1.23,rad)) + 1.9*np.cos(yrel*.24)
heightShape=1-soft(.65,1.22,np.abs(zz-midZ)/np.maximum(thick,3.2))
# Fibres run downwind (x) and are coherent through the upper 3D ice, while
# source microstructure remains present; no global arbitrary opacity noise.
fibres=.76+.14*np.sin(yrel*.40+xrel*.047+zz*.26)+.10*np.sin(yrel*.93-xrel*.028+zz*.13)
upper=anvilFoot*heightShape*np.clip(fibres,.53,1.0)*(.47+.13*upperCore[None,:,:])
# Bridge from the original main shaft to the upper anvil locally in 3D.
bridgeRad=((xx-(x0+13.0))/18.)**2+((yy-(y0-3.5))/13.)**2+((zz-94.)/15.0)**2
bridge=.53*(1-soft(.35,1.23,np.sqrt(bridgeRad)))
# The wet lower root is ragged, real finite volumetric density and from the
# same field, not the separate flat Ns carrier. Keep Ns as another material
# for causality; don't claim it is a merged medium yet.
rootBand=soft(9.,18.,zz)*(1-soft(32.,49.,zz))
rootShape=soft(.035,.22,gaussian_filter(s,sigma=(1.1,2.,2.)))
rootTatter=.78+.12*np.sin(xx*.19+yy*.11+zz*.28)+.10*np.sin(yy*.36-zz*.21)
root=.36*rootBand*rootShape*rootTatter
# CRITICAL S162 change: genuine subtraction. The source parent is NOT
# unioned back by np.maximum(source, candidate). Clear dry notches between
# separate living towers and attenuate off-envelope original diffuse cover.
mask=np.clip(.07+.89*sculpt+.16*rootShape*rootBand,0.,1.)
# Constrain original source to actual authored body; preserve details near
# the roots and caps, eliminate broad mid-density haze elsewhere.
sourceDetail=s*mask
# 3D dry chasms placed between source-identified rising turrets: anisotropic
# finite bodies, not an x/y painted hole or an independent cloud object.
notches=[(roots[0][0]+7.5,(roots[0][1]+roots[2][1])*.5,57.,7.4,7.5,25.,.83),
         ((roots[0][0]+roots[3][0])*.5,roots[0][1]+5.0,72.,7.8,7.5,23.,.76),
         (roots[1][0]-2.,roots[1][1]+12.,48.,6.5,7.0,18.,.52)]
carve=np.ones_like(s)
for cx,cy,cz,rx,ry,rz,depth in notches:
    q=((xx-cx)/rx)**2+((yy-cy)/ry)**2+((zz-cz)/rz)**2
    carve*=1-depth*(1-soft(.48,1.30,np.sqrt(q)))
# No uncontrolled max(original, added) — this final density may be LOWER
# than the original in broad source diffuse regions and empty-space lanes.
volume=(sourceDetail*.66+sculpt*.59+root+upper+bridge)*carve
# Retain original minute volumetric detail in dense turrets, not all haze.
localMicro=gaussian_filter(s,sigma=(.75,1.1,1.1))-gaussian_filter(s,sigma=(2.5,3.,3.))
volume+=.35*localMicro*np.clip(sculpt,0,1)
# Edge fidelity/boundary safety: all faces zero to avoid rectangular cutoff;
# no artificial mid-volume plane. Preserve distinct input frame bytes.
horizontalEdge=np.minimum(np.minimum(xx,W-1-xx),np.minimum(yy,H-1-yy))
edge=soft(1.,8.,horizontalEdge)*soft(3.,10.,zz)*(1-soft(116.,119.,zz))
volume=np.clip(volume*edge,0.,1.)
assert np.isfinite(volume).all() and volume.min()>=0 and volume.max()<=1
# Actual source-subtraction proof and independent source SHA guard.
if not (np.mean(volume<s-.03)>.08 and np.mean(volume>s+.03)>.05):
    raise RuntimeError('not a genuine replacement with both erosion and authored enhancement')
if arr_bytes(SRC)!=src_hash: raise RuntimeError('original S113 source mutated')
OUT.parent.mkdir(exist_ok=True,parents=True)
volume.astype('<f2').tofile(OUT)
assert OUT.stat().st_size==D*H*W*2
sha=arr_bytes(OUT)
metrics={'stage':'S162 PRIVATE/UNAPPROVED; offline volumetric diagnosis, NOT native acceptance',
 'hypothesis':'subtractive source-conditioned 3D silhouette replacing S94 diffuse max-union at opt-in renderer gate',
 'references':['WMO cumulonimbus capillatus incus','Guerrilla Nubis voxel authoring','SideFX Houdini Cloud Shape from Line / Density Profile'],
 'shape_zyx':[D,H,W],'source_sha256':src_hash,'output_sha256':sha,
 'source_identity':'field_8 from actual S113 maxima; 10 original user VDB fields UNMODIFIED',
 'roots':individual,'removed_voxels_gt_0.03':int(np.count_nonzero(volume<s-.03)),
 'enhanced_voxels_gt_0.03':int(np.count_nonzero(volume>s+.03)),
 'original_mass':round(float(s.sum()),4),'output_mass':round(float(volume.sum()),4),
 'occupancy':{},'components':{}, 'altitude_by_ten':{},'boundary_max_density':{},
 'status':'OFF by default; no art approval; no release'}
for threshold in (.06,.10,.15,.25,.35,.50):
    for name,v in [('source',s),('trial',volume)]:
        key=f'{name}_gt_{threshold:.2f}'
        metrics['occupancy'][key]=float(np.mean(v>threshold))
        lab,n=label(v>threshold)
        c=np.bincount(lab.ravel())[1:]
        metrics['components'][key]={'number':int(n),'largest_fraction':float(c.max()/c.sum()) if len(c) else 0.,'voxel_count':int(c.sum())}
for i in range(0,D,10):
    metrics['altitude_by_ten'][str(i)]={'source_mass':float(s[i:i+10].sum()),'trial_mass':float(volume[i:i+10].sum()),
                                       'source_occupied_0.15':float(np.mean(s[i:i+10]>.15)),
                                       'trial_occupied_0.15':float(np.mean(volume[i:i+10]>.15))}
for name,v in [('source',s),('trial',volume)]:
    metrics['boundary_max_density'][name]=float(max(np.max(v[0]),np.max(v[-1]),np.max(v[:,:,0]),np.max(v[:,:,-1]),np.max(v[:,0,:]),np.max(v[:,-1,:])))
METRICS.write_text(json.dumps(metrics,indent=2)+'\n')
print(json.dumps({'source_sha256':src_hash,'output_sha256':sha,'metrics':metrics['occupancy'],'removed':metrics['removed_voxels_gt_0.03'],'enhanced':metrics['enhanced_voxels_gt_0.03'],'roots':individual,'boundary':metrics['boundary_max_density']},indent=2))
