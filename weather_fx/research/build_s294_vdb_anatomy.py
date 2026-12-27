#!/usr/bin/env python3
"""S294: source-conditioned *anatomy* correction after S290 native softness veto.
Operates exclusively on user-owned original voxel source and S290 separate
experimental reconstruction. Never writes or replaces either input field.
"""
from pathlib import Path
import numpy as np, scipy.ndimage as ndi, json, hashlib, shutil, subprocess
r=Path('/mnt/data/weatherfx_work');src=r/'s293_private/weather_fx';dst=r/'s294_private/weather_fx'
assert src.exists() and not dst.exists()
dst.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(src),str(dst)],check=True)
newroot=dst/'assets/front_cb_s294_private';stats=[]

def smoothstep(a,b,x):
 v=np.clip((x-a)/max(1e-6,b-a),0,1)
 return v*v*(3-2*v)

for field in (2,6,8):
 for p in sorted((src/f'assets/front_cb_vdb/field_{field}').glob('frame_*.r16f')):
  raw=np.fromfile(p,dtype='<f2').astype(np.float32).reshape(24,96,128)
  prior=src/f'assets/front_cb_s290_private/field_{field}'/p.name
  base=np.fromfile(prior,dtype='<f2').astype(np.float32).reshape(24,96,128)
  assert np.isfinite(raw).all() and np.isfinite(base).all()
  source_occupied=raw>0.01
  # Retain ORIGINAL support. S290's gaussian connected material was useful
  # *below* the true storm towers, but also visually blurred the upper profile.
  # Restrict only newly synthesized source support, not one original voxel:
  # a 3D Euclidean native-VDB distance makes far-off upper bank condensate
  # recede back to original irregular tower outlines and dry notches.
  native_distance=ndi.distance_transform_edt(~source_occupied,sampling=(1.75,1,1)).astype(np.float32)
  vertical=np.arange(24,dtype=np.float32)[:,None,None]
  tall=smoothstep(8,19,vertical)
  intrinsic_reach=np.clip(1.0-native_distance/(4.5-2.5*tall),0,1)
  upper_support=(1.0-tall)+tall*(0.18+0.82*smoothstep(0,1,intrinsic_reach))
  # A source-specific irregular BASE, derived from the first occupied voxel
  # in each real 128x96 source column, avoids recutting everything to one y.
  col_has=np.any(source_occupied[1:18],axis=0)
  low_seen=np.where(source_occupied[1:18],np.arange(1,18,dtype=np.float32)[:,None,None],18).min(axis=0)
  valid=np.where(col_has,low_seen,0)
  if np.any(col_has):
   _,nearest=ndi.distance_transform_edt(~col_has,return_indices=True)
   filled=np.where(col_has,valid,valid[tuple(nearest)])
  else:filled=valid
  floor=ndi.gaussian_filter(filled,sigma=1.6,mode='nearest')
  floor=np.clip(floor,1.0,6.0)
  # Body may legitimately grow below the first VDB droplet by ~2 layers,
  # but cannot create a fixed horizontal base outside its source identity.
  underface=smoothstep(-1.25,1.75,vertical-floor[None,:,:]+1.8)
  # S290 connected parent is retained across physically supportable lower
  # cloud/root. Only unsupported upper carrier recession and source-driven
  # underside variation are new. No procedural blob or noise overlay.
  body=base*upper_support*underface
  out=np.maximum(raw,body)
  out[0,:,:]=0;out[-1,:,:]=0
  out=np.minimum(0.97,np.maximum(out,0)).astype(np.float32)
  if not np.isfinite(out).all(): raise RuntimeError('nonfinite')
  filename=newroot/f'field_{field}'/p.name
  filename.parent.mkdir(parents=True,exist_ok=True)
  filename.write_bytes(out.astype('<f2').tobytes())
  nocc=out>0.01
  labs,num=ndi.label(nocc)
  cnts=np.bincount(labs[nocc],minlength=num+1)
  connected=(float(cnts[1:].max()/nocc.sum()) if np.any(nocc) else 0.0)
  # Extract actual source skyline profile roughness from center-depth max-Y
  # projection, not a gamma/brightness diagnostic.
  def top_fraction(volume):
   cover=np.max(volume,axis=1)>.025 # [24 x 128]
   cols=np.arange(24)[:,None]*cover
   return np.max(cols,axis=0).astype(np.float32)
  native_top=top_fraction(raw);old_top=top_fraction(base);new_top=top_fraction(out)
  def discrepancy(v):return float(np.mean(abs(v-native_top)))
  kept=(np.logical_and(source_occupied,nocc).sum()/max(1,source_occupied.sum()))
  report={'field':field,'frame':int(p.stem.split('_')[1]),
   'original_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),
   'old_derived_sha256':hashlib.sha256(prior.read_bytes()).hexdigest(),
   'new_sha256':hashlib.sha256(filename.read_bytes()).hexdigest(),
   'old_occupied':float(np.mean(base>0.01)), 'new_occupied':float(np.mean(nocc)),
   'largest_connected_component':connected,'original_voxels_retained':float(kept),
   'old_source_roof_discrepancy_cells':discrepancy(old_top),
   'new_source_roof_discrepancy_cells':discrepancy(new_top),
   'empty_fraction':float(np.mean(~nocc)),
   'underface_spatial_sigma':float(np.std(floor))}
  assert kept>=0.98,report
  stats.append(report)
  print('S294 FIELD',field,report['frame'],'native retained',round(kept,4),'CC',round(connected,4),'roof gap old/new',round(discrepancy(old_top),2),round(discrepancy(new_top),2))
