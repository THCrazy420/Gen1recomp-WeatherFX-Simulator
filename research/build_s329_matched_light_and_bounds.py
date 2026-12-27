#!/usr/bin/env python3
"""Source-coherent sunlight transport and conservative swept A/B hull for S329."""
from pathlib import Path
import json,hashlib,sys
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build_s322_source_light_atlas import source_to_light
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'assets/front_cb_s329_private/field_8'
LGT=ROOT/'assets/front_s322_light_private/s329/field_8'
LGT.mkdir(parents=True,exist_ok=True)
receipts=[]
hulls={}
for f in sorted(SRC.glob('frame_*.r16f')):
 raw=f.read_bytes();a=np.frombuffer(raw,dtype='<f2').reshape(32,192,256).astype('f4')
 light=source_to_light(a);binary=light.tobytes()
 dest=LGT/(f.stem+'.rgba16f');dest.write_bytes(binary)
 assert light.shape==(32,96,128,4)
 assert len(binary)==32*96*128*8
 assert np.isfinite(light).all() and light.min()>=0 and float(light.max())<40
 z,y,x=np.where(a>0.0004)
 extx=min(1.,2*(max(abs(int(x.min())-128),abs(int(x.max())+1-128))+6)/256)
 exty=min(1.,2*(max(abs(int(y.min())-96),abs(int(y.max())+1-96))+6)/192)
 zz0=max(0,(int(z.min())-4)/32);zz1=min(1,(int(z.max())+5)/32)
 assert ((abs((x+.5)/256-.5)*2)<extx+1e-6).all()
 assert ((abs((y+.5)/192-.5)*2)<exty+1e-6).all()
 frame=int(f.stem.split('_')[1]);hulls[frame]=[extx,exty,zz0,zz1]
 receipts.append({'frame':frame,'density_sha256':hashlib.sha256(raw).hexdigest(),
                  'light_sha256':hashlib.sha256(binary).hexdigest(),
                  'bounds':hulls[frame], 'light_min':float(light.min()),'light_max':float(light.max())})
assert len(receipts)==8
lines=['-- S329 immutable source-geometry swept hulls; no camera dependence.',
'local frames={']
for frame,b in sorted(hulls.items()):
 lines.append('  ['+str(frame)+']={'+','.join(f'{v:.7f}' for v in b)+'},')
lines += ['}', 'local M={}', 'function M.get(profile,field,a,b)',
'  if profile~="s329" or field~=8 then return nil end',
'  local x,y=frames[a],frames[b]',
'  if not x or not y then return nil end',
'  return {math.max(x[1],y[1]),math.max(x[2],y[2]),math.min(x[3],y[3]),math.max(x[4],y[4])}',
'end','return M']
(ROOT/'lib/S329SourceHull.lua').write_text('\n'.join(lines)+'\n')
(ROOT/'research/S329_LIGHT_AND_HULL_QA.json').write_text(json.dumps({'checkpoint':'S329','profiles_count':{'s329':8},'sunlight_data':'RGBA16F four source-owned semi-Lagrangian optical columns','hull_includes_full_animated_source':True,'records':receipts},indent=2)+'\n')
print('PASS S329 matched sunlight',len(receipts),'halved XY source light, 32-layer 3D, swept hull')
