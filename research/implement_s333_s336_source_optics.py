#!/usr/bin/env python3
"""Four private, reversible Weather FX cloud-quality engineering passes.

S333: correct storm-world to VDB-light azimuth handedness (texZ = 0.5 - r.y).
S334: limited source-normal illumination from 2 same-world VDB probes.
S335: optical depth measured in physical voxel metres / mean free path.
S336: atomically validate matched A/B sunlight textures for renderer fallback.
This edits only the copied S332 source; approved/public source is never touched.
"""
from pathlib import Path
import json
ROOT=Path(__file__).resolve().parents[1]
P=ROOT/'lib/voxel_atmos/CinematicAtmos.lua'
s=P.read_text()
reps=[]
def repl(old,new,tag):
 global s
 c=s.count(old)
 assert c==1,(tag,'found',c)
 s=s.replace(old,new)
 reps.append(tag)

repl('  uniform float frontS332ExactSunsetRay;\n', '''  uniform float frontS332ExactSunsetRay;
  uniform float frontS333SunAzimuthRegistration;
  uniform float frontS334SourceBoundaryRelief;
  uniform float frontS335MetricSolarDepth;
''','uniforms')
repl('''    local=vec2(cos(a)*local.x-sin(a)*local.y,sin(a)*local.x+cos(a)*local.y);
    // R=(+x,+z), G=(-x,+z), B=(+x,-z), A=(-x,-z).
    float posX=smoothstep(-0.13,0.13,local.x);
    float posZ=smoothstep(-0.13,0.13,local.y);
''','''    local=vec2(cos(a)*local.x-sin(a)*local.y,sin(a)*local.x+cos(a)*local.y);
    // S333: source texture Z is 0.5-r.y/(2*length) in the SAME
    // wxS288RegisteredUVW transform used by density. The four precomputed
    // sunlight cones are expressed in increasing atlas X and Z; failing
    // to invert the WORLD forward component reverses shadow orientation.
    // Preserve S332 exactly unless this test is explicitly opted into.
    float sourceZ=(frontS333SunAzimuthRegistration>0.5) ? -local.y : local.y;
    // R=(+atlasX,+atlasZ), G=(-atlasX,+atlasZ),
    // B=(+atlasX,-atlasZ), A=(-atlasX,-atlasZ).
    float posX=smoothstep(-0.13,0.13,local.x);
    float posZ=smoothstep(-0.13,0.13,sourceZ);
''','registered-azimuth')
repl('''            sunOpticalTau=min(9.0,0.47*sourceLight.x*
              frontS106ExtinctionGain*frontS296NativeExtinctionCalibration);
''','''            // S335: S322's 0.47 was an arbitrary source-voxel optical
            // coefficient. Under the private metric gate, each baked slice
            // contributes its ACTUAL height in world units, normalized by
            // this cloud's world-space mean free path. For 32-layer basal
            // banks the ORIGINAL 24 slices still occupy the ORIGINAL height.
            float solarVoxelOptical=0.47;
            if (frontS335MetricSolarDepth>0.5) {
              float nativeSlabCount=frontS310BasalExtension>0.5 ? 24.0 :
                max(1.0,frontNativeDimensions.y);
              float voxelWorld=height/nativeSlabCount;
              solarVoxelOptical=clamp(voxelWorld/max(1.0,meanFreePath),0.025,1.25);
            }
            sunOpticalTau=min(9.0,solarVoxelOptical*sourceLight.x*
              frontS106ExtinctionGain*frontS296NativeExtinctionCalibration);
''','metric-beer')
repl('''        // S173 source-dependent limited multi-scattering (Nubis/UE principle)
''','''        // S334: source-owned local optical normal, estimated with ONLY two
        // symmetric probes through the exact same actual world-space VDB.
        // A thin billow facing the sun has denser material BEHIND than AHEAD;
        // rear facets receive less direct response. This is deliberately a
        // small, bounded colour-only term. It never changes alpha, volume,
        // VDB positions, rain ownership, phase clock, or ray count.
        // No extra VDB reads on the default/off or unlit/night branches.
        if (frontS334SourceBoundaryRelief>0.5 && frontS322LightValid>0.5 &&
            s283GeneralNativeVdbTrial>0.5 && directStrength>0.05 &&
            sunDir.y>0.025 && frontS173CoreScatterTrial<0.5) {
          float sampleRadius=clamp(meanFreePath*0.16,10.0,65.0);
          float facingDensity=wxS122NativeRho(coreP+sunDir*sampleRadius);
          float behindDensity=wxS122NativeRho(coreP-sunDir*sampleRadius);
          float directionalSlope=clamp((behindDensity-facingDensity)/
            max(0.12,behindDensity+facingDensity),-1.0,1.0);
          float shallowShell=1.0-smoothstep(0.19,0.60,coreRho);
          float sunlightAvailable=clamp(directStrength*sunTrans,0.0,1.0);
          coreColor*=clamp(1.0+0.24*directionalSlope*shallowShell*
            sunlightAvailable,0.81,1.23);
        }
        // S173 source-dependent limited multi-scattering (Nubis/UE principle)
''','source-optical-slope')
repl('''CinematicAtmos._S332ExactSunsetRayTrial = false -- S332 source-matched slant sunlight taps, sunset ONLY OFF
''','''CinematicAtmos._S332ExactSunsetRayTrial = false -- S332 source-matched slant sunlight taps, sunset ONLY OFF
CinematicAtmos._S333SunAzimuthRegistrationTrial = false -- correct world-to-light atlas Z handedness, PRIVATE OFF
CinematicAtmos._S334SourceBoundaryReliefTrial = false -- 2 VDB same-world shape-normal taps, PRIVATE OFF
CinematicAtmos._S335MetricSolarDepthTrial = false -- world-voxel / mean-free-path Beer opacity, PRIVATE OFF
CinematicAtmos._S336TransactionalLightPairTrial = false -- paired source-sunlight fallback, PRIVATE OFF
''','private-flags')
repl('''            s322A=st._s322SourceLight.get(owner.field,lightFA,s322Profile)
            s322B=st._s322SourceLight.get(owner.field,lightFB,s322Profile)
''','''            if CinematicAtmos._S336TransactionalLightPairTrial==true then
              s322A,s322B=st._s322SourceLight.getPair(owner.field,lightFA,lightFB,s322Profile)
            else
              s322A=st._s322SourceLight.get(owner.field,lightFA,s322Profile)
              s322B=st._s322SourceLight.get(owner.field,lightFB,s322Profile)
            end
''','atomic-light-pair')
repl('''        V.safeCall(sh.send,sh,'frontS332ExactSunsetRay',
          (s322Active and CinematicAtmos._S332ExactSunsetRayTrial==true) and 1 or 0)
''','''        V.safeCall(sh.send,sh,'frontS332ExactSunsetRay',
          (s322Active and CinematicAtmos._S332ExactSunsetRayTrial==true) and 1 or 0)
        -- S333-335 are opt-in and require the same source profile as the
        -- camera ray. Reset EVERY draw, including source failure/rollback.
        local s333Active=s322Active and CinematicAtmos._S333SunAzimuthRegistrationTrial==true
        V.safeCall(sh.send,sh,'frontS333SunAzimuthRegistration',s333Active and 1 or 0)
        V.safeCall(sh.send,sh,'frontS334SourceBoundaryRelief',
          (s333Active and CinematicAtmos._S334SourceBoundaryReliefTrial==true) and 1 or 0)
        V.safeCall(sh.send,sh,'frontS335MetricSolarDepth',
          (s333Active and CinematicAtmos._S335MetricSolarDepthTrial==true) and 1 or 0)
''','uniform-reset')
P.write_text(s)

