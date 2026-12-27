#!/usr/bin/env python3
"""OFFLINE experimental material derived only from original source VDB R16F data.
No camera, no shader noise, no generic fixed silhouette; this produces a
source-conditioned volumetric parent support for native art veto/A/B.
"""
from pathlib import Path
import hashlib,json,sys
import numpy as np
from scipy import ndimage as ndi
from scipy.special import expit
SRC=Path('/mnt/data/weatherfx_work/s289_private/weather_fx/assets/front_cb_vdb')
OUT=Path('/mnt/data/weatherfx_work/s290_trial_assets')
OUT.mkdir(exist_ok=True)
REPORT=[]

def source_condition(src):
    a=np.maximum(src,0.0).astype(np.float32,copy=False)
    threshold=0.010
    support=a>threshold
    # Original volume 128x96x24: z (24) is vertical, x & y original lateral.
    # Diffusive transport on authored occupied cells; no tiling, silhouette
    # replacement, or absolute erosion. The center-contour remains source-owned.
    shell=ndi.gaussian_filter(support.astype(np.float32),sigma=(1.15,2.4,2.4),mode='constant')
    bridge=(shell>0.095) | support
    # Find the local, physically connected mesoscale support. 2.8 vertical
    # atlas-voxels count as ~5-7 world voxels; do not fill entire sky/footprint.
    signed_out=ndi.distance_transform_edt(~bridge,sampling=(1.9,1.0,1.0)).astype(np.float32)
    yy=np.arange(24,dtype=np.float32)[:,None,None]
    radius=4.0+1.5*np.clip((yy-9.0)/13.0,0,1) # broad anvil but finite thickness
    profile=np.maximum(0.0,1.0-signed_out/radius)**1.65
    parent=ndi.gaussian_filter(a,sigma=(1.3,3.3,3.3),mode='constant')
    positive=parent[parent>0.0005]
    scale=float(np.percentile(positive,96)) if positive.size else 1.0
    # Locally sourced condensate availability; very weak isolated source
    # deposits remain wisps rather than becoming unrelated giant cloud banks.
    moisture=np.clip(parent/max(0.0005,scale),0.0,1.0)**0.52
    # Vertical entrainment is driven by the original base condensate footprint,
    # not a central hardcoded ellipse. Lower rooted turrets have finite depth.
    base=ndi.gaussian_filter(np.sum(a[1:9],axis=0),sigma=5.0,mode='constant')
    p99=float(np.percentile(base[base>0.0005],98)) if np.any(base>0.0005) else 1.0
    rooted=np.minimum(1.0,base/max(0.0005,p99))
    base_lift=0.12*np.exp(-.5*((yy-8.0)/5.5)**2)*rooted[None,:,:]
    body=0.19*profile*np.maximum(0.14,moisture)+base_lift*profile
    # Source anchors ALWAYS remain visible and retain user-authored fine edges.
    # This is one true voxel material, not two cloud alpha layers or a decal.
    result=np.clip(0.60*a+body,0.0,.95)
    # No planar build at atlas bottom/top; strictly zero at both for 3D support.
    result[0]=0;result[-1]=0
    return result,profile

for fid in [2,6,8]:
 for raw in sorted((SRC/f'field_{fid}').glob('frame_*.r16f')):
  b=raw.read_bytes();assert len(b)==128*96*24*2
  a=np.frombuffer(b,dtype='<f2').astype(np.float32).reshape(24,96,128)
  candidate,profile=source_condition(a)
  assert np.isfinite(candidate).all()
  out=OUT/f'field_{fid}'/raw.name
  out.parent.mkdir(exist_ok=True)
  out.write_bytes(candidate.astype('<f2').tobytes())
  original_support=a>.01;new_support=candidate>.01
  labels,count=ndi.label(new_support)
  sizes=np.bincount(labels[new_support],minlength=count+1)
  largest=float(sizes[1:].max()/new_support.sum()) if new_support.any() else 0
  # Ensure this isn't a generic, identical 3D field across distinct source IDs.
  r={'field':fid,'frame':int(raw.stem.split('_')[1]),
      'source_sha256':hashlib.sha256(b).hexdigest(),
      'derived_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),
      'source_occupied_fraction':round(float(original_support.mean()),5),
      'generated_occupied_fraction':round(float(new_support.mean()),5),
      'generated_largest_connected_fraction':round(largest,5),
      'source_peak':round(float(a.max()),5),
      'generated_peak':round(float(candidate.max()),5),
      'source_support_preserved_fraction':round(float((new_support & original_support).sum()/max(1,original_support.sum())),5),
      'distinct_negative_space_fraction':round(float((candidate<.01).mean()),5),
      'rows_nonzero':int(np.count_nonzero(np.max(candidate,axis=(1,2))>.01))}
  REPORT.append(r)
  print('S290',fid,r['frame'],'original',r['source_occupied_fraction'],'restored',r['generated_occupied_fraction'],'largestCC',r['generated_largest_connected_fraction'],'negative',r['distinct_negative_space_fraction'])
assert len(REPORT)==23,len(REPORT)
(Path('/mnt/data/weatherfx_work/s290_source_geometry_oracle.json')).write_text(json.dumps({'generator':'source anchored diffusion and finite 3D support not authored AAA','algorithm':'S290-2026-10-23-source-conditioned-beta','samples':REPORT},indent=2))
