#!/usr/bin/env python3
"""Weather FX S174 PRIVATE/ART VETO — source-anchored 3D storm-anatomy experiment.

Research-based separation of macro geometry, entrainment erosion and ice phase,
following Guerilla Nubis and UE volume-material workflows. This is not a CFD
simulation, new weather owner, or claim of unbounded procedural variety.

Input is S170 connected lower structure with actual Field8 source-root centers.
S171 only supplies the protected comparison. Existing 71 VDB derivatives,
shader, world storm cells and lighting are not modified by this generator.
An additional 3D atlas pair, density 112x112x120 and phase 56x56x60, is written.
"""
from pathlib import Path
import hashlib, json, re
import numpy as np
from scipy.ndimage import gaussian_filter, label

R=Path(__file__).resolve().parents[1]
SRC=R/'assets/front_cb_s170_private/field8_mesoscale_envelope.r16f'
PARENT=R/'assets/front_cb_s171_private/field8_towers_sheared_ice_anvil.r16f'
OUT=R/'assets/front_cb_s174_private/field8_separated_towers_ice_112x112x120.r16f'
PHASE=R/'assets/front_cb_s174_private/field8_phase_56x56x60.r16f'
MET=R/'research/S174_FIELD8_SEPARATED_ANATOMY_METRICS.json'
D,H,W=120,112,112
fr=list((R/'assets/front_cb_vdb').glob('field_*/frame_*.r16f'))
original={str(p.relative_to(R)):hashlib.sha256(p.read_bytes()).hexdigest() for p in fr}
assert len(original)==71 and len([k for k in original if '/field_8/' in k])==8
assert re.search(r'\[8\]\s*=\s*\{dims=\{443,104,598\}',(R/'lib/voxel_atmos/UserCbFieldData.lua').read_text())
s170=np.fromfile(SRC,dtype='<f2').astype('f4').reshape(D,H,W)
s171=np.fromfile(PARENT,dtype='<f2').astype('f4').reshape(D,H,W)
roots=json.loads((R/'research/S170_FIELD8_ENVELOPE_METRICS.json').read_text())['root_positions']
assert len(roots)==3
z,y,x=np.ogrid[:D,:H,:W];z=z.astype('f4');y=y.astype('f4');x=x.astype('f4')
def sm(lo,hi,v):
    u=np.clip((v-lo)/max(1e-6,hi-lo),0,1)
    return u*u*(3-2*u)
def ell(cx,cy,cz,rx,ry,rz):
    return np.sqrt(((x-cx)/rx)**2+((y-cy)/ry)**2+((z-cz)/rz)**2)
# Separate low-frequency geometry displacement and meso-scale fractal
# perturbation. IMPORTANT: never add random scalar density across the volume.
rng=np.random.default_rng(1748008)
noise={}
for key,sig in (('macro',(5.4,6.2,6.4)),('meso',(2.0,2.45,2.55)),('edge',(1.2,1.35,1.4))):
    n=gaussian_filter(rng.normal(size=(D,H,W)).astype('f4'),sig)
    noise[key]=n/max(1.e-5,float(n.std()))
