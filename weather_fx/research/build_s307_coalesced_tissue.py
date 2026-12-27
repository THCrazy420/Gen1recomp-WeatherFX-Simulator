#!/usr/bin/env python3
"""S307: remove S306 stamp periodicity + source-column-specific irregular basal extinction.

S305, S306 and all unmodified original VDBs are retained on disk. Private OFF.
"""
from pathlib import Path
from scipy import ndimage as ndi
import numpy as np, hashlib,json
root=Path(__file__).resolve().parents[1]
p0=root/'assets/front_cb_s305_private/field_8'
p1=root/'assets/front_cb_s306_private/field_8'
out=root/'assets/front_cb_s307_private/field_8';out.mkdir(parents=True,exist_ok=True)
Z,Y,X=np.ogrid[:24,:192,:256]

def smooth(a,b,x):
    t=np.clip((x-a)/np.maximum(.001,b-a),0,1)
    return t*t*(3-2*t)
receipts=[]
for file in sorted(p1.glob('frame_*.r16f')):
    base=np.fromfile(p0/file.name,'<f2').astype('f4').reshape(24,192,256)
    trial=np.fromfile(file,'<f2').astype('f4').reshape(24,192,256)
    delta=np.maximum(trial-base,0)
    # Coalesce only S306's original-VDB-derived feeder root condensate.
    # The 3D low/mid density is anisotropically integrated through space,
    # removing evenly spaced donor repeats without smearing original tower tips.
    merged=ndi.gaussian_filter(delta,sigma=(.72,3.8,4.7),mode='constant')
    conditioned=merged*1.54
    # Preserve some original source lobe creases instead of one uniform bank.
    conditioned=np.maximum(conditioned,ndi.gaussian_filter(delta,sigma=(.5,1.25,1.6),mode='constant')*.24)
    # No disconnected generated additive cell may reach the hard atlas walls.
    border=np.minimum(np.minimum(X,255-X),np.minimum(Y,191-Y))
    conditioned*=smooth(0.,12.,border)
    cloud=base+conditioned
    # The low-bank silhouette is NOT a horizontal plane. Its locally varying
    # base follows *existing source condensate support* (not a 2D card),
    # with denser column roots descending farther toward the underside.
    # Only the bottom 5/24 native layers receive this shaping; the entire
    # upper/middle 3D storm and all original source files remain unchanged.
    support=ndi.gaussian_filter(np.max(base[3:10],axis=0),sigma=3.0,mode='constant')
    rootness=smooth(.018,.21,support)
    source_curvature=ndi.gaussian_filter(support,sigma=8.0,mode='constant')-ndi.gaussian_filter(support,sigma=3.0,mode='constant')
    base_level=1.45+2.3*(1.0-rootness)+np.clip(source_curvature*6.0,-.8,.8)
    gate=smooth(base_level[None]-1.5,base_level[None]+1.65,Z)
    # Keep the dense original core material and central S296 visual direction;
    # control only generated/soft lower condensate, never high source densities.
    guard=smooth(.12,.24,base)
    cloud=cloud*(gate+(1.-gate)*guard)
    cloud=np.maximum(cloud,base*(base>.18))
    # Exact original Field8 VDB coordinates restored for its nonzero voxels;
    # cannot lose any user-owned original material during derived processing.
    original_path=root/'assets/front_cb_vdb/field_8'/file.name
    assert original_path.is_file(),original_path
    original=np.fromfile(original_path,'<f2').astype('f4').reshape(24,96,128)
    section=cloud[:,48:144,64:192]
    # Prior S305 might already add material in the original core's volume;
    # preserve any exact nonzero native authored source voxels, never reduce.
    section[:]=np.maximum(section,original)
    cloud=np.clip(cloud,0,1)
    quant=cloud.astype('<f2')
    dst=out/file.name;dst.write_bytes(quant.tobytes())
    reread=np.fromfile(dst,'<f2').reshape(24,192,256).astype('f4')
    source_integrity=bool(np.all(reread[:,48:144,64:192]>=original-1e-5))
    assert source_integrity
    outermax=float(max(reread[:,:,0].max(),reread[:,:,-1].max(),reread[:,0,:].max(),reread[:,-1,:].max()))
    assert outermax<.017,(file.name,outermax)
    receipts.append({'frame':file.name,'sha256':hashlib.sha256(dst.read_bytes()).hexdigest(),
       's305_mass':float(base.sum()),'s306_mass':float(trial.sum()),'s307_mass':float(reread.sum()),
       'outer_boundary_max':outermax,'original_source_retained':source_integrity,
       'low_layer_mass':float(reread[:5].sum()),'s305_low_layer_mass':float(base[:5].sum())})
    print(file.name,'S305',round(base.sum()),'S306',round(trial.sum()),'S307',round(reread.sum()),'underbase',round(reread[:5].sum()),'was',round(base[:5].sum()))
(root/'research/S307_COALESCED_TISSUE_INTEGRITY.json').write_text(json.dumps({'approval':'PRIVATE SOURCE ONLY; native visual TBD', 'method':'original VDB donor volume 3D coalescence + source-column lower morphology','frames':receipts},indent=2)+'\n')
