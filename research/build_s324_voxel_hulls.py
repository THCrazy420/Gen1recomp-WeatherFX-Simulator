#!/usr/bin/env python3
"""S324 exact-source conservative occupied hulls for better ray sample use.

The hull is a *safe* enclosure of all nonzero source density, plus trilinear
and shear/eddy guard margins. It cannot turn into geometry, cloud cards,
or camera-owned material. It does not alter a single source voxel.
"""
from pathlib import Path
import json,hashlib
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
receipts=json.loads((ROOT/'research/S322_SOURCE_LIGHT_ATLAS_QA.json').read_text())['records']
tables={}
reports=[]
for r in receipts:
    w,h,d=r['source_dim']
    a=np.fromfile(ROOT/r['source'],dtype='<f2').reshape(d,h,w)
    mask=a>0.0004
    if not mask.any():
        # no material => leave original AABB; no possibility of unsafe cull
        bounds=(1,1,0,1)
        count=0
    else:
        z,y,x=np.where(mask)
        # Full halfwidth for centered AABB.  Six XY voxels guard cubic interpolation,
        # source motion, and oblique lobe boundary; +4 Y layers guard temporal A/B.
        extentX=min(1.0,2.*(max(abs(int(x.min())-w*.5), abs(int(x.max())+1-w*.5))+6.0)/w)
        extentZ=min(1.0,2.*(max(abs(int(y.min())-h*.5), abs(int(y.max())+1-h*.5))+6.0)/h)
        y0=max(0.,(int(z.min())-4.)/d)
        y1=min(1.,(int(z.max())+5.)/d)
        bounds=tuple(round(float(v),7) for v in (extentX,extentZ,y0,y1))
        count=int(mask.sum())
        # Verify every above-threshold source voxel is inside the generated
        # symmetric hull: exact geometry inclusion rather than guessed art.
        assert (abs((x+0.5)/w-0.5)*2 <= extentX+1e-5).all()
        assert (abs((y+0.5)/h-0.5)*2 <= extentZ+1e-5).all()
        assert ((z+0.5)/d >= y0-1e-5).all()
        assert ((z+0.5)/d <= y1+1e-5).all()
    profile=r['profile'];fld=int(Path(r['source']).parent.name.split('_')[1]);frame=int(Path(r['source']).stem.split('_')[1])
    tables.setdefault(profile,{}).setdefault(fld,{})[frame]=bounds
    reports.append({'profile':profile,'field':fld,'frame':frame,'bounds':bounds,'visible_voxels':count})
# Small, immutable module using only source positions, no visual edits.
lines=['-- S324 source-volume occupied hulls. Offline derived. No original VDB edits.',
       '-- vec4=(full symmetric X half extent, Z half extent, min vertical UV, max vertical UV)',
       'local bank={']
for p,fields in sorted(tables.items()):
    lines.append('  '+p+'={')
    for field,frames in sorted(fields.items()):
        lines.append('    ['+str(field)+']={')
        for frame,b in sorted(frames.items()):
            lines.append('      ['+str(frame)+']={'+','.join(f'{v:.7f}' for v in b)+'},')
        lines.append('    },')
    lines.append('  },')
lines.extend(['}',
'local M={}',
'function M.get(profile,field,a,b)',
'  local family=bank[profile] and bank[profile][field]',
'  local x=family and family[a]',
'  local y=family and family[b]',
'  if not x or not y then return nil end',
'  -- Inclusive UNION of BOTH animation frames: no clipping in crossfade.',
'  return {math.max(x[1],y[1]),math.max(x[2],y[2]),math.min(x[3],y[3]),math.max(x[4],y[4])}',
'end',
'return M'])
(ROOT/'lib/S324OccupiedHull.lua').write_text('\n'.join(lines)+'\n')
(ROOT/'research/S324_OCCUPIED_HULL_QA.json').write_text(json.dumps({'version':'S324','no_camera_dependence':True,
    'never_modifies_source_volume':True,'frame_count':len(reports),'cases':reports},indent=2)+'\n')
print('PASS source hulls',len(reports),'profile/family pairs',len(tables))
