#!/usr/bin/env python3
"""S160 PRIVATE Field 8 source-conditioned, finite-thickness 3D tower study.

Offline density authoring, *not* an atmospheric CFD model. Preserves the
original licensed/user VDB and S113 source without editing their bytes.
All coordinates/voxels are in S113 112x112x120 world-aligned source UVW;
there is no camera data, frame buffer, billboard or new weather owner.
"""
import hashlib
import json
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter, maximum_filter, label

ROOT=Path(__file__).resolve().parent.parent
SOURCE=ROOT/'assets/front_cc0_cloudpack_s113/field8_cc0_reauthored_wmo_cb_connected.r16f'
OUTPUT=ROOT/'assets/front_cb_s160_private/field8_source_conditioned_towers.r16f'
METRICS=ROOT/'research/S160_FIELD8_3D_SOURCE_ANATOMY_METRICS.json'
W,H,D=112,112,120

def soft(a, b, x):
    v=np.clip((x-a)/(b-a),0,1)
    return v*v*(3-2*v)

s=np.fromfile(SOURCE,dtype='<f2').astype('float32').reshape((D,H,W))
assert s.shape==(120,112,112) and np.isfinite(s).all() and 0<=s.min()<=s.max()<=1
src_sha=hashlib.sha256(SOURCE.read_bytes()).hexdigest()
rng=np.random.default_rng(8088123)
zz,yy,xx=np.meshgrid(np.arange(D,dtype=np.float32),np.arange(H,dtype=np.float32),np.arange(W,dtype=np.float32),indexing='ij')
h=zz/(D-1)
# Locate real base columns in S113 rather than inventing arbitrary separate
# 3D ellipsoids. Maxima are chosen only where source density persists over
# multiple adjacent altitudes.
base=gaussian_filter(np.mean(s[17:47],axis=0),sigma=5.0)
peaks=maximum_filter(base,size=19)
candidates=np.argwhere((base==peaks)&(base>0.095))
if len(candidates)<3:
  raise RuntimeError('Not enough authentic source towers; do not fabricate independent sources')
candidates=sorted(candidates,key=lambda q:-base[tuple(q)])
anchors=[]
for y,x in candidates:
  if all((float(x)-a[0])**2+(float(y)-a[1])**2>16.0**2 for a in anchors):
    anchors.append((float(x),float(y),float(base[y,x])))
  if len(anchors)>=4: break
if len(anchors)<3: raise RuntimeError('Source roots too close for distinct authentic towers')
# 3D entrainment structures and source-imprinted billows. This is a volume,
# not a 2-D extrusion. Anisotropic correlated 3D turbulence is deliberately
# subordinate to the three-dimensional source backbone.
coarse=gaussian_filter(rng.standard_normal(s.shape).astype('float32'),sigma=(3.2,4.2,5.0))
coarse=coarse/max(1e-5,float(np.std(coarse)))
fine=gaussian_filter(rng.standard_normal(s.shape).astype('float32'),sigma=(1.45,2.1,2.4))
fine=fine/max(1e-5,float(np.std(fine)))
# Smooth, material-specific 3-D deformation of every lofted source column.
# Avoid repeated same-radius cylinders and keep all material inside the source
# volume before hitting the renderer's proxy border.
loft=np.zeros_like(s)
plume_positions=[]
for i,(x0,y0,strength) in enumerate(anchors):
  wind=1 if i%2==0 else -1
  cx=x0+(4.0+1.35*i)*h*h + wind*2.6*np.sin(h*8.1+0.7*i)
  cy=y0+(3.1+1.2*i)*h*h + 2.4*np.sin(h*7.5+1.8*i)
  # Source's own altitude-varying density determines growth and decay.
  sig=(9.0+1.8*i)+(9.6+1.1*i)*np.sin(np.pi*np.clip(h,0,1))**2
  sigy=sig*(0.74+0.22*np.sin(3.1*h+i)**2)
  rad=np.sqrt(((xx-cx)/sig)**2+((yy-cy)/sigy)**2)
  rough=np.clip(1.0 +0.09*coarse+0.035*fine,0.74,1.28)
  blob=1.0-soft(0.62,1.33,rad*rough)
  vertical=soft(0.065+0.018*i,0.23+0.012*i,h)*(1.0-soft(0.83+0.015*i,0.995,h))
  # Preserve source-occupied columns and taper 3D boundaries smoothly.
  # No free-floating add-on at unoccupied source altitudes.
  growth=np.clip(0.39+0.52*gaussian_filter(s,sigma=(5,7,7)),.38,.88)
  plume=blob*vertical*growth*(0.90-0.08*i)*np.clip(0.83+0.16*coarse+0.08*fine,.40,1.1)
  loft=np.maximum(loft,plume.astype('float32'))
  plume_positions.append({'x':x0,'y':y0,'base_density':round(strength,5)})
