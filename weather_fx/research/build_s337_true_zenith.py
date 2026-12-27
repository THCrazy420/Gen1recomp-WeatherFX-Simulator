#!/usr/bin/env python3
"""S337 source-matched vertical 3D sun/sky optical column.

Uses the exact original 3D density frames or their explicitly chosen private
source descendants. Never edits existing source VDBs or directional S322 light.
Each R16F voxel contains the (unscaled) sum of authored density ABOVE that
voxel's altitude, in the source texture's positive-Z/physical-up direction.
This is a vertical optical-depth cache; no color, alpha, or camera ownership.
"""
from pathlib import Path
import hashlib,json
import numpy as np
from scipy.ndimage import gaussian_filter
ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'assets'
PROFILES={
 'original':('front_cb_vdb',128,96,24),
 's316':('front_cb_s316_private',256,192,32),
 's326':('front_cb_s326_private',256,192,32),
 's329':('front_cb_s329_private',256,192,32),
 's318':('front_cb_s318_private',128,96,24),
}
SHA=lambda b:hashlib.sha256(b).hexdigest()
def vertical_zenith(a):
 assert a.ndim==3 and np.isfinite(a).all() and np.min(a)>=0
 z,h,w=a.shape
 assert h%2==0 and w%2==0
 reduced=a.reshape(z,h//2,2,w//2,2).mean(axis=(2,4))
 # Same bounded subtexel light-only prefilter used in the existing S322 cones.
 reduced=gaussian_filter(reduced,(.25,.42,.42),mode='nearest').astype('f4')
 # At slice k, optical depth is the integrated (prefiltered) density strictly
 # ABOVE k, exactly zero at the top of the volume. Integrating from the top
 # to the bottom also avoids noise from repeatedly stepping through a volume
 # texture when the camera moves.
 result=np.zeros_like(reduced)
 running=np.zeros_like(reduced[0])
 for k in range(z-2,-1,-1):
  running+=reduced[k+1]
  result[k]=running
 return result.astype('<f2')
def main():
 records=[]
 root=BASE/'front_s337_zenith_private'
 for profile,(folder,w,h,d) in PROFILES.items():
  frames=sorted((BASE/folder).glob('field_*/frame_*.r16f'))
  for f in frames:
   raw=f.read_bytes()
   assert len(raw)==w*h*d*2,(profile,f,len(raw))
   density=np.frombuffer(raw,dtype='<f2').reshape(d,h,w).astype('f4')
   zenith=vertical_zenith(density)
   assert zenith.shape==(d,h//2,w//2)
   assert float(zenith.max())<40 and float(zenith.min())>=0
   assert not np.any(np.diff(zenith.astype('f4'),axis=0)>0.06),f
   output=root/profile/f.parent.name/f.name
   output.parent.mkdir(exist_ok=True,parents=True)
   binary=zenith.tobytes()
   output.write_bytes(binary)
   records.append(dict(profile=profile,frame=str(f.relative_to(ROOT)),source_sha256=SHA(raw),
     zenith=str(output.relative_to(ROOT)),zenith_sha256=SHA(binary),
     source_dims=[w,h,d],zenith_dims=[w//2,h//2,d],
     vertical_min=float(zenith.min()),vertical_max=float(zenith.max()),
     top_zero=bool(np.all(zenith[-1]==0)),bytes=len(binary)))
 totals={name:sum(x['profile']==name for x in records) for name in PROFILES}
 assert totals=={'original':71,'s316':8,'s326':8,'s329':8,'s318':7},totals
 assert all(x['top_zero'] for x in records)
 report=dict(pass_id='S337',source_kind='real original/user 3D VDB and exact chosen private source bank',
  method='vertical upward density integral per voxel, R16F; source-matched world-space 3D',
  original_geometry_modified=False,frame_counts=totals,frame_count=len(records),
  total_bytes=sum(x['bytes'] for x in records),camera_dependent=False,visual_approved=False,
  records=records)
 (ROOT/'research/S337_ZENITH_GEOMETRY_MANIFEST.json').write_text(json.dumps(report,indent=2)+'\n')
 print('PASS S337',totals,report['total_bytes'],'bytes')
if __name__=='__main__':main()
