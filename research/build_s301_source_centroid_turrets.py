#!/usr/bin/env python3
"""S301 private Field8: independently constructed original-source rooted Atlas.
Unlike S300's donor sampling into mostly empty donor x/y windows, source centroid
maps use actual authored dense regions. The original Field8 occupies its
original 3D positions; two unequal towers come from transformed author source
Field2, anchored to the *original Field8 low-level maxima*; no camera cards.
Offline independent implementation: not Guerrilla proprietary rendering code.
"""
from pathlib import Path
import subprocess,json,hashlib
import numpy as np
import scipy.ndimage as ndi
R=Path('/mnt/data/weatherfx_work');A=R/'s300_private/weather_fx';B=R/'s301_private/weather_fx'
assert A.exists() and not B.exists(); B.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(A),str(B)],check=True)
new=B/'assets/front_cb_s301_private'
new.mkdir(exist_ok=True)
shape=(24,96,128)
Z=np.arange(24,dtype=np.float32)[:,None,None]
Y,X=np.mgrid[:96,:128].astype(np.float32)
def sm(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
edge=sm(0,10,np.minimum(X,127-X))*sm(0,12,np.minimum(Y,95-Y))
f2=sorted((A/'assets/front_cb_s294_private/field_2').glob('frame_*.r16f'))
f8=sorted((A/'assets/front_cb_vdb/field_8').glob('frame_*.r16f'))
assert len(f2)==len(f8)==8
# Consistent stem alignment all frames. Stable averaged source center-of-mass
# for each height is crucial to avoid teleporting the towers between frames.
a2=np.mean([np.fromfile(p,'<f2').astype('f4').reshape(shape) for p in f2],axis=0)
centers=[]
for iz in range(24):
 q=np.maximum(a2[iz],0);sumq=float(q.sum())
 if sumq>0:
  cx=float((q*X).sum()/sumq);cy=float((q*Y).sum()/sumq)
 else:cx,cy=(75.,55.)
 centers.append((cy,cx))
# Original user Field8 pockets independently anchor left and right roots.
a8=np.mean([np.fromfile(p,'<f2').astype('f4').reshape(shape)[3:11].sum(0) for p in f8],axis=0)
smoothed=ndi.gaussian_filter(a8,4)
anchors=[]
for xr,yr in [((18,60),(16,87)),((86,115),(14,85))]:
 xmin,xmax=xr;ymin,ymax=yr
 q=smoothed[ymin:ymax,xmin:xmax]
 j,i=np.unravel_index(np.argmax(q),q.shape)
 anchors.append((float(xmin+i),float(ymin+j),float(q.max())))
assert anchors[0][0]<anchors[1][0]
provenance=[]
for field in (2,6,8):
 source=sorted((A/f'assets/front_cb_s300_private/field_{field}').glob('frame_*.r16f'))
 for index,p in enumerate(source):
  prior=np.fromfile(p,'<f2').astype('f4').reshape(shape)
  raw=np.fromfile(A/f'assets/front_cb_vdb/field_{field}'/p.name,'<f2').astype('f4').reshape(shape)
  out=prior.copy();added=[]
  if field==8:
   donor=np.fromfile(f2[index],'<f2').astype('f4').reshape(shape)
   cfg=[
    dict(name='western-turret',anchor=anchors[0],xscale=.70,yscale=.81,angle=-.24,gain=1.03,offsetZ=1.6,scaleZ=.80,top=21.7,topfade=2.8,driftX=-1.2),
    dict(name='eastern-turret',anchor=anchors[1],xscale=.82,yscale=.70,angle=.38,gain=.93,offsetZ=2.4,scaleZ=.74,top=19.2,topfade=3.7,driftX=-2.8),
   ]
   for d in cfg:
    ax,ay,_=d['anchor']
    growth=sm(2.5,16.0,Z)
    xmid=ax + d['driftX']*growth
    ymid=ay+(54-ay)*.54*growth
    dx=X[None,:,:]-xmid
    dy=Y[None,:,:]-ymid
    c=np.cos(d['angle']);s=np.sin(d['angle'])
    ux=(c*dx-s*dy)/d['xscale'];uy=(s*dx+c*dy)/d['yscale']
    # Source's actual z-dependent density centroid, not arbitrary donor x/y.
    zz=np.broadcast_to(d['offsetZ']+d['scaleZ']*Z,shape)
    donorcy=ndi.map_coordinates(np.array([v[0] for v in centers],np.float32),[zz.ravel()],order=1,mode='nearest').reshape(shape)
    donorcx=ndi.map_coordinates(np.array([v[1] for v in centers],np.float32),[zz.ravel()],order=1,mode='nearest').reshape(shape)
    sample=ndi.map_coordinates(donor,[zz,donorcy+uy,donorcx+ux],order=1,mode='constant',cval=0)
    fade=sm(2.0,5.8,Z)*(1-sm(d['top']-d['topfade'],d['top'],Z))
    shape3d=np.maximum(sample,0)*fade*d['gain']*edge[None,:,:]
    prior_a=out.copy();out=np.maximum(out,shape3d)
    added.append({'name':d['name'],'donor_field':2,'donor_frame':f2[index].name,'root_xy':(ax,ay),'local_gain':d['gain'],
       'summed_positive_tissue':round(float(np.maximum(out-prior_a,0).sum()),2),
       'upper_added_positive_tissue':round(float(np.maximum(out[13:22]-prior_a[13:22],0).sum()),2)})
  # Preserve every positive original voxel, including genuine density in
  # top/bottom slices. No cap below raw original's own authored peak.
  out=np.maximum(out,raw)
  out=np.clip(out,0,1).astype('f4')
  assert np.isfinite(out).all() and np.all(out+1e-6>=raw)
  target=new/f'field_{field}'/p.name;target.parent.mkdir(parents=True,exist_ok=True)
  target.write_bytes(out.astype('<f2').tobytes())
  border=float(max(out[:,:,0].max(),out[:,:,-1].max(),out[:,0,:].max(),out[:,-1,:].max()))
  assert border<.015 if field==8 else True,(field,border)
  provenance.append({'field':field,'frame':int(p.stem[6:]),'target_sha256':hashlib.sha256(target.read_bytes()).hexdigest(),
     'original_field_sha256':hashlib.sha256((A/f'assets/front_cb_vdb/field_{field}'/p.name).read_bytes()).hexdigest(),
     'delta_density_from_S300':round(float((out-prior).sum()),3),
     'max_border_density':border, 'donors':added})
  print('S301',field,p.name,'change',round(float((out-prior).sum()),1),'border',round(border,4))
assert len(provenance)==23
code=(A/'lib/SourceConditioningS300.lua').read_text().replace('S300','S301').replace('s300_private','s301_private')
(B/'lib/SourceConditioningS301.lua').write_text(code)
p=B/'lib/voxel_atmos/CinematicAtmos.lua';s=p.read_text()
a='CinematicAtmos._S300NativeAtlasCompositionTrial = false -- original user VDB 3D multi-source Atlas, PRIVATE OFF'
assert s.count(a)==1;s=s.replace(a,a+'\nCinematicAtmos._S301SourceCentroidTurretsTrial = false -- genuine source-density-centroid-aligned 3D towers, PRIVATE OFF',1)
a='''          local s300On=s299On and CinematicAtmos._S300NativeAtlasCompositionTrial==true
          local generator
          if s300On then generator=st._s300Atlas'''
b='''          local s300On=s299On and CinematicAtmos._S300NativeAtlasCompositionTrial==true
          local s301On=s300On and CinematicAtmos._S301SourceCentroidTurretsTrial==true
          local generator
          if s301On then generator=st._s301SourceCentroid
          elseif s300On then generator=st._s300Atlas'''
assert s.count(a)==1;s=s.replace(a,b,1)
a="local module=s300On and 'SourceConditioningS300' or"
assert s.count(a)==1;s=s.replace(a,"local module=s301On and 'SourceConditioningS301' or\n             (s300On and 'SourceConditioningS300' or",1)
a="(s294On and 'SourceConditioningS294' or 'SourceConditioningS290'))))"
assert s.count(a)==1;s=s.replace(a,"(s294On and 'SourceConditioningS294' or 'SourceConditioningS290')))))",1)
a='''            if s300On then st._s300Atlas=generator'''
assert s.count(a)==1;s=s.replace(a,'''            if s301On then st._s301SourceCentroid=generator
            elseif s300On then st._s300Atlas=generator''',1)
a='''            if s300On and st._s300LastLogged~=tostring(owner.field) then'''
assert s.count(a)==1;s=s.replace(a,'''            if s301On and st._s301LastLogged~=tostring(owner.field) then
              st._s301LastLogged=tostring(owner.field)
              print('[WX-S301-SOURCE-CENTROID] authored VDB atlas world owner field='..tostring(owner.field)
                ..' frames='..tostring(fA)..'/'..tostring(fB))
            end
'''+a,1)
p.write_text(s)
m=B/'manifest.json';d=json.loads(m.read_text());d.update(version='8.5.7-dev.191',name='Weather FX S301 — source-centroid multiple towers PRIVATE',description='Original user VDB/Field2 anatomically rooted source-centroid Field8 turrets; no original voxel loss, OFF by default, protected rollback, not AAA art approved.');m.write_text(json.dumps(d,indent=2)+'\n')
(B/'research/S301_ORIGINAL_SOURCE_CENTROID_ATLAS_PROVENANCE.json').write_text(json.dumps({'method':'Independent offline cross-author-source VDB Atlas, source-attributed 3D geometry, no image-plane cards','source_pockets':anchors,'original_field2_centroid_by_height':centers,'frames':provenance,'user_visual_approved':False},indent=2)+'\n')
(B/'research/build_s301_source_centroid_turrets.py').write_text(Path(__file__).read_text())
(B/'docs/S301_ORIGINAL_SOURCE_CENTROID_ATLAS.md').write_text('''# S301 private / source-conditioned true-3D Field8 secondary towers

S300 donor material projected mostly into EMPTY donor source regions. S301
samples each donor at its actual height-dependent original authored density
centroid, maps its volumetric shape near original Field8 low-storm maxima,
and adds TWO unequal, distinct 3D cumulonimbus side towers. Parent anvil remains
S299. All original 71 R16F and prior 23-frame banks are protected verbatim.
Original Field8 voxel intensities are preserved, including top nonzero pixels
which older derived generators clipped. Native Yellow + Crystal art acceptance
and actual 3D side/front/near/far evidence REQUIRED. No visual approval asserted.
New branch stays OFF by default and must not change cloud Director owner/IDs.
''')
print('S301 files',sum(x.is_file() for x in B.rglob('*')),'source anchors',anchors)
