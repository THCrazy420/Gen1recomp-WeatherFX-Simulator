-- Wind-aligned, irregular rolls in an established regional Stratocumulus
-- bank. Deform the parent 3-D field vertically, inside the same material
-- box and horizontal footprint. Both packed ages use one formation chart.
local V = ...
local bank = V.require("RegionalScBank542")
local chart = V.require("RegionalStratocumulus541")
local min,max = math.min,math.max
-- First nine array slots hold the shared S542 source-column parameters.
-- Keep the hot per-column state in the same contiguous Lua array.
local BOTTOM,TOP,BELOW,BODY,ABOVE,WATER = 10,11,12,13,14,15
local LOWER_CELL,MID_CELL,UPPER_CELL = 17,18,19
local function smooth(x)
  x = min(1,max(0,x))
  return x*x*(3-2*x)
end

local function column(tile,x,z,phase,reuse)
  -- Reserve the complete record once. B can replace A in the same
  -- private array after the last A slice has been packed.
  local lo,hi,g,u,v,wet,base,roof,gain=bank.columnParameters(tile,x,z,phase)
  local r=reuse
  if r then
    r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9]=lo,hi,g,u,v,wet,base,roof,gain
    if wet<=0 then
      for i=10,19 do r[i]=nil end
    end
  else
    r={lo,hi,g,u,v,wet,base,roof,gain,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil}
  end
  if wet<=0 then return r end
  local p=tile.field.p
  local bend = bank.layerNoise(p,1.73*u,2.14*v,397)-.5
  local stagger = bank.layerNoise(p,2.57*u,1.69*v,419)-.5
  -- S546: the prevailing wind organizes the bank, but a single roll does
  -- not extend through every neighboring updraft. The slowly varying chart
  -- turns the short shoulders through the longer, connected body.
  local along = u+.36*bend
  local across = v+.29*stagger
  local body = bank.layerNoise(p,2.73*along+1.06*across,3.87*across-.68*along,151)
  local saddle = chart.rollInterior(p,2.31*along+.43*across,3.65*across-.37*along)
  local pocket = bank.layerNoise(p,5.14*along-1.48*across,4.42*across+2.02*along,203)
  -- Finite, oblique shoulders break the edge of each larger lobe. Their
  -- frequency and local orientation differ from the broad roll axes.
  local shoulder=chart.rollInterior(p,4.16*along-2.33*across+.74*bend,
                                      4.39*across+2.71*along+.81*stagger)
  local crest = smooth((.37*body+.19*saddle+.19*pocket+.25*shoulder-.14)/.70)
  local relief=.52+.88*bank.layerNoise(p,.47*u,.58*v,463)
  local bottomMove = (.43-.91*crest)*wet*relief
  local topMove = (.15*body+.13*pocket-.11)*wet*relief
  local b = min(roof-.15,max(-.88,base+bottomMove))
  local t = max(b+.15,min(.89,roof+topMove))
  r[BOTTOM],r[TOP]=b,t
  r[BELOW]=(base+1)/(b+1)
  r[BODY]=(roof-base)/(t-b)
  r[ABOVE]=(1-roof)/(1-t)
  -- Concentrate moisture inside bulges and dilute the channels. The
  -- transfer leaves zero and full density fixed, avoiding a clipped plateau.
  r[WATER]=(crest-.42)*.76*wet*relief
  -- Sample an inclined cell at three levels. Neighboring heights share
  -- the same continuous formation chart, while the middle and upper lobes
  -- move across the lower lobe. This limits vertical coherence inside the
  -- layer without changing the ray marcher or filtering its silhouette.
  local cu=8.1*(u-.022*phase)+2.45*v+1.31*bend
  local cv=10.2*v-2.24*(u-.022*phase)+1.39*stagger
  local su=.52+.62*stagger
  local sv=.32+.51*bend
  r[LOWER_CELL]=chart.rollInterior(p,cu,cv)
  r[MID_CELL]=chart.rollInterior(p,cu+su,cv-sv)
  r[UPPER_CELL]=bank.layerNoise(p,cu+2*su,cv-2*sv,231)
  return r
end

local function sampleColumn(tile,r,y,phase)
  local sourceY=y
  if r[BOTTOM] then
    if y<=r[BOTTOM] then sourceY=-1+(1+y)*r[BELOW]
    elseif y<r[TOP] then sourceY=r[7]+(y-r[BOTTOM])*r[BODY]
    else sourceY=1-(1-y)*r[ABOVE] end
  end
  local raw=bank.densityFromColumn(tile,sourceY,phase,r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9])
  if not r[BOTTOM] then return raw end
  local bulk=raw+raw*(1-raw)*r[WATER]
  if bulk<=.18 then return bulk end
  local height=smooth((y-r[BOTTOM])/(r[TOP]-r[BOTTOM]))
  local lower=r[LOWER_CELL]+(r[MID_CELL]-r[LOWER_CELL])*min(1,2*height)
  local cell=lower+(r[UPPER_CELL]-r[MID_CELL])*max(0,2*height-1)
  local structure=2*smooth((cell-.14)/.72)-1
  -- Only exchange water in an already occupied bank interior. Interstices
  -- retain a connected layer. No local extinction or exposure override.
  local wet=r[6]*smooth((bulk-.18)/.23)
  local capacity=structure>0 and .82*(1-bulk) or .63*(bulk-.18)
  return bulk+wet*structure*capacity
end

return {column=column, density=sampleColumn}
