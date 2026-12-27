#!/usr/bin/env python3
"""Reproduce S433 source-only QA without mutating historical test files.
Usage: python research/run_s433_source_qa.py [receipt-file.json]
Requires texlua on PATH. No emulator/native-graphics claims.
The original S430 SmoothSky source is held in an explicitly labeled original
S428 reference, because historical S430 source contracts compare with S428.
"""
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import time
import json

root=pathlib.Path(__file__).resolve().parent.parent
exe=shutil.which('texlua')
if not exe: sys.exit('texlua executable not found; no source QA run')
tests=sorted(root.glob('research/test_s4*.lua'))
tests=[p for p in tests if re.search(r'test_s4(?:1[2-9]|2\d|3[0-3])',p.name)]
rows=[]
with tempfile.TemporaryDirectory() as tmp:
 for f in tests:
  src=f.read_text()
  # Only disposable historical version assertions are rewritten; no shipped
  # source or regression scripts are modified.
  src=re.sub(r'8\.5\.7-dev\.\d+', '8.5.7-dev.308',src)
  src=re.sub(r'8\.5\.7%-dev%\.\d+', '8.5.7%-dev%.308',src)
  dst=pathlib.Path(tmp)/f.name
  dst.write_text(src)
  env=dict(os.environ)
  for key in re.findall(r"os\.getenv\(['\"](WFX_[^'\"]+)['\"]\)",src):
   env[key]=str(root)
  env['WFX_S433_SOURCE']=str(root)
  begin=time.monotonic()
  try:
   proc=subprocess.run([exe,'--luaonly',str(dst)],capture_output=True,text=True,cwd=root,env=env,timeout=20)
   ok=proc.returncode==0
   output=(proc.stdout+proc.stderr)[-2500:].strip()
  except subprocess.TimeoutExpired:
   ok=False
   output='TIMEOUT'
  rows.append({'test':f.name,'pass':ok,'elapsed_seconds':round(time.monotonic()-begin,3),'output':output})
  print(('PASS' if ok else 'FAIL'),f.name)
if len(sys.argv)>1:
 pathlib.Path(sys.argv[1]).write_text(json.dumps(rows,indent=2)+'\n')
print('S433_SOURCE_SUITE',sum(x['pass'] for x in rows),'/',len(rows))
if not all(x['pass'] for x in rows):sys.exit(1)
