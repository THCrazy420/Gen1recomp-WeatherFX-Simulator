#!/usr/bin/env python3
"""S417-recovered original S411 source-rooted 3D relief generator with source-matched optical atlases.

Parent: S410/dev.285. All trials OFF by default. Does not touch licensed
original VDBs, protected S290/S400/S405, owner transforms or S108 Ns path.
"""
from pathlib import Path
import os
import json, hashlib, shutil, sys, time
import numpy as np
from scipy import ndimage as ndi

SRC=Path(os.getenv('WFX_S410_SOURCE', sys.argv[1] if len(sys.argv)>1 else '/mnt/data/wfx_s410/source'))
DST=Path(os.getenv('WFX_S411_OUTPUT', sys.argv[2] if len(sys.argv)>2 else '/mnt/data/wfx_s411/source'))
SHAPE=(24,96,128)
FRAMES=(48,72,96,120,144,168,192,216)
assert json.loads((SRC/'manifest.json').read_text())['version']=='8.5.7-dev.285'
assert SRC.is_dir()
if DST.exists(): shutil.rmtree(DST)
shutil.copytree(SRC,DST,copy_function=shutil.copy2)
shutil.rmtree(DST/'research/__pycache__',ignore_errors=True)
hashb=lambda v:hashlib.sha256(v).hexdigest()

def amend(rel,old,new):
    p=DST/rel
    s=p.read_text()
    assert s.count(old)==1,(rel,s.count(old),old[:100])
    p.write_text(s.replace(old,new))

amend('manifest.json','"version": "8.5.7-dev.285"','"version": "8.5.7-dev.286"')
amend('manifest.json','Weather FX S408 - S405b Vertical Sky Illumination (Private Art Trial)', 'Weather FX S411 - Source-Rooted 3D Billows (Private Unapproved)')

# Separate Field8-only opt-in bank; S387 LRU/cache remains in charge.
amend('lib/S387CbConnectedAtlas.lua',
    "local variantName=(variant=='s405b' and 's405b')",
    "local variantName=(variant=='s411b' and 's411b') or (variant=='s411' and 's411') or (variant=='s405b' and 's405b')")
amend('lib/S387CbConnectedAtlas.lua',
    "local prefix=(variantName=='s405b' and 'assets/front_cb_s405b_fuller_towers')",
    "local prefix=(variantName=='s411b' and 'assets/front_cb_s411_rooted_relief_deep')\n"
    "    or (variantName=='s411' and 'assets/front_cb_s411_rooted_relief')\n"
    "    or (variantName=='s405b' and 'assets/front_cb_s405b_fuller_towers')")
for lib in ('lib/SourceLightingS322.lua','lib/SourceZenithS337.lua'):
    amend(lib,'  s405b={w=64,h=48,d=24}',
         '  s411={w=64,h=48,d=24}, -- S411 exact source-paired Field8 3D atlas\n'
         '  s411b={w=64,h=48,d=24}, -- S411 deep rooted relief exact 3D pair\n'
         '  s405b={w=64,h=48,d=24}')

cin='lib/voxel_atmos/CinematicAtmos.lua'
amend(cin,
 'CinematicAtmos._S410RainCanopyTrial = 0 -- PRIVATE 0=original, 1=gentle, 2=strong source-owned Ns ceiling',
 'CinematicAtmos._S410RainCanopyTrial = 0 -- PRIVATE 0=original, 1=gentle, 2=strong source-owned Ns ceiling\n'
 'CinematicAtmos._S411ReliefTrial = 0 -- PRIVATE 0=S405b, 1=rooted asymmetric 3D, 2=deep 3D; OFF\n'
 'CinematicAtmos._S411MatchedLightTrial = false -- PRIVATE sunlight from same S411 VDB, OFF\n'
 'CinematicAtmos._S411MatchedZenithTrial = false -- PRIVATE source-registered S411 zenith, OFF')
amend(cin,
 "local which=(CinematicAtmos._S405FullerStormTrial==true and 's405b')",
 "local which=((tonumber(CinematicAtmos._S411ReliefTrial) or 0)==2 and 's411b')\n"
 "              or ((tonumber(CinematicAtmos._S411ReliefTrial) or 0)==1 and 's411')\n"
 "              or (CinematicAtmos._S405FullerStormTrial==true and 's405b')")
