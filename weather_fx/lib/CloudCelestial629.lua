-- S629: cloud-facing celestial energy. All values are game-relative radiance,
-- not calibrated SI lux. Read the current astronomical snapshot, not a lagged
-- winner-takes-all ground receiver. No opacity, weather or exposure writes.
local M={}
local min,max,sqrt=math.min,math.max,math.sqrt
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
local function clamp(x,a,b) if not finite(x) then return a end;return max(a,min(b,x)) end
local function smooth(a,b,x) local t=clamp((x-a)/(b-a),0,1);return t*t*(3-2*t) end
local function rgb(v) return type(v)=='table' and finite(v[1]) and finite(v[2]) and finite(v[3]) end
local function mul(c,e) return {clamp(c[1],0,2)*e,clamp(c[2],0,2)*e,clamp(c[3],0,2)*e} end
local function lum(c)return .2126*c[1]+.7152*c[2]+.0722*c[3] end
local function dir(body)
 if not (finite(body.dx) and finite(body.dy) and finite(body.dz)) then return nil end
 local l=sqrt(body.dx^2+body.dy^2+body.dz^2);if l<1e-6 then return nil end
 return {body.dx/l,body.dy/l,body.dz/l}
end
-- The voxel world is vertically compressed; do not interpret its world Y as
-- metres. Representative Earth cloud-level heights (km), not altitude claims
-- about a particular game parcel. This preserves the ordering of Earth shadow.
local heights={stratus=.7,cumulus=2,stratocumulus=1.5,altocumulus=4.5,altostratus=5,nimbostratus=3.5,cirrus=10,cirrostratus=9,cirrocumulus=10,cumulonimbus=6}
function M.horizonDip(family)
 local h=heights[family] or heights.cumulus
 return math.deg(math.acos(6371/(6371+h)))
end
-- The generated S533/S632 and fragment S648/S654 receivers use
-- min(2.4, .28 + .72 * HG(mu)/HG(0)). A side-normalized HG is brighter
-- than a unit angular mean, especially for ice. Integrate in d(mu)/2
-- up to the cap, add the forward cone and normalize only those receivers.
-- Neither the sun/sky simulation nor already normalized HG shaders change.
local function phaseScale(g)
 local a=1+g*g
 local edge=a*(.72/(2.4-.28))^(2/3)
 local cut=(a-edge)/(2*g)
 local integral=.28*(cut+1)+.72*a^1.5/g*(1/sqrt(edge)-1/(1+g))+2.4*(1-cut)
 return 2/integral
end
local liquid,ice=phaseScale(.38),phaseScale(.49)
-- S672. CelestialEngine.skyBands returns *nodes* at t=(i-1)/(n-1)
-- including the zenith and horizon. Integrate its linear interpolant with
-- 2 sin(theta) cos(theta) dtheta, theta=t*pi/2. Each interval contributes
-- to both endpoints. A bright horizon has a small projected solid angle.
local quadrature={}
local function skyWeights(n)
 if quadrature[n] then return quadrature[n] end
 local step=math.pi/(n-1)
 local w={0}
 for i=1,n-1 do
  local a,b=(i-1)*step,i*step
  local mean=(math.sin(b)-math.sin(a))/step
  w[i]=w[i]+.5*(math.cos(a)-mean)
  w[i+1]=.5*(mean-math.cos(b))
 end
 if n<=32 then quadrature[n]=w end
 return w
