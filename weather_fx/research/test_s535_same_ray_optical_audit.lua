-- S535 ROM-free source QA for the private, always-OFF single-ray transport audit.
-- Runs in the original LuaJIT language environment. No pixel/art claims.
local p=assert(io.open(arg[1] or 'lib/voxel_atmos/CinematicAtmos.lua','rb'))
local s=p:read('*a');p:close()
local tests=0
local function has(v,why)
  tests=tests+1;assert(s:find(v,1,true),why or v)
end
local function one(v)
  tests=tests+1
  local n=0;for _ in s:gmatch(v) do n=n+1 end
  assert(n==1,('expected exactly one %s; found %d'):format(v,n))
end
has('CinematicAtmos._S535PhysicalRayAuditMode = 0','S535 must be OFF by default')
has('uniform float s535PhysicalRayAuditMode;','audit GLSL uniform is missing')
has('s535RhoWorldColumn+=max(0.0,d)*segDt','must use actual world ray density, no synthetic fill')
has('s535PeakRho=max(s535PeakRho,max(0.0,d))','peak must follow same source rho')
has('float meanRho=s535RhoWorldColumn/max(0.001,pathLen)','normalize by physical ray length')
has('float sourceAlpha=clamp(1.0-s216Trans,0.0,1.0)','optics must use Beer transmittance')
has('s415AmbientGeneratedValid>0.5 && frontVolume<0.5','source owner gate')
has("CinematicAtmos._S496SendActive(sh,'s535PhysicalRayAuditMode',0)",'per-owner reset')
has('st._s533UniformOk=(diagnostic==0 or diagnosticOk==true)','active uniform rejection must fail closed')
has('if (s535PhysicalRayAuditMode>0.5 &&','actual shader gate')
has('return vec4(clamp(vec3(meanRho,sourceAlpha,s535PeakRho),0.0,1.0),1.0)','false-colour not beauty')
has('CinematicAtmos._S533IncidentTransportTrial = false','inherited new transport remains off')
has('CinematicAtmos._S534NoDoubleWeatherToneTrial = false','inherited grade remains off')
print('S535 SAME-RAY SOURCE AUDIT PASS assertions='..tests)