warp=np.clip(1.+.094*noise['macro']+.046*noise['meso']+.018*noise['edge'],.66,1.40)
wet=np.zeros((D,H,W),dtype='f4')
# Heights/trajectories arise from the genuine Field8 condensate source roots;
# each is not a clone of one plume. The strongest can overshoot the glaciation
# height, a second grows into the anvil, and the third becomes congestus.
towers=[
  {'top':112.,'dx': 17.0,'dy':-13.0,'radius':(11.1,11.8),'weight':.94,'lobes':(44,57,69,78,86,94,101,109)},
  {'top':99.,'dx':-20.0,'dy': -5.0,'radius':(10.2,10.5),'weight':.87,'lobes':(40,51,61,72,81,89,97)},
  {'top':85.,'dx': 12.0,'dy': 11.0,'radius':(9.6,10.1),'weight':.78,'lobes':(38,49,61,71,82)},
]
per_tower=[]
for i,(r,p) in enumerate(zip(roots,towers)):
    h=np.clip((z-11)/max(1.,p['top']-11),0,1)
    # Independently rising shafts; location not a function of camera view.
    cx=r['x']+p['dx']*sm(.04,.96,h)+2.6*np.sin(6.6*h+i*1.8)*h
    cy=r['y']+p['dy']*sm(.10,.90,h)+2.2*np.cos(5.1*h+i*1.7)*h
    scallop=1+.115*np.sin(z*.24+i*2.17)+.055*np.sin(z*.53+i*1.12)
    rx=p['radius'][0]*(1+0.12*sm(27,77,z))*scallop
    ry=p['radius'][1]*(1+0.16*sm(29,70,z))*(1+.08*np.cos(z*.29+i*.65))
    dd=np.sqrt(((x-cx)/rx)**2+((y-cy)/ry)**2)
    stem=(1-sm(.49,1.13,dd*warp))*sm(12,30,z)*(1-sm(p['top']-5,p['top']+2,z))*.69*p['weight']
    tower=stem
    # Rolled, non-identical rising cauliflower crowns with a random-size
    # hierarchy (big billows plus daughter scallops). Connected to the shaft.
    for j,cz in enumerate(p['lobes']):
        u=np.float32((cz-11)/max(1.,p['top']-11))
        angle=.56+j*2.18+i*1.93
        tx=float(r['x']+p['dx']*sm(.04,.96,u)+2.6*np.sin(6.6*u+i*1.8)*u)
        ty=float(r['y']+p['dy']*sm(.10,.90,u)+2.2*np.cos(5.1*u+i*1.7)*u)
        mx=tx+np.cos(angle)*(5.1+5.4*u)
        my=ty+np.sin(angle)*(5.1+4.9*u)
        ax=(10.2+2.1*u)*(1+.10*np.sin(j*1.91+i))
        ay=(10.0+2.0*u)*(1+.08*np.cos(j*1.77+i))
        az=6.3+1.8*u
        billow=(1-sm(.51,1.18,ell(mx,my,cz,ax,ay,az)*warp))*(.65+.12*u)*p['weight']
        tower=np.maximum(tower,billow)
        for k in range(2):
            off=angle+1.25+k*2.37
            bx=mx+np.cos(off)*ax*.62;by=my+np.sin(off)*ay*.64
            d=ell(bx,by,cz+(k-.5)*2.6,ax*.58,ay*.58,az*.64)
            bud=(1-sm(.48,1.20,d*warp))*(.48+.07*u)*p['weight']
            tower=np.maximum(tower,bud)
    wet=np.maximum(wet,tower)
    per_tower.append({'root':i,'source_root_xy':[r['x'],r['y']],'top_z':p['top'],
       'trajectory_dxdy':[p['dx'],p['dy']],'wet_visible_gt_0p15':int(np.count_nonzero(tower[45:]>0.15))})
# Keep the proven connected base. It is neither a featureless slab nor a
# screen attached underlay. Preserve exactly below 30. Above z~42 replace
# its near-uniform middle with the distinct updraft corridors.
transition=sm(29,58,z)
wet=s170*(1-transition)+wet*transition
# Eroded rain-free air intrusions, primarily in *between* source-rooted
# updrafts. They leave the low storm connector intact. Fully 3D and disjoint.
entrainment=np.ones((D,H,W),dtype='f4')
cavities=[
 (51,47,67,10.5,8.4,22,.89),
 (55,63,73,9.1,10.0,20,.90),
 (42,34,82,6.7,8.5,17,.63),
 (67,57,87,7.3,8.1,14,.79),
 (50,76,61,8.3,7.5,18,.69),
]
for cx,cy,cz,rx,ry,rz,dep in cavities:
    dry=1-sm(.43,1.20,ell(cx,cy,cz,rx,ry,rz)*warp)
    entrainment*=1-dep*dry
