#!/usr/bin/env python3
"""S297 private source-driven convective Atlas: retain S296 optics and original R16F bank.

Reconstruct field 8/6 from source-owned mature VDB geometry. Three separate media
features: original connected VDB core; smaller flank towers warped from DIFFERENT
source regions/time frames; and anisotropically advected upper anvil using the
source high-altitude material. All phases occupy a single volumetric R16F atlas;
no camera-facing impostors, hard plane support or public default changes.
"""
from pathlib import Path
import os, json, hashlib, shutil, subprocess, math
import numpy as np
from scipy import ndimage as ndi
R=Path('/mnt/data/weatherfx_work'); SRC=R/'s296_private/weather_fx';DST=R/'s297_private/weather_fx'
assert SRC.exists() and not DST.exists(), 'requires clean S297 root'
DST.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(SRC),str(DST)],check=True)
OUT=DST/'assets/front_cb_s297_private';OUT.mkdir(parents=True,exist_ok=True)
Y,X=np.mgrid[:96,:128].astype(np.float32); ZZ=np.arange(24,dtype=np.float32)[:,None,None]
T=np.arange(24,dtype=np.float32)[:,None,None]

def smoothstep(a,b,x):
    t=np.clip((x-a)/max(1.e-5,b-a),0,1);return t*t*(3-2*t)

def weighted_xy(vol,zmin,zmax):
    p=np.maximum(vol[zmin:zmax].sum(axis=0),0); mass=p.sum()
    if mass<.0001:return (64.,48.)
    return float((X*p).sum()/mass),float((Y*p).sum()/mass)

def load_data(fid):
    frames=sorted((SRC/f'assets/front_cb_vdb/field_{fid}').glob('frame_*.r16f'))
    pairs=[]
    for p in frames:
      raw=np.fromfile(p,'<f2').astype('f4').reshape(24,96,128)
      connected=np.fromfile(SRC/f'assets/front_cb_s294_private/field_{fid}'/p.name,'<f2').astype('f4').reshape(24,96,128)
      pairs.append((p,raw,connected))
    return pairs

def anchor_plan(pairs,fid):
    # Stable between animation frames: choose root sites from the average original
    # (not a changing per-frame local maximum -> geometry teleport).
    avg=np.mean(np.stack([a[2:11].sum(axis=0) for p,a,b in pairs]),axis=0)
    meanmap=ndi.gaussian_filter(avg,sigma=2.8)
    peaks=(meanmap==ndi.maximum_filter(meanmap,size=15)) & (meanmap>np.percentile(meanmap,89))
    coords=sorted([(float(meanmap[y,x]),float(x),float(y)) for y,x in np.argwhere(peaks)],reverse=True)
    if fid==8:
       # Preserve strongest updraft; two authentic low-level roots in the outer flanks.
       # Restrict to persistent original-source pockets rather than camera placement.
       primary=next((p for p in coords if 52<=p[1]<=77 and 44<=p[2]<=76),coords[0])
       flank_a=max((p for p in coords if 32<=p[1]<=58 and 8<=p[2]<=42),default=(.15,49.,23.))
       flank_b=max((p for p in coords if 88<=p[1]<=115 and 8<=p[2]<=42),default=(.15,104.,21.))
       anchors=[primary,flank_a,flank_b]
    else:
       anchors=[coords[0]]
       for p in coords[1:]:
         if all(np.hypot(p[1]-q[1],p[2]-q[2])>=18 for q in anchors):anchors.append(p)
         if len(anchors)==4:break
    return anchors,coords

