#!/usr/bin/env python3
"""S434 source-only regressions; historical version normalization only in disposable scratch scripts.
Use: python research/run_s434_source_qa.py [JSON results destination]. No native claims.
"""
import os,re,sys,subprocess,shutil,tempfile,pathlib,json,time
root=pathlib.Path(__file__).resolve().parent.parent
exe=shutil.which('texlua')
if not exe:raise SystemExit('texlua required')
tests=[p for p in sorted(root.glob('research/test_s4*.lua')) if re.search(r'test_s4(?:1[2-9]|2\d|3[0-4])',p.name)]
results=[]
with tempfile.TemporaryDirectory() as td:
 for f in tests:
  src=f.read_text()
  src=re.sub(r'8\.5\.7-dev\.\d+', '8.5.7-dev.309',src)
  src=re.sub(r'8\.5\.7%-dev%\.\d+', '8.5.7%-dev%.309',src)
  src=re.sub(r'8%\.5%\.7%-dev%\.\d+', '8%.5%.7%-dev%.309',src)
  temp=pathlib.Path(td)/f.name;temp.write_text(src)
  env=dict(os.environ)
  for key in re.findall(r"os\.getenv\(['\"](WFX_[^'\"]+)['\"]\)",src):env[key]=str(root)
  env['WFX_S434_SOURCE']=str(root)
  begin=time.monotonic()
  try:
   r=subprocess.run([exe,'--luaonly',str(temp)],cwd=root,env=env,text=True,capture_output=True,timeout=30)
   passed=r.returncode==0;output=(r.stdout+r.stderr)[-2000:].strip()
  except subprocess.TimeoutExpired:passed=False;output='TIMEOUT'
  results.append({'test':f.name,'passed':passed,'elapsed_s':round(time.monotonic()-begin,3),'output':output})
  print(('PASS' if passed else 'FAIL'),f.name,output[-150:])
if len(sys.argv)>1:pathlib.Path(sys.argv[1]).write_text(json.dumps(results,indent=2)+'\n')
print('S434_SOURCE_QA',sum(v['passed'] for v in results),'/',len(results))
if not all(v['passed'] for v in results):sys.exit(1)
