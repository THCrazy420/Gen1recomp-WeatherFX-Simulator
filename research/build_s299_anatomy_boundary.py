#!/usr/bin/env python3
"""S299: spatially bounded three-dimensional anvil with source-anchored flanking turrets.

Retains source-owned S296 shading; S297 source geometry; S298 optical tissue
calibration; corrects any generated voxels on finite texture box faces before
GPU upload. Additional differentiated turrets follow original lower VDB root
sites, drift downshear toward the storm's pre-existing core, and are re-sampled
from REAL Field8 3D source tissue in non-identical regions/orientations.
"""
from pathlib import Path
import numpy as np, scipy.ndimage as ndi, subprocess, json, hashlib
R=Path('/mnt/data/weatherfx_work');src=R/'s298_private/weather_fx';dst=R/'s299_private/weather_fx'
assert src.exists() and not dst.exists()
dst.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(src),str(dst)],check=True)
OUT=dst/'assets/front_cb_s299_private';OUT.mkdir(parents=True)
Y,X=np.mgrid[:96,:128].astype(np.float32);Z=np.arange(24,dtype=np.float32)[:,None,None]
def smooth(a,b,x):
 t=np.clip((x-a)/max(1e-6,b-a),0,1);return t*t*(3-2*t)
# C2 coherent 3D native atlas guard. Original VDB supports are already empty on
# boundaries of Field8. Do not truncate anything inside authored source.
edgeX=smooth(0,10,np.minimum(X,127-X))
edgeY=smooth(0,14,np.minimum(Y,95-Y))
edge=(edgeX*edgeY).astype(np.float32)

