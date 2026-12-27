from pathlib import Path
import shutil,subprocess,json
r=Path('/mnt/data/weatherfx_work');src=r/'s294_private/weather_fx';dst=r/'s295_private/weather_fx'
assert src.exists() and not dst.exists()
dst.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['cp','-a','--reflink=auto',str(src),str(dst)],check=True)
p=dst/'lib/voxel_atmos/CinematicAtmos.lua';s=p.read_text()
def one(a,b):
 global s
 if s.count(a)!=1:raise ValueError(f'needle found {s.count(a)}: {a[:120]}')
 s=s.replace(a,b,1)
one('''  uniform float frontS293CloudOpticsV2Trial; // S293: ONE physical 3D wet-root+VDB transport, PRIVATE''', '''  uniform float frontS293CloudOpticsV2Trial; // S293: ONE physical 3D wet-root+VDB transport, PRIVATE
  uniform float frontS295AttachedWetRootMode; // 1=source only, 2=source-column anchored wet-root; QA only''')
one('''  void wxS108OrderedTransport(vec3 ray,float enter,float exitT,
''','''  // S295 material support: the *authored original* VDB owns each wet-root
  // horizontal column. Three distinct source altitudes preserve actual tower
  // morphology, storm yaw/shear and historical A/B animation. A rain shield
  // cannot freely span empty xz merely because a 2D bank exists there.
  // This is intentionally expensive and PRIVATE pending visibility/perf proof.
  float wxS295NativeColumnSupport(vec3 wp) {
    float coreY=frontS88Vertical.x;
    float coreH=max(64.0,frontS88Vertical.y-frontS88Vertical.x);
    float r0=wxS122NativeRho(vec3(wp.x,coreY+0.14*coreH,wp.z));
    float r1=wxS122NativeRho(vec3(wp.x,coreY+0.36*coreH,wp.z));
    float r2=wxS122NativeRho(vec3(wp.x,coreY+0.62*coreH,wp.z));
    return smoothstep(0.012,0.11,max(r0,max(r1,r2)));
  }
  void wxS108OrderedTransport(vec3 ray,float enter,float exitT,
''')
one('''      if (nsHi>nsLo+0.0001 && frontS293CloudOpticsV2Trial<0.5) {''','''      if (nsHi>nsLo+0.0001 && frontS293CloudOpticsV2Trial<0.5 && frontS295AttachedWetRootMode<0.5) {''')
one('''      // S292: the old wide procedural rain shield and the new authored Cb''','''      // S295 source-column AB: distinguish pure authored Cb radiance from
      // a wet-root that is physically ATTACHED below/downwind of actual Cb
      // occupied voxel columns. No new sky cards or global opacity factor.
      if (frontS295AttachedWetRootMode>0.5) {
        nsTau=0.0;nsRho=0.0;
        if (frontS295AttachedWetRootMode>1.5 && nsHi>nsLo+0.0001) {
          vec3 wetP=cameraPos+ray*(0.5*(nsLo+nsHi));
          float nativeColumn=wxS295NativeColumnSupport(wetP);
          float nativeLocal=wxS122NativeRho(wetP);
          nsRho=wxS150CloudLiquid(wetP)*nativeColumn*
            (1.0-smoothstep(0.055,0.22,nativeLocal));
          nsTau=min(10.0,nsRho*(nsHi-nsLo)/meanFreePath*
                        frontS106ExtinctionGain*0.70);
          nsSampleY=clamp((wetP.y-frontLowBase)/lowSpan,0.0,1.0);
        }
      }
      // S292: the old wide procedural rain shield and the new authored Cb''')