L=ROOT/'lib/SourceLightingS322.lua'
ls=L.read_text()
anchor='function M.releaseAll()\n'
assert ls.count(anchor)==1
ls=ls.replace(anchor,'''-- S336: the camera-density A/B and sunlight A/B must succeed TOGETHER.
-- Failed or single-frame sources may not create a half-updated shader binding.
-- Keep the existing bounded LRU and negative-cache intact: no extra resident
-- GPU allocation, per-frame reload, or source lookup if a == b.
function M.getPair(field,a,b,profile)
  if type(a)~='number' or type(b)~='number' then return nil,nil end
  local first=M.get(field,a,profile)
  if not first then return nil,nil end
  local second=(a==b) and first or M.get(field,b,profile)
  if not second then return nil,nil end
  return first,second
end
''' + anchor)
L.write_text(ls)
manifest=ROOT/'manifest.json'
m=json.loads(manifest.read_text())
assert m['version']=='8.5.7-dev.222',m['version']
m['version']='8.5.7-dev.226'
manifest.write_text(json.dumps(m,indent=2,ensure_ascii=False)+'\n')
change=ROOT/'CHANGELOG.md'
old=change.read_text()
change.write_text('''## 8.5.7-dev.226 / S336 PRIVATE — source-registered sun, shell normal, metric Beer, transactional light pairs

- S333: opt-in correction for world-to-source sunlight azimuth (source atlas Z reverses storm-local forward). Fixes a real shadow-axis registration error in prior experimental source lighting. Original OFF/default is unchanged.
- S334: opt-in two-probe directional source-density slope at real world points to reveal sun-facing billow surfaces. Bounded colour-only correction, two additional reads when active, none otherwise.
- S335: opt-in sunlight Beer optical depth using real voxel-world thickness divided by cloud mean-free-path; preserves the special 32-layer basal atlas mapping of original 24 physical layers.
- S336: opt-in atomic matched A/B sunlight pair retrieval. No half-frame shadow atlas binding; same four-image resident cache and negative-missing-resource protection.
- All trials OFF by default; source and rollback protected. NO original VDB modification, NO alpha boost, NO billboard, NO new cloud owner. Requires original native Yellow/Crystal AAA visual A/B and physical-GPU qualification.

'''+old)
report=ROOT/'research/S333_S336_IMPLEMENTATION_RECEIPT.json'
report.write_text(json.dumps({'checkpoint':'S336','coded_version':m['version'],'changes':reps,
    'source_VDB_files_rewritten':0,'new_experimental_textures':0,'new_extra_texture_fetches_when_off':0,
    'gating':'all off by default','visual_approval':False},indent=2)+'\n')
print('Integrated',reps, 'version',m['version'])
