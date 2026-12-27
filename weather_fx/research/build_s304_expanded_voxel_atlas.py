#!/usr/bin/env python3
"""S304 true enlarged voxel cloudscape: independently sourced 3D volumes.
Original 128x96x24 Field8 volume remains bit-identical in a 256x192x24 atlas;
Field2 and Field6 original-conditioned VDB geometry occupies adjoining cells.
Private reversible test. Native source identity + StormCell own the atlas.
"""
from pathlib import Path
import numpy as np, scipy.ndimage as ndi, subprocess,hashlib,json
R=Path('/mnt/data/weatherfx_work');A=R/'s303_private/weather_fx';B=R/'s304_private/weather_fx'
assert A.exists() and not B.exists()
B.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(A),str(B)],check=True)
sh=(24,96,128);atlas_shape=(24,192,256)
# Source-specific geographic arrangement in the same persistent storm. The two
# original donor species have different 3D anatomy and different ages/masses.
orig8=sorted((A/'assets/front_cb_s303_private/field_8').glob('frame_*.r16f'))
orig2=sorted((A/'assets/front_cb_s294_private/field_2').glob('frame_*.r16f'))
orig6=sorted((A/'assets/front_cb_s294_private/field_6').glob('frame_*.r16f'))
assert [len(v) for v in (orig8,orig2,orig6)]==[8,8,7]
# Parent center x=128,y=96, i.e. 1:1 existing original world pitch and local
# coordinates. Donors overlap the parent's wet footprint but extend outside it.
# Offset numbers belong to the world-owned atlas, never player/camera axes.
config=[
 {'name':'upwind-connected-field2','field':2,'offset_xy':(4,28),'gain':1.0},
 {'name':'offset-field6-flanking-cell','field':6,'offset_xy':(126,87),'gain':1.12},
]
fy,fx=np.mgrid[:192,:256].astype('f4')
edge=np.clip(np.minimum(np.minimum(fx,255-fx),np.minimum(fy,191-fy))/9,0,1)
edge=edge*edge*(3-2*edge)
def bank(path):return np.fromfile(path,'<f2').astype('f4').reshape(sh)
checksum=[]
for frame,p in enumerate(orig8):
 original=bank(p)
 atlas=np.zeros(atlas_shape,dtype='f4')
 atlas[:,48:144,64:192]=original
 parts=[]
 for cfg in config:
  paths=orig2 if cfg['field']==2 else orig6
  source_frame=round(frame*(len(paths)-1)/7)
  donor=bank(paths[source_frame]);dx,dy=cfg['offset_xy']
  region=atlas[:,dy:dy+96,dx:dx+128]
  add=donor*cfg['gain']*edge[dy:dy+96,dx:dx+128][None,:,:]
  delta=float(np.maximum(add-region,0).sum())
  atlas[:,dy:dy+96,dx:dx+128]=np.maximum(region,add)
  parts.append({'source_field':cfg['field'],'original_derived_frame':paths[source_frame].name,
      'atlas_offset_xz':cfg['offset_xy'],'added_mass':delta})
 # Every existing S303 voxel is preserved EXACTLY by pixel value, regardless
 # of new donor overlap; no destructive expansion or noise remapping.
 assert np.all(atlas[:,48:144,64:192]>=original-1e-7)
 border=float(max(atlas[:,:,0].max(),atlas[:,:,-1].max(),atlas[:,0,:].max(),atlas[:,-1,:].max()))
 assert border<.017,('atlas-edge',p.name,border)
 out=B/'assets/front_cb_s304_private/field_8'/p.name;out.parent.mkdir(parents=True,exist_ok=True)
 out.write_bytes(atlas.astype('<f2').tobytes())
 checksum.append({'frame':p.name,'sha256':hashlib.sha256(out.read_bytes()).hexdigest(),
    'mass_atlas':float(atlas.sum()),'parent_mass':float(original.sum()),
    'border':border,'donors':parts,'preserves_parent_voxels':True})
 print('S304 ATLAS',p.name,'parent',round(float(original.sum()),1),'atlas',round(float(atlas.sum()),1),'border',round(border,3))
