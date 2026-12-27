-- S501 source-only guard; use the original Gen1Recomp LuaJIT parser + native A/B/A.
local f=io.open('lib/voxel_atmos/CinematicAtmos.lua','rb');assert(f);local s=f:read('*a');f:close()
assert(s:find('CinematicAtmos._S501AltostratusCurvedSupportTrial = false',1,true))
assert(s:find('clipMetric=mix(s501Square,s501Rounded,alt);',1,true))
assert(s:find('(CinematicAtmos._S501AltostratusCurvedSupportTrial==true and not front and mode==1)',1,true))
print('S501 private Altostratus source guard PASS')