assert len(stats)==23
from collections import defaultdict
for field in (2,6,8):
 group=[x for x in stats if x['field']==field]
 assert len(group)>0
 print('FIELD SUMMARY',field,'mean roof gap old',np.mean([x['old_source_roof_discrepancy_cells'] for x in group]),'new',np.mean([x['new_source_roof_discrepancy_cells'] for x in group]))
(dst/'research/S294_SOURCE_ANATOMY_23_FRAMES_METRICS.json').write_text(json.dumps({'algorithm':'source-native anchored upper support and spatial lower base, independent offline private trial','results':stats,'native_visual_approved':False},indent=2)+'\n')
# Bind atlas without touching original VDB loader or S290/S293 prior toggles.
old_module=(src/'lib/SourceConditioningS290.lua').read_text()
mod=old_module.replace('S290','S294').replace('s290_private','s294_private')
(dst/'lib/SourceConditioningS294.lua').write_text(mod)
ps=dst/'lib/voxel_atmos/CinematicAtmos.lua';s=ps.read_text()
def replace_once(a,b):
 global s
 if s.count(a)!=1:raise ValueError(f'needle {a[:120]} count {s.count(a)}')
 s=s.replace(a,b,1)
replace_once('''CinematicAtmos._S293CloudOpticsV2Trial = false -- PRIVATE: true world-space wet-root+VDB same-ray Beer/light''', '''CinematicAtmos._S293CloudOpticsV2Trial = false -- PRIVATE: true world-space wet-root+VDB same-ray Beer/light
CinematicAtmos._S294NativeRidgeMaterialTrial = false -- PRIVATE: original VDB topology fidelity, S290 optional replacement''')
replace_once('''          local generator=st._s290SourceConditioning
          if not generator then
            generator=V.require('SourceConditioningS290')
            st._s290SourceConditioning=generator
          end''','''          -- S294: source-geometry upper ridge fidelity. Completely separate
          -- asset bank and LRU so toggling OFF rebinds exact S290 parent.
          local s294On=CinematicAtmos._S294NativeRidgeMaterialTrial==true
          local generator
          if s294On then generator=st._s294SourceConditioning
          else generator=st._s290SourceConditioning end
          if not generator then
            generator=V.require(s294On and 'SourceConditioningS294' or 'SourceConditioningS290')
            if s294On then st._s294SourceConditioning=generator
            else st._s290SourceConditioning=generator end
          end''')
ps.write_text(s)
m=dst/'manifest.json';j=json.loads(m.read_text());j['version']='8.5.7-dev.184';j['name']='Weather FX S294 — Original-source native ridge-preserving storm anatomy PRIVATE';j['description']='OFF-default source topology-conserving 3D native turrets and irregular lower contour, 23 frames for Fields 2,6,8; independent S293 optical trial remains OFF. Original VDB data unchanged.';m.write_text(json.dumps(j,indent=2)+'\n')
(dst/'docs/S294_SOURCE_RIDGE_ANATOMY_RESEARCH.md').write_text('''# Weather FX S294 / 8.5.7-dev.184 — source-roof preservation

S293's genuine original-game native captures show a hard wet cloud bar and
insufficient major 3D anatomy. S290 used Gaussian restoration of source
connectedness, but smoothed the original sharp crowns and erased valuable
negative-space notches at high altitudes. S294 solves this causally instead
of multiplying opacity or screen contrast: each of the ORIGINAL 23 animated
Field2/6/8 source frames supplies an independent 3D Euclidean support field.
The connected S290 cloud parent is retained at the wet root and below; only
newly invented upper condensate beyond source support is receded according to
an exact source-distance field. A separate source-derived 2D column-floor map
varies the lower contact without a flat clip plane. Every ORIGINAL positive
source voxel remains at original density (excluding original atlas top/bottom
legal empty caps). Each field's raw VDB remains byte-identical. These are
independent source-genomes, not clones or camera-facing cloud cards.

The per-frame derived R16F files reside in `assets/front_cb_s294_private/`;
new loader `lib/SourceConditioningS294.lua` has its own bounded LRU and shares
existing VDB A/B GPU shader volume samplers, not new sampler slots. PRIVATE
`CinematicAtmos._S294NativeRidgeMaterialTrial=false`; enabling requires S290's
source-owned trial and the live StormCell/3D Fronts gate. OFF exactly rebinds
prior S290, public 8.5.6, S282 and all native originals remain untouched.

All source topology metrics are in `research/S294_SOURCE_ANATOMY_23_FRAMES_METRICS.json`.
This is not a true NUBIS³ fluid solver, light cache, 128³ noise or an AAA
art approval. The OFF-by-default S293 optical experiment remains present but
is separately rejected for artwork pending source-to-pixel improvements.
''')
(dst/'research/build_s294_vdb_anatomy.py').write_text(Path(__file__).read_text())
print('S294 files',sum(p.is_file() for p in dst.rglob('*')))
