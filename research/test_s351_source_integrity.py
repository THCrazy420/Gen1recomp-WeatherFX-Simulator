#!/usr/bin/env python3
"""S351 source and source-asset conservation audit; not an art-approval test."""
import hashlib,json,re,zipfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
baseline=Path('/mnt/data/weather_fx_visual_fix/WEATHER_FX_8.5.7-dev.236_S346_PRIVATE_FAMILY_ANATOMY_EDITABLE_NO_ROM.zip')
changes={'lib/voxel_atmos/CinematicAtmos.lua','manifest.json','CHANGELOG.md'}
with zipfile.ZipFile(baseline) as z:
    original=[n for n in z.namelist() if not n.endswith('/')]
    changed=[]; equal=[]; missing=[]
    for n in original:
        f=root/n
        if not f.exists():missing.append(n);continue
        if hashlib.sha256(z.read(n)).digest() != hashlib.sha256(f.read_bytes()).digest():changed.append(n)
        else:equal.append(n)
assert not missing,missing[:8]
assert set(changed)==changes,changed
s=(root/'lib/voxel_atmos/CinematicAtmos.lua').read_text()
checks={
 'Cs continuous veil density in physical 3D scalar field':'s347ContinuousCirrostratusTrial>0.5' in s and 'plan=support*clamp(veilOpacity' in s,
 'Cc non-lattice path bypasses 2x2 ellipse grid':'s348NonlatticeCirrocumulusTrial>0.5' in s and s.index('s348NonlatticeCirrocumulusTrial>0.5')<s.index('      if (high>0.5) {'),
 'Ns depth depends on physical source separation':'s349PhysicalNimbostratusDepthTrial>0.5 &&' in s and 's341StormFamilySourceSeparationTrial>0.5' in s,
 'Flags default off':all(f'CinematicAtmos._S{n}{name} = false' in s for n,name in [('347','ContinuousCirrostratusTrial'),('348','NonlatticeCirrocumulusTrial'),('349','PhysicalNimbostratusDepthTrial')]),
 'GPU uniforms declared':all('uniform float s'+n+name+';' in s for n,name in [('347','ContinuousCirrostratusTrial'),('348','NonlatticeCirrocumulusTrial'),('349','PhysicalNimbostratusDepthTrial')]),
 'Expected cloud source banks and VDB assets unchanged':not any(x.startswith('assets/') for x in changed),
 'No game saves/ROM files':not any(f.suffix.lower() in ('.gb','.gbc','.gba','.sav','.srm') for f in root.rglob('*') if f.is_file()),
}
assert all(checks.values()),checks
receipt={'status':'pass','build':'8.5.7-dev.241/S351','source_baseline':'8.5.7-dev.236/S346','all_existing_files':len(original),'unchanged_existing_files':len(equal),'modified_existing_files':changed,'missing_existing_files':missing,'checks':checks,'build_approval':'PRIVATE/NOT VISUALLY APPROVED'}
path=root/'research/S351_SOURCE_INTEGRITY.json';path.write_text(json.dumps(receipt,indent=2)+'\n')
print(json.dumps(receipt,indent=2))
