#!/usr/bin/env python3
"""S331 fail-closed bounded source cache, S332 opt-in actual-ray low sun correction."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]
cache=root/'lib/SourceLightingS322.lua';s=cache.read_text()
def replace(t,a,b,n=1):
 assert t.count(a)==n,(a,t.count(a),n)
 return t.replace(a,b)
s=replace(s,'''local M={cache={},tick=0,maxResident=4,loads=0,errors=0,bytesResident=0}''','''local M={cache={},failed={},tick=0,maxResident=4,loads=0,errors=0,bytesResident=0}''')
s=replace(s,'''  M.tick=M.tick+1
  if M.cache[key] then''','''  M.tick=M.tick+1
  -- Permanently missing/unsupported source for this trial lifecycle cannot
  -- trigger the same disk read and 3-D allocation every render frame.
  if M.failed[key] then return nil end
  if M.cache[key] then''')
s=replace(s,'''    M.errors=M.errors+1
    return nil
  end
  local texture,err=upload(raw,profile)''','''    M.errors=M.errors+1
    M.failed[key]=true
    return nil
  end
  local texture,err=upload(raw,profile)''')
s=replace(s,'''  if not texture then
    M.errors=M.errors+1''','''  if not texture then
    M.failed[key]=true
    M.errors=M.errors+1''')
s=replace(s,'''  M.bytesResident=0
  return count
end''','''  M.bytesResident=0
  M.failed={}
  return count
end''')
s=replace(s,'''  return {resident=count,bytes=M.bytesResident,capacity=M.maxResident,loads=M.loads,errors=M.errors}''','''  local missing=0
  for _ in pairs(M.failed) do missing=missing+1 end
  return {resident=count,bytes=M.bytesResident,capacity=M.maxResident,loads=M.loads,errors=M.errors,failed=missing}''')
cache.write_text(s)
# SourceBank fail-closed: protect newly added S329 file only, not original.
bank=root/'lib/SourceConditioningS329.lua';s=bank.read_text()
s=replace(s,'''local M={cache={},stamp=0,maxResident=4,loads=0,errors=0}''','''local M={cache={},failed={},stamp=0,maxResident=4,loads=0,errors=0}''')
s=replace(s,'''  M.stamp=M.stamp+1
  local hit=M.cache[key]''','''  M.stamp=M.stamp+1
  if M.failed[key] then return nil end
  local hit=M.cache[key]''')
s=replace(s,'''    M.errors=M.errors+1
    return nil
  end
  local tex,err''','''    M.errors=M.errors+1
    M.failed[key]=true
    return nil
  end
  local tex,err''')
s=replace(s,'''  if not tex then
    M.errors=M.errors+1''','''  if not tex then
    M.errors=M.errors+1
    M.failed[key]=true''')
s=replace(s,'''function M.releaseAll()
  local released=0''','''function M.releaseAll()
  local released=0
  M.failed={}''')
bank.write_text(s)
shader=root/'lib/voxel_atmos/CinematicAtmos.lua';s=shader.read_text()
s=replace(s,'''CinematicAtmos._S330SourceSkyTransportTrial = false -- S330 coherent source-sampled ambient & directional phase PRIVATE OFF''','''CinematicAtmos._S330SourceSkyTransportTrial = false -- S330 coherent source-sampled ambient & directional phase PRIVATE OFF
CinematicAtmos._S332ExactSunsetRayTrial = false -- S332 source-matched slant sunlight taps, sunset ONLY OFF''')
s=replace(s,'''  uniform float frontS330SourceSkyTransport;
''','''  uniform float frontS330SourceSkyTransport;
  uniform float frontS332ExactSunsetRay;
''')
s=replace(s,'''        V.safeCall(sh.send,sh,'frontS330SourceSkyTransport',
          (s322Active and CinematicAtmos._S330SourceSkyTransportTrial==true) and 1 or 0)''','''        V.safeCall(sh.send,sh,'frontS330SourceSkyTransport',
          (s322Active and CinematicAtmos._S330SourceSkyTransportTrial==true) and 1 or 0)
        V.safeCall(sh.send,sh,'frontS332ExactSunsetRay',
          (s322Active and CinematicAtmos._S332ExactSunsetRayTrial==true) and 1 or 0)''')
s=replace(s,'''            sunOpticalTau=min(9.0,0.47*sourceLight.x*
              frontS106ExtinctionGain*frontS296NativeExtinctionCalibration);
            sunTrans=exp(-sunOpticalTau);''','''            sunOpticalTau=min(9.0,0.47*sourceLight.x*
              frontS106ExtinctionGain*frontS296NativeExtinctionCalibration);
            // S332: the fixed-45-degree source cone is insufficient near
            // sunset. Four ACTUAL 3D cloud samples follow the world-space
            // solar direction, reducing angle mismatch without a new pass.
            // Expensive path is expressly OFF until GPU qualification.
            if (frontS332ExactSunsetRay>0.5 && sunDir.y>0.025 && sunDir.y<0.38) {
              float m=meanFreePath;
              float q0=wxS122NativeRho(coreP+sunDir*(m*0.45));
              float q1=wxS122NativeRho(coreP+sunDir*(m*1.05));
              float q2=wxS122NativeRho(coreP+sunDir*(m*2.00));
              float q3=wxS122NativeRho(coreP+sunDir*(m*3.70));
              float slantTau=min(9.0,(0.65*q0+0.90*q1+1.10*q2+1.40*q3)*
                frontS106ExtinctionGain*frontS296NativeExtinctionCalibration);
              float sunsetWeight=1.0-smoothstep(0.08,0.38,sunDir.y);
              sunOpticalTau=mix(sunOpticalTau,slantTau,sunsetWeight);
            }
            sunTrans=exp(-sunOpticalTau);''')
# Release cache on shader profile invalid even when originally requested.
s=replace(s,'''        if st._s322WasActive and not s322Requested and st._s322SourceLight then''','''        if st._s322WasActive and not s322Active and st._s322SourceLight then''')
s=replace(s,'''        st._s322WasActive=s322Requested''','''        st._s322WasActive=s322Active''')
shader.write_text(s)
print('PASS S331/S332 source-lifecycle and low sun exact-ray trial integration')
