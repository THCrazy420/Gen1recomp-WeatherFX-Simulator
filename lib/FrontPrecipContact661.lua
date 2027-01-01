-- S661. A contact is a point in the existing moving precipitation field.
-- Read the same owner and phase as WeatherState. Never substitute the nearest
-- cloud, a stronger neighbouring cell, or a dry observer's regional forecast.
local V=...
local M={_S661ContactTrial=false}
local Cells,World,State,Types
local frame,point,phase,flash={},{},{},{}
local function source(frame,mapId,channel)
  frame.cell,frame.passage,frame.channels=nil,nil,nil
  if not M._S661ContactTrial then return nil end
  State=State or V.require("WeatherState")
  if State.pinnedBy~="front_physical" or (State.directorAllows and not State.directorAllows(channel)) then return nil end
  Cells=Cells or V.require("StormCells")
  World=World or V.require("WeatherWorldSpace")
  Types=Types or V.require("Types")
  frame.ox,frame.oz=World.toWorld(0,0,mapId)
  frame.indoors=State._wasIndoors==true
  local q=Cells.peek()
  -- A physical channel may still be easing down after an exit or during a
  -- rebase. Stop new deposits until the actual source is known.
  if State._wasIndoors or not Cells.enabled() or not q or (q.precip or 0)<=.008
      or not q.weather or q.weather~=State._cellWeather then return frame end
  for _,c in ipairs(Cells.cells()) do
    if c.id==q.cellId and c.sourceKey==q.sourceKey and c.weather==q.weather then
      frame.cell=c
      -- Respect WeatherDirector severity substitutions (e.g. HAIL → SLEET).
      frame.channels=Types.get(State._frontLocalWeather or c.weather).ch
      if c.weather=="STORM" and State.passage552 and State.passage552() then
        frame.passage=V.require("StormPassage552")
      elseif c.weather=="DRAGONSTORM" and State.passage551 and State.passage551() then
        frame.passage=V.require("StormPassage551")
      end
      break
    end
  end
  return frame
end
function M.airModule()
  return V.require("FrontPrecipContact672")
end

function M.beginFrame(mapId)
  return source(frame,mapId,"intensity")
end

-- S671. Match the moving source used by _frontCompositePlan, even when
-- the player hides cloud drawing. Don't inherit a rendered altitude from
-- a previous camera frame, pooled descriptor, or earlier height setting.
local function band(f)
  if not f or not f.cell then return end
  local settings=V.require("Settings")
  if not settings.cloudHeightScale then return end
  local D=V.require("DistantWeather")
  local CA=V.require("CloudArchitecture")
  local items,n=D.items()
  local c=f.cell
  for i=1,n do
    local a=items[i]
    if a.id==c.id and a.sourceKey==c.sourceKey and a.weather==c.weather and a.cloudSeed==Cells.cloudSeed(c) then
      local family=CA.familyFor(a.cloudWeather or a.weather,{
        cloud=a.cloud,precip=a.precip,storm=math.max(a.lightning or 0,a.charge or 0),
        humidity=a.visualHumidity or .55,wind=a.gust or 0})
      local low=family=="cumulonimbus" and "nimbostratus" or family=="altostratus" and "stratocumulus" or family
      local q=CA.DECK_BANDS[low]
      if not q or q[2]<=q[1] then return end
      local h=settings.cloudHeightScale()
      -- Emit from the lower body, with the existing 30-unit spread cap.
      return q[1]*h,math.min(30,(q[2]-q[1])*h*.30)
    end
  end
end

function frame.band()
  local channels=frame.channels
  if channels and ((channels.rain or 0)>0 or (channels.snow or 0)>0 or (channels.hail or 0)>0) then
    return band(frame)
  end
end

function M.lightningBand(mapId,weather)
  -- A bolt can arrive independently of a particle update.
  local f=source(flash,mapId,"lightning")
  if f and f.cell and f.cell.weather==weather then return band(f) end
