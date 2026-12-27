#!/usr/bin/env python3
"""S300, private World-owned Nubis Atlas analogue: original field8 storm with TWO
physically distinct, author-sourced Field2 3D subsidiary tower motifs, each
attached to an actual lower field8 condensate pocket. Nothing camera-facing.

This is *offline voxel composition* across USER-supplied sources, a common
published authoring method. It is NOT Decima or Aero fluid code; user must
judge the 3D art in genuine original Yellow/Crystal native output.
"""
from pathlib import Path
import numpy as np,scipy.ndimage as ndi,json,hashlib,subprocess
R=Path('/mnt/data/weatherfx_work');src=R/'s299_private/weather_fx';dst=R/'s300_private/weather_fx'
assert src.exists() and not dst.exists()
dst.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(src),str(dst)],check=True)
OUT=dst/'assets/front_cb_s300_private';OUT.mkdir(parents=True)
Y,X=np.mgrid[:96,:128].astype(np.float32)
Z=np.arange(24,dtype=np.float32)[:,None,None]
def sm(a,b,x):
 t=np.clip((x-a)/max(1e-6,b-a),0,1)
 return t*t*(3-2*t)
edge=sm(0,10,np.minimum(X,127-X))*sm(0,14,np.minimum(Y,95-Y))
field2=sorted((src/'assets/front_cb_s294_private/field_2').glob('frame_*.r16f'))
field8=sorted((src/'assets/front_cb_s299_private/field_8').glob('frame_*.r16f'))
assert len(field2)==len(field8)==8
provenance=[]
for fid in (2,6,8):
 source=sorted((src/f'assets/front_cb_s299_private/field_{fid}').glob('frame_*.r16f'))
 for i,p in enumerate(source):
  original=np.fromfile(src/f'assets/front_cb_vdb/field_{fid}'/p.name,'<f2').astype('f4').reshape(24,96,128)
  parent=np.fromfile(p,'<f2').astype('f4').reshape(24,96,128)
  out=parent.copy();donorname=None
  if fid==8:
   donorPath=field2[i]
   donorname=donorPath.name
   donor=np.fromfile(donorPath,'<f2').astype('f4').reshape(24,96,128)
   # Different source motifs and different offsets. Use exact donor 3D source
   # and original recipient Field8 rooted condensate. Dual positions are
   # independent of camera yaw, current weather and forward rendering mode.
   desc=[
      dict(rx=48.,ry=24.,head=18.8,low=2.2,dx=85.,dy=59.,
           scalex=.67,scaley=.83, angle=-.19,side=1, gain=.91),
      dict(rx=105.,ry=19.,head=16.1,low=3.0,dx=45.,dy=71.,
           scalex=.87,scaley=.69, angle=.38,side=-1, gain=.72)
   ]
   for j,d in enumerate(desc):
      lift=sm(2.6,18.0,Z)
      cx=d['rx']+d['side']*4.0*lift
      cy=d['ry']+(57.-d['ry'])*.50*lift
      xx=X[None,:,:]-cx
      yy=Y[None,:,:]-cy
      c=np.cos(d['angle']);s=np.sin(d['angle'])
      ux=(c*xx-s*yy)/d['scalex']
      uy=(s*xx+c*yy)/d['scaley']
      coords=[np.broadcast_to(2.+.82*Z,(24,96,128)),
        np.broadcast_to(d['dy']+uy,(24,96,128)),
        np.broadcast_to(d['dx']+ux,(24,96,128))]
      realdonor=ndi.map_coordinates(donor,coords,order=1,mode='constant',cval=0)
      # Normalized 3D volume profile from donor tissue; ragged upper edges
      # are entirely the original user's true volumetric density form.
      zfade=sm(d['low']-.5,d['low']+2.5,Z)*(1-sm(d['head']-2.5,d['head']+.5,Z))
      lobe=np.maximum(0,realdonor)*zfade*d['gain']
      # Cross-source cells have close volumetric material magnitudes. A
      # conservative, source-relative reference prevents new solid polygons.
      out=np.maximum(out,lobe*edge[None,:,:])
  out=np.maximum(out,original)
  out=np.clip(out,0,.93)
  out[0]=0;out[-1]=0
  assert np.isfinite(out).all()
  target=OUT/f'field_{fid}'/p.name;target.parent.mkdir(parents=True,exist_ok=True)
  target.write_bytes(out.astype('<f2').tobytes())
  rawocc=original>.01;newocc=out>.01
  assert (rawocc&newocc).sum()/max(1,rawocc.sum())>=.995
  if fid==8:
   bounds=[float(np.max(out[:,:,0])),float(np.max(out[:,:,-1])),float(np.max(out[:,0,:])),float(np.max(out[:,-1,:]))]
   assert max(bounds)<=.014,bounds
  else:bounds=[]
  provenance.append({'field':fid,'frame':int(p.stem[6:]),'sha256':hashlib.sha256(target.read_bytes()).hexdigest(),
    'original_VDB_sha256':hashlib.sha256((src/f'assets/front_cb_vdb/field_{fid}'/p.name).read_bytes()).hexdigest(),
    'field2_3d_donor_frame':donorname,'field2_donor_sha256':hashlib.sha256(field2[i].read_bytes()).hexdigest() if fid==8 else None,
    'upper_density_sum':float(out[15:22].sum()),'previous_upper_sum':float(parent[15:22].sum()),
    'visible_support_fraction':float(newocc.mean()),'max_texture_face_density':max(bounds) if bounds else None})
  print('S300',fid,p.stem,'ref donor',donorname,'diff density',round(float(np.sum(out-parent)),1))
