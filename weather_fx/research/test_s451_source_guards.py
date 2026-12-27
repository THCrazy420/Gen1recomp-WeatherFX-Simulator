#!/usr/bin/env python3
"""S451 read-only source safety / rollback / shader-path contract; not native QA.
Usage: python test_s451_source_guards.py S450R2_FULL.zip S451_FULL.zip
"""
from pathlib import Path
import sys,zipfile,hashlib,json,re
oldpath,newpath=map(Path,sys.argv[1:]); sha=lambda b:hashlib.sha256(b).hexdigest()
parent_expected='4f0d29d61a5310eff8a36b607d4b50774b4c64101457e7858f1421cbd00238fa'
assert sha(oldpath.read_bytes())==parent_expected
with zipfile.ZipFile(oldpath) as old,zipfile.ZipFile(newpath) as new:
    assert old.testzip() is None and new.testzip() is None
    a,b=set(old.namelist()),set(new.namelist())
    assert len(a)==1537 and len(b)==1541,(len(a),len(b))
    added=b-a
    assert added=={
      'README_S451_CIRRUS_OWNERSHIP_FIBER_PRIVATE_SOURCE_ONLY.md',
      'research/native_s451_cirrus_owner_and_fiber_ab.lua',
      'research/test_s451_source_guards.py',
      'research/test_s451_morphology_numerics.py'}
    assert a<=b
    changed=sorted(n for n in a if sha(old.read(n))!=sha(new.read(n)))
    assert changed==['lib/voxel_atmos/CinematicAtmos.lua','manifest.json'],changed
    before=old.read('lib/voxel_atmos/CinematicAtmos.lua').decode()
    after=new.read('lib/voxel_atmos/CinematicAtmos.lua').decode()
    assert "CinematicAtmos._S450CirrusSourceFilamentTrial = false" in after
    assert "CinematicAtmos._S446LowMaterialCardFallbackTrial = false" in after
    assert after.count('uniform float s451CirrusSourceMode;')==1
    assert after.count('CinematicAtmos._S451CirrusSourceMode = 0')==1
    assert after.count("'s451CirrusSourceMode'")==1
    assert 'sourceDensity=0.0; // strict diagnostic' in after
    assert 'vec2 iceUV=vec2(alongAcross.x*.61+bend,' in after
    assert 'float bridge=.045*wetCarrier*fiber*core*span;' in after
    assert 's415AmbientGeneratedValid<0.5' in after
    assert 'if (wispy>0.5 && frontVolume<0.5' in after
    assert 's451CirrusSourceMode' not in before
    # All new shader source is nested inside original (mode 8) volumetric branch,
    # and must be before the original branch's return, not in a new draw pass.
    a0=after.index('      float sourceDensity=diff*core*span*substructure')
    b0=after.index('      // S365: connected 3D Sc/Ac morphology.',a0)
    interior=after[a0:b0]
    assert interior.count('#ifdef WX_S16_SOURCE_VOLUME')==1
    assert interior.count('#endif')==1
    assert interior.count('if (wispy>0.5 && frontVolume<0.5')==1
    # Strict lexical regression: removing the S451 4 inserted fragments recovers
    # S450R2 byte-for-byte; no cloud owner/weather/front/sky code was modified.
    import difflib
    lines_before=before.splitlines(keepends=True);lines_after=after.splitlines(keepends=True)
    hunks=[(i1,i2,j1,j2) for tag,i1,i2,j1,j2 in difflib.SequenceMatcher(None,lines_before,lines_after,autojunk=False).get_opcodes() if tag!='equal']
    assert len(hunks)==4,hunks
    assert all(i1==i2 for i1,i2,_,_ in hunks),hunks
    for i1,i2,j1,j2 in hunks:
        assert lines_after[j1:j2][0].lstrip().startswith( ('// S451','CinematicAtmos._S451','if st.nativeCatalog','#ifdef') ) if i1!=0 else True
    new_driver=new.read('research/native_s451_cirrus_owner_and_fiber_ab.lua').decode()
    for label in ['BASELINE_PROCEDURAL','CI_SOURCE_ABLATED','RESTORED_AFTER_ABLATION','INTERNAL_FIBER','RESTORED_AFTER_FIBER']:
        assert new_driver.count("frame('"+label+"'")==1
    assert "Cin._S451CirrusSourceMode=0" in new_driver
    assert "Cin._S415AmbientGeneratedVdbTrial=false" in new_driver
    assert 'S451' in new.read('manifest.json').decode()
    print(json.dumps({'status':'SOURCE_SAFE_PASS','parent_sha256':parent_expected,
      'existing_source_unchanged_members':len(a)-2,'source_additions':len(added),
      'changed_existing':changed,'s451_added_hunks':len(hunks),
      'default_off':True,'native_game_visual_qa':'NOT_RUN'},indent=2))