wet*=1-(1-entrainment)*sm(34,53,z)
# Source-specific wind-shear: anvil is an irregular three-dimensional outflow
# of the PRIMARY/SECONDARY wet towers at the tropopause, not a flat disk.
r0=roots[0];base_x=float(r0['x']+13.4);base_y=float(r0['y']-9.9)
wind_x,wind_y=.855,-.519
along=(x-base_x)*wind_x+(y-base_y)*wind_y
cross=-(x-base_x)*wind_y+(y-base_y)*wind_x
# Broad fan with downwind entrainment not uniformly thick. Prongs along
# wind-shear direction, larger than subpixel wisps at real 576x432 distances.
positive=sm(-12,1,along)*(1-sm(43,55,along))
width=10+15*sm(2,48,along)
center_c=2.3*np.sin(.052*along+.6)
fan_mask=(1-sm(.70,1.19,np.abs(cross-center_c)/(width+1e-3)))*positive
roof=101.0+.077*along+1.7*np.sin(.11*along+.04*cross)
thick=8.0-4.2*sm(5,44,along)+1.9*(1-sm(-7,15,along))
# Parent ice cloud is porous and sheared, not a monochrome plate.
voids=np.clip(.70+.15*noise['macro']+.10*noise['meso'],.22,1.13)
ice=fan_mask*(1-sm(.43,1.20,np.abs(z-roof)/thick))*voids*.41
filaments=[]
for k,f in enumerate((-.89,-.70,-.51,-.30,-.07,.17,.38,.61,.83)):
    start=2.0+(k%3)*2.6
    end=34.5+(k%4)*4.8+(k%2)*2.4
    u=sm(start,end,along)
    rail_center=f*(10+16*sm(-2,51,along))+(1.1+.19*k)*np.sin(along*(.092+.004*k)+k*.9)*u
    rail_width=(2.6+.5*(k%3))*(1-.18*u)
    lat=(1-sm(.46,1.24,np.abs(cross-rail_center)/rail_width))
    z0=roof+1.5*np.sin(along*.14+k*.67)+.5*np.sin(cross*.14)
    vert=(1-sm(.39,1.17,np.abs(z-z0)/(3.3+1.3*(1-u))))
    mass=lat*vert*sm(start-6,start+1,along)*(1-sm(end-6,end+2,along))
    # Larger, interrupted fractal ribbons supply identifiable radial
    # strands even at moderate visual distance without camera-facing cards.
    mass*=np.clip(.87+.10*noise['meso']+.05*noise['edge'],.62,1.07)
    ice=np.maximum(ice,mass*(.39+.045*(k%3)))
    filaments.append({'index':k,'end':end,'fan':f})
# Ice is physically registered to wet towers at z=~96-111; finite-thickness
# neck and overshooting top keep a single connected storm owner in 3D.
neck=(1-sm(.42,1.18,ell(base_x-4,base_y+2,97,10.0,11.4,12.5)*warp))*.58
overshoot=(1-sm(.45,1.15,ell(base_x-8,base_y+4,109,6.1,7.2,6.1)*warp))*.44
ice=np.maximum(ice,np.maximum(neck,overshoot))
# Real negative ice-space concavities; keep wisps, remove fake pancake edges.
for i,(cx,cy,cz,rx,ry,rz) in enumerate(((94,24,105,7.0,7,5.3),(101,39,103,6.4,6.2,3.6))):
    dry=(1-sm(.43,1.12,ell(cx,cy,cz,rx,ry,rz)*warp))
    ice*=1-.58*dry