# 3-D fibrous glaciated outflow derives from the elevated source column and
# lofted tower tops. No flat ice sheet, common bottom-Y cutoff, or gray oval.
# Distinct x/y trajectories impose anisotropic wind shear rather than
# camera-relative horizontal strokes.
upper=np.maximum(s,loft)
upper_source=gaussian_filter(np.max(upper[76:103],axis=0),sigma=3.6)
upper_source/=max(1e-5,float(upper_source.max()))
# Re-evaluate a spatially transported top-source map at each upper altitude.
from scipy.ndimage import map_coordinates
anvil=np.zeros_like(s)
for k in range(77,116):
  hh=k/119.0
  ys,xs=np.meshgrid(np.arange(H,dtype='float32'),np.arange(W,dtype='float32'),indexing='ij')
  # Continuity begins inside the existing convective top, then spreads
  # irregularly downwind; fibrous striations arise from 3D variation.
  sh=(hh-0.65)
  dx=sh*22.0+2.7*np.sin(xs/13.0+hh*9.0)
  dy=-sh*7.0+2.2*np.sin(ys/15.0+hh*11.0)
  sampled=map_coordinates(upper_source,[ys-dy,xs-dx],order=1,mode='constant')
  spread=gaussian_filter(sampled,sigma=2.1+sh*9.5)
  local=0.78+0.20*coarse[k]+0.12*fine[k]
  hEnvelope=soft(0.62,0.77,hh)*(1.0-soft(0.905,0.977,hh))
  anvil[k]=(0.37*spread*hEnvelope*np.clip(local,0.2,1.2)).astype('float32')
# Source, lofted towers and upper ice all participate in one scalar body.
# Keep much of the original S113 high-frequency structure and NEVER modify it.
volume=np.maximum(s,np.maximum(loft,anvil))
# Thin transitions with the existing source rather than alpha-compositing a
# separate detached object. Bias only the additions, not the source data.
volume=np.clip(volume,0.0,1.0)
volume[:4,:,:]=s[:4,:,:] # source boundary remains explicitly empty
# Hard safety envelope only at the horizontal source texture edge; subtract
# no arbitrary plane within the cloud body.
edge=np.minimum.reduce(np.broadcast_arrays(xx,W-1-xx,yy,H-1-yy))
mask=soft(1.0,7.0,edge)
volume=np.maximum(s,volume*mask)
assert np.all(np.isfinite(volume)) and volume.min()>=0 and volume.max()<=1
assert np.all(volume>=s-1e-6)
out=volume.astype('<f2')
OUTPUT.parent.mkdir(parents=True,exist_ok=True);out.tofile(OUTPUT)
metrics={'stage':'PRIVATE experimental, NOT art approved','shape':[D,H,W],
 'source_sha256':src_sha,'output_sha256':hashlib.sha256(OUTPUT.read_bytes()).hexdigest(),
 'source_anchors':plume_positions,'bytes':OUTPUT.stat().st_size,
 'input_occupied_fraction_gt_0.10':float(np.mean(s>.10)),
 'output_occupied_fraction_gt_0.10':float(np.mean(volume>.10)),
 'minmax':[float(volume.min()),float(volume.max())],
 'per_altitude_occupied_gt_0.15':[float(np.mean(volume[k]>.15)) for k in range(D)],
 'threshold_connectivity':{}}
for thresh in (0.06,0.10,0.17,0.28):
 comp,n=label(volume>thresh)
 counts=np.bincount(comp.ravel())[1:]
 metrics['threshold_connectivity'][str(thresh)]={'components':int(n),'largest_component_share':float(counts.max()/counts.sum()) if len(counts) else 0,
  'active_voxels':int(counts.sum())}
METRICS.write_text(json.dumps(metrics,indent=2))
print(json.dumps({k:v for k,v in metrics.items() if k!='per_altitude_occupied_gt_0.15'},indent=2))
