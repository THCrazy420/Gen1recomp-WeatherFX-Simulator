-- S575: morphology is a source property, not a post-process sharpness knob.
-- Values are dimensionless artistic/model coefficients constrained by WMO
-- morphology, NOT measured CAPE, turbulence or meteorological thresholds.
local M={}
local min,max,floor=math.min,math.max,math.floor
local function clamp(v,a,b) return max(a,min(b,v)) end
local function finite(v,d) return type(v)=='number' and v==v and math.abs(v)<1e12 and v or d end
local function unit(seed,salt)
 local n=(floor(math.abs(finite(seed,1)))+salt*104729)%2147483647
 n=(n*48271+salt*131+17389)%2147483647
 local lo,hi=n%65521,floor(n/65521)
 return ((lo*hi*43+lo*31991+hi*61981+11939)%2147483647)/2147483647
end
M.unit=unit
-- rough surface relief, coherent mounds, density-edge softness, vertical growth
local family={cirrus={.43,.22,.66,.82},cirrocumulus={.48,.56,.49,.86},
 cirrostratus={.14,.16,.73,.85},altocumulus={.42,.58,.52,.93},
 altostratus={.17,.19,.71,.92},stratus={.19,.20,.57,.90},
 stratocumulus={.50,.68,.51,1},cumulus={.55,.65,.39,.88},
 nimbostratus={.31,.38,.72,1},cumulonimbus={.70,.86,.36,1}}
-- Species overrides only where valid for the family. A smooth lens/veil is
-- not equivalent to a low-density cloud. Edge diffuseness and surface relief
-- are deliberately independent.
local species={
 cumulus={humilis={.28,.43,.38,.67},mediocris={.56,.68,.37,.96},congestus={.78,.90,.31,1.22},fractus={.86,.34,.59,.72}},
 altocumulus={stratiformis={.29,.48,.56,.85},floccus={.72,.52,.51,.97},castellanus={.65,.86,.35,1.30}},
 cirrocumulus={stratiformis={.29,.47,.57,.76},floccus={.74,.53,.55,.89},castellanus={.67,.83,.39,1.18}},
 cirrus={fibratus={.26,.15,.61,.78},uncinus={.42,.23,.57,.92},spissatus={.21,.25,.74,1.03},floccus={.66,.47,.58,.86}},
 cirrostratus={nebulosus={.07,.10,.80,.85},fibratus={.31,.20,.64,.92}},
 stratus={nebulosus={.08,.12,.61,.90},fractus={.72,.29,.58,.83}},
 stratocumulus={stratiformis={.38,.58,.54,.95},castellanus={.66,.85,.36,1.14},volutus={.24,.70,.44,.94}},
 cumulonimbus={calvus={.45,.81,.51,1.05},capillatus={.69,.85,.50,1.10}}}
-- Local condensation context at BIRTH. Use existing Director instability
-- signal, not viewer's current weather when GPU memory is reloaded. The
-- fair-weather lift estimate is bounded and explicitly procedural; no claim
-- to a fluid simulation. No lenticular classification without wave evidence.
function M.birthConvection(arch,humidity,wind,shape,seed,localConv)
 arch=arch or {}
 local h=clamp(finite(humidity,.55),0,1)
 local w=clamp(finite(wind,.3),0,1)
 local m=clamp(finite(shape,.5),0,1)
 -- Prefer source-local influence over the observer-local weather state.
 local synoptic=clamp(finite(localConv,finite(arch.convectiveEnergy,0)),0,1)
 local fair=(.08+.42*m)*(.58+.42*h)*(1-.28*w)
 return clamp(max(.78*synoptic,fair)+.14*(unit(seed,101)-.5),0,1)
end
function M.profile(name,o,seed)
 o=o or {};seed=finite(o.seed,seed or 1)
 local b=(species[name] and species[name][o.subtype]) or family[name]
 if not b then return nil end
 local h=clamp(finite(o.humidity,.60),0,1)
 local shear=clamp(finite(o.wind,finite(o.shear,.40)),0,1)
 local cover=clamp(finite(o.coverage,.5),0,1)
 local rough=clamp(b[1]+.20*(unit(seed,11)-.5)+.14*(shear-.4)+.09*(.60-h),.035,.96)
 local mound=clamp(b[2]+.23*(unit(seed,23)-.5)+.08*(h-.5),.05,.98)
 local soft=clamp(b[3]+.10*(unit(seed,37)-.5)+.05*(h-.5),.28,.86)
 return {rough=rough,mound=mound,soft=soft,vertical=clamp(b[4]*(.88+.24*unit(seed,51)),.55,1.38),
  erosion=clamp(.08+.51*rough+.12*(1-h),.08,.70),
  merge=clamp(.18+.52*h+.21*cover-.24*rough,.08,.91),
  humidity=h,shear=shear,subtype=o.subtype or 'standard',seed=seed}
end
function M.storm(seed,weather,shear)
 -- Synoptic heavy rain can remain smooth while convective storms exhibit
 -- embedded updraft relief. Keep variation tied to persistent birth inputs.
 local b=weather=='HEAVY_RAIN' and .29 or weather=='THUNDERSNOW' and .48 or .72
 local sh=clamp(finite(shear,.45),0,1)
 local rough=clamp(b+.25*(unit(seed,71)-.5)+.18*(sh-.45),.10,.94)
 return {rough=rough,warp=.52+.86*rough,branch=.64+.50*rough,
  radius=1.11-.24*rough,dry=.58+.74*rough}
end
return M
