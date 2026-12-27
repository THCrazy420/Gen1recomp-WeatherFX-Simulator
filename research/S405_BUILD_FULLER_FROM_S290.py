"""Second S405 morphology ablation: fuller S400 updrafts with S290 underbase.
Eight original S290 / S400 assets are read only; no real/cloud art accepted.
"""
from pathlib import Path
import numpy as np, scipy.ndimage as ndi, zipfile,hashlib,json,os
source=Path(os.environ['WFX_S404_PARENT_ZIP'])
dest=Path(os.environ.get('WFX_S405_OUTPUT_DIR', '.'))/'assets/front_cb_s405b_fuller_towers/field_8';dest.mkdir(parents=True,exist_ok=True)
shape=(24,96,128); frames=(48,72,96,120,144,168,192,216)
rng=np.random.default_rng(20261027)
n1=ndi.gaussian_filter(rng.standard_normal(shape).astype('f4'),(1.5,5.8,6.5));n1=(n1-n1.mean())/n1.std()
n2=ndi.gaussian_filter(rng.standard_normal(shape).astype('f4'),(2.6,10,10));n2=(n2-n2.mean())/n2.std()
mod=np.clip(.88 + .14*n1+.075*n2,.54,1.20)
h=np.arange(24,dtype='f4')[:,None,None]
taper=np.ones(24,dtype='f4');taper[18:]=[.99,.94,.78,.60,.24,0.];taper=taper[:,None,None]
checks=[]
with zipfile.ZipFile(source) as z:
 for frame in frames:
  f=f'frame_{frame:03d}.r16f'
  old=np.frombuffer(z.read(f'assets/front_cb_s290_private/field_8/{f}'),'<f2').astype('f4').reshape(shape)
  tower=np.frombuffer(z.read(f'assets/front_cb_s400_billowed/field_8/{f}'),'<f2').astype('f4').reshape(shape)
  smooth=ndi.gaussian_filter(tower,(1.1,1.15,1.2),mode='constant')
  fine=np.maximum(0.,smooth-.04)*1.04*mod*taper
  underbase=1.08*old*np.clip(1.-.18*h/24,.80,1.)
  weight=np.clip((h-3.)/3.,0.,1.)
  output=underbase*(1-weight)+np.maximum(underbase,fine)*weight
  output[0]=output[-1]=0
  output[:,:,:2]=output[:,:,-2:]=0
  output[:,:2,:]=output[:,-2:,:]=0
  output=np.clip(output,0,.9).astype('<f2')
  (dest/f).write_bytes(output.tobytes())
  checks.append({'frame':frame,'sha256':hashlib.sha256(output.tobytes()).hexdigest(),
                 'density_mean':round(float(output.astype('f4').mean()),6),
                 'density_z20':round(float(output.astype('f4')[20:22].mean()),6),
                 'occupancy_gt_0025':round(float((output>.025).mean()),6)})
report={'trial':'S405B-fuller-natural-towers','status':'PRIVATE OFF until full dual-native A/B approval',
        'shape_zyx':shape,'frames':checks}
(dest.parent/'S405B_MANIFEST.json').write_text(json.dumps(report,indent=2))
print(json.dumps({'frames':len(checks),'mean_range':[min(x['density_mean'] for x in checks),max(x['density_mean'] for x in checks)]},indent=2))