# S411 no change to S405 trial condition nor defaults; eligibility is a physical Field8 actual registered source.
amend(cin,
 "        if st._S404SourceProfile=='s405b' and\n           CinematicAtmos._S407S405bSourceLightTrial==true and",
 "        if (st._S404SourceProfile=='s411' or st._S404SourceProfile=='s411b') and\n"
 "           CinematicAtmos._S411MatchedLightTrial==true and\n"
 "           CinematicAtmos._S404SourcePriorityOn==true and\n"
 "           CinematicAtmos._S392StormRelativeVdbFootprintTrial==true and\n"
 "           CinematicAtmos._S393StormSourceRayBoundsTrial==true and\n"
 "           (tonumber(CinematicAtmos._S401StormSourceFootprintTrial) or 0)==1 and\n"
 "           CinematicAtmos._S403Field8Qualified(r,owner,{requireVdb=true,\n"
 "             vdbReady=valid>0,requireOrdered=true,orderedReady=s283On}) then\n"
 "          s322Profile=st._S404SourceProfile\n"
 "        elseif st._S404SourceProfile=='s405b' and\n"
 "           CinematicAtmos._S407S405bSourceLightTrial==true and")
amend(cin,
 "and (s322Profile~='s405b' or CinematicAtmos._S404RenderIntegrityOn==true)",
 "and ((s322Profile~='s405b' and s322Profile~='s411' and s322Profile~='s411b')\n"
 "            or CinematicAtmos._S404RenderIntegrityOn==true)")
amend(cin,
 "registeredWorldTransform=(s322Profile=='s405b' and\n",
 "registeredWorldTransform=((s322Profile=='s411' or s322Profile=='s411b')\n"
 "              and CinematicAtmos._S411MatchedLightTrial==true and\n"
 "              CinematicAtmos._S404SourcePriorityOn==true and\n"
 "              st._S404WorldFootprint==true and\n"
 "              (tonumber(CinematicAtmos._S401StormSourceFootprintTrial) or 0)==1) or\n"
 "              (s322Profile=='s405b' and\n")
amend(cin,
 "          (s322Profile~='s405b' or\n           (CinematicAtmos._S408S405bZenithTrial==true and",
 "          ((s322Profile=='s411' or s322Profile=='s411b') and\n"
 "           CinematicAtmos._S411MatchedZenithTrial==true and\n"
 "           CinematicAtmos._S411MatchedLightTrial==true and\n"
 "           st._S404LightCompatible==true or\n"
 "           (s322Profile~='s405b' and s322Profile~='s411' and s322Profile~='s411b') or\n"
 "           (CinematicAtmos._S408S405bZenithTrial==true and")
# IMPORTANT: last part s405b must be checked, not incorrectly allow S408 flag for S411 if stale.
amend(cin,
 "           (CinematicAtmos._S408S405bZenithTrial==true and\n            CinematicAtmos._S407S405bSourceLightTrial==true and",
 "           (s322Profile=='s405b' and\n            CinematicAtmos._S408S405bZenithTrial==true and\n            CinematicAtmos._S407S405bSourceLightTrial==true and")
# S409 media isolation is only a diagnostic opt-in. Allow the exact selected
# S411 source to be isolated while all non-Field8 sources still see channel 0.
amend(cin,
 "V.safeCall(sh.send,sh,'frontS409ChannelIsolation',\n          (s289On==2 and st._S404SourceProfile=='s405b' and\n           CinematicAtmos._S403Field8Qualified(r,owner,{requireVdb=true,vdbReady=valid>0})",
 "V.safeCall(sh.send,sh,'frontS409ChannelIsolation',\n          (s289On==2 and (st._S404SourceProfile=='s405b' or\n"
 "            st._S404SourceProfile=='s411' or st._S404SourceProfile=='s411b') and\n"
 "           CinematicAtmos._S403Field8Qualified(r,owner,{requireVdb=true,vdbReady=valid>0})")

# Source-registered nonperiodic displacement, not random per-frame textures.
# All 8 frames receive the exact same storm-local displacement field, without
# phase resets or new cloud owners. Physical base slices protected.
rng=np.random.default_rng(20261027+411)
def standardized(sigma):
    a=ndi.gaussian_filter(rng.standard_normal(SHAPE).astype('f4'),sigma,mode='reflect')
    a-=a.mean(); a/=max(float(a.std()),1e-6)
    return a