end

-- S672. Exact contacts and the bounded airborne field share the same
-- arbitration. Scratch records are consumed immediately by the caller.
local function column(x,z,coarse)
  local wx,wz=x+frame.ox,z+frame.oz
  -- At an overlap the observer and the landing can have different winners.
  -- Use the same arbitration and tie order as the simulation.
  local p
  if #Cells.cells()>1 then
    -- A dry owner cannot win a wet point. Skip the complete multi-owner
    -- arbitration for empty raster texels, never for an actual contact.
    if coarse and (Cells.influenceInto(frame.cell,wx,wz,point).precip or 0)<=.008 then return end
    p=Cells.sampleInto(wx,wz,point)
    if p.cellId~=frame.cell.id or p.sourceKey~=frame.cell.sourceKey then return end
  else
    p=Cells.influenceInto(frame.cell,wx,wz,point)
  end
  if (p.precip or 0)>.008 and frame.passage then
    if frame.cell.weather=="STORM" then
      -- Neither contacts nor the airborne raster use the wind, section
      -- name or gust normal. Clear any prior mixed-phase snow sample.
      local rain=frame.passage.sampleInto(frame.cell,wx,wz,phase,p,true)
      if rain==nil then return p end
      phase.rainFlux,phase.snowFlux=rain,nil
      return p,phase
    end
    return p,frame.passage.sampleInto(frame.cell,wx,wz,phase,p)
  end
  return p
end

-- The .008 supply floor matches WeatherState and the S553 column test.
function frame.accept(kind,x,z)
  if not frame.cell or (frame.channels[kind] or 0)<=0 then return false,0 end
  local p,s=column(x,z)
  if not p then return false,0 end
  local flux=p.precip or 0
  if s and kind=="rain" then flux=s.rainFlux or 0
  elseif s and kind=="snow" then flux=s.snowFlux or 0 end
  return flux>.008,flux
end

function frame.flux(x,z)
  if not frame.cell then return 0,0,0,0 end
  local p,s=column(x,z,true)
  if not p or (p.precip or 0)<=.008 then return 0,0,0,0 end
  local c=frame.channels
  local rain=(c.rain or 0)>0 and (s and (s.rainFlux or 0) or p.precip) or 0
  local snow=(c.snow or 0)>0 and (s and (s.snowFlux or 0) or p.precip) or 0
  local hail=(c.hail or 0)>0 and p.precip or 0
  local supply=rain
  if s and frame.cell.weather=="STORM" and (c.rain or 0)>0 and (p.cloud or 0)>0 then
    -- Same rain-lobe supply as StormFallstreaks550. Aloft water is never
    -- authorization for a splash, deposit, face hit or change in wetness.
    supply=math.max(rain,p.precip*math.max(p.downdraft or 0,p.rainFootprint or 0)*(1-(p.clearSlot or 0)))
  end
  return rain,snow,hail,supply
end

-- Lens intersections happen before the ordinary support collision branch.
-- A newly streamed particle can already be below a roof when it starts.
function frame.exposed(kind,x,y,z,SP,ctx)
  if not frame.accept(kind,x,z) then return false end
  if ctx and ctx.collisionEnabled and SP and SP.surfaceAt then
    local top,material=SP.surfaceAt(ctx,x,z)
    if material=="raised" and top and y<top then return false end
  end
  return true
end

-- Sparse additional splashes are support samples, never permission to wet
-- bare ground through a roof, a canopy or an unknown streamed map.
function frame.splash(SP,ctx,x,z,size,mark)
  if not (ctx and ctx.collisionEnabled and SP and SP.surfaceAt and frame.accept("rain",x,z)) then return false end
  local y,kind,class,art,_,region=SP.surfaceAt(ctx,x,z)
  if not y or kind=="raised" or kind=="tree" or (not region and kind~="water" and kind~="ice") then return false end
  return mark(x,y,z,size,kind,class,art)
end
return M
