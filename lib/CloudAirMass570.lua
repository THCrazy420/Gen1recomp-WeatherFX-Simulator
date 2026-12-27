-- Three independent altitude reservoirs. This is a bounded procedural
-- condensation model, not a numerical fluid/thermodynamics solver.
local V=...
local A=V.require('CloudAirMass569')
local M={}
local Regional=V.require('CloudRegionalAir579')
local min,max,sqrt,cos,sin=math.min,math.max,math.sqrt,math.cos,math.sin
local function clamp(x)return max(0,min(1,x))end
local function ease(x)x=clamp(x);return x*x*(3-2*x)end
local bands={{'cumulus','stratus','stratocumulus'},{'altocumulus','altostratus'},{'cirrus','cirrocumulus','cirrostratus'}}
local familyLayer={}
local directionOffset={-.20,.16,.48}
local speedFactor={.79,1.04,1.24}
local companionChance={.34,.40,.51}
for i,band in ipairs(bands)do for _,name in ipairs(band)do familyLayer[name]=i end end
function M.layer(family)return familyLayer[family] or 1 end
-- Continuous wind steering, with a slowly changing shear between elevations.
-- All speeds are game world units per simulation second, not real m/s.
function M.wind(layer,dx,dz,speed,t,seed)
 -- Surface gusts can veer several times while one upper-air cloud crosses the
 -- world. A long-lived seeded synoptic flow supplies the prevailing direction;
 -- local surface direction contributes only a bounded perturbation.
 local salt=tonumber(seed) or 570
 local phase=((salt*48271)%2147483647)/2147483647*math.pi*2
 local prevailing=phase+.40*sin(t/2400+phase)+.18*sin(t/4100+phase*2)
 local angle=prevailing+directionOffset[layer]+.16*sin(t/1500+layer*1.7+phase)
 local x,z=.85*cos(angle)+.15*dx,.85*sin(angle)+.15*dz
 local length=sqrt(x*x+z*z)
 local s=speed*speedFactor[layer]
 return x/length*s,z/length*s
end
-- S578: one coherent condensation regime with optional compatible companion
-- decks. Coverage is an approximate horizontal support budget, NOT visible
-- celestial solid angle; overlap of physical volumes is not additive cover.
local companions={
 cumulus={[2]='altocumulus',[3]='cirrus'},
 stratus={[2]='altostratus',[3]='cirrostratus'},
 stratocumulus={[2]='altocumulus',[3]='cirrus'},
 altocumulus={[1]='cumulus',[3]='cirrus'},
 altostratus={[1]='stratocumulus',[3]='cirrostratus'},
 cirrus={[1]='cumulus',[2]='altocumulus'},
 cirrocumulus={[1]='cumulus',[2]='altocumulus'},
 cirrostratus={[1]='stratocumulus',[2]='altostratus'},
}
-- Relative occupied horizontal area estimated from the existing S563 footprint
-- dimensions and finite density support. Sc uses its separate bank producer.
-- These are game calibration constants, not measured cloud optical depths.
local areas={cumulus=.86,stratus=2.10,stratocumulus=1.65,altocumulus=1.48,
 altostratus=2.65,cirrus=1.55,cirrocumulus=1.90,cirrostratus=2.80}
function M.area(family)return areas[family] or 1 end
local function roll(seed,salt)
 local n=(seed+salt*104729+salt*salt*7919)%2147483647;n=(n*48271)%2147483647;n=(n*48271)%2147483647;return n/2147483647
