from pathlib import Path
import shutil, subprocess, json, hashlib, numpy as np, statistics
root=Path('/mnt/data/weatherfx_work')
src=root/'s295_private/weather_fx'; dst=root/'s296_private/weather_fx'
assert src.exists() and not dst.exists()
dst.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(src),str(dst)],check=True)
frame_map={2:[168,190],6:[210,240],8:[192,216]}
report={'experiment':'S296 physically dimensioned original VDB density/optical path calibration','interpretation':'The source voxel density is arbitrary authoring units, not measured liquid-water content. Fixed tau=2.8 at 80th-percentile positive column means a bounded *rendering reference*, not a meteorological measurement or AAA artwork approval.','target_mature_p80_tau':2.8,'footprint_multiplier':2.8,'native_3d_dimensions':[128,96,24],'original_r16f_immutable':True,'per_field':{}}
cal={}
for f,frames in frame_map.items():
    cols=[];detail=[]
    for t in frames:
        p=src/f'assets/front_cb_s294_private/field_{f}/frame_{t:03d}.r16f'
        a=np.fromfile(p,'<f2').astype('f4').reshape((24,96,128))
        axis_values={}
        for axis,name in [(1,'z-ray'),(2,'x-ray')]:
            s=a.sum(axis=axis)
            v=s[s>0.10]
            p80=float(np.percentile(v,80))
            cols.append(p80);axis_values[name]=p80
        detail.append({'frame':t,'sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'density_column_p80':axis_values})
    raw=statistics.median(cols)
    # Native S291 reprojects 128x96 voxel horizontal pitch as footprint*radius/max(X,Z)
    # Mean free path is estimated as 0.88*radius; default source material gain is 4.
    original_tau=raw*(2.8/(128*.88))*4.0
    coefficient=2.8/original_tau
    assert 1<coefficient<8,(f,coefficient)
    cal[f]=coefficient
    report['per_field'][str(f)]={'reference_column_sum':raw,'legacy_expected_tau_before_live_convective_factor':original_tau,'calibrated_extinction_coefficient':coefficient,'frames':detail}
print('Calibrated coefficients',cal)

p=dst/'lib/voxel_atmos/CinematicAtmos.lua';s=p.read_text()
def one(a,b):
 global s
 count=s.count(a)
 if count!=1:raise RuntimeError(f'needle {count}: {a[:80]!r}')
 s=s.replace(a,b,1)
one('''  uniform float frontS295AttachedWetRootMode; // 1=source only, 2=source-column anchored wet-root; QA only''','''  uniform float frontS295AttachedWetRootMode; // 1=source only, 2=source-column anchored wet-root; QA only
  uniform float frontS296NativeExtinctionCalibration; // authored VDB path calibration, default 1''')
one('''          float coreUnclampedTau=materialRho*segDt/meanFreePath*frontS106ExtinctionGain;''','''          // S296: native VDB scalar is arbitrary normalized authoring density,
          // not an extinction coefficient in SI units. Calibrate using
          // field-specific 3D column integrals, identical world-path spacing,
          // and ONE fixed optical-depth reference. Not a post-alpha gain.
          float coreUnclampedTau=materialRho*segDt/meanFreePath*
            frontS106ExtinctionGain*frontS296NativeExtinctionCalibration;''')
one('''        float wetLight=exp(-min(8.0,(sNative+0.70*sWet)*''','''        float wetLight=exp(-min(8.0,(sNative*frontS296NativeExtinctionCalibration+0.70*sWet)*''')
one('''          sunOpticalTau=min(5.0,(0.72*s1+0.78*s2)*frontS106ExtinctionGain);''','''          // S296: the SAME calibrated source density controls view-ray
          // extinction and source-only sun attenuation. Wet Ns not modified.
          sunOpticalTau=min(5.0,(0.72*s1+0.78*s2)*frontS106ExtinctionGain*
            frontS296NativeExtinctionCalibration);''')
one('''CinematicAtmos._S295SourceAttachedWetRootMode = 0 -- 0=OFF, 1=source-only, 2=source-column wet-root; PRIVATE''','''CinematicAtmos._S295SourceAttachedWetRootMode = 0 -- 0=OFF, 1=source-only, 2=source-column wet-root; PRIVATE
CinematicAtmos._S296NativeExtinctionCalibrationTrial = false -- optical authoring-to-view coefficient; PRIVATE, OFF''')
one('''        V.safeCall(sh.send,sh,'frontS295AttachedWetRootMode',
          (s290On and CinematicAtmos._S294NativeRidgeMaterialTrial==true)
            and max(0,min(2,tonumber(CinematicAtmos._S295SourceAttachedWetRootMode) or 0)) or 0)
        V.safeCall(sh.send,sh,'frontS105Mode',s105Mode)''','''        local s296FieldGain=1
        if s290On and CinematicAtmos._S294NativeRidgeMaterialTrial==true
           and (tonumber(CinematicAtmos._S295SourceAttachedWetRootMode) or 0)>0
           and CinematicAtmos._S296NativeExtinctionCalibrationTrial==true
           and owner and owner.field then
          -- Avoid allocating per-frame table during the renderer hot path.
          if owner.field==2 then s296FieldGain=%.9f
          elseif owner.field==6 then s296FieldGain=%.9f
          elseif owner.field==8 then s296FieldGain=%.9f end
        end
        if s296FieldGain>1 and st._s296LastLoggedOwner~=owner.field then
          st._s296LastLoggedOwner=owner.field
          print(('[WX-S296-OPTICAL] field=%%d authored VDB scale=%%.5f referenceTau=2.8'):format(owner.field,s296FieldGain))
        end
        V.safeCall(sh.send,sh,'frontS296NativeExtinctionCalibration',s296FieldGain)
        V.safeCall(sh.send,sh,'frontS295AttachedWetRootMode',
          (s290On and CinematicAtmos._S294NativeRidgeMaterialTrial==true)
            and max(0,min(2,tonumber(CinematicAtmos._S295SourceAttachedWetRootMode) or 0)) or 0)
        V.safeCall(sh.send,sh,'frontS105Mode',s105Mode)'''%(cal[2],cal[6],cal[8]))
p.write_text(s)
m=dst/'manifest.json';j=json.loads(m.read_text());j['version']='8.5.7-dev.186';j['name']='Weather FX S296 — source-calibrated 3D optical depth PRIVATE';j['description']='OFF-default original VDB field column integral calibrated Beer–Lambert medium. Same source view/sun density, no shader texture additions, source and public 8.5.6 protected. Experimental, not visually approved.';m.write_text(json.dumps(j,indent=2)+'\n')
(dst/'research/S296_REFERENCE_OPTICAL_PATH_CALIBRATION.json').write_text(json.dumps(report,indent=2)+'\n')
(dst/'research/build_s296_calibrated_extinction.py').write_text(Path(__file__).read_text())
(dst/'docs/S296_REFERENCE_OPTICAL_PATH_CALIBRATION.md').write_text('''# S296 — SOURCE 3D PHYSICAL-PATH NORMALIZATION (PRIVATE)

S294 demonstrated 3D source tower connectivity from original VDB-derived
voxel coordinates. S295 isolated the source alone and proved its normally lit
extinction still too weak. The original VDB scalar is author-normalized, not
liquid water concentration in a physical unit. Beer–Lambert requires converting
that scalar to optical thickness over physical distance; previously one
shared Cb/shield coefficient was applied without source normalization.

S296 derives one field-specific immutable native extinction coefficient from
P80 of 3D occupied positive source column integrals in mature frame pairs,
normalized for the S291 physical voxel pitch and renderer mean-free-path. It
uses explicit tau=2.8 reference target, an ART/TRANSPORT calibration not a
claim of meteorological measured liquid water. View-ray tau AND sun ray
attenuation use the SAME coefficient; wet-root and other genres unchanged.
No extra 3D texture fetches, GPU texture bytes, cloud cards, post-contrast or
post-alpha adjustments. Gated to actual world StormCell owner field2/6/8,
loaded S294 reconstructed field, S295 mode 1/2, private flag ON. Default OFF;
all other art and protected rollbacks unchanged.

Acceptance veto: black solid blobs, cutouts, tower silhouette wall, excessive
shadow contrast, bad view/light match, profile hitch, missing clouds on yaw,
loss of 15-degree margin, sky regression. Original Yellow/Crystal native A/B
required; no automatic public release. See measured numeric table in
research/S296_REFERENCE_OPTICAL_PATH_CALIBRATION.json. If poor art, retain
S296 as measured calibration evidence only, not an accepted cloud renderer.
''')
print('S296 filecount',sum(x.is_file() for x in dst.rglob('*')))
