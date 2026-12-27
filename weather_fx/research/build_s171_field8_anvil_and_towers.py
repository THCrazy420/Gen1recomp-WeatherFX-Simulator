#!/usr/bin/env python3
"""S171 PRIVATE / Field8 ONLY: replace S170's near-round top with independently
source-rooted cumuliform heads and a wind-sheared, finite-thickness ice anvil.

This is a bounded 3-D anatomy experiment, not CFD, a universal cloud prefab,
or an art-approved optical model. The 8 animated original VDB derivatives stay
immutable; the engine still samples them at the same registered world XYZ.
"""
from pathlib import Path
import json, hashlib, re
import numpy as np
from scipy.ndimage import gaussian_filter, label

R=Path(__file__).resolve().parents[1]
SRC=R/'assets/front_cb_s170_private/field8_mesoscale_envelope.r16f'
OUT=R/'assets/front_cb_s171_private/field8_towers_sheared_ice_anvil.r16f'
MET=R/'research/S171_FIELD8_TOWERS_ICE_METRICS.json'
F=R/'assets/front_cb_vdb/field_8'
FRAMES=sorted(F.glob('frame_*.r16f'))
assert len(FRAMES)==8
before={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in FRAMES}
D,H,W=120,112,112
s170=np.fromfile(SRC,dtype='<f2').astype('f4').reshape(D,H,W)
roots=json.loads((R/'research/S170_FIELD8_ENVELOPE_METRICS.json').read_text())['root_positions']
assert len(roots)==3
assert re.search(r'\[8\]\s*=\s*\{dims=\{443,104,598\}',(R/'lib/voxel_atmos/UserCbFieldData.lua').read_text())
zz,yy,xx=np.ogrid[:D,:H,:W]
zz=zz.astype('f4');yy=yy.astype('f4');xx=xx.astype('f4')
def sm(a,b,v):
    t=np.clip((v-a)/max(1e-6,b-a),0,1)
    return t*t*(3-2*t)
def ell(cx,cy,cz,rx,ry,rz):
    return np.sqrt(((xx-cx)/rx)**2+((yy-cy)/ry)**2+((zz-cz)/rz)**2)

# Introduce an anisotropic three-scale boundary perturbation, not a uniform
# density multiplier. The source-root trajectories are the S170 trajectories.
rng=np.random.default_rng(1710808)
coarse=gaussian_filter(rng.normal(size=(D,H,W)).astype('f4'),(5.1,5.7,6.4))
mid=gaussian_filter(rng.normal(size=(D,H,W)).astype('f4'),(2.0,2.5,2.7))
fine=gaussian_filter(rng.normal(size=(D,H,W)).astype('f4'),(.90,1.20,1.40))
coarse/=max(1e-6,float(coarse.std()))
mid/=max(1e-6,float(mid.std()))
fine/=max(1e-6,float(fine.std()))
edge_mod=np.clip(1+.115*coarse+.060*mid+.022*fine,.64,1.42)

# Liquid/wet updrafts: three distinguishable source-rooted heads, each with
# different terminal height and real three-dimensional pockets of dry air.
# Their bases are inherited from S170 and need no fictional new condensate.
heads=np.zeros((D,H,W),dtype='f4')
T=[(111.,16.,-12.,.95),(97.,-16.,-3.,.83),(86.,12.,9.,.71)]
wet_voxels=[]
for i,r in enumerate(roots):
    top,vx,vy,strength=T[i]
    h=np.clip((zz-12)/(top-12),0,1)
    cx=r['x']+vx*sm(.04,.93,h)+2.4*np.sin(8.*h+1.9*i)*h
    cy=r['y']+vy*sm(.09,.89,h)+1.9*np.cos(6.*h+1.3*i)*h
    rx=(11.5+2.5*sm(20,58,zz)-1.5*sm(78,103,zz))*(1.+.12*np.sin(zz*.23+i*2.1))
    ry=(10.5+2.7*sm(20,61,zz)-1.9*sm(77,102,zz))*(1.+.11*np.sin(zz*.19+i*1.4))
    dist=np.sqrt(((xx-cx)/rx)**2+((yy-cy)/ry)**2)
    plume=(1-sm(.54,1.17,dist*edge_mod))*sm(9,27,zz)*(1-sm(top-8,top+3,zz))*.77*strength
    head=plume
    heights=([.52,.61,.69,.76,.84,.92] if i==0 else [.47,.58,.72,.86] if i==1 else [.46,.61,.75,.88])
    for j,f in enumerate(heights):
        cz=12+(top-12)*f
        # Convective turrets are unevenly staggered around the SOURCE-derived
        # path, never a ring of identical spheres or a camera-facing billboard.
        ang=1.28+j*2.01+i*1.67
        hf=float(f)
        xc=float(r['x']+vx*sm(.04,.93,hf)+2.4*np.sin(8*hf+1.9*i)*hf+np.cos(ang)*(4+5*hf))
        yc=float(r['y']+vy*sm(.09,.89,hf)+1.9*np.cos(6*hf+1.3*i)*hf+np.sin(ang)*(3+5*hf))
        ax=8.0+3.6*hf+(j%3)*.9
        ay=7.2+3.1*hf+(j%2)*1.4
        az=5.9+2.9*hf
        bulb=(1-sm(.42,1.15,ell(xc,yc,cz,ax,ay,az)*edge_mod))*(.76+.06*np.sin(j+2*i))*strength
        head=np.maximum(head,bulb)
        for k in range(2):
            aa=ang+1.4+k*2.3
            bcx=xc+np.cos(aa)*ax*.66
            bcy=yc+np.sin(aa)*ay*.68
            bud=(1-sm(.49,1.17,ell(bcx,bcy,cz+(k-.5)*2.3,ax*.65,ay*.60,az*.65)*edge_mod))*(.51+.06*k)*strength
            head=np.maximum(head,bud)
    heads=np.maximum(heads,head)
    wet_voxels.append(int((head[70:99]>.13).sum()))

