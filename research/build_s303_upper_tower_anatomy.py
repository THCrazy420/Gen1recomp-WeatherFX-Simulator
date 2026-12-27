#!/usr/bin/env python3
"""S303: original VDB-rooted lifted/leaning asymmetric donor volumes.
Grounded in REAL field8 source seed columns and original field2 donor 3D frames,
not camera-facing sprites or new cloud owners. Private OFF trial until native signoff.
"""
from pathlib import Path
import numpy as np, scipy.ndimage as ndi, hashlib, json, subprocess
R=Path('/mnt/data/weatherfx_work');A=R/'s302_private/weather_fx';B=R/'s303_private/weather_fx'
assert A.exists() and not B.exists();B.parent.mkdir(exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(A),str(B)],check=True)
sh=(24,96,128);Z=np.arange(24,dtype='f4')[:,None,None];Y,X=np.mgrid[:96,:128].astype('f4')
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
edge=smooth(0,9,np.minimum(X,127-X))*smooth(0,9,np.minimum(Y,95-Y))
originals={i:sorted((A/f'assets/front_cb_vdb/field_{i}').glob('frame_*.r16f')) for i in (2,6,8)}
donor_f2=sorted((A/'assets/front_cb_s294_private/field_2').glob('frame_*.r16f'));assert len(donor_f2)==8
basis=np.mean([np.fromfile(p,'<f2').astype('f4').reshape(sh) for p in donor_f2],axis=0)
center=[]
for z in range(24):
 w=basis[z];sumw=max(1e-8,float(w.sum()))
 center.append((float((w*X).sum()/sumw),float((w*Y).sum()/sumw)))
cent=np.array(center,dtype='f4')
seed8=np.mean([np.fromfile(p,'<f2').astype('f4').reshape(sh)[3:10].sum(0) for p in originals[8]],axis=0)
# Verified real source trunk pockets; the lifted material remains attached to
# an existing strong source path at the bottom and advects out with height.
# The 2 towers use DISTINCT original source pockets near x 59 / y 72 and
# x 63 / y 54, sampled at different donor 3D heights/angles.
roots=[(59,72),(63,54)]
for x,y in roots:assert float(ndi.gaussian_filter(seed8,4)[y,x])>.26,(x,y)
config=[
 dict(name='downshear-west',root=roots[0],lean=(-30.0,-12.0),angle=-.31,scale=(.86,.77),weight=1.02,sourceZ=(2.6,.62),floor=(3.0,6.3),top=(19.2,22.7)),
 dict(name='high-east-feeder',root=roots[1],lean=(31.0,-10.0),angle=.29,scale=(.70,.79),weight=.91,sourceZ=(3.5,.55),floor=(4.1,7.0),top=(17.6,21.4)),
]
new=B/'assets/front_cb_s303_private';new.mkdir(exist_ok=True)
checks=[]
for field in (2,6,8):
 bank=sorted((A/f'assets/front_cb_s301_private/field_{field}').glob('frame_*.r16f'))
 for frame,p in enumerate(bank):
  existing=np.fromfile(p,'<f2').astype('f4').reshape(sh)
  ori=np.fromfile(A/f'assets/front_cb_vdb/field_{field}'/p.name,'<f2').astype('f4').reshape(sh)
  volume=existing.copy()
  addons=[]
  if field==8:
   donor=np.fromfile(donor_f2[frame],'<f2').astype('f4').reshape(sh)
   for cfg in config:
    grow=smooth(cfg['floor'][0],15.0,Z)
    rootX,rootY=cfg['root'];leanX,leanY=cfg['lean']
    axisX=rootX+leanX*grow
    axisY=rootY+leanY*grow
    dx=X[None,:,:]-axisX;dy=Y[None,:,:]-axisY
    cs=np.cos(cfg['angle']);sn=np.sin(cfg['angle'])
    xx=(cs*dx-sn*dy)/cfg['scale'][0]
    yy=(sn*dx+cs*dy)/cfg['scale'][1]
    # S301 truncates donor at near-empty high-Z. S303 maps each high source
    # altitude onto actual ORIGINAL donor's populated Z range, preserving
    # physical variation in each layer rather than extruding a repeated slice.
    sourceZ=cfg['sourceZ'][0]+cfg['sourceZ'][1]*Z
    zsrc=np.broadcast_to(sourceZ,sh)
    xcent=np.broadcast_to(np.interp(sourceZ[:,0,0],np.arange(24),cent[:,0])[:,None,None],sh)
    ycent=np.broadcast_to(np.interp(sourceZ[:,0,0],np.arange(24),cent[:,1])[:,None,None],sh)
    sample=ndi.map_coordinates(donor,[zsrc,ycent+yy,xcent+xx],order=1,mode='constant',cval=0)
    fade=smooth(*cfg['floor'],Z)*(1-smooth(*cfg['top'],Z))
    # The new tissue is bounded and strictly source-conditioned; the old
    # S301 VDB and every original nonzero source voxel are unmodified.
    addition=np.maximum(sample,0)*fade*edge[None,:,:]*cfg['weight']
    prior=volume.copy();volume=np.maximum(volume,addition)
    addons.append({'name':cfg['name'],'source':'Field 2 original-conditioned S294','source_frame':donor_f2[frame].name,
        'root_original_xy':cfg['root'],'height_dependent_advection':cfg['lean'],
        'additional_mass':round(float(np.maximum(0,volume-prior).sum()),3),
        'upper_14_to_22_mass':round(float(np.maximum(0,volume[14:23]-prior[14:23]).sum()),3)})
  volume=np.maximum(volume,ori)
  assert np.all(volume+1e-6>=ori) and np.all(volume+1e-6>=existing)
  volume=np.clip(volume,0,1).astype('f4')
  border=float(max(volume[:,:,0].max(),volume[:,:,-1].max(),volume[:,0,:].max(),volume[:,-1,:].max()))
  assert border<.015 if field==8 else True,(field,p.name,border)
  dest=new/f'field_{field}'/p.name;dest.parent.mkdir(parents=True,exist_ok=True)
  dest.write_bytes(volume.astype('<f2').tobytes())
  checks.append({'field':field,'frame':p.name,'sha256':hashlib.sha256(dest.read_bytes()).hexdigest(),
      'additional_source_mass':float(max(0,(volume-existing).sum())),'upper_14_22_delta':float(max(0,(volume[14:23]-existing[14:23]).sum())),'border':border,'donors':addons})
  print('S303',field,p.name,'delta',round(checks[-1]['additional_source_mass'],1),'upper',round(checks[-1]['upper_14_22_delta'],1),'border',round(border,4))
