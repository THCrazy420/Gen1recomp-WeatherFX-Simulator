-- Independent S533 source QA. Usage: texlua test_s533...lua /path/to/lib/CloudIllumination533.lua
local path=assert(arg and arg[1],'module path required')
local transport=assert(dofile(path))
local n=0
local function check(c,msg) n=n+1;assert(c, 'S533: '..msg) end
local function setup(alt)
 return {sunAltitude=alt,sunDirection={.4,.8,.2},moonDirection={-.3,.7,.6},
   directSunColor={1,.95,.87},moonlightColor={.60,.70,.85},
   skyAmbientColor={.42,.57,.82},cloudIncidentSunIntensity=.8,
   cloudIncidentMoonIntensity=.08,moonIntensity=.08,receiverAmbientIntensity=.7}
end
local st=setup(55)
local a=assert(transport.resolve(st,'sun'))
check(a.mode=='sun','sun mode')
check(math.abs(a.directRGB[1]-.8)<1e-9,'red direct sun from transmittance')
check(math.abs(a.directRGB[2]-.76)<1e-9,'green direct sun from spectrum')
check(a.directRGB[1]>a.directRGB[3],'daylight spectral color, not copied sky palette')
check(a.diffuseRGB[3]>a.diffuseRGB[1],'world sky blue stays blue')
local cameraFree=assert(transport.resolve(st,'sun'))
for i=1,3 do check(cameraFree.directRGB[i]==a.directRGB[i],'camera-independent signal') end
st.directSunColor={.85,.28,.07};st.sunAltitude=3
local sunset=assert(transport.resolve(st,'sun'))
check(sunset.directRGB[1]>sunset.directRGB[2]*2,'low Sun red follows shared spectrum')
check(sunset.directRGB[2]>sunset.directRGB[3]*2,'sunset not an arbitrary palette gradient')
st.sunAltitude=50;st.cloudIncidentSunIntensity=.16
local occluded=assert(transport.resolve(st,'sun'))
check(occluded.directRGB[1]<a.directRGB[1],'upper-cloud attenuation')
local night=setup(-35)
night.cloudIncidentSunIntensity=0;night.cloudIncidentMoonIntensity=.10
local mo=assert(transport.resolve(night,'moon'))
check(mo.directRGB[3]>mo.directRGB[1],'moon reflectance spectrum from state')
check(mo.directRGB[3]<a.directRGB[3],'moon does not become noon')
check(mo.diffuseRGB[1]<a.diffuseRGB[1],'night diffuse sky lower than day')
night.moonDirection={0,-1,0}
local below=assert(transport.resolve(night,'moon'))
for i=1,3 do check(below.directRGB[i]==0,'below-horizon Moon cannot illuminate') end
night.moonDirection={0,1,0};night.cloudIncidentMoonIntensity=0
local dark=assert(transport.resolve(night,'moon'))
for i=1,3 do check(dark.directRGB[i]==0,'new Moon cannot illuminate') end
local zero=assert(transport.resolve(night,'none'))
for i=1,3 do check(zero.directRGB[i]==0,'no primary => no invented direct energy') end
local rejected=transport.resolve(nil,'sun')
check(rejected==nil,'missing authoritative state fails closed')
local nanos=setup(40);nanos.cloudIncidentSunIntensity=0/0
local clean=assert(transport.resolve(nanos,'sun'))
check(clean.directRGB[1]==0,'non-finite energy never reaches shader')
print('S533_TRANSPORT_QA',n,'assertions PASS')
