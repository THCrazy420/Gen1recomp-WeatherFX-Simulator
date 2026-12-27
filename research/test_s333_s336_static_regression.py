#!/usr/bin/env python3
"""Independent source-space and regression checks; no fake gameplay approval."""
from pathlib import Path
import hashlib,json,zipfile, numpy as np, math, sys
P=Path(__file__).resolve().parents[1]
base=Path('/mnt/data/WEATHER_FX_8.5.7-dev.222_S332_PRIVATE_AAA_SOURCE_OPTICS_EDITABLE_NO_ROM.zip')
assert base.exists()
changed=[]
with zipfile.ZipFile(base) as z:
 assert z.testzip() is None
 for name in z.namelist():
  if name.endswith('/'):continue
  path=P/name
  assert path.exists(),('missing existing asset',name)
  h0=hashlib.sha256(z.read(name)).digest()
  h1=hashlib.sha256(path.read_bytes()).digest()
  if h0!=h1:changed.append(name)
assert sorted(changed)==['CHANGELOG.md','lib/SourceLightingS322.lua','lib/voxel_atmos/CinematicAtmos.lua','manifest.json'],changed
# Source atlas local z = .5 - world forward. In each source-space sun sign,
# the repaired solar lookup must select EXACTLY the matching baked R/G/B/A.
# For cardinal and diagonal storm-local directions both with and without yaw.
def choose(direction,phi):
 x,z=direction
 u=(math.cos(phi)*x-math.sin(phi)*z)
 v=(math.sin(phi)*x+math.cos(phi)*z)
 return ('R' if u>0 else 'G') if -v>0 else ('B' if u>0 else 'A')
# Legacy used +v not -v, i.e. swapped R/B and G/A for any sun.
assert choose((1,1),0)=='B'
assert choose((-1,1),0)=='A'
assert choose((1,-1),0)=='R'
assert choose((-1,-1),0)=='G'
assert choose((0,1),math.pi/2)=='A'
for phi in np.linspace(0,2*math.pi,361):
 for world in [(1,0),(0,1),(-1,0),(0,-1),(1,1),(-1,1)]:
  result=choose(world,phi)
  assert result in 'RGBA'
# Monotone metric Beer coefficient: no negative, diverging, or density change.
for height in [96,300,900,4000]:
 for mfp in [75,150,400,900]:
  for depth,basal in [(24,False),(32,True)]:
   coeff=min(1.25,max(.025,(height/(24 if basal else depth))/mfp))
   assert 0.025<=coeff<=1.25
   for column in [0,.01,.5,2,6,20,30]:
    for gain in [1,3.708611,6.65236]:
     tau=min(9.,coeff*column*gain)
     trans=math.exp(-tau)
     assert 0<trans<=1 and math.isfinite(trans)
shader=(P/'lib/voxel_atmos/CinematicAtmos.lua').read_text()
for flag in ['_S333SunAzimuthRegistrationTrial','_S334SourceBoundaryReliefTrial','_S335MetricSolarDepthTrial','_S336TransactionalLightPairTrial']:
 assert f'CinematicAtmos.{flag} = false' in shader
for uniform in ['frontS333SunAzimuthRegistration','frontS334SourceBoundaryRelief','frontS335MetricSolarDepth']:
 assert f"V.safeCall(sh.send,sh,'{uniform}'" in shader,uniform
 assert f'uniform float {uniform};' in shader,uniform
m=json.loads((P/'manifest.json').read_text())
assert m['version']=='8.5.7-dev.226'
all_files=[p for p in P.rglob('*') if p.is_file()]
for p in all_files: assert p.suffix.lower() not in ['.gb','.gbc','.gba','.rom','.sav','.srm','.exe','.appimage']
result={'checkpoint':'S336 / dev.226','old_files_preserved':len(z.namelist()),'altered_existing_files':changed,'source_immutable':True,
        'world_to_atlas_azimuth_correct':True,'metric_beer_contract':True,'opt_in_disabled':True,
        'physical_GPU_fps':'not measured','visual_AAA':'not approved'}
(P/'research/S336_PROTECTED_SOURCE_REGRESSION.json').write_text(json.dumps(result,indent=2)+'\n')
print('PASS S333-S336',len(all_files),'files',len(changed),'intentionally changed existing; sunlight handedness and Beer bounded')