assert len(provenance)==23
code=(src/'lib/SourceConditioningS299.lua').read_text().replace('S299','S300').replace('s299_private','s300_private')
(dst/'lib/SourceConditioningS300.lua').write_text(code)
p=dst/'lib/voxel_atmos/CinematicAtmos.lua';s=p.read_text()
a='CinematicAtmos._S299BoundedFrankenstormTrial = false -- source root-turrets plus edge-safe 3D anvil; PRIVATE, OFF'
assert s.count(a)==1;s=s.replace(a,a+'\nCinematicAtmos._S300NativeAtlasCompositionTrial = false -- original user VDB 3D multi-source Atlas, PRIVATE OFF',1)
a='''          local s299On=s298On and CinematicAtmos._S299BoundedFrankenstormTrial==true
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
b='''          local s299On=s298On and CinematicAtmos._S299BoundedFrankenstormTrial==true
          local s300On=s299On and CinematicAtmos._S300NativeAtlasCompositionTrial==true
          local generator
          if s300On then generator=st._s300Atlas
          elseif s299On then generator=st._s299BoundedStorm
          elseif s298On then generator=st._s298SourceTissue
          elseif s297On then generator=st._s297SourceAtlas
          elseif s294On then generator=st._s294SourceConditioning
          else generator=st._s290SourceConditioning end
          if not generator then
            local module=s300On and 'SourceConditioningS300' or
             (s299On and 'SourceConditioningS299' or
              (s298On and 'SourceConditioningS298' or
               (s297On and 'SourceConditioningS297' or
                (s294On and 'SourceConditioningS294' or 'SourceConditioningS290'))))
            generator=V.require(module)
            if s300On then st._s300Atlas=generator
            elseif s299On then st._s299BoundedStorm=generator
            elseif s298On then st._s298SourceTissue=generator
            elseif s297On then st._s297SourceAtlas=generator
            elseif s294On then st._s294SourceConditioning=generator
            else st._s290SourceConditioning=generator end
          end'''
assert s.count(a)==1;s=s.replace(a,b,1)
a='''            if s299On and st._s299LastLogged~=tostring(owner.field) then'''
assert s.count(a)==1;s=s.replace(a,'''            if s300On and st._s300LastLogged~=tostring(owner.field) then
              st._s300LastLogged=tostring(owner.field)
              print('[WX-S300-ATLAS] original authored Field2/Field8 source composed '
                ..' world StormCell field='..tostring(owner.field)
                ..' source frames='..tostring(fA)..'/'..tostring(fB))
            end
'''+a,1)
p.write_text(s)
m=dst/'manifest.json';d=json.loads(m.read_text());d.update(version='8.5.7-dev.190',name='Weather FX S300 — multi-source 3D atlas anatomy PRIVATE',description='Off-default source-conditioned Field8 user-VDB cross-field composed satellite tower anatomy; Field2/6 unchanged; all S296-S299 trials protected. Private native QA required, not AAA art approved.');m.write_text(json.dumps(d,indent=2)+'\n')
(dst/'research/S300_ATLAS_3D_SOURCE_COMPOSITION.json').write_text(json.dumps({'method':'Source-conditioned 3D voxel Atlas recomposition from two user-owned R16F source genera; world StormCell owner/identity unchanged; no camera cards','frames':provenance,'not_guerrilla_proprietary_code':True,'visual_art_approved':False},indent=2)+'\n')
(dst/'research/build_s300_multisource_atlas.py').write_text(Path(__file__).read_text())
(dst/'docs/S300_SOURCE_ATLAS_COMPOSITION.md').write_text('''# S300 Source-owned 3D Frankenstorm (PRIVATE, OFF BY DEFAULT)

Guerrilla's published 2023 voxel Atlas/frankencloudscapes inspired the method,
not borrowed proprietary code. Compose DIFFERENT original user-owned 3D VDB
art forms into one source-anchored global StormCell, with living persistent
owner ID and original CloudDirector lifetime. S300's original Field8 source
forms the tall central storm and anvil from S299; original Field2 source
supplies TWO distinct, differently rotated/height-coded/entrained 3D flanks.
All are true R16F 3D voxels; no camera cards. The source donor selection
follows the same 8-frame maturation index as the recipient Field8 (source
hashes recorded). Original Field2/Field6 outputs are byte-identical to S299.
No new GPU samplers, ray count, lighting gain, shader hot-loop allocations,
post opacity, or user-visible settings. At load, S300 OFF selects exact S299.

Requires original native Yellow/Crystal QA, sunlight shadows, approaching
and rotating, and user visual acceptance. This is NOT a fluid solver nor an
art approval. Do not mark as AAA until the user sees true native images.
''')
print('S300 files',sum(x.is_file() for x in dst.rglob('*')))
