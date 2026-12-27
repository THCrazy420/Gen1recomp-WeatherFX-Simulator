#!/usr/bin/env python3
"""Create reproducible ROM-free S340 full ZIP and S336 delta; verify integrity.

Keep all original S336 source assets. Never package test cartridges, saves,
renderer, screen capture fixtures or host AppImage.
"""
from pathlib import Path
import zipfile,hashlib,json,os
ROOT=Path(__file__).resolve().parents[1]
OUT=Path('/mnt/data')
PREV=OUT/'WEATHER_FX_8.5.7-dev.226_S336_PRIVATE_SOURCE_OPTICS_EDITABLE_NO_ROM.zip'
FULL=OUT/'WEATHER_FX_8.5.7-dev.230_S340_SOURCE_ZENITH_PRIVATE_EDITABLE_NO_ROM.zip'
DELTA=OUT/'WEATHER_FX_S340_EXACT_RECOVERY_OVER_S336.zip'
SHA=lambda b:hashlib.sha256(b).hexdigest()
files=sorted(p for p in ROOT.rglob('*') if p.is_file() and '__pycache__' not in p.parts)
assert all(p.suffix.lower() not in ('.gb','.gbc','.gba','.sav','.srm','.rom','.appimage','.exe','.dll','.so') for p in files)
with zipfile.ZipFile(PREV,'r') as old:
 old_files={n:old.getinfo(n) for n in old.namelist() if not n.endswith('/')}
 old_h={n:SHA(old.read(n)) for n in old_files}
files_relative={str(p.relative_to(ROOT)):p for p in files}
assert set(old_files).issubset(files_relative)
changed=[n for n in old_files if SHA(files_relative[n].read_bytes())!=old_h[n]]
new=[n for n in files_relative if n not in old_files]
assert set(changed)=={'manifest.json','CHANGELOG.md','lib/voxel_atmos/CinematicAtmos.lua'},changed
# Deterministic order, timestamps preserved by ZipFile.write where possible.
for filename,selection in [(FULL,list(files_relative)),(DELTA,sorted(changed+new))]:
 with zipfile.ZipFile(filename,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=6,allowZip64=True) as z:
  for n in selection:
   z.write(files_relative[n],n)
 with zipfile.ZipFile(filename,'r') as z:
  assert z.testzip() is None
  assert len(z.namelist())==len(selection)
  assert 'manifest.json' in z.namelist()
 print('PACKAGED',filename.name,filename.stat().st_size,'bytes',len(selection),'files')
receipt={'checkpoint':'S340 / 8.5.7-dev.230','source_basis':'S336 / 8.5.7-dev.226',
 'full_name':FULL.name,'full_size':FULL.stat().st_size,'full_sha256':SHA(FULL.read_bytes()),
 'full_entries':len(files_relative),'source_previous_entries':len(old_files),
 'changed_previous_files':sorted(changed),'new_files':sorted(new),
 'delta_name':DELTA.name,'delta_size':DELTA.stat().st_size,'delta_sha256':SHA(DELTA.read_bytes()),
 'recoverable_from_s336':True,'source_assets_changed':False,'test_cartridges_or_saves_in_build':False,
 'full_visual_AAA_approved':False,'physical_GPU_approved':False}
(OUT/'WEATHER_FX_S340_SHA256_AND_SOURCE_PRESERVATION.json').write_text(json.dumps(receipt,indent=2)+'\n')
print('PASS source recovery and SHA',receipt['full_sha256'])
