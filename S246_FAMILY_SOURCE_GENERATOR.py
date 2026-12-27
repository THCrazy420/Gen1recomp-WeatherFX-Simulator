#!/usr/bin/env python3
"""Weather FX S246 experimental connected 3-D family density. Offline, deterministic.
Run with `python S246_FAMILY_SOURCE_GENERATOR.py` from the mod root.
No unlicensed assets or ROMs. All calculations are source-space normalized XYZ.
These assets are **research-only**, original S244 OFF path untouched.
"""
from pathlib import Path
import hashlib,json,numpy as np
from scipy.ndimage import gaussian_filter,map_coordinates,label

ROOT=Path(__file__).resolve().parent
DEST=ROOT/'assets/cloud_s246_family'
DEST.mkdir(parents=True,exist_ok=True)
NX=96; NY=48; NZ=96

def ss(lo,hi,v):
 t=np.clip((v-lo)/(hi-lo),0.0,1.0)
 return t*t*(3.0-2.0*t)

def field(seed, shape, scale, kind='reflect'):
 rng=np.random.default_rng(seed)
 coarse=rng.normal(0,1,(12,12)).astype('float32')
 smooth=gaussian_filter(coarse,1.0,mode=kind)
 smooth=smooth/max(.001,np.std(smooth))
 a=np.linspace(1,10,shape[0],dtype=np.float32)
 b=np.linspace(1,10,shape[1],dtype=np.float32)
 aa,bb=np.meshgrid(a,b,indexing='ij')
 # Normalized sculpt controls only, never fake screen-space detail.
 return np.clip(.5+scale*map_coordinates(smooth,[aa,bb],order=3,mode=kind),0.0,1.0)

x=np.linspace(-1,1,NX,dtype=np.float32)[:,None]
z=np.linspace(-1,1,NZ,dtype=np.float32)[None,:]
xx=np.broadcast_to(x,(NX,NZ)); zz=np.broadcast_to(z,(NX,NZ))

# S246B new macro topology: a source-owned connected wet spine with irregular
# branching Sc cell supports, not a dome, global horizontal slab, row of spheres
# or a warped copy of S244. Negative S246A is preserved separately in QA.
macro=field(24619,(NX,NZ),.25)
meso=field(24631,(NX,NZ),.23)
phase=field(24647,(NX,NZ),.23)
wx=xx+.095*(macro-.5)+.045*np.sin(7.0*zz+4*phase)
wz=zz+.10*(meso-.5)-.060*np.sin(4.8*xx+4*macro)

def asymmetric_support(sites):
    support=np.zeros((NX,NZ),dtype=np.float32)
    crown=np.zeros((NX,NZ),dtype=np.float32)
    for cx,cz,rx,rz,h,ang in sites:
        u=wx-cx;v=wz-cz
        ca=np.cos(ang); sa=np.sin(ang)
        dx=(ca*u+sa*v)/rx; dz=(-sa*u+ca*v)/rz
        rr=np.sqrt(dx*dx+dz*dz)
        # Raised turrets share a coherent continuous wet root, connected by
        # multiple unequal overlaps. Per-cell latitude stretches anisotropic.
        lob=1-ss(.42,1.12,rr)
        support=np.maximum(support,lob)
        crown=np.maximum(crown,h*(1-ss(.22,.93,rr)))
    return np.clip(support,0,1),crown

sc_support,sc_crown=asymmetric_support([
    (-.68,-.25,.53,.45,.48,.42),(-.24,-.43,.49,.62,.75,-.25),
    (.24,-.23,.73,.40,.51,.65),(.56,.19,.44,.59,.64,-.43),
    (-.43,.39,.70,.42,.42,.16),(.19,.56,.52,.58,.57,-.27),
    (-.05,.06,.60,.55,.65,.56)])