end
function M.resolve(st,cel,bands,family,center,receiver)
 if type(st)~='table' or type(cel)~='table' or type(cel.sim)~='table' or type(bands)~='table' or #bands<3 then return nil,'missing-current-sky' end
 local sun,moon=cel.sim.sun,cel.sim.moon
 if type(sun)~='table' or type(moon)~='table' or not (finite(sun.altitudeDeg) and finite(moon.altitudeDeg) and finite(sun.intensity) and finite(moon.intensity) and rgb(sun.color) and rgb(moon.color) and finite(cel.ambient)) then return nil,'invalid-celestial' end
 local sd,md=dir(sun),dir(moon);if not sd or not md then return nil,'invalid-direction' end
 local dip=M.horizonDip(family)
 local alt=sun.altitudeDeg
 -- Only direct sunlight that clears the curved Earth at this cloud level.
 -- Finite solar disc approximated by smooth edge, not enlarged game billboard.
 local gate=smooth(-.27,.27,alt+dip)
 local eclipse=clamp(cel.sim.eclipse and cel.sim.eclipse.solarObscuration or 0,0,1)
 local base=clamp(sun.intensity,0,1)
 -- CelestialSim's low-angle irradiance fade is a game-relative model. Offset
 -- it by the cloud horizon dip at low angles, keeping the high Sun unchanged.
 local elevated=smooth(-4,12,alt+dip)*(1-.96*eclipse)
 local sunEnergy=(base+(elevated-base)*(1-smooth(4,16,alt)))*gate
 local high=(heights[family] or 2)>=8
 local air=clamp(st.highCloudDirectFraction or 1,0,1)
 local upper=high and 1 or clamp(st.upperDeckTransmission or 1,0,1)
 local moonAir=clamp(st.highCloudMoonFraction or 1,0,1)
 local moonUpper=upper
 local paths=st._s662Cloud
 if paths then
  upper,moonUpper=paths:sample(family,center)
  air,moonAir=paths.sun.air,paths.moon.air
 end
 local openSun=sunEnergy*air*(1-.46*clamp(st.frontPenumbra or 0,0,1))
 sunEnergy=sunEnergy*air*upper*(1-.46*clamp(st.frontPenumbra or 0,0,1))
 local moonBase=clamp(moon.intensity,0,.35)
 local malt=moon.altitudeDeg
 -- The ground intensity contains CelestialSim's -2..15 degree altitude
 -- ramp. At moonrise that ramp is zero even for a cirrus deck with a
 -- clear line of sight. Evaluate it at cloud height using the same phase,
 -- lunar event and eclipse terms. Keep external/dimmed lights authoritative,
 -- including snapshots whose apparent orbit moved during solar alignment.
 if paths and malt<15 and finite(moon.illumination) and finite(moon.luminanceScale) then
  local event=cel.sim.eclipse or {}
  local full=.22*clamp(moon.illumination,0,1)^.72*clamp(moon.luminanceScale,0,2)
  local ground=smooth(-2,15,malt)
  local dark=clamp(event.lunarDarkening or 0,0,1)
  if math.abs(full*ground*(1-.72*dark)-moonBase)<1e-9 then
   local elevatedMoon=smooth(-2,15,malt+dip)
   if finite(event.lunar) then dark=clamp(event.lunar,0,1)*elevatedMoon end
   moonBase=clamp(full*elevatedMoon*(1-.72*dark),0,.35)
  end
 end
 local moonEnergy=moonBase*smooth(-.27,.27,malt+dip)
 local openMoon=moonEnergy*moonAir*(1-.34*clamp(st.frontPenumbra or 0,0,1))
 moonEnergy=moonEnergy*moonAir*moonUpper*(1-.34*clamp(st.frontPenumbra or 0,0,1))
 -- Integrate existing *current* sky bands with cosine-weighted hemisphere
 -- quadrature. Bands carry twilight colour and night sky glow already; apply
 -- the celestial ambient energy once, NOT the S533 altitude/lunar ramp as well.
 local ambient=clamp(cel.ambient,0,1.5)*(1-.10*clamp(st.frontPenumbra or 0,0,1))
 local diffuse={0,0,0};local total=0
 local weights=paths and skyWeights(#bands)
 for i,c in ipairs(bands) do
  if not rgb(c) then return nil,'invalid-sky-band' end
  local lo=(i-1)/#bands;local hi=i/#bands
  local weight=weights and weights[i] or math.cos(lo*math.pi/2)^2-math.cos(hi*math.pi/2)^2
  total=total+weight;for j=1,3 do diffuse[j]=diffuse[j]+clamp(c[j],0,2)*weight end
 end
 for j=1,3 do diffuse[j]=diffuse[j]*ambient/total end
 local scale=paths and receiver=='generated' and (high and ice or liquid) or 1
 local sr,mr=mul(sun.color,sunEnergy*scale),mul(moon.color,moonEnergy*scale)
 local mode=lum(sr)>=lum(mr) and 'sun' or 'moon'
 local dominant=mode=='sun' and sr or mr;local direction=mode=='sun' and sd or md
 if lum(dominant)<=0 then mode='none';direction={0,1,0} end
 local packet={phaseScale=scale,mode=mode,direction=direction,directRGB=dominant,diffuseRGB=diffuse,sunRGB=sr,moonRGB=mr,sunDir=sd,moonDir=md,sunEnergy=sunEnergy,moonEnergy=moonEnergy,skyEnergy=ambient,sunAltitude=alt,moonAltitude=moon.altitudeDeg,moonPhase=moon.illumination,solarGate=gate,cloudHorizonDip=dip}
 -- Preserve centre-sampled S662 values for ordinary fallbacks. Only the
 -- projected shader receives the pre-deck beams, applied exactly once.
 if paths and paths.projected and not high and center then
  local band=paths.bands[family]
  if band then
   packet._s666={field=paths.projected,low=band[3]=='low' or band[3]=='low-fragment',
     sunRGB=mul(sun.color,openSun*scale),moonRGB=mul(moon.color,openMoon*scale)}
  end
 end
 return packet
end
return M
