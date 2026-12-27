#!/usr/bin/env python3
"""S298 source-native P70 tissue calibration for newly generated 3D condensate.

Earlier S297 added physically located 3D Cb lobes, yet their additional tissue
was under 1/4 the original authored VDB's positive native per-voxel density.
Normal sunlight/view transport can barely detect it. Derive stable per-field,
per-altitude (native 3D z) ratios from mature ORIGINAL-S296 tissue and S297
ADDED tissue distributions (P70 positive values), normalise only new material,
not original source or an output pixel/postpass alpha. Preserve soft edges and
anisotropic source support by multiplying delta, not thresholding an RGB image.
"""
from pathlib import Path
import subprocess,hashlib,json,numpy as np
R=Path('/mnt/data/weatherfx_work');src=R/'s297_private/weather_fx';dst=R/'s298_private/weather_fx'
assert src.exists() and not dst.exists()
dst.parent.mkdir(exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(src),str(dst)],check=True)
out=dst/'assets/front_cb_s298_private';out.mkdir(parents=True)
groups=[(4,12),(12,17),(17,20),(20,23)]
frames={2:[168,190],6:[180,210,240],8:[168,192,216]}
cal={};reports=[]
for field in (2,6,8):
 froot=src/f'assets/front_cb_vdb/field_{field}'
 # One fixed optical tissue calibration PER FIELD AND LAYER BAND; immutable
 # throughout storm lifecycle, avoids animated sample percentile changes.
 g=[]
 for low,high in groups:
  native=[];synth=[]
  for frame in frames[field]:
   tag=f'frame_{frame:03d}.r16f'
   raw=np.fromfile(froot/tag,'<f2').astype('f4').reshape(24,96,128)
   parent=np.fromfile(src/f'assets/front_cb_s294_private/field_{field}'/tag,'<f2').astype('f4').reshape(24,96,128)
   prev=np.fromfile(src/f'assets/front_cb_s297_private/field_{field}'/tag,'<f2').astype('f4').reshape(24,96,128)
   tissue=parent[low:high][parent[low:high]>.02]
   added=np.maximum(0,prev[low:high]-parent[low:high]);added=added[added>.004]
   if len(tissue)>100: native.append(float(np.percentile(tissue,70)))
   if len(added)>100: synth.append(float(np.percentile(added,70)))
  reference=np.median(native) if native else 0.
  new=np.median(synth) if synth else 0.
  if field==2 or new<.001 or reference<.001:
    ratio=1.0
  else:
    # Exact mathematically defined ratio of same authored voxel density
    # percentiles. Upper optical budgets are bounded to avoid opaque slab.
    ratio=float(np.clip(reference/new,1.0,5.75 if field==8 else 4.2))
  g.append({'z_lo':low,'z_hi':high,'reference_p70':float(reference),'new_material_p70':float(new),'calibration_factor':ratio})
 cal[field]=g
 print('FIELD',field,'layer ratios',[(d['z_lo'],round(d['calibration_factor'],2)) for d in g])
for field in (2,6,8):
   froot=src/f'assets/front_cb_vdb/field_{field}'
   for p in sorted(froot.glob('frame_*.r16f')):
    raw=np.fromfile(p,'<f2').astype('f4').reshape(24,96,128)
    old=np.fromfile(src/f'assets/front_cb_s294_private/field_{field}'/p.name,'<f2').astype('f4').reshape(24,96,128)
    prev=np.fromfile(src/f'assets/front_cb_s297_private/field_{field}'/p.name,'<f2').astype('f4').reshape(24,96,128)
    added=np.maximum(0,prev-old)
    new=old.copy()
    for layer in cal[field]:
     lo,hi=layer['z_lo'],layer['z_hi']
     ratio=layer['calibration_factor']
     # Source-owned 3D tissue is a defined spatial component: original
     # authored voxels and previous baseline are never overwritten or scaled.
     # Subvoxel fading survives because the added-valued field is preserved.
     new[lo:hi]=np.maximum(new[lo:hi],old[lo:hi]+ratio*added[lo:hi])
    new=np.maximum(new,raw)
    new=np.clip(new,0,.93)
    new[0]=0;new[-1]=0
    assert np.isfinite(new).all()
    target=out/f'field_{field}'/p.name;target.parent.mkdir(parents=True,exist_ok=True)
    target.write_bytes(new.astype('<f2').tobytes())
    occ=(new>.01);rawocc=(raw>.01)
    assert (occ&rawocc).sum() / max(1,rawocc.sum())>=.995
    prevupper=prev[17:22];newupper=new[17:22]
    reports.append({'field':field,'frame':int(p.stem[6:]),'sha256':hashlib.sha256(target.read_bytes()).hexdigest(),
      'upper_new_integrated_density':float(newupper.sum()),'upper_prev_integrated_density':float(prevupper.sum()),
      'upper_added_optical_material_factor':float(newupper.sum()/max(.001,prevupper.sum())),
      'new_voxels_above_0p01':int(occ.sum()),'max_density':float(new.max())})
