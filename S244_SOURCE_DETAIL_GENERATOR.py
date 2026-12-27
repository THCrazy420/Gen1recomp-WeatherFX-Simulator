"""S244 research-only periodic 3D detail atlas; deterministic editable generator.
The 3D detail never changes weather coverage/cloud IDs or source macros.
"""
from pathlib import Path
import json,hashlib
import numpy as np
N=64
rng=np.random.default_rng(24420261020)
p=np.arange(N,dtype=np.float32)/N
X,Y,Z=np.meshgrid(p,p,p,indexing='ij')
def noise(freq):
    tab=rng.uniform(0,1,(freq,freq,freq)).astype(np.float32)
    u=X*freq;v=Y*freq;w=Z*freq
    ix=np.floor(u).astype(np.int32)%freq; iy=np.floor(v).astype(np.int32)%freq; iz=np.floor(w).astype(np.int32)%freq
    fx=u-np.floor(u);fy=v-np.floor(v);fz=w-np.floor(w)
    fx=fx*fx*(3-2*fx);fy=fy*fy*(3-2*fy);fz=fz*fz*(3-2*fz)
    out=np.zeros_like(X)
    for dx in (0,1):
      for dy in (0,1):
       for dz in (0,1):
        weights=(fx if dx else 1-fx)*(fy if dy else 1-fy)*(fz if dz else 1-fz)
        out+=tab[(ix+dx)%freq,(iy+dy)%freq,(iz+dz)%freq]*weights
    return out
macro=noise(4);meso=noise(9);micro=noise(19)
# Periodic nearest-cell distance, 7^3 lattice with seeded irregular feature points.
freq=7
cent=rng.uniform(.18,.82,(freq,freq,freq,3)).astype(np.float32)
fx=X*freq;fy=Y*freq;fz=Z*freq
cx=np.floor(fx).astype(np.int16);cy=np.floor(fy).astype(np.int16);cz=np.floor(fz).astype(np.int16)
short=np.ones_like(X)*1000
for dx in (-1,0,1):
 for dy in (-1,0,1):
  for dz in (-1,0,1):
   cell=cent[(cx+dx)%freq,(cy+dy)%freq,(cz+dz)%freq]
   ds=(fx-(cx+dx+cell[...,0]))**2+(fy-(cy+dy+cell[...,1]))**2+(fz-(cz+dz+cell[...,2]))**2
   short=np.minimum(short,ds)
dist=np.sqrt(short)
# Higher values mean denser coherent billow lobes, lower values are dry vents.
worley=np.clip(1.12-dist/.92,0,1)
field=.42*macro+.30*meso+.12*micro+.16*worley
field=np.clip((field-.37)/.30,0,1)
field=np.clip(field,0,1).astype(np.float32)
raw=field.transpose(2,1,0).astype('<f2').tobytes()
assert len(raw)==N*N*N*2
p=Path(__file__).resolve().parent/'assets/cloud_s244_detail';p.mkdir(parents=True,exist_ok=True)
out=p/'periodic_perlin_worley_64x64x64.r16f';out.write_bytes(raw)
metadata={"purpose":"private S244 resolution-separated world-anchored 3D boundary detail; no weather ownership","method":"periodic smooth 3D value-noise octaves + jittered Worley7 cellular mask","resolution":[N,N,N],"channels":"R16F","layout":"z slices of row-major y,x little-endian binary16","seed":24420261020,"sha256":hashlib.sha256(raw).hexdigest(),"mean":float(field.mean()),"stddev":float(field.std()),"min":float(field.min()),"max":float(field.max()),"generation":"make_s244_3d_edge.py"}
(p/'PERIODIC_3D_DETAIL_PROVENANCE.json').write_text(json.dumps(metadata,indent=2)+'\n')
print(json.dumps(metadata,indent=2))