one('''      if (frontS293CloudOpticsV2Trial>0.5 && nsTau>0.0001) {''','''      if ((frontS293CloudOpticsV2Trial>0.5 || frontS295AttachedWetRootMode>1.5) && nsTau>0.0001) {''')
one('''        float sWet=wxS150CloudLiquid(sunP)*
          (1.0-smoothstep(0.055,0.22,sNative));''','''        float sWet=wxS150CloudLiquid(sunP)*
          (1.0-smoothstep(0.055,0.22,sNative));
        if (frontS295AttachedWetRootMode>1.5)
          sWet*=wxS295NativeColumnSupport(sunP);''')
one('''CinematicAtmos._S294NativeRidgeMaterialTrial = false -- PRIVATE: original VDB topology fidelity, S290 optional replacement''','''CinematicAtmos._S294NativeRidgeMaterialTrial = false -- PRIVATE: original VDB topology fidelity, S290 optional replacement
CinematicAtmos._S295SourceAttachedWetRootMode = 0 -- 0=OFF, 1=source-only, 2=source-column wet-root; PRIVATE''')
one('''        V.safeCall(sh.send,sh,'frontS293CloudOpticsV2Trial',
          (s290On and CinematicAtmos._S293CloudOpticsV2Trial==true) and 1 or 0)
        V.safeCall(sh.send,sh,'frontS105Mode',s105Mode)''','''        V.safeCall(sh.send,sh,'frontS293CloudOpticsV2Trial',
          (s290On and CinematicAtmos._S293CloudOpticsV2Trial==true) and 1 or 0)
        V.safeCall(sh.send,sh,'frontS295AttachedWetRootMode',
          (s290On and CinematicAtmos._S294NativeRidgeMaterialTrial==true)
            and max(0,min(2,tonumber(CinematicAtmos._S295SourceAttachedWetRootMode) or 0)) or 0)
        V.safeCall(sh.send,sh,'frontS105Mode',s105Mode)''')
# Source-only must suppress core Ns even when S292 is on. Already S295 follows it.
p.write_text(s)
m=dst/'manifest.json';j=json.loads(m.read_text());j['version']='8.5.7-dev.185';j['name']='Weather FX S295 — physically source-column attached 3D condensate PRIVATE';j['description']='OFF-default source-only and original-VDB-column rooted wet cloud AB, 3D original material maintained. No public or approved artwork change.';m.write_text(json.dumps(j,indent=2)+'\n')
(dst/'docs/S295_VDB_COLUMN_MATERIAL_OWNER_RESEARCH.md').write_text('''# S295 / 8.5.7-dev.185 — authored VDB columns actually own wet-root 3D material

**Research question:** Previous S293's source and wet-root same ray used genuine
3D positions, but the broad procedural wet root remained a sheet-like bank
not sufficiently related to irregular high-altitude VDB tower positions.
This is an original-asset-conditioned *material position* experiment, not
an opacity or lighting sweep. Mode1 renders the true VDB alone in the same
production Beer–Lambert path for causal baseline. Mode2 samples ORIGINAL 3D
source at three physically distinct heights in each parent's native StormCell
coordinates and allows same-owner rooted wet cloud only where actual source
column supports it. The same physical field and source owner supply the
sunlight probe. Mode0 OFF matches S294 exactly.

`CinematicAtmos._S295SourceAttachedWetRootMode=0` by default. The shader
uniform is forced to zero for any scene lacking the exact source-conditioned
Field2/6/8 StormCell owner and loaded S294 3D material. No user menu, no
save setting, no camera-local volume, no new source textures, no change to
precipitation particle ownership, weather transitions, or other cloud genera.

This conditional creates up to 3 extra source reads per wet-root view/light
sample and is NOT APPROVED for hardware performance. A narrower/empty cloud,
hard corners, loss of ground precipitation connection, floating/unlit top or
stutters are explicit rejection conditions. Original S282/8.5.6 rollback and
all ten source families remain protected. Show original native Yellow/Crystal
before/after screenshot buffers to establish an *art* judgment.
''')
(dst/'research/build_s295_source_wet_root.py').write_text(Path(__file__).read_text())
print('S295 source ready:',sum(x.is_file() for x in dst.rglob('*')))