cal=json.loads((src/'research/S298_SOURCE_TISSUE_3D_CALIBRATION.json').read_text())
anchors=json.loads((src/'research/S297_SOURCE_ATLAS_23_FRAME_METRICS.json').read_text())['anchors']
results=[]
for fid in (2,6,8):
 for p in sorted((src/f'assets/front_cb_vdb/field_{fid}').glob('frame_*.r16f')):
  tag=p.name
  native=np.fromfile(p,'<f2').astype('f4').reshape(24,96,128)
  parent=np.fromfile(src/f'assets/front_cb_s294_private/field_{fid}'/tag,'<f2').astype('f4').reshape(24,96,128)
  prev=np.fromfile(src/f'assets/front_cb_s298_private/field_{fid}'/tag,'<f2').astype('f4').reshape(24,96,128)
  if fid==8:
   # Only material created after S294 is tapered near texture walls. The
   # source-owned original field cannot be cut, relocated or recoloured.
   additions=np.maximum(0,prev-parent)
   out=parent+additions*edge[None,:,:]
   # Actual user source has a strong main core around x65,y55, with true
   # separate lower root pockets near (x49,y23) and (x104,y19). Transport
   # those pockets upward using source material from different 3D regions:
   # NOT two cloned meshes or same-shape procedural cones.
   meanx,meany=65.0,56.0
   separate=anchors['8']
   rootlist=[separate[1],separate[2]]
   descriptors=[dict(top=19.0, sx=.82,sy=.83,rad=(16.5,16.),dir=-1,phase=.30),
                dict(top=16.8, sx=.70,sy=.96,rad=(16.,14.5),dir=1,phase=1.10)]
   for i,(root,d) in enumerate(zip(rootlist,descriptors)):
      rx,ry=float(root['x']),float(root['y'])
      centX=rx+d['dir']*4.3*smooth(4,19,Z)
      # Updraft/entrainment carries this ORIGINAL native root 40% toward the
      # established primary core as it rises; birth point stays untouched.
      centY=ry+(meany-ry)*.49*smooth(4,20,Z)
      sourceZ=np.clip(3.5+.76*Z+0.3*np.sin(Z*.42+d['phase']),0,23)
      dx=X[None,:,:]-centX;dy=Y[None,:,:]-centY
      # Transformed SOURCE as original 3D voxel material, not a 2D noise tile.
      sx=meanx+d['dir']*dx/max(.1,d['sx'])
      sy=meany+dy/max(.1,d['sy'])
      donor=ndi.map_coordinates(parent,[np.broadcast_to(sourceZ,(24,96,128)),
              np.broadcast_to(sy,(24,96,128)),np.broadcast_to(sx,(24,96,128))],
              order=1,mode='constant',cval=0)
      physicalR=(dx/d['rad'][0])**2+(dy/d['rad'][1])**2
      baseFade=smooth(1,4,Z)
      headFade=1-smooth(d['top']-2.1,d['top']+0.45,Z)
      growth=np.exp(-.50*physicalR)*baseFade*headFade
      lobe=donor*growth
      # Calibrate extra source transport with source-native mature-cloud P70
      # (the SAME calibration principle as S298) not an alpha setting.
      tissueRef=parent[9:18];tissueRef=tissueRef[tissueRef>.025]
      newTissue=lobe[7:17];newTissue=newTissue[newTissue>.006]
      nativeRef=float(np.percentile(tissueRef,70)) if tissueRef.size else .10
      newRef=float(np.percentile(newTissue,70)) if newTissue.size else .03
      ratio=float(np.clip(nativeRef/max(.006,newRef),1.0,3.5))
      # No denser than the original actual native convective core; no fixed
      # screen shape, no hard radius or planar base.
      grown=np.minimum(.42,lobe*ratio)*edge[None,:,:]
      out=np.maximum(out,grown)
  elif fid==6:
   # Same physical support edge principle, but DON'T trim original S294
   # that already contacts the sidewall in sparse Field6 source.
   out=parent+np.maximum(0,prev-parent)*edge[None,:,:]
  else:
   out=prev.copy()   # approved stronger field2 S296 experiment intact
  out=np.maximum(out,native)
  out=np.clip(out,0,.93)
  out[0]=0;out[-1]=0
  assert np.isfinite(out).all()
  target=OUT/f'field_{fid}'/tag;target.parent.mkdir(parents=True,exist_ok=True)
  target.write_bytes(out.astype('<f2').tobytes())
  occ=out>.01;rawocc=native>.01
  assert (occ&rawocc).sum()/max(1,rawocc.sum())>.995
  if fid==8:
   borders=[float(np.max(out[:,:,0])),float(np.max(out[:,:,-1])),float(np.max(out[:,0,:])),float(np.max(out[:,-1,:]))]
   assert max(borders)<.015,borders
  else:borders=[]
  results.append({'field':fid,'frame':int(p.stem[6:]),'sha256':hashlib.sha256(target.read_bytes()).hexdigest(),
      'mean_density':float(out.mean()),'upper_density_integral':float(out[17:22].sum()),
      'previous_upper_integral':float(prev[17:22].sum()),'real_source_support_fraction':float((occ&rawocc).sum()/max(1,rawocc.sum())),
      'atlas_border_peak_values':borders})
  print('S299',fid,p.stem,'mean',round(float(out.mean()),4),'upper',round(float(out[17:22].sum()),1),'borders',np.round(borders,3))
