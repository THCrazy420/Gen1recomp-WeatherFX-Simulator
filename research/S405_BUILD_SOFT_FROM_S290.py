"""S405 research-only Field8 voxel morphology.

Restores S290 source-conditioned material's gentle connected envelope while
retaining only vertically smoothed S400 tower mass. All source VDBs untouched.
No output is accepted artwork; native Yellow/Crystal A/B is mandatory.
"""
from pathlib import Path
import numpy as np
import scipy.ndimage as ndi
import zipfile, json, hashlib, os

SRC=Path(os.environ['WFX_S404_PARENT_ZIP'])
OUT=Path(os.environ.get('WFX_S405_OUTPUT_DIR', '.'))/'assets/front_cb_s405_natural_storm/field_8'
OUT.mkdir(parents=True,exist_ok=True)
frames=(48,72,96,120,144,168,192,216)
reports=[]
shape=(24,96,128)
rng=np.random.default_rng(20261027)
# STATIC noise in world-source coordinates, shared by all eight animation frames.
# Two spatial scales reduce identical stacked-ellipsoid silhouette without
# independent random re-seeding on every animation frame.
n1=ndi.gaussian_filter(rng.standard_normal(shape).astype('f4'),(1.8,6.0,7.0))
n2=ndi.gaussian_filter(rng.standard_normal(shape).astype('f4'),(2.6,11.0,11.0))
for n in (n1,n2):
    n-=n.mean();n/=max(n.std(),1e-9)
modulator=np.clip(0.84 + .115*n1 + .095*n2,.45,1.16)
height=np.arange(shape[0],dtype=np.float32)[:,None,None]
# S400's hard z20-21 ledge and thin summit must not produce repeated flat caps.
summit=np.ones(shape[0],dtype='f4')
summit[18:]=[.99,.89,.67,.45,.12,0.]
summit=summit[:,None,None]
with zipfile.ZipFile(SRC) as z:
  for frame in frames:
    p290=f'assets/front_cb_s290_private/field_8/frame_{frame:03d}.r16f'
    p400=f'assets/front_cb_s400_billowed/field_8/frame_{frame:03d}.r16f'
    old=np.frombuffer(z.read(p290),dtype='<f2').astype('f4').reshape(shape)
    newer=np.frombuffer(z.read(p400),dtype='<f2').astype('f4').reshape(shape)
    # Avoid the repeated discrete stacked horizontal bands of the newer S400
    # sculpt without inventing a detached sky-colored 2D overlay.
    volume=ndi.gaussian_filter(newer,(1.55,1.25,1.25),mode='constant')
    # Fine-scale volume erosion primarily at the native source's rim; no
    # independent free-floating clouds outside the StormCell source support.
    relief=np.maximum(0.,volume-.065)*modulator
    detail=0.48*relief*summit
    # Preserve the S290 occupied lower/root topology and its gentle optical
    # falloff. Maintain world position, source frames and temporal identity.
    legacy=1.06*old*np.clip(1.-.20*(height/24),.8,1.)
    combined=np.maximum(legacy, detail)
    # Guarantee first original connected condensate layers remain drawn from
    # S290's native source rather than the higher towers' base texture.
    combined[0:4]=legacy[0:4]
    # Smoothly connect rather than suddenly switch between low parent and
    # upper structure. Keeps a single physically source-rooted volume.
    weight=np.clip((height-3.)/3.,0.,1.)
    combined=legacy*(1-weight)+np.maximum(legacy, detail)*weight
    # Exact empty outer rim and full non-negative finite extent.
    combined[0]=combined[-1]=0
    combined[:,:,:2]=combined[:,:,-2:]=0
    combined[:,:2,:]=combined[:,-2:,:]=0
    combined=np.clip(combined,0,0.85).astype('<f2')
    b=combined.tobytes(order='C')
    p=OUT/f'frame_{frame:03d}.r16f';p.write_bytes(b)
    nonzero=float((combined.astype('f4')>.025).mean())
    reports.append({'frame':frame,'bytes':len(b),'sha256':hashlib.sha256(b).hexdigest(),
      'original_s290_sha256':hashlib.sha256(z.read(p290)).hexdigest(),
      'original_s400_sha256':hashlib.sha256(z.read(p400)).hexdigest(),
      'occupancy_gt_0025':round(nonzero,6),
      'mean_density':round(float(combined.astype('f4').mean()),6),
      'lower_original_max_abs_delta':round(float(np.abs(combined.astype('f4')[1:4]-(1.06*old*np.clip(1.-.20*(height/24),.8,1.))[1:4]).max()),5),
      'z_layer_means':[round(float(x),5) for x in combined.astype('f4').mean(axis=(1,2))]})
manifest={'checkpoint':'S405-research','status':'NOT ART APPROVED','shape_z_y_x':shape,
 'asset_family':'original S290 + S400 source-registered Field8 cumulonimbus','original_source_files_unchanged':True,
 'source_parent':'WEATHER_FX_8.5.7-dev.279_S404_COMPLETE_EDITABLE_PRIVATE_NO_ROM.zip',
 'all_trials_default_off':True,'frames':reports}
(OUT.parent/'S405_MANIFEST.json').write_text(json.dumps(manifest,indent=2))
print(json.dumps({'number_frames':len(reports),'range_mean':[min(x['mean_density'] for x in reports),max(x['mean_density'] for x in reports)],'paths':str(OUT)},indent=2))