# Mature turbulent entrainment: subtract dry pockets ONLY in the lofted liquid
# region; the basal connectors inherited from S170 below z=57 stay connected.
entrain=np.ones((D,H,W),dtype='f4')
for cx,cy,cz,rx,ry,rz,depth in [
 (52,39,75,8,9,15,.82),(59,58,69,8,11,14,.90),
 (53,72,78,10,8,14,.71),(38,35,91,7,8,9,.55)]:
    dry=1-sm(.42,1.20,ell(cx,cy,cz,rx,ry,rz)*edge_mod)
    entrain*=1-depth*dry
heads*=entrain

# Replace the former upper smooth cap, not MAX it underneath a new shape.
# S170 supplies full connected native-root wet mass at low/middle altitudes.
# z=54-79 transitions to distinctly lobed towers; above z=84 S170's round
# dome is completely removed, making a new, genuinely volumetric glaciation.
blend=sm(53,83,zz)
wet=s170*(1-blend)+heads*blend
# Downwind is in source-local horizontal axes; axis unchanging with camera.
# Anvil attaches to primary head near its cessation / the tropopause level.
r0=roots[0]
anchorX=float(r0['x']+14.)
anchorY=float(r0['y']-10.)
windX,windY=.86,-.51
along=(xx-anchorX)*windX+(yy-anchorY)*windY
cross=-(xx-anchorX)*windY+(yy-anchorY)*windX
alongNorm=np.clip(along/51,0,1)
# Broad dense glaciated entry transitions into a fanning, lightweight fibrous
# downwind sheet. The sheet has a finite true 3-D varying thickness (2-11
# voxels) and holes, not a 2-D decal or symmetric disk.
width=12.0+15.0*sm(2,47,along)
longmask=sm(-16,-3,along)*(1-sm(42,54,along))
edge=1-sm(.64,1.10,abs(cross)/(width+1e-4))
coreThickness=8.2*(1-sm(6,46,along))+2.2
midZ=101.5+0.061*along+1.3*np.sin(along*.13+cross*.06)+.7*np.sin(cross*.28)
vertical=1-sm(.44,1.22,abs(zz-midZ)/(coreThickness+1e-4))
baseIce=longmask*edge*vertical*(.18+.32*(1-sm(3,43,along)))
# Multiple non-identical sheared ice ribbons. Striations are geometric
# channels and taper at ends; varying widths, gentle height and lateral
# meanders; no common rounded rim or identical radial branches.
ice=baseIce.astype('f4')
filament_report=[]
for k,f in enumerate((-.89,-.66,-.46,-.25,-.06,.16,.38,.59,.82)):
    start=4.5+(k%3)*2.7
    finish=34.5+(k%4)*4.4+(k%2)*2.0
    q=np.clip((along-start)/max(1.,finish-start),0,1)
    center=(f*(9+15*sm(1,47,along))
            + (1.1+.13*k)*np.sin(along*(.11+.005*k)+k*.87)*q)
    fw=2.4+1.5*(1-q)+.16*(k%3)
    rail=(1-sm(.55,1.25,abs(cross-center)/fw))
    rail*=sm(start-5,start+2,along)*(1-sm(finish-7,finish+1,along))
    strandZ=midZ+.8*np.sin(along*.19+k*.77)+.45*f*np.cos(cross*.12)
    thick=3.0+1.9*(1-q)
    rail=rail*(1-sm(.51,1.18,abs(zz-strandZ)/thick))
    # Preserve a small amount of microfibrillar roughness at the boundary;
    # weak modulation of optical density alone would not break a round cap.
    rail*=np.clip(1-.070*mid-.032*fine,.62,1.15)
    ice=np.maximum(ice,.43*rail)
    filament_report.append({'rail':k,'start':start,'finish':finish,'fan':f,'width':fw if isinstance(fw,float) else 'variable'})

