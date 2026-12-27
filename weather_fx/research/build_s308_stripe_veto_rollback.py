#!/usr/bin/env python3
"""S308 veto repair: retain S307 continuous source feeder, restore S305 lower tissue.

The S307 24-slice varying low-cloud base made vertical striping in real Crystal.
No such signed-height cut is present in this source-derived alternative. All
original data and previous derived banks remain unchanged.
"""
from pathlib import Path
import numpy as np,hashlib,json
root=Path(__file__).resolve().parents[1]
a=root/'assets/front_cb_s305_private/field_8';b=root/'assets/front_cb_s307_private/field_8'
out=root/'assets/front_cb_s308_private/field_8';out.mkdir(parents=True,exist_ok=True)
records=[]
for p in sorted(a.glob('frame_*.r16f')):
    base=np.fromfile(p,'<f2').astype('f4').reshape(24,192,256)
    test=np.fromfile(b/p.name,'<f2').astype('f4').reshape(24,192,256)
    # Pure source union: retain old bottom, only add coalesced feeder volume.
    # Original VDB centers and BOTTOM density are never destroyed.
    result=np.where(base>=.18,base,np.maximum(base,test)).astype('<f2')
    assert (result>=base-1e-5).all()
    assert np.array_equal(result[:,:,:,][base>=.18],base[base>=.18])
    boundary=max(float(result[:,:,0].max()),float(result[:,:,-1].max()),float(result[:,0,:].max()),float(result[:,-1,:].max()))
    assert boundary<.017,(p.name,boundary)
    dest=out/p.name;dest.write_bytes(result.tobytes())
    rec={'frame':p.name,'sha256':hashlib.sha256(dest.read_bytes()).hexdigest(),
         'inherited_lower_source_mass':float(base[:5].sum()),
         'candidate_lower_mass':float(result[:5].sum()),
         'additional_feeder_mass':float(np.maximum(result-base,0).sum()),
         'max_atlas_boundary':boundary,'original_high_density_unchanged':True}
    records.append(rec)
    print(p.name,'extra',round(rec['additional_feeder_mass']),'base_lower',round(rec['inherited_lower_source_mass']),'trial_lower',round(rec['candidate_lower_mass']))
(root/'research/S308_STRIPE_VETO_SOURCE_INTEGRITY.json').write_text(json.dumps({'cause':'S307 source-derived 24-layer lower clipping caused native Crystal right-edge striping; rollback low layers','frames':records,'visual_approval':False},indent=2)+'\n')