# IMPORTANT: material and density are two separate 3D quantities;
# geometric voids are NOT filled back with old S171/S94/VDB scalar max.
shape=np.maximum(wet,ice)
edge=np.minimum.reduce(np.broadcast_arrays(x,W-1-x,y,H-1-y))
mask=sm(2,8,edge)*sm(2,9,z)*(1-sm(111,119,z))
shape*=mask
shape=np.where(z<29,s170,shape)
shape=np.clip(shape,0,1).astype('f4')
assert np.isfinite(shape).all() and shape.min()>=0 and shape.max()<=1
assert all(float(q.max())<1e-4 for q in (shape[0],shape[-1],shape[:,0],shape[:,-1],shape[:,:,0],shape[:,:,-1]))
assert np.allclose(shape[10:28],s170[10:28],atol=0.00001,rtol=0),'S170 basal connectivity lost'
assert float(np.mean(shape[34:82]>.12))<.52,'uniform gray sheet returned'
assert float(np.mean(shape[84:112]>.12))>.032,'tower/anvil missing'
assert float(np.mean(shape[84:112]>.12))<.29,'upper uniform cap returned'
cc,n=label(shape>.14); counts=np.bincount(cc.ravel())[1:]
connected=float(np.max(counts)/max(1,counts.sum()))
assert connected>.92,('storm split',connected)
# Glaciated phase takes actual overlap/density into account; unlike S172 the
# new phase is derived from the same newly modeled 3D wet+ice pair.
phase=(ice/(ice+wet+.052))*sm(67,93,z)*sm(.04,.17,shape)
phase=np.clip(gaussian_filter(phase,sigma=(.6,.75,.75)),0,1)
small=phase.reshape(60,2,56,2,56,2).mean(axis=(1,3,5)).astype('f4')
assert float(small.max())>.35 and float(small[:22].mean())<.0002
assert float((small[40:]>.30).mean())>.003,'ice material region vanished'
OUT.parent.mkdir(parents=True,exist_ok=True)
shape.astype('<f2').tofile(OUT)
small.astype('<f2').tofile(PHASE)
assert OUT.stat().st_size==D*H*W*2 and PHASE.stat().st_size==60*56*56*2
assert all(hashlib.sha256((R/k).read_bytes()).hexdigest()==sha for k,sha in original.items())
metrics={
 'version':'S174 / 8.5.7-dev.86 PRIVATE geometry experiment, ART VETO',
 'comparison':'S173 same owner, shader, light and genotypes',
 'input_S170_sha256':hashlib.sha256(SRC.read_bytes()).hexdigest(),
 'control_S171_sha256':hashlib.sha256(PARENT.read_bytes()).hexdigest(),
 'density_sha256':hashlib.sha256(OUT.read_bytes()).hexdigest(),
 'phase_sha256':hashlib.sha256(PHASE.read_bytes()).hexdigest(),
 'density_shape_zyx':[D,H,W],'phase_shape_zyx':[60,56,56],
 'connected_fraction_gt_0p14':connected,
 'density_occupancy_gt_0p1':float(np.mean(shape>.1)),
 'S171_density_occupancy_gt_0p1':float(np.mean(s171>.1)),
 'middle_occupancy_gt_0p12':float(np.mean(shape[34:82]>.12)),
 'upper_occupancy_gt_0p12':float(np.mean(shape[84:112]>.12)),
 'main_root_base_kept_exact':True,
 'changed_voxels_gt_0p08':int(np.count_nonzero(abs(shape-s171)>.08)),
 'newly_eroded_voxels_gt_0p1':int(np.count_nonzero(s171-shape>.1)),
 'new_condensate_voxels_gt_0p1':int(np.count_nonzero(shape-s171>.1)),
 'phase_max':float(small.max()),'original_vdb_frames_unchanged':71,
 'updrafts':per_tower,'ice_ribbons':filaments,
 'status':'single Field8 renderable experiment, OFF by default, no AAA art or performance approval',
 'method':'connected source roots + separate vertical updrafts + carved entrainment + 3D ice-phase fan, common sample space'
}
MET.write_text(json.dumps(metrics,indent=2)+'\n')
print(json.dumps({k:v for k,v in metrics.items() if isinstance(v,(float,int))},indent=2))