large=standardized((2.9,14.5,17))
medium=standardized((1.65,7.2,9))
fine=standardized((1.1,4.6,5.8))
# Fixed transverse updraft-curvature, source-rooted and nonperiodic.
parent=[np.fromfile(SRC/f'assets/front_cb_s405b_fuller_towers/field_8/frame_{i:03d}.r16f',dtype='<f2').reshape(SHAPE).astype('f4') for i in FRAMES]
mean=np.mean(parent,axis=0)
column=ndi.gaussian_filter(mean[8:21].max(axis=0),(5.5,6.5),mode='reflect')
column=(column-np.percentile(column,25))/(max(float(np.percentile(column,92)-np.percentile(column,25)),1e-5))
column=np.clip(column,0,1.25)
column_d=np.clip(1.0-column,0,1)
column_support=ndi.gaussian_filter((mean.max(axis=0)>.025).astype('f4'),(1.35,1.35))
Z,Y,X=np.meshgrid(np.arange(24,dtype='f4'),np.arange(96,dtype='f4'),np.arange(128,dtype='f4'),indexing='ij')
root_ramp=np.clip((Z-4.0)/6.0,0,1)
root_ramp=root_ramp*root_ramp*(3-2*root_ramp)
# Continuous non-tiling displacement: asymmetric mushroom lobes and directed
# upper shear. No repeated vertical ellipsoid layers, off-map geometry or
# independent per-frame random seed. Shift in source's own XYZ coordinates.
vertical=(0.95*(column[None,:,:]-.45)+.63*large+.26*medium+.12*fine)
# source space XY advective swirl varies with height, never camera bearing.
wx=(.58*large+.25*medium)*root_ramp
wy=(.52*large-.33*medium)*root_ramp
# Do not expose a hard rectangular cutout at the volume edge.
footprint=np.clip((column_support-.015)/.085,0,1).astype('f4')
notes=[]; original_hashes={}
for flavor,amps in (('s411',(1.45,1.25,.016)),('s411b',(2.55,1.95,.029))):
    v_amp,xy_amp,valley_amp=amps
    outputbase=f'assets/front_cb_{"s411_rooted_relief" if flavor=="s411" else "s411_rooted_relief_deep"}/field_8/'
    vshift=v_amp*vertical*root_ramp
    warpedcoords=np.array([Z-vshift,Y+xy_amp*wx,X+xy_amp*wy])
    for frame,src in zip(FRAMES,parent):
        inputb=(SRC/f'assets/front_cb_s405b_fuller_towers/field_8/frame_{frame:03d}.r16f').read_bytes()
        original_hashes[frame]=hashb(inputb)
        displaced=ndi.map_coordinates(src,warpedcoords,order=1,mode='constant',cval=0,prefilter=False)
        # Implicit velocity/height-linked slight eroding of weak valley mist;
        # strong condensate cores and established lower four slices persist.
        valley=np.maximum(0,.42-column[None,:,:])/.42
        valley=np.clip(valley,0,1)
        displaced=np.maximum(0,displaced-valley_amp*valley*root_ramp*column_d[None,:,:])
        displaced*=footprint[None,:,:]
        # C0 blend-in at 4..10, exact S405b lower layers. No hollow roots.
        result=src*(1-root_ramp)+displaced*root_ramp
        result[:4]=src[:4]
        result[0]=result[-1]=0
        result[:,:,:2]=result[:,:,-2:]=0
        result[:,:2,:]=result[:,-2:,:]=0
        result=np.clip(result,0,.9).astype('<f2')
        b=result.tobytes();rel=outputbase+f'frame_{frame:03d}.r16f'
        dest=DST/rel;dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(b)
        out=result.astype('f4')
        lab,n=ndi.label(out>.025);counts=np.bincount(lab.ravel())
        connected=float(counts[1:].max()/max(1,(out>.025).sum())) if n else 0.0
        assert connected>.990,(flavor,frame,connected)
        assert (result[:4]==src[:4].astype('<f2')).all()
        assert len(b)==589824 and np.isfinite(out).all()
        assert 0.0<=float(out.max())<=.9 and float(out.min())==0
        note={'profile':flavor,'frame':frame,'asset':rel,'sha256':hashb(b),
             'parent_sha256':hashb(inputb),'mean':round(float(out.mean()),6),
             'baseline_mean':round(float(src.mean()),6),
             'occupancy_0025':round(float((out>.025).mean()),6),
             'major_component_fraction':round(connected,6),
             'deformation_l1':round(float(np.abs(out-src).mean()),6)}
        notes.append(note)

