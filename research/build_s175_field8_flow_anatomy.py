#!/usr/bin/env python3
"""Weather FX S175 PRIVATE Field 8: irregular 3-D updraft flow/ice-outflow trial.

Retains exact S170 connected genuine Field8 lower body. No camera-related
geometry, fake slabs, global opacity, sun/shader changes, or new weather owner.
Inspired by Nubis³ cloud anatomy and UE independent shape/erosion controls;
not CFD or AAA-art qualified. Original ten VDB field families remain untouched.
"""
from pathlib import Path
import hashlib, json
import numpy as np
from scipy.ndimage import gaussian_filter, label
P=Path(__file__).resolve().parents[1]
D,H,W=120,112,112
src=P/'assets/front_cb_s170_private/field8_mesoscale_envelope.r16f'
prior=P/'assets/front_cb_s174_private/field8_separated_towers_ice_112x112x120.r16f'
vol=P/'assets/front_cb_s175_private/field8_advected_updrafts_112x112x120.r16f'
phasepath=P/'assets/front_cb_s175_private/field8_flow_ice_phase_56x56x60.r16f'
metric=P/'research/S175_FIELD8_FLOW_ANATOMY_METRICS.json'
rootpos=json.loads((P/'research/S170_FIELD8_ENVELOPE_METRICS.json').read_text())['root_positions']
oldfiles=sorted((P/'assets/front_cb_vdb').glob('field_*/frame_*.r16f'))
original={str(f.relative_to(P)):hashlib.sha256(f.read_bytes()).hexdigest() for f in oldfiles}
assert len(rootpos)==3 and len(oldfiles)==71 and len({int(f.parent.name.split('_')[1]) for f in oldfiles})==10
S170=np.fromfile(src,dtype='<f2').astype('f4').reshape(D,H,W)
S174=np.fromfile(prior,dtype='<f2').astype('f4').reshape(D,H,W)
z,y,x=np.ogrid[:D,:H,:W];z=z.astype('f4');y=y.astype('f4');x=x.astype('f4')
def sm(a,b,t):
    q=np.clip((t-a)/max(1e-6,b-a),0.,1.);return q*q*(3.-2.*q)
def ellipse(cx,cy,cz,rx,ry,rz,shearx=0.,sheary=0.):
    h=(z-cz)/rz
    return np.sqrt(((x-cx-shearx*h)/rx)**2+((y-cy-sheary*h)/ry)**2+h*h)
rs=np.random.default_rng(1758008)
# Fully three-dimensional finite-correlation turbulent displacement. No vertical
# harmonic used for tower size or cell birth; removes repeating S174 tiers.
def smnoise(sig):
    a=gaussian_filter(rs.standard_normal((D,H,W),dtype='f4'),sigma=sig,mode='reflect')
    return np.clip(a/max(.00001,float(np.std(a))),-2.6,2.6)
macro=smnoise((7.3,6.1,6.6))
meso=smnoise((3.25,2.9,3.1))
edge=smnoise((1.7,1.4,1.7))
# Flow-oriented low-frequency world displacement. Correlated in all 3 axes,
# not independent jitter per altitude. Keeps source family identity.
flowx=3.1*macro+1.05*meso
flowy=2.7*smnoise((6.9,5.8,7.8))+.95*smnoise((2.8,2.6,3.4))
qz=np.clip((z-19.)/91.,0.,1.)
wet=np.zeros((D,H,W),dtype='f4')
# Each core is source-rooted and evolves in a different direction/height;
# cell radii and crown positions do not share any fixed periodic height bands.
settings=[
 dict(top=113.,xdr=15.,ydr=-10.,rx=10.6,ry=11.8,weight=.92,
      heights=(42.0,56.3,68.1,80.2,89.5,101.2,109.4),azimuth=(.23,2.1,4.15,1.04,5.21,2.84,4.90)),
 dict(top=98.0,xdr=-19.,ydr=-3.,rx=9.3,ry=10.4,weight=.80,
      heights=(40.4,53.2,65.0,79.4,91.3),azimuth=(3.13,5.31,1.53,4.12,2.27)),
 dict(top=82.,xdr=10.,ydr=9.,rx=9.4,ry=10.0,weight=.72,
      heights=(37.1,47.8,62.4,75.2),azimuth=(.94,4.73,2.42,5.52))]