def composition(fid,frames,plan):
    anchors,_=plan
    primary=anchors[0]
    stats=[]
    for ni,(p,a,base) in enumerate(frames):
      out=base.copy()
      source_hash=hashlib.sha256(p.read_bytes()).hexdigest()
      if fid==8:
        # Art-direct lower, source-anchored satellite updraft cells, not a stock
        # cloud shell. Transform nonidentical portions of this cloud's native 3D
        # source frame; rotations/height/centroid are stable across animation.
        donor=base
        mainx,mainy=weighted_xy(a,10,20)
        donorx,donory=mainx,mainy
        # selected from independent actual source root maxima, with differing
        # top heights, two-axis squash/shear, and different VDB donor slices.
        descriptors=[
          dict(target=anchors[1], top=18.6,rx=14.,ry=14.5, sx=.74,sy=.90,
               shear=(.23,-.12), zscale=1.18, zshift=1.0,flip=-1.,gain=.84),
          dict(target=anchors[2], top=15.7,rx=13.5,ry=16., sx=.80,sy=.79,
               shear=(-.19,.28), zscale=1.34,zshift=.8, flip=1.,gain=.73)
        ]
        for d in descriptors:
           _,tx,ty=d['target']
           # Donor starts above native base and never extends into the top cap.
           # Native texture is in volume axis (height, depth, across).
           z0=8.2
           zmap=np.clip((ZZ-d['zshift'])*d['zscale']+z0*.10,0,23)
           sheer=smoothstep(5,20,ZZ)
           x_src=donorx+d['flip']*(X[None,:,:]-tx-d['shear'][0]*10*sheer)/d['sx']
           y_src=donory+(Y[None,:,:]-ty-d['shear'][1]*10*sheer)/d['sy']
           res=ndi.map_coordinates(donor,[np.broadcast_to(zmap,(24,96,128)),
                       np.broadcast_to(y_src,(24,96,128)),np.broadcast_to(x_src,(24,96,128))],order=1,mode='constant',cval=0)
           r2=((X[None,:,:]-tx-d['shear'][0]*10*sheer)/d['rx'])**2+((Y[None,:,:]-ty-d['shear'][1]*10*sheer)/d['ry'])**2
           span=(1-smoothstep(d['top']-3,d['top']+.6,ZZ))*smoothstep(.2,2.8,ZZ)
           # Connected beneath true root but with deeply scalloped 3D upper lobes.
           envelope=np.exp(-.57*r2)*span
           plume=np.maximum(res*.82,ndi.gaussian_filter(res,sigma=(.5,1.2,1.2))*.75)
           plume*=envelope*d['gain']
           # Native root-site support also lifts mid column density where a
           # real voxel source root existed, without filling the whole floor.
           rootflux=float(ndi.map_coordinates(ndi.gaussian_filter(a[2:10].sum(axis=0),2),[[ty],[tx]],order=1,mode='nearest')[0])
           rootstrength=np.clip(rootflux/.32,.32,1.)
           out=np.maximum(out,plume*rootstrength)
        # Physically 3D mature anvil: anisotropic high-altitude native VDB
        # material advected downshear from the core and the taller flank, with
        # altitude-dependent spread and ragged outline inherited from density.
        loft=(.75*a[14:21]+.25*base[14:21])
        canopy_seed=np.maximum(ndi.gaussian_filter(np.max(loft,axis=0),sigma=3.2),
                ndi.gaussian_filter(np.max(base[16:21],axis=0),sigma=2.0)*.8)
        upper_centroid=np.array(weighted_xy(a,15,22))
        lower_centroid=np.array(weighted_xy(a,3,11))
        wind=upper_centroid-lower_centroid
        wind=wind/max(1.,np.linalg.norm(wind))
        # Anvil never appears as an artificial horizontal solid bar: both
        # footprint and thickness vary continuously in 3 dimensions.
        for z in range(16,23):
            h=(z-16)/6.
            # spread grows at upper levels, but shrinks at last volume layer
            sx=1.10+1.20*smoothstep(0,0.83,h)
            sy=1.10+1.40*smoothstep(0,0.88,h)
            drift=(3.+8.*h)*wind
            u=(X-upper_centroid[0]-drift[0])/sx+upper_centroid[0]
            v=(Y-upper_centroid[1]-drift[1])/sy+upper_centroid[1]
            mantle=ndi.map_coordinates(canopy_seed,[v,u],order=1,mode='constant')
            # Keep separate, nonuniform lobes from actual source texture.
            extra=ndi.gaussian_filter(base[max(12,z-2)],sigma=1.2)
            rough=np.clip(extra/(ndi.gaussian_filter(extra,sigma=5.0)+.006),.42,1.50)
            taper=smoothstep(15.2,18.5,z)*(1-smoothstep(20.5,22.8,z))
            anvil=mantle*rough*taper*(0.72+.32*np.sin((z-15)*.45))
            out[z]=np.maximum(out[z],.82*anvil)
        # Reconnect any under-filled root by local source transport ONLY near
        # original condensate, not a blanket Ns shield.
        rootdensity=ndi.gaussian_filter(a[2:10].sum(axis=0),sigma=3.0)
        rootdensity=np.clip(rootdensity/.9,0,1)
        for z in range(4,12):
            out[z]=np.maximum(out[z],.045*rootdensity*(1-smoothstep(7,12,z)))
      elif fid==6:
        # Fragmented source: spread from four persistent *original* updraft
        # roots and connect with finite radius at low altitude, not arbitrary
        # full-width blur. Adjacent layers inherit their actual voxel peaks.
        for j,(_,x,y) in enumerate(anchors[:4]):
            root=ndi.gaussian_filter(a[2:11].sum(axis=0),sigma=2.6)
            flux=float(ndi.map_coordinates(root,[[y],[x]],mode='nearest')[0])
            horiz=np.exp(-((X-x)/(12.-j*.7))**2-((Y-y)/(12.+j))**2)
            for z in range(3,21):
                donor=base[min(22,int(z*1.10))]
                drift=(z/22.)*(1.8+j*.8)
                donor_warp=ndi.shift(donor,shift=(drift,(-1)**j*drift),order=1,mode='constant')
                vert=(1-smoothstep(12+j*2,19+j*.6,z))
                out[z]=np.maximum(out[z],np.maximum(donor_warp*.35*vert,horiz*flux*.12*vert))
      # STRICT preservation of all original positive source voxels (outside
      # untouched empty cap), source-volume ownership and atlas integrity.
      out=np.clip(np.maximum(out,a),0,.975)
      out[0]=0;out[-1]=0
      assert np.isfinite(out).all()
      target=OUT/f'field_{fid}'/p.name;target.parent.mkdir(parents=True,exist_ok=True)
      target.write_bytes(out.astype('<f2').tobytes())
      occ=out>.012;rawocc=a>.012
      labs,num=ndi.label(occ);sizes=np.bincount(labs[occ],minlength=num+1)
      upper=out[17:22]>.012
      st={'field':fid,'frame':int(p.stem.split('_')[1]),'source_sha256':source_hash,
          'generated_sha256':hashlib.sha256(target.read_bytes()).hexdigest(),
          'source_occupied_retained':float((occ&rawocc).sum()/max(1,rawocc.sum())),
          'base_occupancy':float((base>.012).mean()),'new_occupancy':float(occ.mean()),
          'upper_x_coverage':int(np.count_nonzero(upper.any(axis=(0,1)))),
          'upper_y_coverage':int(np.count_nonzero(upper.any(axis=(0,2)))),
          'largest_3d_component':float(sizes[1:].max()/occ.sum()) if occ.any() else 0.0,
          'core_original_max':float(a.max()),'material_max':float(out.max())}
      assert st['source_occupied_retained']>=.995,st
      stats.append(st)
      print('S297',fid,st['frame'],'root',round(st['source_occupied_retained'],3),'CC',round(st['largest_3d_component'],3),'upper',st['upper_x_coverage'],st['upper_y_coverage'])
    return stats