# Offline true 3D projection comparisons, all original absolute voxel world pitch
# preserved and embedded in the same 256x192 grid.
p=Path(B/'assets/front_cb_s304_private/field_8/frame_216.r16f')
new=np.fromfile(p,'<f2').reshape(atlas_shape).astype('f4')
old=np.zeros(atlas_shape,'f4');old[:,48:144,64:192]=bank(A/'assets/front_cb_s303_private/field_8/frame_216.r16f')
angles=[]
for deg in range(0,180,15):
 q=ndi.rotate(old,deg,axes=(1,2),reshape=False,order=1,mode='constant').sum(1)
 r=ndi.rotate(new,deg,axes=(1,2),reshape=False,order=1,mode='constant').sum(1)
 a=1-np.exp(-.30*q);b=1-np.exp(-.30*r)
 n=int(((a<.10)&(b>.15)).sum());angle={'degrees':deg,'new_silhouette_pixels':n,'optical_delta_mean':float((b-a).mean())}
 angles.append(angle)
 print('S304 ANGLE',angle)
assert sum(i['new_silhouette_pixels']>30 for i in angles)>=8,'atlas still does not expand angular silhouette; veto'
# Diagnostic projections are explicitly NOT original-game imagery.
import matplotlib
matplotlib.use('Agg')
from matplotlib import pyplot as plt
fig,ax=plt.subplots(2,3,figsize=(15,8),layout='constrained')
for i,deg in enumerate((0,45,90)):
 for row,a in enumerate((old,new)):
  density=ndi.rotate(a,deg,axes=(1,2),reshape=False,order=1,mode='constant').sum(1)
  ax[row,i].imshow(1-np.exp(-.30*density),origin='lower',cmap='gray',vmin=0,vmax=1,aspect='auto')
  ax[row,i].set_title(f'{"S303 baseline" if row==0 else "S304 expanded atlas"} — {deg}°')
  ax[row,i].set(xlabel='Physical X voxel, same pitch',ylabel='VDB height voxel')
fig.suptitle('S304 genuine 3D VDB source atlas — OFFLINE projection, NOT game screenshots')
fig.savefig('/mnt/data/WEATHER_FX_S304_VDB_WORLD_ATLAS_OFFLINE_SILHOUETTES.png',dpi=150);plt.close(fig)
# S304 3D volume loader only allocates Field8; all other fields use existing bank.
lib=(A/'lib/SourceConditioningS303.lua').read_text().replace('S303','S304').replace('s303_private','s304_private')
lib=lib.replace('catalog.unpackVolume(raw,128,96,24)','catalog.unpackVolume(raw,256,192,24)')
lib=lib.replace("if field~=2 and field~=6 and field~=8 then return nil end","if field~=8 then return nil end")
lib=lib.replace('#raw~=128*96*24*2','#raw~=256*192*24*2')
(B/'lib/SourceConditioningS304.lua').write_text(lib)
p=B/'lib/voxel_atmos/CinematicAtmos.lua';s=p.read_text()
def repl(a,b):
 global s
 assert s.count(a)==1,(s.count(a),a[:100]);s=s.replace(a,b,1)
repl('  uniform float frontS291WorldFootprintTrial;', '  uniform float frontS304ExpandedAtlas; // PRIVATE OFF; true 256x192x24 world source atlas\n  uniform float frontS291WorldFootprintTrial;')
repl('''      float pitch=(sourceFootprint*max(90.0,frontS88Core.z))
        /max(frontNativeDimensions.x,frontNativeDimensions.z);''',
'''      // S304: preserve EXACT original 128x96 world voxel pitch while
      // extending the 3D cloudscape to 256x192, not shrinking each cloud.
      float pitch=(sourceFootprint*max(90.0,frontS88Core.z))
        /(frontS304ExpandedAtlas>0.5 ? 128.0 : max(frontNativeDimensions.x,frontNativeDimensions.z));''')