tracked=[]
for i,(root,meta) in enumerate(zip(rootpos,settings)):
    t=sm(19,meta['top']-2,z)
    cx=root['x']+meta['xdr']*(t**1.25)+.55*flowx*sm(28,65,z)
    cy=root['y']+meta['ydr']*(t**1.15)+.56*flowy*sm(28,65,z)
    # Smooth irregular trunk, NOT a z-periodic onion-ring radius.
    expand=1+.21*sm(34,75,z)-.12*sm(meta['top']-19,meta['top']+1,z)
    radiusx=meta['rx']*expand*(1+.085*macro+.032*meso)
    radiusy=meta['ry']*expand*(1+.068*macro+.045*meso)
    rxy=np.sqrt(((x-cx)/(radiusx+1e-3))**2+((y-cy)/(radiusy+1e-3))**2)
    edge_fuzz=.041*meso+.025*edge
    trunk=(1-sm(.43,1.29,rxy+edge_fuzz))*sm(13,29,z)*(1-sm(meta['top']-4,meta['top']+3,z))*(.74*meta['weight'])
    billows=np.zeros_like(wet)
    for j,(height,ang) in enumerate(zip(meta['heights'],meta['azimuth'])):
        tt=float(sm(19,meta['top']-2,np.float32(height)))
        centx=root['x']+meta['xdr']*tt**1.25
        centy=root['y']+meta['ydr']*tt**1.15
        # Centers tilt, protrude on alternating flow-facing sides, with
        # non-commensurate height offsets and no horizontal annular scaffold.
        px=centx+np.cos(ang)*(5.0+3.9*tt)
        py=centy+np.sin(ang)*(4.6+3.4*tt)
        ax=(8.7+3.1*tt)*(1+.13*np.cos(1.24*j+i))
        ay=(9.2+2.8*tt)*(1+.12*np.sin(.91*j+1.4*i))
        az=(10.1+2.1*tt)*(1+.08*np.sin(1.9*j+i))
        sf=1.1+(.22*np.sin(ang+.6*i))
        d=ellipse(px,py,height,ax,ay,az,2.6*np.cos(ang)*sf,2.2*np.sin(ang)*sf)
        # Derive billows from 3D deforming iso-surfaces. The direction of
        # the position distortion follows the rising cell, not z-slices.
        field=(1-sm(.46,1.21,d+.06*meso+.035*edge))*(.60+.13*tt)*meta['weight']
        billows=np.maximum(billows,field)
        # Smaller upward daughter puff; offset spatially and stretched along
        # tilted flow, producing scallops but never a row of flat discs.
        off=ang+1.33+(j%3)*.37
        d2=ellipse(px+5.6*np.cos(off),py+5.3*np.sin(off),height+4.1,
                  ax*.61,ay*.57,az*.67,2.9*np.cos(off),1.8*np.sin(off))
        spr=(1-sm(.49,1.24,d2+.046*meso+.037*edge))*(.48+.10*tt)*meta['weight']
        billows=np.maximum(billows,spr)
    # Use a smooth, irregular union; avoid artificial periodic spheres.
    plume=np.maximum(trunk,billows)
    # Dry-air fingers bite into exterior edges in *three dimensions* but do
    # not remove the supported central stem.
    nibble=sm(.45,.97,rxy)*sm(35,70,z)*(.085*sm(-.1,1.2,meso)+.036*sm(.2,1.4,edge))
    plume=np.clip(plume-nibble,0.,1.)
    wet=np.maximum(wet,plume)
    tracked.append(dict(root_idx=i,source_root=[root['x'],root['y']],top=meta['top'],billows=len(meta['heights']),trajectory=[meta['xdr'],meta['ydr']]))
