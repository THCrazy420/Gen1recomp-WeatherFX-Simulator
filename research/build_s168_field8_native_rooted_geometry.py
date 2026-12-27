#!/usr/bin/env python3
"""S168 Field8 PRIVATE source-registered volumetric geometry candidate (revision B).

Densities are float16 (depth=120, height=112, width=112), registered in the
S113 world-space prism but ROOTED in actual original Field8 animation frames.
The original frame/metadata/other nine fields are read-only, never modified.
An independent animating VDB signal is sampled at the SAME world XYZ in the
native shader; the derived static macro is *not* an animation replacement.

Authoring principles: source-rooted varying plume paths, connected basal root,
non-periodic thermals/meso lobes, subtractive voids and thick volume ice anvil;
not a box, quad, max-union or camera-attached sprite.
References: Guerrilla Nubis Evolved; SideFX Houdini Cloud Shape from Line /
Billowy / Wispy; WMO International Cloud Atlas cumulonimbus incus.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter, maximum_filter, map_coordinates, label
import re
import hashlib, json

ROOT=Path(__file__).resolve().parent.parent
FRAMES=ROOT/'assets/front_cb_vdb/field_8'
OUT=ROOT/'assets/front_cb_s168_private/field8_source_rooted_cumulonimbus.r16f'
MET=ROOT/'research/S168_FIELD8_ORIGINAL_VDB_REGISTERED_METRICS.json'
SRC=ROOT/'assets/front_cb_s162_private/field8_subtractive_updraft_incusp.r16f'
D,H,W=120,112,112
NATIVE_SHAPE=(24,96,128)

def soft(a,b,x):
    v=np.clip((x-a)/(b-a),0,1)
    return v*v*(3.-2.*v)
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
# Assert physical dimensions against mod authority, not guessed from atlas.
meta=(ROOT/'lib/voxel_atmos/UserCbFieldData.lua').read_text()
assert re.search(r'\[8\]\s*=\s*\{dims=\{443,104,598\}',meta), 'Field8 native physical dimensions changed'
files=sorted(FRAMES.glob('frame_*.r16f'))
assert len(files)==8, 'Require all eight genuine animated Field8 sources'
initial={str(p):sha(p) for p in files}
frames=[]
for p in files:
    a=np.fromfile(p,dtype='<f2').astype('float32')
    assert a.size==24*96*128 and np.all(np.isfinite(a))
    frames.append(a.reshape(NATIVE_SHAPE))
# Persistently placed source-root anchors: selected from 5 developed, actual
# Field8 evolution frames; no S113 sculpture as a root selector. Select peaks
# from the native VDB's three-dimensional condensate's basal columns.
reference=np.mean(frames[3:],axis=0)
source_map=gaussian_filter(np.mean(reference[1:13],axis=0),sigma=2.8)
peaks=maximum_filter(source_map,size=15)
places=sorted(np.argwhere((peaks==source_map)&(source_map>0.011)),key=lambda q:-source_map[tuple(q)])
roots=[]
for iy,ix in places:
    if all((float(ix)-r['native_x'])**2+(float(iy)-r['native_z'])**2>=14**2 for r in roots):
        # Native axis (x,z) -> authoring world-axis (x,y) is NOT a blind resize.
        # S122's world pitch is 1.80*cr/max(443,598), NOT divided by
        # the downsampled 128x96x24 GPU atlas resolution. Field8 has
        # original X=443 and Z=598. This distinction is critical:
        # half-width=0.66672cr and half-length=0.90000cr.
        wxspan=1.8*443/598
        wzspan=1.8
        ax=56+(float(ix)/127-.5)*(wxspan/3.348)*112
        ay=56+(.5-float(iy)/95)*(wzspan/3.348)*112
        roots.append({'native_x':int(ix),'native_z':int(iy),'atlas_x':round(ax,3),
                      'atlas_y':round(ay,3),'support':float(source_map[iy,ix])})
    if len(roots)>=3:break
assert len(roots)==3, 'Field8 must have 3 independent genuine root clusters'
assert max(r['atlas_x'] for r in roots)<87 and min(r['atlas_x'] for r in roots)>25
assert max(r['atlas_y'] for r in roots)<86 and min(r['atlas_y'] for r in roots)>26
# Raw source registered onto the SAME cloud-body coordinates. Vertical axis
# includes the S105/S122 1.07 scale and vertical offset; do not simply
# upsample original 24 layers into authored 120 layers.
zz,yy,xx=np.ogrid[:D,:H,:W]
zz=zz.astype('float32');yy=yy.astype('float32');xx=xx.astype('float32')
# Exact S122 horizontal transformation for ORIGINAL 443x598 physical
# source shape, distinct from its 128x96 GPU texture compression.
texX=.5+(xx/112-.5)*3.348/(1.8*443/598)
texZ=.5-(yy/112-.5)*3.348/1.8
texY=(zz/119.*1.07-.035)
coords=[np.broadcast_to(texY*(24-1),(D,H,W)),
        np.broadcast_to(texZ*(96-1),(D,H,W)),
        np.broadcast_to(texX*(128-1),(D,H,W))]
registered=map_coordinates(reference,coords,order=1,mode='constant',cval=0.0)
# Reference is sparse. Keep its deposited liquid detail inside the source-anchored
# silhouette; the live input is separately sampled/animated in the shader.
ref_smoothed=gaussian_filter(registered,sigma=(1.0,1.6,1.6))
# Field8-specific mature towers, selected strictly from live-source anchors.
# One sustained convective column, two individually maturing daughters;
# superposed 3D plume envelopes grow continuously from an actual wet base.
heights=[(15.,112.,1.0),(12.,91.,.82),(12.,79.,.73)]
rng=np.random.default_rng(8088168)
coarse=gaussian_filter(rng.normal(size=(D,H,W)).astype('float32'),sigma=(4.0,4.8,5.3))
coarse/=max(1e-6,float(coarse.std()))
meso=gaussian_filter(rng.normal(size=(D,H,W)).astype('float32'),sigma=(1.65,2.0,2.2))
meso/=max(1e-6,float(meso.std()))
shape_perturb=np.clip(1+.13*coarse+.052*meso,.68,1.4)
body=np.zeros((D,H,W),dtype='float32')
# For optional offline connectivity/attribution, author first and then carve.
root_info=[]
for i,r in enumerate(roots):
    lo,hi,strength=heights[i]
    x0,y0=r['atlas_x'],r['atlas_y']
    h=np.clip((zz-lo)/(hi-lo),0,1)
    # Real 3D steering with altitude, updraft speed & shear, in SOURCE axes.
    xcenter=x0+(6.8+3.2*i)*h*h+1.45*np.sin(h*6.7+1.8*i)*h+(-8.0 if i==2 else 9.0 if i==1 else 0.0)*soft(.17,.74,h)
    ycenter=y0+(-10.6+2.3*i)*h*h+1.95*np.sin(h*8.9+1.1*i)*h
    core_width=(7.4+9.0*soft(.12,.82,h))*(1.0+.11*np.sin(10.0*h+i*.6))
    core_length=core_width*(.75+.16*np.sin(4.0*h+i*.8))
    distance=np.sqrt(((xx-xcenter)/core_width)**2+((yy-ycenter)/core_length)**2)
    support=soft(lo-4,lo+10,zz)*(1.-soft(hi-9,hi+3,zz))
    plume=(1.-soft(.43,1.23,distance*shape_perturb))*support
    part=np.array(plume*strength,dtype='float32',copy=True)
    # Nonuniformly spaced, asymmetric 3D lobes. They cannot cross outside
    # the native Field8's source-registered source frame or detached anvil.
    packets=([.19,.36,.56,.74,.88] if i==0 else
             [.24,.49,.70,.87] if i==1 else [.27,.53,.80])
    for j,f in enumerate(packets):
        centerZ=lo+(hi-lo)*f
        offsetAngle=1.83*j+2.31*i+.27*j*j
        cx=x0+(6.8+3.2*i)*f*f+(-8.0 if i==2 else 9.0 if i==1 else 0.0)*float(soft(.17,.74,f))+np.cos(offsetAngle)*(5.8+3.5*f)
        cy=y0+(-10.6+2.3*i)*f*f+np.sin(offsetAngle)*(5.2+3.7*f)
        rx=(9.6+5.0*f)*(1.0+.21*np.sin(i+2.0*j))
        ry=(9.0+4.1*f)*(1.0+.20*np.cos(2.1*j-i))
        rz=6.4+3.3*f+1.2*(j%2)
        d=np.sqrt(((xx-cx)/rx)**2+((yy-cy)/ry)**2+((zz-centerZ)/rz)**2)
        lobe=(1.-soft(.36,1.14,d*shape_perturb))*(.84+.12*strength)
        part=np.maximum(part,lobe.astype('float32'))
        for k in (0,1):
            a=offsetAngle+k*2.2+.7
            px=cx+np.cos(a)*rx*.73;py=cy+np.sin(a)*ry*.7
            pz=centerZ+(-1 if k==0 else 1)*2.6
            budR=4.7+2.8*f
            dd=np.sqrt(((xx-px)/budR)**2+((yy-py)/(budR*.83))**2+((zz-pz)/(budR*.90))**2)
            part=np.maximum(part, (.72+.11*strength)*(1.-soft(.30,1.10,dd*shape_perturb)))
    body=np.maximum(body,part*strength)
    root_info.append({**r,'base':lo,'top':hi,'packets':len(packets)})
# A true source-conditioned basal bridge below the updraft—not a cardboard
# horizontal shelf. Roots are connected at low Y while upper gaps remain dry.
base_profile=gaussian_filter(np.mean(registered[4:31],axis=0),sigma=3.4)
base_profile/=max(1.e-5,float(base_profile.max()))
rootband=soft(5,14,zz)*(1.-soft(27,39,zz))
basal=rootband * (.20+.26*base_profile[None,:,:]) * soft(.025,.39,base_profile[None,:,:])
# A small connector between genuine root-clusters, only in the wet lower area.
for i in range(len(roots)-1):
  a,b=roots[i],roots[i+1]
  vx=b['atlas_x']-a['atlas_x'];vy=b['atlas_y']-a['atlas_y']
  f=np.clip(((xx-a['atlas_x'])*vx+(yy-a['atlas_y'])*vy)/(vx*vx+vy*vy),0,1)
  d=np.sqrt(((xx-a['atlas_x']-f*vx)/5.5)**2+((yy-a['atlas_y']-f*vy)/5.5)**2)
  bridge=(1.-soft(.44,1.36,d*shape_perturb))*soft(7,16,zz)*(1.-soft(26,40,zz))*.32
  basal=np.maximum(basal,bridge)
pre_carve=np.maximum(body,basal)
# Three-dimensional inter-tower dry lanes. Avoid carving the source peaks or
# basal connectors. Cavities have volume, depth, loft, and a soft rim.
carve=np.ones((D,H,W),dtype='float32')
for i in range(2):
    a,b=roots[i],roots[i+1]
    cx=(a['atlas_x']+b['atlas_x'])/2+2*(i-.5)
    cy=(a['atlas_y']+b['atlas_y'])/2-1.1
    cz=58.+9*i
    dd=np.sqrt(((xx-cx)/(7.2+1.1*i))**2+((yy-cy)/(7.5+1.3*i))**2+((zz-cz)/(19.5+3.0*i))**2)
    carve*=1.-.90*(1.-soft(.38,1.28,dd))
# Sheared finite-thickness glaciated ice outflow, anchored to top of primary
# 3D tower, with a broad but nonplanar cap and separately tapering underside.
x0,y0=roots[0]['atlas_x'],roots[0]['atlas_y']
anvil_x=x0+14.;anvil_y=y0-9.
rx=(xx-anvil_x)/36.;ry=(yy-anvil_y)/26.
rad=np.sqrt(rx*rx+ry*ry)
foot=(1.-soft(.58,1.14,rad*shape_perturb)) * soft(-30.,-12.,xx-anvil_x)
top_mid=101.5+5.8*rx-3.2*ry+1.7*np.sin((xx-anvil_x)*.20)
width=6.8+4.3*(1-soft(.4,1.0,rad))+.8*np.cos((yy-anvil_y)*.34)
cap=(1.-soft(.53,1.16,np.abs(zz-top_mid)/np.maximum(2.7,width)))
cap*=soft(84,97,zz)*(1.-soft(111,119,zz))
# Frozen ice strands are volumetric streaks along the wind, not a flat sheet.
striae=.77+.16*np.sin((yy-anvil_y)*.43+(xx-anvil_x)*.09+zz*.23)+.07*np.sin((yy-anvil_y)*.85-zz*.12)
anvil=foot*cap*np.clip(striae,.43,1.0)*.61
# The upper tower connects to the cap through a genuinely 3D transition.
cap_bridge=np.sqrt(((xx-(x0+6.)) / 11.)**2+((yy-(y0-5.))/9.)**2+((zz-96.)/12.)**2)
join=.47*(1.-soft(.36,1.19,cap_bridge))
# Convective source support imprints material in its own registered 3D region.
# By construction the input is sparse; it must never reinflate cavities as a
# max(source,body) union. Live temporal structure is applied in shader.
local_source=soft(.018,.27,ref_smoothed)*(1.-soft(.46,.68,zz/119.))
shape=(pre_carve*.84+local_source*pre_carve*.18+anvil+join)*carve
# Negative-space and texture boundary preservation.
xyedge=np.minimum.reduce(np.broadcast_arrays(xx,W-1-xx,yy,H-1-yy))
edge=soft(2.,9.,xyedge)*soft(2.,10.,zz)*(1.-soft(114.,119.,zz))
shape=np.clip(shape*edge,0,1).astype('float32')
assert np.all(np.isfinite(shape)) and shape.min()>=0 and shape.max()<=1
for b in (shape[0],shape[-1],shape[:,0],shape[:,-1],shape[:,:,0],shape[:,:,-1]):
    assert float(np.max(b))<0.0001
src_stat=np.fromfile(SRC,dtype='<f2').astype('float32').reshape(D,H,W)
# Source-registered root support must actually differ in geometry and remove
# comparable diffuse S162 fill; no mere opacity/noise/re-exposure pass.
neg=int(np.count_nonzero((src_stat>.10)&(shape<src_stat-.12)))
pos=int(np.count_nonzero((shape>.16)&(shape>src_stat+.12)))
assert neg>40000 and pos>20000,(neg,pos)
# Each mature main tower must exist at its authored upper layers.
assert float(np.max(shape[96:111]))>.2
cc,n=label(shape>.14)
counts=np.bincount(cc.ravel())[1:]
major=float(max(counts)/sum(counts)) if len(counts) else 0
assert major>.84,(n,major)
# Preserve original VDB + S162 bytes and other weather asset identities.
assert all(sha(Path(k))==v for k,v in initial.items())
OUT.parent.mkdir(parents=True,exist_ok=True)
shape.astype('<f2').tofile(OUT)
assert OUT.stat().st_size==D*H*W*2
report={'build':'S168-private Field8 VDB-rooted anatomy, ART UNAPPROVED',
 'trial_default':False,'source':'exact Field8 eight original converted animated VDB frames',
 'source_sha256':{Path(k).name:v for k,v in initial.items()},
 's162_source_hash':sha(SRC),'new_volume_sha256':sha(OUT),
 'shape_zyx':list(shape.shape),'macro_volume_bytes':OUT.stat().st_size,
 'actual_original_root_positions':root_info,
 'source_registered_sampling':{'pitch_world_per_native_x_voxel':'1.80*cr/598 (original depth, NOT 128 atlas width)',
 'original_y_source_units':'S105 (ch+.035)/1.07; S122 texY=ch',
 'UV atlas_extent_cr':3.348,'native_half_width_cr':.5*1.8*443/598,'native_half_length_cr':.9,
 'yaw_shear':'shader uses ORIGINAL native VDB owner yaw/shear on authored macro texture'},
 'rendering':'original A/B temporal live 3D VDB drives morphology multiplier at SAME world XYZ without max union',
 'veto':{'not_physical_CFD':True,'not_PBR_light':True,'not_visual_approved':True},
 'removed_vs_S162_gt_.12':neg,'added_vs_S162_gt_.12':pos,
 'threshold_largest_component_fraction_.14':major,'threshold_component_count_.14':int(n),
 'density_mean':float(shape.mean()),'original_S162_density_mean':float(src_stat.mean()),
 'occupancy_gt_.1':float(np.mean(shape>.1)),'original_occupancy_gt_.1':float(np.mean(src_stat>.1)),
 'upper_density_gt_.1':float(np.mean(shape[90:115]>.1)),
 'original_upper_gt_.1':float(np.mean(src_stat[90:115]>.1)),
 'quantitative_not_visual_approval':True}
MET.write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({k:v for k,v in report.items() if k not in ('source_sha256','source_registered_sampling')},indent=2))
