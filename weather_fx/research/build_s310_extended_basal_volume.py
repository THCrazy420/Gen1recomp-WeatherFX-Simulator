#!/usr/bin/env python3
"""S310 experimental 32-slice native 3D cloud with lower source-rooted pannus.

A distinct VOLUME below old Field8 base is allocated. Earlier 24 layers are
copied exactly into slices 8..31, never rescaled, blurred, or damaged. The shader
remaps world-to-texture coordinates so original voxel centers remain fixed.
This model only extrapolates source-derived low condensate into the 8 new lower
slices, physically tapering to empty space without hard XY/Z column clips.
"""
from __future__ import annotations
from pathlib import Path
import hashlib, json
import numpy as np
from scipy import ndimage as ndi
ROOT=Path(__file__).resolve().parents[1]
IN=ROOT/'assets/front_cb_s309_private/field_8'
OUT=ROOT/'assets/front_cb_s310_private/field_8';OUT.mkdir(parents=True,exist_ok=True)
YY,XX=np.mgrid[:192,:256]

def roots(a):
 support=ndi.gaussian_filter(np.max(a[1:7],axis=0),sigma=(4.2,4.6),mode='constant')
 maximum=(support>=ndi.maximum_filter(support,size=(23,23),mode='constant')-1.e-7)&(support>.095)
 ys,xs=np.where(maximum)
 peaks=sorted(zip(support[ys,xs],xs,ys),key=lambda t:(-float(t[0]),int(t[1]),int(t[2])))
 selected=[]
 for value,cx,cy in peaks:
  if cx<20 or cx>235 or cy<18 or cy>175:continue
  if any(((cx-x)/21.)**2+((cy-y)/22.)**2<1 for _,x,y in selected):continue
  selected.append((float(value),int(cx),int(cy)))
  if len(selected)>=9:break
 assert len(selected)>=5,len(selected)
 return selected

def build(a):
 out=np.zeros((32,192,256),dtype='f4')
 out[8:]=a
 pk=roots(a)
 # Only use original 3D near-base source, never invented atmospheric noise.
 base=ndi.gaussian_filter(.35*a[0]+.44*a[1]+.21*a[2],sigma=(1.75,2.65),mode='constant')
 sourceSupport=ndi.gaussian_filter(np.max(a[1:6],axis=0),sigma=3.2,mode='constant')
 valid=np.clip((sourceSupport-.017)/.16,0,1)
 valid=valid*valid*(3.-2.*valid)
 for j in range(8):
  depth=8-j
  mat=np.zeros((192,256),dtype='f4')
  for rank,(support,x,y) in enumerate(pk):
   # Root orientation/height is nonperiodic, dependent on ORIGINAL VDB pocket.
   tilt=(x-128.)/128.
   curl=(y-96.)/96.
   shiftx=depth*.72*tilt
   shifty=depth*.45*curl
   x0=x+shiftx;y0=y+shifty
   widthx=11.0+9.0*np.clip(support/.5,0,1)
   widthy=11.0+7.5*np.clip(support/.5,0,1)
   mask=np.exp(-.76*(((XX-x0)/widthx)**2+((YY-y0)/widthy)**2)).astype('f4')
   # Densest parent updraft's pannus is relatively short; younger feeders
   # sometimes have slightly longer ragged extensions. WMO: pannus may merge.
   lifetime=2.2+1.6*np.clip(support/.5,0,1)+(0.40 if rank>=4 else 0.0)
   strength=.83 if rank==0 else .92
   alpha=strength*np.exp(-(depth-1)/lifetime)
   mat=np.maximum(mat,base*mask*alpha)
  # Local 3D source support only. Outside the original cloud there is no
  # synthetic uniform fog. Last basal layer tapers toward zero in world space.
  mat*=valid
  mat*= (.29 if j==0 else 1.0)
  out[j]=mat
 # Upper original 24 slices retain exact half floats, not even float math.
 result=out.astype('<f2')
 assert np.array_equal(result[8:],a.astype('<f2'))
 boundary=max(float(result[:,:,0].max()),float(result[:,:,-1].max()),float(result[:,0,:].max()),float(result[:,-1,:].max()))
 assert boundary<.017,boundary
 # Coordinate invariance CPU oracle: physically identical old world sample
 # centers (z+0.5)/24 map exactly to new (z+8.5)/32.
 u=(np.arange(24,dtype=np.float64)+.5)/24.
 reproject=(u+8./24.)/(32./24.)
 expected=(np.arange(24,dtype=np.float64)+8.5)/32.
 assert np.max(np.abs(reproject-expected))<1.e-14
 return result,pk,boundary

ledger=[]
for path in sorted(IN.glob('frame_*.r16f')):
 a=np.fromfile(path,'<f2').reshape(24,192,256).astype('f4')
 out,pk,b=build(a)
 p=OUT/path.name;p.write_bytes(out.tobytes())
 assert p.stat().st_size==256*192*32*2
 total=float(out[:8].astype('f4').sum())
 new=dict(frame=path.name,source_sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
  extended_sha256=hashlib.sha256(p.read_bytes()).hexdigest(),
  source24_layer_byte_exact=True,extra_basal_8_layer_mass=total,
  max_horizontal_edge_density=b,source_root_centers=[dict(x=x,y=y,v=v) for v,x,y in pk])
 ledger.append(new)
 print(p.name,'basal',round(total,1),'roots',len(pk),'rim',round(b,5))
(ROOT/'research/S310_EXTENSION_CPU_WORLD_MAPPING_PROOF.json').write_text(json.dumps({'experiment':'S310','approved':False,'base':'S309 24 original slices are byte identical at new slice indices 8..31',
 'world_map_invariant':'new_texture_v=(old_normalized_v+8/24)/(32/24) = (old_z+8.5)/32',
 'known_limit':'GPU shader/native software frames and hardware profiling still required',
 'frames':ledger},indent=2)+'\n')