# Retain S170 exact basal cloud connection; above it is an open convective
# structure. Below z28 the tested S170 volume is bit-for-bit identical.
wet=S170*(1-sm(27,52,z))+wet*sm(27,52,z)
# Eroded dry-air tunnels between shafts, with tilted centerlines and tortuous
# 3D cavities; no horizontal slabs and no global opacity reduction.
voidspec=[(50,52,63,7.7,10.2,19, .84, 6,-3),
          (53,64,80,8.9,9.0,21,.93,-7,2),
          (42,39,84,6.8,7.0,18,.66,-6,3),
          (67,49,91,8.1,8.3,14,.72,4,-3),
          (48,74,63,7.6,8.1,19,.78,-5,4)]
for cx,cy,cz,rx,ry,rz,depth,dx,dy in voidspec:
    d=ellipse(cx+.22*flowx,cy+.22*flowy,cz,rx,ry,rz,dx,dy)
    dry=1-sm(.37,1.23,d+.053*meso)
    wet*=1-depth*dry*sm(37,57,z)
# True glaciated outflow: ONE contiguous irregular crown with downwind
# feathered fibers. No ring shells, screen-facing planes or repeating heights.
root=rootpos[0]
base_x,base_y=root['x']+11.5,root['y']-8.2
windx,windy=.85,-.527
a=(x-base_x)*windx+(y-base_y)*windy
b=-(x-base_x)*windy+(y-base_y)*windx
u=sm(-11,2,a)*(1-sm(47,62,a))
# Upper envelope bends/descends downwind; thinner toward the distal margin.
fanwidth=8.1+18.0*sm(-2,53,a)
centerline=.52*flowy+1.8*np.sin(a*.055)
fanw=np.maximum(0.,1-sm(.53,1.21,np.abs(b-centerline)/(fanwidth+.001)))
roof=104.4+.07*a-1.4*sm(14,54,a)+.75*macro
h=5.8-2.9*sm(4,53,a)+.4*sm(-5,14,a)
# deliberately a thin, ragged physical ice veil, not opaque horizontal cap
baselens=(1-sm(.41,1.19,np.abs(z-roof)/(h+.001)))*u*fanw
baselens*=np.clip(.52+.095*macro+.095*meso+.045*edge,.18,.81)
ice=.29*baselens
ribbons=[]
for k,lat in enumerate((-.80,-.47,-.16,.21,.54,.80)):
    start=float((-2+3*(k%3)))
    end=float((35.+(k%4)*5.5))
    along=sm(start-6,start+3,a)*(1-sm(end-8,end+4,a))
    offset=lat*(9.8+15.2*sm(-4,54,a))
    offset+=((1.2+.24*k)*np.sin(a*(.079+.003*k)+k*.91))
    # Individual streamers have different uplift and downwind *vertical*
    # curvature, so they cannot form a single stack of horizontal discs.
    stream_roof=roof+(k-2.8)*1.27-2.8*sm(18,55,a)*(.5+.11*k)+.46*flowx
    width=(2.1+.45*(k%3))*(1-.17*sm(10,48,a))
    hstream=2.4+(.5*(k%2))
    lateral=(1-sm(.40,1.28,np.abs(b-offset)/(width+.001)))
    vertical=(1-sm(.40,1.22,np.abs(z-stream_roof)/(hstream+.001)))
    # Fractal breakage only along physically advected streamers.
    fract=np.clip(.75+.11*meso+.05*edge,.44,.96)
    ribbon=.42*along*lateral*vertical*fract
    ice=np.maximum(ice,ribbon)
    ribbons.append(dict(id=k,begin=start,end=end,fan_offset=lat))
# Attached ice neck and smaller overshooting dome. The source wet towers
# persist under the fan; the top is not a free-floating pancake.
neck=(1-sm(.43,1.24,ellipse(base_x-3,base_y+2,102,9.2,10.1,11.2,-3,1)+.025*meso))*.52
head=(1-sm(.42,1.17,ellipse(base_x-5,base_y+3,111,6.8,6.7,6.3,1.3,-1.8)+.025*meso))*.37
ice=np.maximum(ice,np.maximum(neck,head))
# Ice dry slots create ragged open gaps between feathers.
for cx,cy,cz,rx,ry,rz in ((94,24,106,7.2,7.2,5.4),(101,39,104,7.4,8.0,4.3)):
    ice*=1-.52*(1-sm(.38,1.24,ellipse(cx,cy,cz,rx,ry,rz)))