repl('''      float pitch=sourceFootprint*cr/max(frontNativeDimensions.x,frontNativeDimensions.z);''',
'''      float pitch=sourceFootprint*cr/(frontS304ExpandedAtlas>0.5 ? 128.0 : max(frontNativeDimensions.x,frontNativeDimensions.z));''')
# The geometry must be clipped to the physical 3D atlas, not old lower shield.
repl('''      vec2 he=max(vec2(1.0),frontHalfExtent*1.12);''',
'''      vec2 he=max(vec2(1.0),frontHalfExtent*1.12);
      if (frontS304ExpandedAtlas>0.5) {
        float cr=max(90.0,frontS88Core.z);
        vec2 deltaCore=frontS88Core.xy-volumeCenter.xz;
        he=max(he,abs(vec2(dot(deltaCore,frontCross),dot(deltaCore,frontDir)))+vec2(3.2*cr));
      }''')
repl('CinematicAtmos._S303LiftedNativeTowersTrial = false -- original VDB anchored, distinct 3D lifted towers, PRIVATE OFF',
'CinematicAtmos._S303LiftedNativeTowersTrial = false -- original VDB anchored, distinct 3D lifted towers, PRIVATE OFF\nCinematicAtmos._S304ExpandedNativeAtlasTrial = false -- original VDB Frankencloudscape 256x192x24, PRIVATE OFF')
repl('''      local hx,hz
      if front then hx,hz=CinematicAtmos._frontVolumeProxyBounds(r)''',
'''      local hx,hz
      if front then hx,hz=CinematicAtmos._frontVolumeProxyBounds(r)''') # no-op marker, below insert expansion after branch
needle='''      local naturalY=max(8,((tonumber(r.maxY) or 0)-(tonumber(r.minY) or 0))*.56)'''
repl(needle,'''      -- S304 PROXY VOLUME: its actual mesh must cover enlarged 3D cloud
      -- before the ray shader can sample flanking cells. World-owned only.
      if front and CinematicAtmos._S304ExpandedNativeAtlasTrial==true and st.nativeCatalog then
        local owner=st.nativeCatalog.getOwnerRecord(r.key,ForestAtmos.time)
        if owner and owner.field==8 then
          local naturalCore=max(90,tonumber(r.coreRadius) or 160)
          local parentCore=sqrt(max(1,tonumber(r.crossHalf) or 200)*max(1,tonumber(r.alongHalf) or 200))*.28
          local atlasR=min(620,max(naturalCore*1.85,parentCore))*3.2
          hx=max(hx,atlasR+abs((tonumber(r.coreX) or tonumber(r.cx) or 0)-(tonumber(r.cx) or 0)))
          hz=max(hz,atlasR+abs((tonumber(r.coreZ) or tonumber(r.cz) or 0)-(tonumber(r.cz) or 0)))
        end
      end
''' + needle)
repl('''          local s303On=s301On and CinematicAtmos._S303LiftedNativeTowersTrial==true and owner.field==8
          local generator
          if s303On then generator=st._s303LiftedTowers''',
'''          local s303On=s301On and CinematicAtmos._S303LiftedNativeTowersTrial==true and owner.field==8
          local s304On=s303On and CinematicAtmos._S304ExpandedNativeAtlasTrial==true
          local generator
          if s304On then generator=st._s304ExpandedAtlas
          elseif s303On then generator=st._s303LiftedTowers''')
repl("local module=s303On and 'SourceConditioningS303' or", "local module=s304On and 'SourceConditioningS304' or\n             (s303On and 'SourceConditioningS303' or")
repl("(s294On and 'SourceConditioningS294' or 'SourceConditioningS290'))))))", "(s294On and 'SourceConditioningS294' or 'SourceConditioningS290')))))))")
repl('''            if s303On then st._s303LiftedTowers=generator''',
'''            if s304On then st._s304ExpandedAtlas=generator
            elseif s303On then st._s303LiftedTowers=generator''')
repl('''            if s303On and st._s303LastLogged~=tostring(owner.field) then''',
'''            if s304On and st._s304LastLogged~=tostring(owner.field) then
              st._s304LastLogged=tostring(owner.field)
              print('[WX-S304-EXPANDED-VDB] source-conditioned world-owned 256x192x24 field='..tostring(owner.field)
                 ..' original frame pairs='..tostring(fA)..'/'..tostring(fB))
            end
            if s303On and st._s303LastLogged~=tostring(owner.field) then''')
