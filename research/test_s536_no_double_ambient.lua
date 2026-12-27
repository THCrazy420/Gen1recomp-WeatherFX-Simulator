-- Original-host-compatible offline gate for private S536.
-- Usage: lua test_s536_no_double_ambient.lua CloudIllumination533.lua CloudIllumination536.lua CinematicAtmos.lua
local parent=assert(dofile(assert(arg[1])))
local trial=assert(dofile(assert(arg[2])))
local source=assert(io.open(assert(arg[3]),'rb')):read('*a')
local n=0
local function check(c,msg) n=n+1;assert(c,('S536 assertion %d: %s'):format(n,msg)) end
local st={sunAltitude=-40,sunDirection={0,-1,0},moonDirection={0,1,0},
 moonlightColor={.70,.80,1},directSunColor={1,.9,.7},
 cloudIncidentMoonIntensity=.12,cloudIncidentSunIntensity=0,moonIntensity=.12,
 ambientIntensity=.42,receiverAmbientIntensity=.43,
 skyAmbientColor={.28,.39,.52}}
local old=assert(parent.resolve(st,'moon'));local new=assert(trial.correct(st,old))
check(new.mode=='moon','preserve lunar direction authority')
check(math.abs(new.directRGB[1]-old.directRGB[1])<1e-10,'preserve direct lunar energy')
check(new.diffuseRGB[1]>old.diffuseRGB[1],'remove duplicate nocturnal dimming')
check(new.diffuseRGB[3]>new.diffuseRGB[1],'preserve atmospheric sky spectrum')
check(new.diffuseRGB[3]>.0,'nonzero sky from measured upstream')
check(math.abs(new.diffuseRGB[1]-.28*.43/(.32+.92*.42))<1e-9,'one ambient-scale calculation')
for i=1,3 do check(new._s536OriginalDiffuse[i]==old.diffuseRGB[i],'diagnostic original sky remains available') end
st.receiverAmbientIntensity=0
local zero=assert(trial.correct(st,old))
for i=1,3 do check(zero.diffuseRGB[i]==0,'zero receiver ambient cannot create sky light') end
st.receiverAmbientIntensity=.2
local occluded=assert(trial.correct(st,old))
for i=1,3 do check(occluded.diffuseRGB[i]<new.diffuseRGB[i],'receiver penumbra reduces light') end
st.receiverAmbientIntensity=.43;st.moonDirection={0,-1,0}
local noMoon=assert(parent.resolve(st,'moon'))
local noMoonCorrected=assert(trial.correct(st,noMoon))
for i=1,3 do check(noMoonCorrected.directRGB[i]==0,'Moon below horizon cannot emit direct light') end
st.moonDirection={0,1,0};st.sunAltitude=65;st.cloudIncidentSunIntensity=.85
local dayOld=assert(parent.resolve(st,'sun'));local dayNew=assert(trial.correct(st,dayOld))
for i=1,3 do check(dayOld.directRGB[i]==dayNew.directRGB[i],'daytime direct sun preserved') end
local before=st.skyAmbientColor[1];local _=assert(trial.correct(st,dayOld))
check(st.skyAmbientColor[1]==before,'upstream state is read-only')
local bad=setmetatable({},{__index=st});bad.skyAmbientColor={0/0,.1,.2}
check(trial.correct(bad,dayOld)==nil,'non-finite color rejected')
bad=setmetatable({},{__index=st});bad.receiverAmbientIntensity=0/0
check(trial.correct(bad,dayOld)==nil,'non-finite ambient rejected')
check(trial.correct(st,nil)==nil,'missing original packet rejected')
local function has(s,why) check(source:find(s,1,true)~=nil,why or s) end
has('CinematicAtmos._S536NoDoubleSkyEnergyTrial=false','off by default')
has("cachedRequire('CloudIllumination536')",'new module only in guarded light branch')
has('CinematicAtmos._S536NoDoubleSkyEnergyTrial==true','explicit trial guard')
has('st._s533Frame=nil','new and old sky packets reset per frame')
has("CinematicAtmos._S496SendActive(sh,'s533DiffuseRGB',st._s533Frame.diffuseRGB)",'same physical shader bind')
has('s415AmbientGeneratedValid>0.5 && frontVolume<0.5','generated owner only')
has('CinematicAtmos._S533IncidentTransportTrial = false','inherited off')
has('CinematicAtmos._S534NoDoubleWeatherToneTrial = false','inherited off')
print('S536 NO DOUBLE AMBIENT',n,'assertions PASS')
