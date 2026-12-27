#!/usr/bin/env python3
"""S178 PRIVATE low-res source-registered ambient sky accessibility cache.

NOT sun direct-shadow transport, NOT full dynamic multiple scattering. Offline
shadowed hemisphere integration; emitted as 3D R16F paired with S175 atlas.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import shift
import hashlib, json
R=Path(__file__).resolve().parents[1]
src=R/'assets/front_cb_s175_private/field8_advected_updrafts_112x112x120.r16f'
out=R/'assets/front_cb_s178_private/field8_sky_access_56x56x60.r16f'
metric=R/'research/S178_SKY_ACCESSIBILITY_METRICS.json'
shape=(120,112,112)
raw=np.fromfile(src,dtype='<f2')
assert raw.size==int(np.prod(shape))
rho=raw.astype('f4').reshape(shape)
assert (rho>=0).all() and (rho<=1).all()
small=rho.reshape(60,2,56,2,56,2).mean(axis=(1,3,5)).astype('f4')
# Uniform equal-solid-angle hemispheric proxy. 5 rays with more upward than
# lateral travel, so neither tall towers nor their dark interiors are flattened.
# Indices stored (z, source-y, source-x) with z increasing upward.
directions=[(1.,0.,0.),(.74,.67,0.),(.74,-.67,0.),(.74,0.,.67),(.74,0.,-.67)]
dist=np.array([1.,2.2,3.8,5.8,8.4,11.6,15.6,20.4,26.,33.,41.,51.,63.],dtype='f4')
coef=.235  # dimensionless per original two-source-voxel coarse pitch, experimental
vis=[]
for zdir,ydir,xdir in directions:
    tau=np.zeros_like(small)
    last=0.0
    for d in dist:
        dt=float(d-last)
        # Shift +d to LOOK AHEAD along ray (array[z] reads upstream[z+d]);
        # scipy shift(data, positive) samples upstream[z-d], hence NEGATIVE shift.
        sampled=shift(small,shift=(-zdir*float(d),-ydir*float(d),-xdir*float(d)),
                      order=1,mode='constant',cval=0.0,prefilter=False)
        tau+=sampled * (coef*dt)
        last=float(d)
    vis.append(np.exp(-np.minimum(tau,16.0)))
sky=np.clip(np.mean(vis,axis=0),0,1).astype('f4')
# Reject solid gray field: extreme higher-vs-lower and interior-vs-envelope
# differences must remain source-rooted, not altitude/position-only lighting.
occ=small>.10
assert occ.any()
lo=sky[:20][occ[:20]]; hi=sky[40:][occ[40:]]
assert len(lo)>100 and len(hi)>100
print('S178 visibility within cloud: low median',np.median(lo),'upper median',np.median(hi), 'all min',sky.min(),'max',sky.max())
assert np.median(hi)>np.median(lo)*1.2
assert float(np.percentile(sky[occ],90))>float(np.percentile(sky[occ],10))*2
# Underflow-safe half float, no camera/seed/light-dependent data. Recompute
# based on *source volume* on genotypic asset bake, not on each game frame.
out.parent.mkdir(exist_ok=True,parents=True)
sky.astype('<f2').tofile(out)
assert out.stat().st_size==56*56*60*2
stats={
 'density_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),
 'cache_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),
 'grid_zyx':[60,56,56], 'bytes':out.stat().st_size,
 'directions_zyx':directions,'sample_d_coarse':dist.tolist(),'optical_coeff':coef,
 'in_cloud_lower_p10_p50_p90':np.percentile(lo,[10,50,90]).tolist(),
 'in_cloud_upper_p10_p50_p90':np.percentile(hi,[10,50,90]).tolist(),
 'all_in_cloud_p10_p50_p90':np.percentile(sky[occ],[10,50,90]).tolist(),
 'provenance':'S175 immutable density in identical XYZ, sky ambient ONLY, no micro-VDB evolution',
 'qualification':'OFF default, not AAA approved, not production dynamic light cache'
}
metric.write_text(json.dumps(stats,indent=2)+'\n')
print(json.dumps(stats,indent=2))