# Synoptic strip/roll organisation modifies the existing connected mass; it
# cannot independently spawn geometrically repeated spheres or tiles.
rollcoord=wx*.69+wz*.72+.37*(macro-.5)+.16*np.sin(3.8*wx+5.0*phase)
roll=np.clip(.5+.5*np.sin(8.5*rollcoord+2.5*(meso-.5)),0,1)
sc_foot=ss(.08,.52,sc_support)*(.68+.32*ss(.29,.70,macro))
sc_top=.12+.52*sc_crown+.13*roll+.12*(macro-.5)
sc_bottom=-.78+.13*(meso-.5)-.13*roll+.06*(macro-.5)
# Dry-air valleys are genuine disconnected air channels only ABOVE the basal
# carrier; cloud connectivity is checked across ALL 3D voxels below.
sc_foot*=1-.21*ss(.44,.81,1-meso)*ss(.18,.68,roll)
sc_foot=np.clip(sc_foot,0,1)

# Mid-level Ac needs bands and clustered irregular shared wet regions rather
# than one smooth oval or a sparse regular series of isolated puff balls.
ac_support,ac_crown=asymmetric_support([
    (-.71,.05,.45,.30,.40,.30),(-.43,.23,.50,.39,.54,-.43),
    (-.07,.05,.45,.51,.72,.26),(.27,.13,.55,.34,.61,-.66),
    (.62,-.08,.41,.47,.43,.31),(.36,.55,.41,.37,.55,.17),
    (-.56,-.49,.43,.42,.59,.68)])
ac_macro=ss(.20,.65,.59*macro+.41*meso)
ac_waves=ss(-.17,.86,np.cos(8.8*(wx*.79-wz*.47)+3*(phase-.5)))
ac_foot=ss(.12,.65,ac_support)*(.53+.47*ac_macro)*(.68+.32*ac_waves)
ac_top=.11+.40*ac_crown+.17*ac_waves+.09*(phase-.5)
ac_bottom=-.62+.07*(macro-.5)-.08*ac_waves
# 3D cell interiors are density with physically meaningful thickness, not an
# opaque plane. Upper ridges rise, valleys remain tied to the moist basal deck.
y=np.linspace(-1,1,NY,dtype=np.float32)
metrics={}
for family,bottom,top,foot in [('stratocumulus',sc_bottom,sc_top,sc_foot),('altocumulus',ac_bottom,ac_top,ac_foot)]:
 rho=np.zeros((NZ,NY,NX),dtype=np.float32)
 for j,yv in enumerate(y):
  base=ss(bottom-.09,bottom+.14,yv)
  crown=1.0-ss(top-.08,top+.13,yv)
  d=base*crown*foot
  # A true 3D, altitude-dependent erosion/gap field tied to shared 2D pattern.
  # It never deletes the continuous low supporting layer.
  local=field(24698+j*7+(1 if family=='altocumulus' else 0),(NX,NZ),.12)
  upper=ss(-.20,.43,yv)
  horizontal=ss(.40,.70,.50*local+.25*meso+.25*phase)
  cave=.19*upper*horizontal
  d*=1.0-cave
  rho[:,j,:]=np.clip(d.T*.96,0,1)
 # IEEE float16 binary density slices contiguous [z][y][x], exact uploader contract.
 out=DEST/f'S246_{family}_connected_96x48x96.r16f'
 out.write_bytes(rho.astype('<f2').tobytes(order='C'))
 occupancy=rho>.075
 cc,n=label(occupancy,structure=np.ones((3,3,3),dtype=int))
 volumes=np.bincount(cc[cc>0].ravel()) if n else np.zeros(0,dtype=int)
 main_fraction=(volumes.max()/volumes.sum()) if len(volumes) and volumes.sum() else 0
 m={'family':family,'grid':[NX,NY,NZ],'mean_density':round(float(rho.mean()),5),'max_density':round(float(rho.max()),5),
   'occupancy_fraction_0.075':round(float(occupancy.mean()),5), 'connected_components_26':int(n),
   'largest_connected_fraction_0.075':round(float(main_fraction),5),'sha256':hashlib.sha256(out.read_bytes()).hexdigest(),
   'bytes':out.stat().st_size}
 metrics[family]=m
 print(m)
(DEST/'S246_VOLUMETRIC_SOURCE_MANIFEST.json').write_text(json.dumps({'resolution':'96x48x96 R16F, X/Y/Z, source-space','method':'source-owned connected cellular, cloud genus specific; excludes protected VDB and cirrus assets','sources':metrics},indent=2))
