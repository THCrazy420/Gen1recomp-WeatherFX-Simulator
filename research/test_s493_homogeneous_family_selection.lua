-- S493 original module contract (run under actual Gen1Recomp test host).
-- The shipped trial defaults OFF, and never changes Director cloud descriptors.
-- This file contains no ROMs, saves, graphics assets, or host binaries.
local function verify(C)
  assert(C._S493HomogeneousFamilyShaderTrial==false)
  C._S493HomogeneousFamilyShaderTrial=true
  local n=0
  for mode=0,10 do
    assert(C._S493HomogeneousFamily({{n=1,mode=mode,front=false},
         {n=2,mode=mode,front=false}},false)==mode)
    local src=assert(C._S493FamilyShaderSource(C._residentStratiformVolumeShaderSource,mode))
    assert(src:find('const float volumeMode = '..string.format('%.1f',mode)..';',1,true))
    assert(src:find('const float frontVolume = 0.0;',1,true));n=n+1
  end
  assert(C._S493HomogeneousFamily({{n=1,mode=8},{n=1,mode=5}},false)==nil)
  assert(C._S493HomogeneousFamily({{n=1,mode=8},{n=1,mode=2,front=true}},false)==nil)
  assert(C._S493HomogeneousFamily({{n=1,mode=8}},true)==nil)
  C._S493HomogeneousFamilyShaderTrial=false
  assert(C._S493HomogeneousFamily({{n=1,mode=8}},false)==nil)
  return n
end
return verify