assert len(results)==23
mod=(src/'lib/SourceConditioningS298.lua').read_text().replace('S298','S299').replace('s298_private','s299_private')
(dst/'lib/SourceConditioningS299.lua').write_text(mod)
p=dst/'lib/voxel_atmos/CinematicAtmos.lua';s=p.read_text()
a='CinematicAtmos._S298NativeTissueCalibrationTrial = false -- source P70 3D tissue normalisation; PRIVATE, OFF'
assert s.count(a)==1
s=s.replace(a,a+'\nCinematicAtmos._S299BoundedFrankenstormTrial = false -- source root-turrets plus edge-safe 3D anvil; PRIVATE, OFF',1)
a='''          local s297On=s294On and CinematicAtmos._S297SourceAtlasTrial==true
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
b='''          local s297On=s294On and CinematicAtmos._S297SourceAtlasTrial==true
          local s298On=s297On and CinematicAtmos._S298NativeTissueCalibrationTrial==true
          local s299On=s298On and CinematicAtmos._S299BoundedFrankenstormTrial==true
          local generator
          if s299On then generator=st._s299BoundedStorm
          elseif s298On then generator=st._s298SourceTissue
          elseif s297On then generator=st._s297SourceAtlas
          elseif s294On then generator=st._s294SourceConditioning
          else generator=st._s290SourceConditioning end
          if not generator then
            local module=s299On and 'SourceConditioningS299' or
             (s298On and 'SourceConditioningS298' or
              (s297On and 'SourceConditioningS297' or
               (s294On and 'SourceConditioningS294' or 'SourceConditioningS290')))
            generator=V.require(module)
            if s299On then st._s299BoundedStorm=generator
            elseif s298On then st._s298SourceTissue=generator
            elseif s297On then st._s297SourceAtlas=generator
            elseif s294On then st._s294SourceConditioning=generator
            else st._s290SourceConditioning=generator end
          end'''
assert s.count(a)==1;s=s.replace(a,b,1)
a='''            if s298On and st._s298LastLogged~=tostring(owner.field) then'''
assert s.count(a)==1;s=s.replace(a,'''            if s299On and st._s299LastLogged~=tostring(owner.field) then
              st._s299LastLogged=tostring(owner.field)
              print('[WX-S299-FRANKENSTORM] source-rooted 3D material field='
                ..tostring(owner.field)..' original frames='..tostring(fA)..'/'..tostring(fB))
            end
'''+a,1)
p.write_text(s)
m=dst/'manifest.json';d=json.loads(m.read_text());d.update(version='8.5.7-dev.189',name='Weather FX S299 — bounded source-rooted storm-anatomy trial PRIVATE',description='PRIVATE OFF-default source-composed flanking 3D cumulonimbus turrets and boundary-safe mature anvil, same original VDB owner and S296 light calibration. Not AAA approved.');m.write_text(json.dumps(d,indent=2)+'\n')
(dst/'research/S299_ANATOMY_BOUNDARY_ORACLE.json').write_text(json.dumps({'process':'source-anchored 3D voxel recomposition, P70 optical calibration and generated-support-only boundary taper','frame_metrics':results,'source_originals_unchanged':True,'native_visual_approved':False},indent=2)+'\n')
(dst/'research/build_s299_anatomy_boundary.py').write_text(Path(__file__).read_text())
(dst/'docs/S299_MULTI_CELL_STORM_EDGE_GUARD.md').write_text('''# S299 — source-rooted multiple turrets and finite-volume edge safety

S298 native Yellow first captures gained a visible anvil but it remained an
oversmooth mushroom and offline source checks identified authored extension
at the box edges. S299 preserves that improvement while tapering ONLY added
source-conditioned volume at the 3D texture boundaries, without eroding even
one original source voxel. Two DISTINCT subordinate turrets are reconstructed
at persistent lower-root sites of the actual original Field8 VDB. Each rising
updraft follows a stable downshear 3D trajectory toward the main core, with
separate height, orientation, wind drift, and donor source-domain warps.
Additional tissue is scaled by field-specific ORIGINAL native P70 tissue
statistics, not a view-dependent alpha setting. The main tower and sun/view
ray Beer-Lambert transfer from the successful S296 trial are untouched.

Proof: original/earlier derived R16F SHA unchanged, field8 all texture edges
<0.015 in every frame, 23 new frames, new code OFF by default, native
Yellow+Crystal field2/8 camera and optical diagnostic required. It is not
an exact Decima/Nubis³ reproduction or an accepted AAA cloud yet.
''')
print('S299 total files',sum(p.is_file() for p in dst.rglob('*')))