assert len(checks)==23
lib=(A/'lib/SourceConditioningS301.lua').read_text().replace('S301','S303').replace('s301_private','s303_private')
(B/'lib/SourceConditioningS303.lua').write_text(lib)
p=B/'lib/voxel_atmos/CinematicAtmos.lua';s=p.read_text()
def repl(a,b):
 global s
 assert s.count(a)==1,(s.count(a),a[:85]);s=s.replace(a,b,1)
repl('CinematicAtmos._S302AuditMode = 0 -- per-pixel TRUE production ray diagnostic, OFF, QA only','CinematicAtmos._S302AuditMode = 0 -- per-pixel TRUE production ray diagnostic, OFF, QA only\nCinematicAtmos._S303LiftedNativeTowersTrial = false -- original VDB anchored, distinct 3D lifted towers, PRIVATE OFF')
repl('''          local s301On=s300On and CinematicAtmos._S301SourceCentroidTurretsTrial==true
          local generator
          if s301On then generator=st._s301SourceCentroid''',
'''          local s301On=s300On and CinematicAtmos._S301SourceCentroidTurretsTrial==true
          local s303On=s301On and CinematicAtmos._S303LiftedNativeTowersTrial==true and owner.field==8
          local generator
          if s303On then generator=st._s303LiftedTowers
          elseif s301On then generator=st._s301SourceCentroid''')
repl("local module=s301On and 'SourceConditioningS301' or", "local module=s303On and 'SourceConditioningS303' or\n             (s301On and 'SourceConditioningS301' or")
repl("(s294On and 'SourceConditioningS294' or 'SourceConditioningS290')))))", "(s294On and 'SourceConditioningS294' or 'SourceConditioningS290'))))))")
repl('''            if s301On then st._s301SourceCentroid=generator''','''            if s303On then st._s303LiftedTowers=generator
            elseif s301On then st._s301SourceCentroid=generator''')
repl('''            if s301On and st._s301LastLogged~=tostring(owner.field) then''',
'''            if s303On and st._s303LastLogged~=tostring(owner.field) then
              st._s303LastLogged=tostring(owner.field)
              print('[WX-S303-LIFTED-SOURCE] qualified world VDB owner field='..tostring(owner.field)
                ..' actual R16F frames='..tostring(fA)..'/'..tostring(fB))
            end
            if s301On and st._s301LastLogged~=tostring(owner.field) then''')
p.write_text(s)
m=B/'manifest.json';j=json.loads(m.read_text());j.update(version='8.5.7-dev.193',name='Weather FX S303 — original VDB anchored upper convection PRIVATE',description='Experimental vertical convective source topology calibrated from original Field 2/8 authored 3D density frames; includes read-only S302 ray diagnostics, all trials OFF by default, no original source replacement and no AAA approval.');m.write_text(json.dumps(j,indent=2)+'\n')
(B/'research/S303_NATIVE_SOURCE_PROVENANCE.json').write_text(json.dumps({'original_data':'original 10 user-owned VDB source identities unchanged','frames':checks,'method':'original field2 3D conditioned donor, layer-conditioned deterministic buoyant vertical remap to two distinct source-root Field8 updraft pockets','approval':False},indent=2)+'\n')
(B/'research/build_s303_upper_tower_anatomy.py').write_text(Path(__file__).read_text())
(B/'docs/S303_LIFTED_3D_TOWERS_VISUAL_GATE.md').write_text('''# S303 — private OFF-by-default Field8 upper cloud anatomy

S302 demonstrated that cumulonimbus core dominates visible optical extinction; broad Nimbostratus fog is not hiding side towers in the current source-only S301 QA scene. S301 donor VDB only created meaningful lower/middle heights; the towers die before the upper anvil. This experiment maps full *original donor VDB 3D anatomy* through different height-conditioned buoyant scale/lean transforms rooted at original Field8 low storm pockets. It does not recolor the cloud, change optical coefficients, add cards, change StormCell, or touch original VDB archives/banks. 2 source-rooted unequal 3D volumes must survive arbitrary camera angles; sharp texture edges or similar-looking mushroom shells veto. OFF by default and not user-approved.
''')
print('S303 all files',sum(x.is_file() for x in B.rglob('*')))