report={'algorithm':'S297 source-owned 3D cloudscape composing original Field8 flank pockets and advected mature VDB upper density; field6 source-pocket bridged','frames':{},'anchors':{},'native_art_approved':False}
for fid in (2,6,8):
    pairs=load_data(fid)
    plan=anchor_plan(pairs,fid)
    report['anchors'][str(fid)]=[{'strength':float(v),'x':float(x),'y':float(y)} for v,x,y in plan[0]]
    report['frames'][str(fid)]=composition(fid,pairs,plan)
assert sum(map(len,report['frames'].values()))==23
# Dedicated loader uses a full standalone LRU, no patch to original source texture
lua=(SRC/'lib/SourceConditioningS294.lua').read_text().replace('S294','S297').replace('s294_private','s297_private')
(DST/'lib/SourceConditioningS297.lua').write_text(lua)
shader=DST/'lib/voxel_atmos/CinematicAtmos.lua'
s=shader.read_text()
a='CinematicAtmos._S296NativeExtinctionCalibrationTrial = false -- optical authoring-to-view coefficient; PRIVATE, OFF'
assert s.count(a)==1
s=s.replace(a,a+'\nCinematicAtmos._S297SourceAtlasTrial = false -- truly 3D source-owned multi-cell storm/anvil; PRIVATE, OFF',1)
a='''          local s294On=CinematicAtmos._S294NativeRidgeMaterialTrial==true
          local generator
          if s294On then generator=st._s294SourceConditioning
          else generator=st._s290SourceConditioning end
          if not generator then
            generator=V.require(s294On and 'SourceConditioningS294' or 'SourceConditioningS290')
            if s294On then st._s294SourceConditioning=generator
            else st._s290SourceConditioning=generator end
          end'''
