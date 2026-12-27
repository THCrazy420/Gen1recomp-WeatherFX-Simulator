-- S430 exact source and prior-sky-serial single-owner arbitration regression.
local root=assert(os.getenv('WFX_S430_SOURCE'),'S430_SOURCE missing')
local H=assert(loadfile(root..'/lib/RegionalSinglePresentation430.lua'))({})
local function candidate(i)
  return {sourceKey='front:TEST:'..i,worldOwned=true,
          rx=4200+(i%11)*43,rz=5100+(i%7)*89,
          coverage=.35+((i%25)/100)}
end
local function ticket(p,serial)
  return {sourceKey=p.sourceKey,ownerKey='owner:140:8',worldOwned=true,
    rx=p.rx,rz=p.rz,coverage=p.coverage,field=8,originalVdb=true,
    low=225,high=485,skyDrawSerial=serial,mode=2,renderer='S108-ordered-Field8'}
end
local all={s424=true,s425=true,s426=true,s427=true,s429=true}
local verified=0
for i=1,1200 do
  local p=candidate(i);local serial=math.floor(i/3)+1;local t=ticket(p,serial)
  assert(H.qualified(p,t,serial,all),'same-source previous physical draw must own once')
  assert(not H.qualified(p,t,serial+1,all),'prior draw lease must expire on NEXT SKY DRAW')
  assert(not H.qualified(p,t,serial-1,all),'no retroactive source ownership')
  for _,flag in ipairs({'s424','s425','s426','s427','s429'}) do
    local f={s424=true,s425=true,s426=true,s427=true,s429=true};f[flag]=false
    assert(not H.qualified(p,t,serial,f),'missing physical flag '..flag)
  end
  local w=ticket(p,serial);w.sourceKey='front:OTHER:'..i
  assert(not H.qualified(p,w,serial,all),'wrong storm source accepted')
  w=ticket(p,serial);w.ownerKey=''
  assert(not H.qualified(p,w,serial,all),'blank owner accepted')
  w=ticket(p,serial);w.field=3
  assert(not H.qualified(p,w,serial,all),'non-Field8 native VDB accepted')
  w=ticket(p,serial);w.originalVdb=false
  assert(not H.qualified(p,w,serial,all),'missing original VDB accepted')
  w=ticket(p,serial);w.mode=4
  assert(not H.qualified(p,w,serial,all),'detached mode4 fallback accepted')
  w=ticket(p,serial);w.renderer='procedural-fallback'
  assert(not H.qualified(p,w,serial,all),'wrong renderer accepted')
  w=ticket(p,serial);w.rx=w.rx+100
  assert(not H.qualified(p,w,serial,all),'wrong 3D radius accepted')
  w=ticket(p,serial);w.rz=w.rz-100
  assert(not H.qualified(p,w,serial,all),'wrong 3D radius accepted')
  w=ticket(p,serial);w.coverage=w.coverage+.08
  assert(not H.qualified(p,w,serial,all),'wrong cloud coverage accepted')
  w=ticket(p,serial);w.low=225.1
  assert(not H.qualified(p,w,serial,all),'wrong world height accepted')
  local copy={sourceKey=p.sourceKey,worldOwned=false,rx=p.rx,rz=p.rz,coverage=p.coverage}
  assert(not H.qualified(copy,t,serial,all),'non-world-owned sky accepted')
  verified=verified+1
end
local sky=assert(io.open(root..'/lib/SmoothSky.lua')):read('*a')
local cin=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
local meta=assert(io.open(root..'/manifest.json')):read('*a')
assert(meta:find('"version": "8.5.7%-dev%.305"'))
assert(sky:find('SmoothSky._S430SingleRegionalPresentationTrial=false',1,true))
assert(sky:find('if enabled428 and can422 and SmoothSky._S430SingleRegionalPresentationTrial==true',1,true))
assert(sky:find("_s422Material[1]=0\n    if SmoothSky._S430LoggedSource",1,true))
assert(sky:find("s430Single=SmoothSky._S430LastSingleEnabled==true",1,true))
assert(cin:find('CinematicAtmos._S430LastRegionalPhysicalTicket=nil',1,true))
assert(cin:find('if s429Enabled and s427Enabled then',1,true))
assert(cin:find("renderer='S108-ordered-Field8'",1,true))
assert(cin:find('skyDrawSerial=proof.drawSerial',1,true))
-- Must preserve the S422 density and both S422/S428 sky path functions; never
-- change unrelated sky (sunsets, moon, stars), optical alpha, or cloud shape.
local function slice(s,start,stop)
  local i=assert(s:find(start,1,true));local j=assert(s:find(stop,i+#start,true))
  return s:sub(i,j-1)
end
local orig=assert(io.open(root..'/research/s430_original_parent_smoothsky_reference.txt')):read('*a')
assert(slice(sky,'float wxS422Density(vec3 p) {','vec4 effect(')==slice(orig,'float wxS422Density(vec3 p) {','vec4 effect('),
  'unexpected modification of physical sky ray density/optics')
print('WFX_S430_SOURCE_PASS',verified,'live source owner fixtures: one-draw lease, wrong VDB, disabled flags, wrong storm, ellipse, low/high, untouched S422/S428 shader')