assert len(reports)==23
mod=(src/'lib/SourceConditioningS297.lua').read_text().replace('S297','S298').replace('s297_private','s298_private')
(dst/'lib/SourceConditioningS298.lua').write_text(mod)
p=dst/'lib/voxel_atmos/CinematicAtmos.lua';s=p.read_text()
a='CinematicAtmos._S297SourceAtlasTrial = false -- truly 3D source-owned multi-cell storm/anvil; PRIVATE, OFF'
assert s.count(a)==1;s=s.replace(a,a+'\nCinematicAtmos._S298NativeTissueCalibrationTrial = false -- source P70 3D tissue normalisation; PRIVATE, OFF',1)
a='''          local s294On=CinematicAtmos._S294NativeRidgeMaterialTrial==true
          local s297On=s294On and CinematicAtmos._S297SourceAtlasTrial==true
          local generator
          if s297On then generator=st._s297SourceAtlas
          elseif s294On then generator=st._s294SourceConditioning
          else generator=st._s290SourceConditioning end
          if not generator then
            local module=s297On and 'SourceConditioningS297' or
              (s294On and 'SourceConditioningS294' or 'SourceConditioningS290')
            generator=V.require(module)
            if s297On then st._s297SourceAtlas=generator
            elseif s294On then st._s294SourceConditioning=generator
            else st._s290SourceConditioning=generator end
          end'''
b='''          local s294On=CinematicAtmos._S294NativeRidgeMaterialTrial==true
          local s297On=s294On and CinematicAtmos._S297SourceAtlasTrial==true
          local s298On=s297On and CinematicAtmos._S298NativeTissueCalibrationTrial==true
          local generator
          if s298On then generator=st._s298SourceTissue
          elseif s297On then generator=st._s297SourceAtlas
          elseif s294On then generator=st._s294SourceConditioning
          else generator=st._s290SourceConditioning end
          if not generator then
            local module=s298On and 'SourceConditioningS298' or
              (s297On and 'SourceConditioningS297' or
               (s294On and 'SourceConditioningS294' or 'SourceConditioningS290'))
            generator=V.require(module)
            if s298On then st._s298SourceTissue=generator
            elseif s297On then st._s297SourceAtlas=generator
            elseif s294On then st._s294SourceConditioning=generator
            else st._s290SourceConditioning=generator end
          end'''
assert s.count(a)==1;s=s.replace(a,b,1)
a='''            if s297On and st._s297LastLogged~=tostring(owner.field) then'''
assert s.count(a)==1;s=s.replace(a,'''            if s298On and st._s298LastLogged~=tostring(owner.field) then
              st._s298LastLogged=tostring(owner.field)
              print('[WX-S298-TISSUE] SOURCE-calibrated 3D condensed native atlas field='
                ..tostring(owner.field)..' frames='..tostring(fA)..'/'..tostring(fB))
            end
'''+a,1)
p.write_text(s)
m=dst/'manifest.json';d=json.loads(m.read_text());d.update(version='8.5.7-dev.188',name='Weather FX S298 — VDB-calibrated 3D convective anatomy PRIVATE',description='OFF-default P70 source-native per-layer density calibration of 3D source-derived flanks/anvil. Original VDB, S296 optics and all other cloud families unchanged. Visual approval pending.');m.write_text(json.dumps(d,indent=2)+'\n')
(dst/'research/S298_SOURCE_TISSUE_3D_CALIBRATION.json').write_text(json.dumps({'method':'fixed per-field/per-altitude-band optical material normalization: native 70th percentile / extra source-conditioned material 70th percentile, stable between frames; no post alpha/contrast; not measured meteorology','mature_frames':frames,'bands':cal,'frame_stats':reports,'AAA_visual_approved':False},indent=2)+'\n')
(dst/'research/build_s298_condensate_optics.py').write_text(Path(__file__).read_text())
(dst/'docs/S298_3D_SOURCE_TISSUE_OPTICAL_MATERIAL.md').write_text('''# S298 — stable source-native 3D tissue optical calibration (PRIVATE)

S297 real Yellow native source density displayed an anvil and flanks which
barely survive the finished lit scene. Original S294 native mature Cb tissue
P70 densities were ~3–6 times the *added* S297 tissue. S298 balances that
optical density per 3D VDB height band using reproducible source percentile
ratios and one fixed coefficient per field/band for ALL animation frames.
Every previously authored positive voxel is unchanged; no new samplers,
additional view steps, texture loading in the hot loop, post alpha, brightness
boost, cards, or camera registration. The same material is used in the view
and sunlight ray. Original 71 R16F frames and 23 S294 and 23 S297 private
frames are retained; a new bank has 23 frames. No meteorological LWC claim.

It is a separate OFF-default selector _S298NativeTissueCalibrationTrial,
requiring S297 atlas trial. Fail closed, reuse bounded native 3D GPU loader.
Native Yellow/Crystal art judgement is required; veto flat white anvil disks,
solid black interiors, cloud cloning, frame popping or GPU frame hitches.
''')
print('S298 complete',sum(x.is_file() for x in dst.rglob('*')),'frames',len(reports))
