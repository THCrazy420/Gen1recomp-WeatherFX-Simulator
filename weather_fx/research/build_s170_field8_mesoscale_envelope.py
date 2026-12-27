#!/usr/bin/env python3
"""Private S170 Field8: VDB-rooted mesoscale connected 3D body (not art approved).

Avoids brightness hacks, flat cards, universal cloud prefab. One source-specific
morphological experiment. Native original VDB is separately animated in shader.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter, maximum_filter, map_coordinates, label
import re, json, hashlib
R=Path(__file__).resolve().parents[1]
F=R/'assets/front_cb_vdb/field_8'
D,H,W=120,112,112
OUT=R/'assets/front_cb_s170_private/field8_mesoscale_envelope.r16f'
MET=R/'research/S170_FIELD8_ENVELOPE_METRICS.json'
S168=R/'assets/front_cb_s168_private/field8_source_rooted_cumulonimbus.r16f'
assert re.search(r'\[8\]\s*=\s*\{dims=\{443,104,598\}',(R/'lib/voxel_atmos/UserCbFieldData.lua').read_text())
frames=sorted(F.glob('frame_*.r16f'));assert len(frames)==8
before={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in frames}
f=np.stack([np.fromfile(p,dtype='<f2').astype('f4').reshape(24,96,128) for p in frames])
ref=np.mean(f[3:],axis=0)
def sm(a,b,x):
 t=np.clip((x-a)/max(1e-7,b-a),0.,1.);return t*t*(3.-2*t)
root_map=gaussian_filter(np.mean(ref[1:13],axis=0),sigma=2.8)
peaks=maximum_filter(root_map,size=15)
places=sorted(np.argwhere((peaks==root_map)&(root_map>.011)),key=lambda q:-root_map[tuple(q)])
roots=[]
for iy,ix in places:
 if all((ix-r['raw_x'])**2+(iy-r['raw_z'])**2>14**2 for r in roots):
  roots.append(dict(raw_x=int(ix),raw_z=int(iy),x=float(56+(ix/127-.5)*(1.8*443/598/3.348)*112),y=float(56+(.5-iy/95)*(1.8/3.348)*112),support=float(root_map[iy,ix])))
 if len(roots)==3:break
assert len(roots)==3
zz,yy,xx=np.ogrid[:D,:H,:W]
zz=zz.astype('f4');yy=yy.astype('f4');xx=xx.astype('f4')
source_z=(zz/119*1.07-.035)*(24-1)
source_x=(.5+(xx/112-.5)*3.348/(1.8*443/598))*(128-1)
source_y=(.5-(yy/112-.5)*3.348/1.8)*(96-1)
source=map_coordinates(ref,np.broadcast_arrays(source_z,source_y,source_x),order=1,mode='constant',cval=0.)
# Actual original support; while atlas is wider, every plume originates at
# an identified Field8 condensate maximum and remains connected below.
bottom_support=gaussian_filter(np.mean(ref[1:15],axis=0),2.4)
source_index_x=(xx/112-.5)*3.348/(1.8*443/598)*127+63.5
source_index_y=(.5-(yy/112-.5)*3.348/1.8)*95
source_column=map_coordinates(bottom_support,np.broadcast_arrays(source_index_y,source_index_x),order=1,mode='constant',cval=0.)
source_column=np.clip(source_column/max(1e-6,float(source_column.max())),0,1)
rng=np.random.default_rng(1708088)
macro=gaussian_filter(rng.normal(size=(D,H,W)).astype('f4'),(6,7,7))
macro=macro/max(1e-5,float(macro.std()))
meso=gaussian_filter(rng.normal(size=(D,H,W)).astype('f4'),(2.4,3.0,3.2))
meso=meso/max(1e-5,float(meso.std()))
perturb=np.clip(1.+.095*macro+.042*meso,.70,1.38)
shape=np.zeros((D,H,W),dtype='f4')
# Each source root drives a separate evolving updraft corridor with increasing
# lateral radius, declining flux at mid-height, and large growing cumuliform
# daughter lobes. The third root has no fictitious full-height tower.
tops=[113.,97.,87.]
strength=[1.,.89,.77]
for i,r in enumerate(roots):
    h=np.clip((zz-12.)/(tops[i]-12.),0,1)
    # Different trajectories branch in genuinely separate X and Y directions.
    vx=[16.0,-16.0,12.0][i]
    vy=[-12.0,-3.0,9.0][i]
    cenX=r['x']+vx*sm(.04,.93,h)+2.4*np.sin(8.*h+1.9*i)*h
    cenY=r['y']+vy*sm(.09,.89,h)+1.9*np.cos(6.*h+1.3*i)*h
    spread=sm(.03,.26,h)
    rx=(13.+7.5*spread+3.5*sm(.50,.83,h))*(1.+.07*np.sin(h*12.+i))
    ry=(11.5+6.7*spread+3.0*sm(.50,.83,h))*(1.+.08*np.cos(h*9.+i))
    dist=np.sqrt(((xx-cenX)/rx)**2+((yy-cenY)/ry)**2)
    vertical=sm(7,22,zz)*(1-sm(tops[i]-12,tops[i]+3,zz))
    column=(1-sm(.60,1.29,dist*perturb))*vertical*(.67+.11*strength[i])
    shape=np.maximum(shape,column)
    for j,age in enumerate(([.22,.34,.47,.59,.72,.83,.91] if i==0 else [.21,.38,.56,.74,.87] if i==1 else [.27,.45,.65,.79])):
        cx=float(r['x']+vx*sm(.04,.93,age))+np.cos(j*1.76+i*2.5)*(11.3+4.3*age)
        cy=float(r['y']+vy*sm(.09,.89,age))+np.sin(j*2.17+i*1.9)*(10.2+4.1*age)
        cz=12+(tops[i]-12)*age
        radx=(13.+6*age)*(1.+.17*np.sin(i+j*1.3))
        rady=(12.+5*age)*(1.+.14*np.cos(i+j*1.7))
        radz=7.5+4.*age
        ds=np.sqrt(((xx-cx)/radx)**2+((yy-cy)/rady)**2+((zz-cz)/radz)**2)
        lobe=(1-sm(.59,1.30,ds*perturb))*(.68+.14*strength[i])
        shape=np.maximum(shape,lobe)
        # Mesoscopic scallops join to the parent plume, not isolated puffs.
        for k in (0,1):
            angle=j*2.17+i*1.41+k*2.5
            dx=np.cos(angle)*radx*.61;dy=np.sin(angle)*rady*.62
            lobed=np.sqrt(((xx-cx-dx)/(radx*.64))**2+((yy-cy-dy)/(rady*.64))**2+((zz-cz+1.3*k)/(radz*.80))**2)
            shape=np.maximum(shape,(1-sm(.5,1.18,lobed*perturb))*(.53+.11*strength[i]))
# Convective feeder/mother mass follows actual original source wet footprint;
# finite 3D bulbous support links the derived roots, NOT a horizontal sheet.
for i,r in enumerate(roots):
    bowl=np.sqrt(((xx-r['x']+1.9)/(18.2+i*2.0))**2+((yy-r['y']-1.)/(19.+i))**2+((zz-(24.+i*2.4))/21.)**2)
    shape=np.maximum(shape,(1-sm(.51,1.26,bowl*perturb))*(.51+.08*source_column))
for ia in range(2):
    r,s=roots[ia],roots[ia+1]
    vx=s['x']-r['x'];vy=s['y']-r['y']
    t=np.clip(((xx-r['x'])*vx+(yy-r['y'])*vy)/max(1.,vx*vx+vy*vy),0,1)
    dist=np.sqrt(((xx-r['x']-t*vx)/(12.0))**2+((yy-r['y']-t*vy)/(11.0))**2+((zz-26.0)/(19.0))**2)
    shape=np.maximum(shape,(1-sm(.57,1.29,dist*perturb))*.53)
# Three-dimensional, non-identical eroded dry air cavities. They are between
# towers and separate the mature heads; never sever root corridors below.
carve=np.ones((D,H,W),dtype='f4')
for cx,cy,cz,rx,ry,rz,depth in [(48,43,69,12,11,18,.79),(67,61,71,12,14,19,.86),(47,72,56,9,11,17,.65)]:
    dd=np.sqrt(((xx-cx)/rx)**2+((yy-cy)/ry)**2+((zz-cz)/rz)**2)
    carve*=1-depth*(1-sm(.37,1.16,dd*perturb))
# Strong directional ice outflow has connected overlapping 3D bodies, not a
# separate disc. Lofted cap takes humidity from main updraft and diffuses with
# source-anisotropic downwind displacement (Field8 only).
primary=roots[0]
x0=primary['x']+14;y0=primary['y']-10
rad=np.sqrt(((xx-x0)/38.)**2+((yy-y0)/26.0)**2)
capshape=(1-sm(.55,1.12,rad*perturb))*(.65+.35*sm(-19,10,xx-x0))
mid=101.+4.2*(xx-x0)/38.-3.5*(yy-y0)/26.+1.0*np.sin((xx-x0)*.24)
thickness=9.0+4.0*(1-sm(.30,.94,rad))
cap=(1-sm(.43,1.12,np.abs(zz-mid)/thickness))*sm(81,95,zz)*(1-sm(113,119,zz))
crystals=.74+.17*np.sin((xx-x0)*.29+(yy-y0)*.12+zz*.23)+.07*np.cos((xx-x0)*.42-zz*.10)
capmass=capshape*cap*crystals*.60
# At high z ice includes an overshooting dome, itself rooted to the strongest
# updraft. The braced 3D join prevents a detached mushroom cap.
joind=np.sqrt(((xx-(primary['x']+10))/17.)**2+((yy-(primary['y']-8))/15.)**2+((zz-92.)/18.)**2)
join=(1-sm(.50,1.34,joind*perturb))*.49
shape=shape*carve
shape=np.maximum(shape,shape*.87+.34*sm(.025,.23,source)*shape)
shape=np.maximum(shape,capmass)
shape=np.maximum(shape,join)
# Boundary always entirely dry so renderer's AABB cannot appear as a box.
edge=np.minimum.reduce(np.broadcast_arrays(xx,yy,W-1-xx,H-1-yy))
shape*=sm(2,9,edge)*sm(1,10,zz)*(1-sm(112,119,zz))
shape=np.clip(shape,0,1).astype('f4')
prior=np.fromfile(S168,dtype='<f2').astype('f4').reshape(D,H,W)
assert shape.max()<=1 and shape.min()>=0 and np.isfinite(shape).all()
assert all(float(np.max(face))<1e-4 for face in (shape[0],shape[-1],shape[:,0],shape[:,-1],shape[:,:,0],shape[:,:,-1]))
cc,n=label(shape>.14);cts=np.bincount(cc.ravel())[1:]
major=max(cts)/max(1,sum(cts))
assert major>.90,major
new_occ=float((shape>.1).mean());old_occ=float((prior>.1).mean())
assert new_occ>old_occ*1.35, (new_occ,old_occ)
# Maintains some genuinely open sky, not all-cloud slab, with connected roofs.
assert (shape[45:82]>.1).mean()<.55
assert max((shape[91:115]>.1).mean(axis=(1,2)))>.07
assert all(hashlib.sha256(p.read_bytes()).hexdigest()==before[p.name] for p in frames)
OUT.parent.mkdir(parents=True,exist_ok=True)
shape.astype('<f2').tofile(OUT)
assert OUT.stat().st_size==D*H*W*2
rep={'project':'Weather FX S170 PRIVATE source-rooted 3D mesoscale anatomy','art_status':'PENDING native visual review, NOT approved','root_positions':roots,
 'predecessor_sha256':hashlib.sha256(S168.read_bytes()).hexdigest(),'new_sha256':hashlib.sha256(OUT.read_bytes()).hexdigest(),
 'original_field8_frame_hashes_unchanged':before,'voxels_zyx':[D,H,W],
 'occupancy_gt_0p1':new_occ,'parent_occupancy_gt_0p1':old_occ,
 'mean_density':float(shape.mean()),'parent_mean_density':float(prior.mean()),
 'main_component_fraction_gt_0p14':float(major),
 'middle_occupancy_gt_0p1':float((shape[30:85]>.1).mean()),
 'middle_parent_gt_0p1':float((prior[30:85]>.1).mean()),
 'lower_occupancy_gt_0p1':float((shape[12:42]>.1).mean()),
 'upper_occupancy_gt_0p1':float((shape[90:116]>.1).mean()),
 'source_metadata_phys_dims':[443,104,598],
 'gpu_atlas_shape':[128,96,24],'note':'Spatial envelope change, not global transfer function opacity/light change; dry cavities stay unfilled. Morph remains seeded through S169; one source only.'}
MET.write_text(json.dumps(rep,indent=2)+'\n')
print(json.dumps({k:v for k,v in rep.items() if isinstance(v,(int,float))},indent=2))