shape=np.maximum(wet,ice)
perim=np.minimum.reduce(np.broadcast_arrays(x,W-1-x,y,H-1-y))
shape*=sm(2,8,perim)*sm(2,8,z)*(1-sm(111,119,z))
shape=np.where(z<28,S170,shape)
shape=np.clip(shape,0,1).astype('f4')
assert np.isfinite(shape).all() and float(shape.min())>=0 and float(shape.max())<=1
assert np.allclose(shape[10:28],S170[10:28],rtol=0,atol=0)
assert all(float(q.max())<=1e-5 for q in (shape[0],shape[-1],shape[:,0],shape[:,-1],shape[:,:,0],shape[:,:,-1]))
lab,n=label(shape>.14);counts=np.bincount(lab.ravel())[1:];connected=float(max(counts)/max(1,sum(counts)))
assert connected>.91,('storm split',connected)
assert .025<float(np.mean(shape[84:112]>.12))<.30
assert float(np.mean(shape[32:84]>.12))<.45
# Material phase shares exact density coordinates. Its ice is not allowed to
# create any alpha independent of the physical cloud density.
phase=(ice/(ice+wet+.05))*sm(65,95,z)*sm(.045,.18,shape)
phase=gaussian_filter(np.clip(phase,0,1),(.6,.75,.75))
small=phase.reshape(60,2,56,2,56,2).mean(axis=(1,3,5)).astype('f4')
assert small.max()>.30 and small[:22].mean()<.0003
assert (small[40:]>.22).mean()>.0025
vol.parent.mkdir(parents=True,exist_ok=True)
shape.astype('<f2').tofile(vol);small.astype('<f2').tofile(phasepath)
assert vol.stat().st_size==D*H*W*2 and phasepath.stat().st_size==56*56*60*2
assert all(hashlib.sha256((P/k).read_bytes()).hexdigest()==h for k,h in original.items())
# A significant *spatial* redistribution versus S174; brightness/opacity not touched.
reduced=int(np.sum(S174-shape>.1));added=int(np.sum(shape-S174>.1))
assert reduced>9000 and added>9000,(reduced,added)
summary={
 'version':'S175 / 8.5.7-dev.87 PRIVATE / ART VETO',
 'source_field':'Field8, original 443x104x598 source-rooted VDB frames',
 'density_sha256':hashlib.sha256(vol.read_bytes()).hexdigest(),
 'phase_sha256':hashlib.sha256(phasepath.read_bytes()).hexdigest(),
 'all_original_71_animated_VDB_sha_unchanged':True,
 'original_VDB_field_families':sorted({int(f.parent.name.split('_')[1]) for f in oldfiles}),
 'source_root_positions':rootpos,
 'source_170_baseline_exact_z10_27':True,
 'connected_component_fraction_gt_0p14':connected,
 'upper_occupancy_gt_0p12':float(np.mean(shape[84:112]>.12)),
 'middle_occupancy_gt_0p12':float(np.mean(shape[32:84]>.12)),
 'eroded_voxels_gt0p1_versus_s174':reduced,
 'new_voxels_gt0p1_versus_s174':added,
 'ice_phase_max':float(small.max()),
 'towers':tracked,'anvil_feathers':ribbons,
 'constraints':'No added shader steps, no camera cards, no VDB source change, no weather owner, no global opacity/lighting tweak',
 'qualification':'Only one Field8 visual trial; NOT full ten-family generator; native and visual review mandatory',
}
metric.write_text(json.dumps(summary,indent=2)+'\n')
print(json.dumps({k:v for k,v in summary.items() if type(v) in (int,float,bool)},indent=2))