b='''          local s294On=CinematicAtmos._S294NativeRidgeMaterialTrial==true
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
assert s.count(a)==1;s=s.replace(a,b,1)
# additional observable proof after successful source binding, not before
needle="""            if st._s290LastOwner~=tostring(owner.field) then"""
assert s.count(needle)==1
s=s.replace(needle,"""            if s297On and st._s297LastLogged~=tostring(owner.field) then
              st._s297LastLogged=tostring(owner.field)
              print('[WX-S297-ATLAS] source-driven multi-cell 3D owner field='
                ..tostring(owner.field)..' native frames='..tostring(fA)..'/'..tostring(fB))
            end
"""+needle,1)
shader.write_text(s)
manifest=DST/'manifest.json';j=json.loads(manifest.read_text());j.update(version='8.5.7-dev.187',name='Weather FX S297 — source-owned 3D multi-cell convective anatomy PRIVATE',description='All original 71 VDB frames immutable; OFF-default derived connected anvil and satellite updraft source atlas Field 2/6/8, S296 optics preserved. Unapproved experimental native visual trial.');manifest.write_text(json.dumps(j,indent=2)+'\n')
(DST/'research/S297_SOURCE_ATLAS_23_FRAME_METRICS.json').write_text(json.dumps(report,indent=2)+'\n')
(DST/'research/build_s297_atlas_cloudscape.py').write_text(Path(__file__).read_text())
(DST/'docs/S297_SOURCE_ATLAS_ENGINEERING.md').write_text('''# S297 OFF-DEFAULT 3D storm-anatomy trial

Composites different-height/width source-derived flanking updrafts at real
VDB lower-root peaks, and grows a sheared anisotropic 3D anvil from high-altitude
VDB upper tissue. Field 6 gets independent root-pocket conditioning; Field 2
keeps its preferred S296 geometry for a visual control. Animates consistently
with original frame interpolation. No camera cards, screen alpha layer, or
unlicensed third-party source assets. All source texture originals protected.

This is an independent interpretive analogue of 2023 Nubis voxel Atlas
composition, NOT Guerrilla code or Aero fluid simulation. Only QUALIFIED
PRIVATE manual S297 mode binds the derived source atlas. All modes are OFF
at boot. S296 source optical path and sky/precip/culling remain unchanged.

Visual veto: no generic cauliflower, identical towers, flat anvil disk,
cloud disconnected from base, billboard, or camera-locked geometry. Native
A/B both games and user review before art approval.
''')
print('S297 files',sum(p.is_file() for p in DST.rglob('*')))