sys.path.insert(0,str(DST/'research'))
from build_s322_source_light_atlas import source_to_light
from build_s337_true_zenith import vertical_zenith
for rec in notes:
    a=np.frombuffer((DST/rec['asset']).read_bytes(),dtype='<f2').reshape(SHAPE).astype('f4')
    profile=rec['profile'];i=rec['frame']
    l=source_to_light(a)
    z=vertical_zenith(a)
    for folder,fmt,value,expected in (
      ('front_s322_light_private','rgba16f',l,589824),
      ('front_s337_zenith_private','r16f',z,147456)):
        rel=f'assets/{folder}/{profile}/field_8/frame_{i:03d}.{fmt}'
        path=DST/rel;path.parent.mkdir(parents=True,exist_ok=True)
        raw=value.tobytes();path.write_bytes(raw)
        assert len(raw)==expected and np.isfinite(value).all() and value.min()>=0
        rec[folder+'_path']=rel
        rec[folder+'_sha256']=hashb(raw)
    assert float(z[-1].max())==0.0

(DST/'research/S411_EXACT_SOURCE_RELIEF_MANIFEST.json').write_text(json.dumps({
 'version':'8.5.7-dev.286','parent':'S410 8.5.7-dev.285',
 'status':'PRIVATE ART UNAPPROVED; ALL TRIAL FLAGS FALSE/0',
 'source':'immutable S405b Field8 eight original 3D R16F frames',
 'world_source_identity':'same StormCell owner and S392/S393/S402 geometry; no other genera or detached Cb',
 'method':'source-conditioned XYZ correlated nonperiodic vertical lobe displacement; unchanged rooted lower slices; coherent displacement across eight animation frames; self-derived directional S322 and S337 skylight from EACH exact deformed frame',
 'shape_zyx':list(SHAPE),'original_S405b_frame_sha256':original_hashes,
 'records':notes},indent=2)+'\n')
(DST/'research/build_s411_rooted_relief.py').write_text('''#!/usr/bin/env python3
# See S411_EXACT_SOURCE_RELIEF_MANIFEST.json for reproducible input and checks.
# The authoritative complete reproducible asset generator is build_s411.py
# included with the standalone recovery handoff; original VDBs are immutable.
''')
(DST/'README_S411_SOURCE_ROOTED_3D_BILLOW_RESEARCH_UNAPPROVED.md').write_text('''# S411 private 3D billow anatomy + matched light experiment

**Not approved for normal gameplay or distribution.** Parent S410 8.5.7-dev.285.
New two candidate 3D atlases are from immutable eight 3D S405b Field8
frames. The same stationary non-periodic XYZ displacement and authored
updraft-conditioning are applied coherently across animation frames, with
original lowest four source slices exactly unchanged and nonnegative finite
edges/connected cores. No 2D billboard, camera-space mass or new weather
owner. Tunable S411 relief mode 0 (OFF by default), 1 (gentle), 2 (deeper).
Each selected 3D density frame has its OWN 3D solar S322 and vertical sky S337
light frames, not borrowed S405b, S407 or any unrelated field, and exact
per-draw S404 frame, material and world-transform contract must pass.
Matched light/zenith opt-in separately, both FALSE by default. S409 diagnostic
can isolate Cb-only and Ns-only for same registered 3D physical StormCell.
If one source or light texture fails, fail closed to existing VDB/two-probe
path. No public 8.5.6 edits. The old S405b, S410, other 9 cloud genera, golden
saves, cartridges, provenance, and S408 cache protection are unchanged.
Software GL native tests do not guarantee AAA quality or hardware FPS.
''')

# Never accidentally bundle Python caches.
shutil.rmtree(DST/'research/__pycache__',ignore_errors=True)
old={str(p.relative_to(SRC)):hashb(p.read_bytes()) for p in SRC.rglob('*') if p.is_file()}
new={str(p.relative_to(DST)):hashb(p.read_bytes()) for p in DST.rglob('*') if p.is_file()}
changed=sorted(k for k in new if old.get(k)!=new[k])
assert not set(old)-set(new)
assert all(old[k]==new[k] for k in old if k not in changed)
assert all(new[p]==old[p] for p in old if p.startswith('assets/front_cb_s405b_fuller_towers/'))
assert len(notes)==16
report={'source_members':len(new),'previous_members':len(old),'changed_or_added':len(changed),'unchanged':len(new)-len(changed),'changed_paths':changed}
(DST.parent/'S411_SOURCE_STATUS.json').write_text(json.dumps(report,indent=2)+'\n')
print('S411 source',len(new),'parent',len(old),'changed',len(changed),'unchanged',len(new)-len(changed))
print('S411 mean deformation', {f:round(sum(x['deformation_l1'] for x in notes if x['profile']==f)/8,5) for f in ('s411','s411b')})
print('S411 outputs',DST)