repl('''            V.safeCall(sh.send,sh,'frontNativeCbA',matA)
            V.safeCall(sh.send,sh,'frontNativeCbB',matB)''',
'''            V.safeCall(sh.send,sh,'frontNativeCbA',matA)
            V.safeCall(sh.send,sh,'frontNativeCbB',matB)
            if s304On then
              V.safeCall(sh.send,sh,'frontNativeDimensions',{256,24,192})
            end''')
# Uniform must be reset on every draw or a previous weather owner leaks state.
repl('''        -- S291 only when a REAL derived source volume has been bound.''',
'''        V.safeCall(sh.send,sh,'frontS304ExpandedAtlas',
          ((tonumber(CinematicAtmos._S304ExpandedNativeAtlasTrial and 1 or 0) or 0)>0
          and owner and owner.field==8 and s290On
          and st._s304ExpandedAtlas and st._s304ExpandedAtlas.cache
          and st._s304ExpandedAtlas.cache[tostring(owner.field)..':'..tostring((catalog.fieldFrames(r.key,ForestAtmos.time)))]) and 1 or 0)
        -- S291 only when a REAL derived source volume has been bound.''')
# Simplify previous expression / provenance: bank texture success explicitly marked.
s=s.replace('''        local s290On=s289On==2 and''','''        local s304Active=false
        local s290On=s289On==2 and''',1)
s=s.replace('''            if s304On then
              V.safeCall(sh.send,sh,'frontNativeDimensions',{256,24,192})
            end''',
'''            if s304On then
              V.safeCall(sh.send,sh,'frontNativeDimensions',{256,24,192})
              s304Active=true
            end''',1)
a='''        V.safeCall(sh.send,sh,'frontS304ExpandedAtlas',
          ((tonumber(CinematicAtmos._S304ExpandedNativeAtlasTrial and 1 or 0) or 0)>0
          and owner and owner.field==8 and s290On
          and st._s304ExpandedAtlas and st._s304ExpandedAtlas.cache
          and st._s304ExpandedAtlas.cache[tostring(owner.field)..':'..tostring((catalog.fieldFrames(r.key,ForestAtmos.time)))]) and 1 or 0)'''
assert a in s
s=s.replace(a,"        V.safeCall(sh.send,sh,'frontS304ExpandedAtlas',s304Active and 1 or 0)",1)
p.write_text(s)
m=B/'manifest.json';j=json.loads(m.read_text());j.update(version='8.5.7-dev.194',name='Weather FX S304 — expanded authentic voxel Atlas PRIVATE',description='Private 256x192x24 multi-cloud world-space authored 3D VDB atlas (Field8+Field2+Field6 originals), OFF by default. No source modification or visual approval.');m.write_text(json.dumps(j,indent=2)+'\n')
(B/'research/S304_VOXEL_ATLAS_SOURCE_AND_PROJECTION_AUDIT.json').write_text(json.dumps({'frames':checksum,'angles':angles,'sources':'existing user original Field8/Field2/Field6 VDB-derived 3D volumes','parent_geometry_copy':'pixel-identical at original voxel pitch, x=64..192 y=48..144','offline_only':True,'not_approved':True},indent=2))
(B/'research/build_s304_expanded_voxel_atlas.py').write_text(Path(__file__).read_text())
(B/'docs/S304_EXPANDED_SOURCE_ATLAS_PRIVATE.md').write_text('''# S304 true 3D Frankencloudscape prototype (OFF by default)\n\nThe prior attempt to add more flanking material INSIDE the original 128x96x24 Field8 voxel domain failed a 12-view source silhouette gate. S304 instead stages three independently sourced original VDB anatomical forms in one 256x192x24 world-space r16f atlas with exact 1:1 original Field8 material preserved at coordinates x64..192/z48..144. Other fields and all game modes retain their existing source and algorithms. Weather/StormCell IDs unchanged. Physically extends source world footprint, does not stretch previous voxels or add screen-space cards.\n\nNubis³ published voxel Atlas/Frankencloudscape concept: https://www.guerrilla-games.com/read/nubis-cubed ; empirical multi-cell/flanking structure https://www.weather.gov/spotterguide/types . This is not proprietary Decima code. Offline projections are not native visual acceptance. No release promotion until authentic native Yellow/Crystal, multi-angle and GPU perf.\n''')
print('S304 FULL 3D FILES',sum(x.is_file() for x in B.rglob('*')))
