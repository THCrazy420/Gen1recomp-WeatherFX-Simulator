-- Wind-aligned, irregular rolls in an established regional Stratocumulus
-- bank. Deform the parent 3-D field vertically, inside the same material
-- box and horizontal footprint. Both packed ages use one formation chart.
local V = ...
local bank = V.require("RegionalScBank542")
local chart = V.require("RegionalStratocumulus541")
local M = {}
local min,max = math.min,math.max
-- First nine array slots hold the shared S542 source-column parameters.
-- Keep the hot per-column state in the same contiguous Lua array.
local BOTTOM,TOP,BELOW,BODY,ABOVE,WATER,WEIGHT = 10,11,12,13,14,15,16
local LOWER_CELL,UPPER_CELL = 17,18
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
      for i=10,18 do r[i]=nil end
    end
  else
    r={lo,hi,g,u,v,wet,base,roof,gain,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil}
  end
  if wet<=0 then return r end
  local p=tile.field.p
  local bend = bank.layerNoise(p,1.73*u,2.14*v,397)-.5
  local stagger = bank.layerNoise(p,2.57*u,1.69*v,419)-.5
  local broad = chart.rollInterior(p,2.46*u+.48*stagger,5.05*v+.78*bend)
  local shoulder = chart.rollInterior(p,4.38*u+.76*bend,7.16*v+.91*stagger)
  -- Broad lobes set the underside, with smaller, staggered shoulders inside
  -- them. The intervening saddles retain a thinner continuous common deck.
  local roll = .77*broad+.23*shoulder
  local crest = smooth((roll-.07)/.82)
  local relief=.52+.88*bank.layerNoise(p,.47*u,.58*v,463)
  local bottomMove = (.49-1.03*crest)*wet*relief
  local topMove = (.18*crest-.075)*wet*relief
  local b = min(roof-.15,max(-.88,base+bottomMove))
  local t = max(b+.15,min(.89,roof+topMove))
  r[BOTTOM],r[TOP]=b,t
  r[BELOW]=(base+1)/(b+1)
  r[BODY]=(roof-base)/(t-b)
  r[ABOVE]=(1-roof)/(1-t)
  -- Concentrate moisture inside bulges and dilute the channels. The
  -- transfer leaves zero and full density fixed, avoiding a clipped plateau.
  r[WATER]=(crest-.42)*.76*wet*relief
  -- Smaller moisture cells inside a mature roll subtend several degrees
  -- at close range. Their axes follow the formation wind, not the viewer.
  -- Use the same pattern at two heights, with slight shear. This gives
  -- sloping cellular shoulders inside the broader connected water cloud.
  local cu = 9.3*(u-phase*.022)+1.37*bend+.62*stagger
  local cv = 14.1*v+1.52*stagger-.84*bend
  r[LOWER_CELL]=chart.rollInterior(p,cu,cv)
  r[UPPER_CELL]=chart.rollInterior(p,cu+.24,cv-.31)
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
  local cell=r[LOWER_CELL]+(r[UPPER_CELL]-r[LOWER_CELL])*height
  local structure=2*smooth((cell-.12)/.76)-1
  -- Only exchange water in an already occupied bank interior. Interstices
  -- retain a connected layer. No local extinction or exposure override.
  local wet=r[6]*smooth((bulk-.18)/.23)
  local capacity=structure>0 and .82*(1-bulk) or .63*(bulk-.18)
  return bulk+wet*structure*capacity
end

local folds
local function evaluators(tile)
  if tile._s546ShearedFolds then
    if not folds then folds=V.require('RegionalScFold546') end
    return folds.column,folds.density
  end
  return column,sampleColumn
end

function M.fieldAt(tile,x,y,z,phase)
  local makeColumn,evaluate=evaluators(tile)
  return evaluate(tile,makeColumn(tile,x,z,phase),y,phase)
end
function M.sample(tile,x,y,z,phase)
  local gx,gz=tile.ix+.5+.71*x,tile.iz+.5+.71*z
  local weight=chart.weight(tile,gx,gz)
  if weight==0 then return 0 end
  return weight*M.fieldAt(tile,gx,y,gz,phase)
end
function M.columns(tile,width,height,phase,first,last,grid)
  local q=tile.columns
  if q and q.sculpt545 and q.sheared==tile._s546ShearedFolds and q.width==width and q.height==height and q.phase==phase then return q end
  local makeColumn,evaluate=evaluators(tile)
  q=grid or {sculpt545=true,sheared=tile._s546ShearedFolds,evaluate=evaluate,width=width,height=height}
  q.phase=phase
  -- A partial build is private to this entry. Publish the cache only
  -- after its final row so other sampler calls cannot read stale columns.
  local k=((first or 1)-1)*width*1
  for j=first or 1,last or height do
    local z=tile.iz+.5+.71*((2*j-1)/height-1)
    for i=1,width do
      local x=tile.ix+.5+.71*((2*i-1)/width-1)
      -- Weight belongs to the regional chart, independent of age.
      -- Only the internal scheduler passes a completed A grid for B.
      local previous=q[k+1]
      local weight=previous and previous[WEIGHT] or chart.weight(tile,x,z)
      if weight>0 then
        local r=makeColumn(tile,x,z,phase,previous)
        r[WEIGHT]=weight
        q[k+1]=r
      end
      k=k+1
    end
  end
  if not last or last==height then tile.columns=q end
  return q
end
function M.sampleColumn(tile,q,index,y)
  local r=q[index]
  if not r then return 0 end
  return r[WEIGHT]*q.evaluate(tile,r,y,q.phase)
end
return M
