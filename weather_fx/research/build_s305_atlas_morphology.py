#!/usr/bin/env python3
"""S305: preserve S304 genuine world VDB super-atlas; remove needle-like
fragmented younger donor, and use physically bounded 128 adaptive ray steps.
This is a private reversible candidate; all source VDBs are immutable.
"""
from pathlib import Path
import numpy as np,scipy.ndimage as ndi,subprocess,json,hashlib
R=Path('/mnt/data/weatherfx_work');A=R/'s304_private/weather_fx';B=R/'s305_private/weather_fx'
assert A.exists() and not B.exists();B.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(A),str(B)],check=True)
sh=(24,96,128);osh=(24,192,256);Z=np.arange(24,dtype='f4')[:,None,None]
def smooth(a,b,v):
 t=np.clip((v-a)/(b-a),0,1);return t*t*(3-2*t)
fy,fx=np.mgrid[:192,:256].astype('f4');ee=np.minimum(np.minimum(fx,255-fx),np.minimum(fy,191-fy))
edge=smooth(0,9,ee)
def load(p):return np.fromfile(p,'<f2').astype('f4').reshape(sh)
base8=sorted((A/'assets/front_cb_s303_private/field_8').glob('frame_*.r16f'))
d2=sorted((A/'assets/front_cb_s294_private/field_2').glob('frame_*.r16f'))
d6=sorted((A/'assets/front_cb_s294_private/field_6').glob('frame_*.r16f'))
assert [len(v) for v in (base8,d2,d6)]==[8,8,7]
checks=[]
for fi,p in enumerate(base8):
 existing=load(p)
 field2=load(d2[fi]);field6=load(d6[round(fi*6/7)])
 # Fragmented Field6 donor is a younger feeder/cumulus tower, not another
 # 24-high anvil or a set of 1-voxel spikes. Smooth only its ORIGINAL 3D
 # spatially sampled anatomy, preserve bounded connectedness near rain root.
 body=ndi.gaussian_filter(field6,sigma=(0.75,2.4,2.4),mode='constant')
 broaden=ndi.maximum_filter(body,size=(1,5,5),mode='constant')
 smooth_body=np.maximum(body,broaden*.77)
 vertical=1-smooth(12.0,20.0,Z)
 donor6=np.clip(smooth_body*vertical*1.15,0,1)
 atlas=np.zeros(osh,'f4');atlas[:,48:144,64:192]=existing
 # Original-authored Field2 remains unchanged from S304.
 old=atlas[:,28:124,4:132]
 atlas[:,28:124,4:132]=np.maximum(old,field2*edge[28:124,4:132][None,:,:])
 # Field6 condensed young feeder: still has unique original source density
 # and world-space location, but its roof/edge are optically continuous.
 old=atlas[:,87:183,126:254]
 atlas[:,87:183,126:254]=np.maximum(old,donor6*edge[87:183,126:254][None,:,:])
 assert np.all(atlas[:,48:144,64:192]>=existing-1e-6)
 border=float(max(atlas[:,:,0].max(),atlas[:,:,-1].max(),atlas[:,0,:].max(),atlas[:,-1,:].max()))
 assert border<.016,(p.name,border)
 out=B/'assets/front_cb_s305_private/field_8'/p.name;out.parent.mkdir(parents=True,exist_ok=True)
 out.write_bytes(atlas.astype('<f2').tobytes())
 oldatlas=np.fromfile(A/'assets/front_cb_s304_private/field_8'/p.name,'<f2').astype('f4').reshape(osh)
 checks.append({'sourceFrame':p.name,'sha256':hashlib.sha256(out.read_bytes()).hexdigest(),
                'density_sum':float(atlas.sum()),'old_density_sum':float(oldatlas.sum()),
                'capped_young_feeder_upper_mass':float(atlas[14:23,:,184:].sum()),
                'old_young_feeder_upper_mass':float(oldatlas[14:23,:,184:].sum()),
                'max_outer_density':border})
 print('S305',p.name,'atlas_mass',round(float(atlas.sum()),1),'old_mass',round(float(oldatlas.sum()),1),'newouterhigh',round(checks[-1]['capped_young_feeder_upper_mass'],2),'oldouterhigh',round(checks[-1]['old_young_feeder_upper_mass'],2))
# Source atlas loader: new bank, same 256x192x24 independent texture budget.
loader=(A/'lib/SourceConditioningS304.lua').read_text().replace('S304','S305').replace('s304_private','s305_private')
(B/'lib/SourceConditioningS305.lua').write_text(loader)
p=B/'lib/voxel_atmos/CinematicAtmos.lua';s=p.read_text()
def rep(a,b):
 global s
 assert s.count(a)==1,(s.count(a),a[:100]);s=s.replace(a,b,1)
rep('  uniform float frontS304ExpandedAtlas; // PRIVATE OFF; true 256x192x24 world source atlas',
'''  uniform float frontS304ExpandedAtlas; // PRIVATE OFF; true 256x192x24 world source atlas
  uniform float frontS305AtlasHighQuality; // PRIVATE OFF; 128 ray samples for expanded atlas only''')
