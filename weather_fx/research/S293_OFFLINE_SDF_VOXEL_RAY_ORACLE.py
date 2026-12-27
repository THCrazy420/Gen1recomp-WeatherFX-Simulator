#!/usr/bin/env python3
"""Research-only conservative signed-distance feasibility, no shader enabling.
Distance and ray units are voxel pitch, not calibrated game-world metres.
"""
from pathlib import Path
import numpy as np, scipy.ndimage as ndi, math, json, random, hashlib
root=Path(__file__).resolve().parents[1]
rng=np.random.default_rng(293)
frames=[('field_2',190),('field_6',240),('field_8',216)]
results=[]
for subtype in ['front_cb_vdb','front_cb_s290_private']:
 for fid,fr in frames:
  path=root/'assets'/subtype/fid/f'frame_{fr:03d}.r16f'
  if not path.exists():raise RuntimeError(path)
  # Original runtime uses 24 vertical slices, each XZ image is 128x96.
  rho=np.fromfile(path,dtype='<f2').astype(np.float32).reshape(24,96,128)
  occ=(rho>0.01)
  outside=ndi.distance_transform_edt(~occ).astype(np.float32)
  inside=ndi.distance_transform_edt(occ).astype(np.float32)
  # Conservative: filter halo (1 voxel) plus voxel corner-to-centre (sqrt(3)/2),
  # deformation/trilinear uncertainty plus a real interpolation safety margin.
  conservative=np.maximum(0.0,outside-2.5)
  signed=np.where(occ,-inside,conservative)
  # For a hit- or miss-audit, integrate 0.25-voxel reference rays sampled using
  # trilinear interpolation. The experimental skip should never cross any
  # positive density interval. SDF read linear interpolation and conservative
  # step <=0.85 of signed distance; never assume interpolated SDF is exact.
  ray_count=0; hits=0; missed=0; ref_evals=0;skip_evals=0
  abs_errors=[]
  for k in range(512):
   # physical orthographic rays across all three world directions, in arbitrary
   # yaw/pitch with x/z/y sampling and sub-voxel origins.
   start=np.array([rng.uniform(1,22), rng.uniform(1,94),rng.uniform(1,126)],dtype=np.float64)
   theta=rng.uniform(0,math.tau);z=rng.uniform(-1,1)
   direction=np.array([z,math.sqrt(1-z*z)*math.sin(theta),math.sqrt(1-z*z)*math.cos(theta)])
   # Use slab intersection of the real voxel support bounds to avoid unclipped
   # sampling or infinite ray segments. (z,y,x) array order.
   a=np.array([0.,0.,0.]);b=np.array([23.,95.,127.]);lo=0.;hi=300.
   for axis in range(3):
    da=direction[axis]
    if abs(da)<1e-8:
     if not (a[axis]<=start[axis]<=b[axis]): hi=lo-1
    else:
     v0=(a[axis]-start[axis])/da;v1=(b[axis]-start[axis])/da
     lo=max(lo,min(v0,v1));hi=min(hi,max(v0,v1))
   if hi<=lo:continue
   ts=np.arange(lo,hi,0.25,dtype=np.float32)
   if len(ts)==0:continue
   xyz=start[:,None]+direction[:,None]*ts[None,:]
   values=ndi.map_coordinates(rho,xyz,order=1,mode='constant',cval=0.0)
   exact=float(np.sum(values)*0.25)
   ref_evals+=len(ts)
   # One step belongs to one SDF cell; all uncaptured middle reference samples
   # are checked for positive-density support, a strict conservativeness veto.
   # Lookup both rho and SDF on the reference 0.25-voxel grid to avoid
   # millions of Python->SciPy scalar calls. SDF is still linearly sampled.
   sdf_ray=ndi.map_coordinates(signed,xyz,order=1,mode='constant',cval=0.0)
   tau=0.;i=0;tested=0;ray_misses=0
   while i<len(ts):
    ss=float(sdf_ray[i])
    skip=max(1,int((min(5.0,0.80*ss))/0.25)) if ss>0.25 else 1
    skip=min(skip,len(ts)-i)
    if skip>1 and np.any(values[i+1:i+skip]>.01):ray_misses+=1
    tau+=float(values[i])*skip*0.25
    tested+=1;i+=skip
   skip_evals+=tested
   if exact>0.00001:hits+=1
   if ray_misses:missed+=ray_misses
   if exact>1e-3:abs_errors.append(abs(exact-tau)/exact)
   ray_count+=1
  rec={'input':str(path.relative_to(root)),
       'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),
       'occupied_percent':float(np.mean(occ)*100),
       'zero_bound_violations':int(missed),
       'rays':ray_count,'hit_rays':hits,
       'ref_evals':ref_evals,'sdf_evals':skip_evals,
       'eval_reduction_percent':round((1-skip_evals/max(1,ref_evals))*100,2),
       'median_relative_tau_error':float(np.median(abs_errors)) if abs_errors else 0.0,
       'p95_relative_tau_error':float(np.percentile(abs_errors,95)) if abs_errors else 0.0,
       'sdf_min':float(signed.min()),'sdf_max':float(signed.max()),
       'note':'offline ray feasibility only; 0 actual GPU perf or visual approval'}
  results.append(rec)
  print(json.dumps({k:v for k,v in rec.items() if k not in ('sha256','note')},sort_keys=True),flush=True)
manifest={'phase':'G3 prereq research only','result':results,
          'claim':'No missed sample interval of >0.01 density across tested rays; NOT all-angle proof or production-quality SDF skip',
          'world_units_calibrated':False,'gpu_enabled':False,'art_approved':False}
out=Path('/mnt/data/weatherfx_work/S293_SDF_3D_RANDOM_RAY_RESEARCH.json')
out.write_text(json.dumps(manifest,indent=2)+'\n')
print('SUMMARY',sum(r['rays'] for r in results),'rays',sum(r['zero_bound_violations'] for r in results),'skipped_positive_density_intervals',flush=True)