end
-- S693. Evaluate the same two possible companion decks entirely in
-- registers. Only construct mutable names and shares for public plan calls.
local noChoices={}
local function distribution(primary,cover,h,salt,serial)
 local main=M.layer(primary)
 local seed=(tonumber(salt) or 570)*17+(tonumber(serial) or 1)*7919
 local choices=companions[primary] or noChoices
 -- A companion belongs to the air mass and is not independently rolled at
 -- each lattice slot. Sparse/clear skies do not automatically have 3 decks.
 local a,b,shareA,shareB
 local remainder=1
 for layer=1,3 do if choices[layer] then
  local threshold=companionChance[layer]*(.45+.55*h)*ease((cover-.08)/.43)
  if roll(seed,layer+578)<threshold then
   local portion=.14+.16*roll(seed,layer+678)
   if not a then a,shareA=layer,portion
   elseif cover>.62 and h>.63 then b,shareB=layer,portion end
   if layer==a or layer==b then remainder=remainder-portion end
  end
 end end
 return main,choices,a,b,shareA,shareB,remainder
end
function M.plan(arch)
 local primary=arch.ambientFamily
 local cover=clamp(arch.ambientTarget or arch.ambientCoverage or 0);local h=clamp(arch.humidity or .55)
 local main,choices,a,b,shareA,shareB,remainder=distribution(primary,cover,h,arch._ambientSalt,arch._ambientSerial or arch.ambientSerial)
 local names,shares={[main]=primary},{0,0,0}
 shares[main]=remainder
 if a then names[a],shares[a]=choices[a],shareA end
 if b then names[b],shares[b]=choices[b],shareB end
 return names,shares,main
end
local function layerSample(layer,cover,h,w,shape,front,family,share,main)
 local influence=clamp(front or 0)
 -- Distinct regional shields own their own condensation. Allow sparse margin
 -- accessories, not a second independent opaque deck under a mature storm.
 local margin=4*influence*(1-influence);local suppression=1-.94*ease((influence-.28)/.72)
 local localCover=cover
 local budget=-math.log(max(.08,1-localCover))*suppression
 -- Secondary fields cluster in coherent moist areas. A gap is a legitimate
 -- outcome; never replenish just to maintain a fixed visible population.
 local presence=layer==main and 1 or (.18+.82*ease((shape-.24)/.53))
 local wanted=(share or 0)*budget*presence
 if layer==main then wanted=wanted+.065*margin end
 -- If no secondary cohort was admitted, this altitude is truly dry.
 local p=family and clamp(wanted/M.area(family)) or 0
 return p,clamp(h+(layer==1 and .06 or layer==3 and -.07 or 0)),w,shape,family
end
function M.sample(layer,ix,iz,t,arch,front,planNames,planShares,main,regionalShape)
 local cover,h,w,shape
 if regionalShape~=nil then
  cover,h,w,shape=arch.ambientCoverage,arch.humidity,arch.wind,regionalShape
 else cover,h,w,shape=A.sample(ix+layer*97,iz-layer*131,t,arch) end
 local names,shares=planNames,planShares
 if not names then names,shares,main=M.plan(arch)end
 return layerSample(layer,cover,h,w,shape,front,names[layer],shares[layer],main)
end
-- A single point in shared world air coordinates has one plan for all bands.
-- This avoids the three wind-shifted lattices independently assigning a regime.
function M.sampleRegional(layer,x,z,t,arch,front)
 local primary,cover,target,h,w,salt,serial,shape,stability=Regional.values(x,z,arch)
 local main,choices,a,b,shareA,shareB,remainder=distribution(primary,target,h,salt,serial)
 local family,share
 if layer==main then family,share=primary,remainder
 elseif layer==a then family,share=choices[a],shareA
 elseif layer==b then family,share=choices[b],shareB end
 local p,humidity,wind,s,f=layerSample(layer,cover,h,w,shape,front,family,share,main)
 return p,humidity,wind,s,f,primary,stability
end
function M.family(layer,primary,h,p,wind,shape,r,selected)
 -- Birth uses the sampled cohort identity. Retain the API for older callers,
 -- but never select a different genus independently for every cloud slot.
 if selected and familyLayer[selected]==layer then return selected end
 if familyLayer[primary]==layer then return primary end
 return (companions[primary] or {})[layer] or bands[layer][1]
end
return M