rep('''    float orderedBudget=(s236AllCloudRaySteps>0.5)
      ? clamp(s236AllCloudRaySteps,12.0,128.0) : clamp(frontRaySteps,12.0,128.0);''',
'''    float orderedBudget=(s236AllCloudRaySteps>0.5)
      ? clamp(s236AllCloudRaySteps,12.0,128.0) : clamp(frontRaySteps,12.0,128.0);
    // S305: 256x192 source atlas doubles the physical ray span. Original
    // 32/64 taps alias upper cloud lobes into stripes. The A/B source/solar
    // density and shader ordering remain exactly unchanged; invest the 128
    // already-supported fixed loop iterations ONLY in the private atlas.
    if (frontS305AtlasHighQuality>0.5 && frontS304ExpandedAtlas>0.5)
      orderedBudget=128.0;''')
rep('CinematicAtmos._S304ExpandedNativeAtlasTrial = false -- original VDB Frankencloudscape 256x192x24, PRIVATE OFF',
'''CinematicAtmos._S304ExpandedNativeAtlasTrial = false -- original VDB Frankencloudscape 256x192x24, PRIVATE OFF
CinematicAtmos._S305AtlasYoungerMorphologyTrial = false -- smoother original-derived young feeder, private OFF
CinematicAtmos._S305Atlas128QualityTrial = false -- only this 3D atlas 128 path, private OFF''')
rep('''          local s304On=s303On and CinematicAtmos._S304ExpandedNativeAtlasTrial==true
          local generator
          if s304On then generator=st._s304ExpandedAtlas''',
'''          local s304On=s303On and CinematicAtmos._S304ExpandedNativeAtlasTrial==true
          local s305On=s304On and CinematicAtmos._S305AtlasYoungerMorphologyTrial==true
          local generator
          if s305On then generator=st._s305YoungerAtlas
          elseif s304On then generator=st._s304ExpandedAtlas''')
rep("local module=s304On and 'SourceConditioningS304' or", "local module=s305On and 'SourceConditioningS305' or\n             (s304On and 'SourceConditioningS304' or")
rep("(s294On and 'SourceConditioningS294' or 'SourceConditioningS290')))))))", "(s294On and 'SourceConditioningS294' or 'SourceConditioningS290'))))))))")
rep('''            if s304On then st._s304ExpandedAtlas=generator''',
'''            if s305On then st._s305YoungerAtlas=generator
            elseif s304On then st._s304ExpandedAtlas=generator''')
rep('''            if s304On and st._s304LastLogged~=tostring(owner.field) then''',
'''            if s305On and st._s305LastLogged~=tostring(owner.field) then
              st._s305LastLogged=tostring(owner.field)
              print('[WX-S305-ATLAS-CLOUD] Field8 world-owned original VDB
 younger anatomy, frame='..tostring(fA)..'/'..tostring(fB))
            end
            if s304On and st._s304LastLogged~=tostring(owner.field) then''')
# Previous replacement inserted invalid literal newline in Lua print; make escaped.
s=s.replace("print('[WX-S305-ATLAS-CLOUD] Field8 world-owned original VDB\n younger anatomy, frame='..", "print('[WX-S305-ATLAS-CLOUD] original world VDB younger anatomy frame='..")
rep("        V.safeCall(sh.send,sh,'frontS304ExpandedAtlas',s304Active and 1 or 0)",
"        V.safeCall(sh.send,sh,'frontS304ExpandedAtlas',s304Active and 1 or 0)\n        V.safeCall(sh.send,sh,'frontS305AtlasHighQuality',s304Active and CinematicAtmos._S305Atlas128QualityTrial==true and 1 or 0)")
m=B/'manifest.json';j=json.loads(m.read_text());j.update(version='8.5.7-dev.195',name='Weather FX S305 — source atlas scoped 128 quality PRIVATE',description='Original Field8/2/6 3D storm atlas, younger feeder source morph and scoped 128 ray steps, all opt-in OFF, neither release nor AAA-approved.');m.write_text(json.dumps(j,indent=2)+'\n')
p.write_text(s)
(B/'research/S305_SCOPED_RAY_AND_YOUNG_FIELD6_ANATOMY.json').write_text(json.dumps({'frames':checks,'source_previous':'S304 original-VDB superatlas','samples_when_trial_enabled':128,'samples_when_trial_off':'unchanged','approval':'NOT APPROVED','original_assets_preserved':True},indent=2)+'\n')
(B/'research/build_s305_atlas_morphology.py').write_text(Path(__file__).read_text())
(B/'docs/S305_RAY_AND_YOUNG_FEEDER_RESEARCH.md').write_text('''# S305 PRIVATE OFF-by-default 3D Cloud Atlas material\n\nThe original Gen1Recomp S304 expanded atlas demonstrated visible geometry but severe contour striping with 32 steps. Direct controlled 32/64/128 native Yellow showed that 128 resolves the broad parent with less aliasing. The standalone S305 trial assigns 128 only to an actively qualified S304 atlas; all ordinary clouds, weather, public and protected rollbacks remain unchanged. This cost has NOT been hardware GPU approved. Original Field6 donor had sharp spike-like disconnected thin features. S305 applies 3D Gaussian entrainment, broadened source-connected younger cell and physically lower young-top fade only within its derived atlas slot. Original user VDB Field6 files are not modified. Visual acceptance pending original Yellow and Crystal.\n''')
print('S305 file count',sum(x.is_file() for x in B.rglob('*')))