# Transition bulb joins primary cumuliform updraft; a small transient
# overshooting-top suggestion is SOURCE aligned and not a floating disk.
neck=(1-sm(.38,1.17,ell(anchorX-3.6,anchorY+2.3,96.0,10.0,10.9,13.5)*edge_mod))*.59
overshoot=(1-sm(.36,1.23,ell(anchorX-5.1,anchorY+3.9,106.7,6.4,7.3,6.2)*edge_mod))*.41
ice=np.maximum(ice,np.maximum(neck,overshoot))
# Very thin downwind trailing feather at slightly different levels.
for k in range(4):
    cy=(-13+8*k)+.12*np.maximum(along,0)*(-1 if k%2 else 1)
    d=np.sqrt(((cross-cy)/(2.1+.3*k))**2+
              ((zz-(99.6+.039*along+.7*k))/(2.4+.4*(k%2)))**2)
    feather=(1-sm(.38,1.08,d))*(sm(23,30,along))*(1-sm(43-k,50-k,along))
    ice=np.maximum(ice,feather*.25)

shape=np.maximum(wet,ice)
# All 6 faces must be strictly dry (alpha cannot reveal texture atlas box).
edgeXYZ=np.minimum.reduce(np.broadcast_arrays(xx,W-1-xx,yy,H-1-yy))
shape*=sm(2,8,edgeXYZ)*sm(2,9,zz)*(1-sm(111,119,zz))
shape=np.where(zz<53,s170,np.clip(shape,0,1)).astype('f4')
assert np.all(np.isfinite(shape)) and shape.min()>=0 and shape.max()<=1
assert all(float(q.max())<.0001 for q in (shape[0],shape[-1],shape[:,0],shape[:,-1],shape[:,:,0],shape[:,:,-1]))
# Base stays the same to avoid trading the actual S170 connectivity fix for
# anvil art; top changes in BOTH directions and stays firmly connected.
assert np.allclose(shape[12:48],s170[12:48],rtol=0,atol=.00001)
changed=int((np.abs(shape-s170)>.065).sum());assert changed>60_000,changed
added=int(((shape-s170)>.075).sum());removed=int(((s170-shape)>.075).sum())
assert removed>18_000 and added>3_000,(added,removed)
cc,n=label(shape>.14)
counts=np.bincount(cc.ravel())[1:]
connected=max(counts)/max(1,sum(counts))
assert connected>.92,connected
assert (shape[65:97]>.10).mean()>.10,'Upper shoulders vanished'
assert (shape[94:111]>.10).mean()>.025,'Anvil vanished'
assert (shape[92:113]>.10).mean()<.36,'Another planar/cap blob'
assert (shape[16:52]>.10).mean()>.14,'S170 wet root lost'
assert all(hashlib.sha256(p.read_bytes()).hexdigest()==before[p.name] for p in FRAMES)
OUT.parent.mkdir(exist_ok=True,parents=True)
shape.astype('<f2').tofile(OUT)
assert OUT.stat().st_size==D*H*W*2
rep={'version':'S171 / 8.5.7-dev.83 PRIVATE Field8 experiment, ART UNAPPROVED',
     'status':'OFF by default; no cloud artwork acceptance claimed',
     'input_s170_sha256':hashlib.sha256(SRC.read_bytes()).hexdigest(),
     'output_sha256':hashlib.sha256(OUT.read_bytes()).hexdigest(),
     'field8_original_hashes_unchanged':before,'original_metadata_3d_dims':[443,104,598],
     'atlas_zyx':[120,112,112],'roots_source':roots,'wet_tower_head_voxels':wet_voxels,
     'filled_occupancy_gt_0p1':float((shape>.1).mean()),
     's170_filled_occupancy_gt_0p1':float((s170>.1).mean()),
     'lower_occupancy':float((shape[12:52]>.1).mean()),
     'upper_occupancy':float((shape[92:112]>.1).mean()),
     'upper_occupancy_old':float((s170[92:112]>.1).mean()),
     'changed_voxels_gt_0p065':changed,'removed_gt_0p075':removed,'added_gt_0p075':added,
     'main_component_fraction_gt_0p14':connected,'components':int(n),
     'filaments':filament_report,
     'notes':'Only occupied-space anatomy changes. Same S168 registered live VDB density, S169 seed warp, S170 wet-body base, unchanged shader/lighting and StormCells.'}
MET.write_text(json.dumps(rep,indent=2)+'\n')
print(json.dumps({k:v for k,v in rep.items() if isinstance(v,(int,float))},indent=2))
