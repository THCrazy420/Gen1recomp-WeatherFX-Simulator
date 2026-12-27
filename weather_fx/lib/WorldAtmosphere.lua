-- S204 PRIVATE RESEARCH: persistent region-scale 2.5D air-mass prototype.
-- NOT release physics, CFD, a new public mode, or a replacement for 3D cloud
-- density. The only normal entry is WeatherDirector's 3D Fronts update;
-- with this manual gate false, no extra simulation/forecast/state is enabled.
-- World state is entirely independent of the camera and observer's weather.
local V=...
local M={_S202FrontFieldManualTrial=false}
local mod=V.mod
local sqrt,exp,sin,cos=math.sqrt,math.exp,math.sin,math.cos
local function clamp(v,a,b) return math.max(a,math.min(b,tonumber(v) or a)) end
local function smooth(v) v=clamp(v,0,1);return v*v*(3-2*v) end
local function hash(k,salt)
  local h=104729+salt*8191
  for i=1,#k do h=(h*131+k:byte(i)+17)%2147483629 end
  return (h%1000003)/1000003
end
-- Physical advisory grid, distinct from the Pokegear display's region.at.
-- 1 unit is an abstract synoptic grid interval, not a screen pixel or km.
-- Anchors are provisional: future WeatherWorldSpace georeferencing must replace
-- them without changing existing world cloud IDs or map-marker coordinates.
local XY={
 NEW_BARK={0,9},CHERRYGROVE={-2,9},VIOLET={-4,8},AZALEA={-4,11},
 GOLDENROD={-7,10},ECRUTEAK={-7,7},OLIVINE={-10,8},CIANWOOD={-13,8},
 MAHOGANY={-3,5},BLACKTHORN={0,5},MT_SILVER={8,7},
 PALLET={11,12},VIRIDIAN={11,10},PEWTER={11,7},CERULEAN={16,5},
 VERMILION={16,10},LAVENDER={20,8},CELADON={14,8},FUCHSIA={15,12},
 SAFFRON={16,8},CINNABAR={11,13},INDIGO={9,6},
}
local records={}
local clock=0
local subsecond=0
local initialized=false
local regionsRef=nil
local function newRecord(r)
  local h=hash(r.id,1)
  local q={id=r.id,low={},mid={},high={},x=XY[r.id][1],z=XY[r.id][2]}
  for i,layer in ipairs({q.low,q.mid,q.high}) do
    layer.temperature=17-5*(i-1)+4*(h-.5)
    layer.moisture=clamp(.48+.16*(hash(r.id,i+5)-.5),.08,.96)
    layer.pressure=1015-1.1*(i-1)+2*(hash(r.id,i+11)-.5)
    layer.vx=.27+.08*i
    layer.vz=.03+.035*i
    layer.cloud=0
  end
  return q
end
local function ensure(regions)
  if initialized then return end
  assert(type(regions)=='table','S202 needs physical region graph')
  for _,r in ipairs(regions) do
    assert(XY[r.id],'missing S202 synoptic anchor '..tostring(r.id))
    assert(type(r.neighbours)=='table','S202 requires FrontTopology graph')
    records[r.id]=newRecord(r)
  end
  assert(#regions==22,'S202 provisional 22-region world only')
  regionsRef=regions;initialized=true
end
function M.enabled() return M._S202FrontFieldManualTrial==true end
function M.reset()
  records={};clock=0;subsecond=0;initialized=false;regionsRef=nil
end
-- A traveling, finite-width frontal boundary is an INPUT to the prototype
-- field. Its wake, convergence, moisture and temperature are evaluated at
-- region coordinates, never at the camera. Phase wraps only OFF the grid.
-- Other atmospheric scalars are transported using upwind neighbor exchange.
-- S204: a finite wake, not an endless step-function air-mass replacement.
-- In S203, once the front passed x it left cold=1 until the 3000-second
-- wrap. That synchronously removed cooling from EVERY previously crossed
-- region on the same frame. The wake now recovers BEFORE the next front starts
-- off the west edge; physical cloud, humidity and surface temperature follow
-- their existing relaxation rates rather than teleporting.
--
-- The 3000s return is an off-world spawn boundary, NOT a storm/cloud reset:
-- the leading and trailing tails have both left all 22 physical region anchors
-- before its new cycle begins. The front serial increments only off-world.
local FRONT_PERIOD=3000
local FRONT_ORIGIN=-37
local FRONT_TRAVEL=73
local FRONT_WAKE_BEGIN=4
local FRONT_WAKE_END=13
local function frontFor(x,t)
  local serial=math.floor(t/FRONT_PERIOD)
  local u=(t%FRONT_PERIOD)/FRONT_PERIOD
  local frontX=FRONT_ORIGIN+FRONT_TRAVEL*u
  local behind=frontX-x
  -- Extinguish weak residual lift beyond the finite trailing cloud bank.
  -- Otherwise the Gaussian still has ~0.55% intensity at the eastern edge
  -- when the next front starts, producing a synchronous source discontinuity.
  local lift=exp(-(.5*(x-frontX)/3.5)^2)
      *(1-smooth((behind-9)/7))
  local leading=smooth((behind+1.5)/5.5)
  local recovery=1-smooth((behind-FRONT_WAKE_BEGIN)/(FRONT_WAKE_END-FRONT_WAKE_BEGIN))
  local cold=leading*recovery
  return lift,cold,serial,frontX,behind
end
local function frontStage(behind)
  -- Semantic phases are for world-authoritative diagnostic/forecast use;
  -- no extra sky cloud or rain entity is spawned here.
  if behind < -9 then return 'distant'
  elseif behind < -3.5 then return 'approaching'
  elseif behind < 2.5 then return 'leading_edge'
  elseif behind < 5 then return 'core'
  elseif behind < FRONT_WAKE_END then return 'clearing'
  else return 'departed' end
end
local function step(regions,seconds)
  local nextState={}
  for _,r in ipairs(regions) do
    local self=records[r.id]
    local lift,cold=frontFor(self.x,clock)
    local nxt={}
    local levelNames={'low','mid','high'}
    for li,name in ipairs(levelNames) do
      local old=self[name]
      local h=hash(r.id,3+li)
      local summer=2.5*sin(.00075*clock+self.z*.21)
      local baseT=17-5*(li-1)+4*(h-.5)+summer
      local targetT=baseT-(6.0-1.0*li)*cold
      local targetQ=.44+.075*sin(clock*.0011+self.z*.16)
          +lift*(.25-.045*(li-1))
      local targetP=1017-1.1*(li-1)-7.2*lift+1.4*(cold-.5)
      -- A bounded, repeatable wind profile; separate low/mid/high velocities
      -- are not aliases of the player's gust channel. Pressure gradients
      -- from adjacent regions steer the horizontal flow.
      local pgx,pgz=0,0
      local upQ,upT,upW=0,0,0
      for _,neighborId in ipairs(r.neighbours) do
        local other=records[neighborId]
        local otherL=other[name]
        local dx,dz=self.x-other.x,self.z-other.z
        local d2=math.max(1,dx*dx+dz*dz)
        local inv=1/sqrt(d2)
        local dp=(old.pressure-otherL.pressure)
        pgx=pgx+dp*dx/d2
        pgz=pgz+dp*dz/d2
        local coming=math.max(0,(old.vx*dx+old.vz*dz)*inv)
        local w=coming*inv
        upQ=upQ+w*(otherL.moisture-old.moisture)
        upT=upT+w*(otherL.temperature-old.temperature)
        upW=upW+w
      end
      local relax=.0035
      local advect=.010
      local nx=clamp(.25+li*.12+.13*pgx+lift*(.05+.29*(li-1)),-1.5,1.5)
      local nz=clamp(.10+li*.035+.13*pgz+lift*(-.05+.17*(li-1)),-1.5,1.5)
      local temperature=old.temperature+seconds*(relax*(targetT-old.temperature)+advect*upT)
      local pressure=old.pressure+seconds*(.005*(targetP-old.pressure))
      local moisture=old.moisture+seconds*(.006*(targetQ-old.moisture)+advect*upQ)
      -- Simplified saturation and condensate removal; source moisture and
      -- uplift create cloud rather than a preselected RAIN label creating RH.
      local saturationLimit=clamp(.47+.013*temperature,.32,.88)
      local excess=math.max(0,moisture-saturationLimit)
      moisture=clamp(moisture-seconds*.007*excess,.04,.99)
      local cloud=clamp(excess*3.4+lift*(li==1 and .20 or .31),0,1)
      nxt[name]={temperature=temperature,moisture=moisture,pressure=pressure,
        vx=old.vx+seconds*.015*(nx-old.vx),
        vz=old.vz+seconds*.015*(nz-old.vz),cloud=cloud}
    end
    nextState[r.id]=nxt
  end
  for _,r in ipairs(regions) do
    local s=records[r.id];local n=nextState[r.id]
    s.low=n.low;s.mid=n.mid;s.high=n.high
  end
end
function M.update(dt,regions)
  if not M.enabled() then return false end
  ensure(regions)
  dt=clamp(dt,0,.25)
  subsecond=subsecond+dt
  while subsecond>=1-1e-8 do
    subsecond=subsecond-1;clock=clock+1;step(regions,1)
  end
  return true
end
function M.climateFor(regionId)
  if not M.enabled() or not initialized then return nil end
  local r=records[regionId];if not r then return nil end
  local low,mid,high=r.low,r.mid,r.high
  local shear=clamp(sqrt((high.vx-low.vx)^2+(high.vz-low.vz)^2)/1.4,0,1)
  local lift,cold,serial,position,behind=frontFor(r.x,clock)
  local saturation=clamp((low.cloud+mid.cloud+high.cloud)/3,0,1)
  local moisture=clamp((low.moisture+mid.moisture+high.moisture)/3,0,1)
  local rain=clamp((low.cloud*.45+mid.cloud*.55)*lift*.9 + math.max(0,moisture-.69)*1.1,0,1)
  local lapse=clamp((low.temperature-high.temperature-6)/10,0,1)
  local storm=clamp(lift*(.30+.40*shear+.20*lapse)+rain*.25,0,1)
  return {temperature=low.temperature,pressure=low.pressure,humidity=low.moisture,
    shear=shear,windLowX=low.vx,windLowZ=low.vz,
    windMidX=mid.vx,windMidZ=mid.vz,windHighX=high.vx,windHighZ=high.vz,
    cloudLow=low.cloud,cloudMid=mid.cloud,cloudHigh=high.cloud,
    precipitation=rain,stormPotential=storm,frontalLift=lift,coldAir=cold,
    frontId=serial,frontPosition=position,frontDistance=behind,
    frontPhase=frontStage(behind),frontWake=cold,age=clock}
end
function M.forecast(regionId)
  local c=M.climateFor(regionId)
  if not c then return nil end
  local cold=c.temperature<=1.5
  if c.precipitation>.18 then
    if cold then return (c.precipitation>.65 and 'BLIZZARD' or 'SNOW_LIGHT') end
    if c.stormPotential>.56 then return 'STORM' end
    return c.precipitation>.52 and 'RAIN_HEAVY' or 'RAIN_LIGHT'
  end
  if c.cloudLow>.60 and c.humidity>.77 then return 'FOG' end
  return 'CLEAR'
end
function M.clock() return clock end
-- A single v2 snapshot protects the atmospheric clock and all three decks
-- against torn/bit-corrupted writes. Fronts's legacy weather-category save
-- remains a separate channel, so this is NOT a multi-key transaction.
-- Read S202/S203 v1 saves and dual-write a legacy v1 compatibility mirror
-- for safe rollback, while v2 stays authoritative for this version. The
-- two keys are NOT atomic together; v2 checksum rejects torn v2 snapshots.
local function checksum(payload)
  local h=1469597
  for i=1,#payload do h=(h*131+payload:byte(i)+17)%2147483629 end
  return tostring(h)
end
function M.persist()
  if not M.enabled() or not initialized then return false end
  local rows={'v2',tostring(clock),string.format('%.9f',subsecond)}
  for _,r in ipairs(regionsRef) do
    local s=records[r.id]; local row={r.id}
    for _,name in ipairs({'low','mid','high'}) do
      local L=s[name]
      for _,key in ipairs({'temperature','moisture','pressure','vx','vz','cloud'}) do
        row[#row+1]=string.format('%.9g',L[key])
      end
    end
    rows[#rows+1]=table.concat(row,',')
  end
  local payload=table.concat(rows,';')
  local ok=pcall(function()
    mod.save:set('s204FrontFieldV2',payload..';'..checksum(payload))
    -- Older S202/S203 code can read the last complete time/decks after a
    -- rollback. Never treat this unchecked mirror as a fallback when a v2
    -- snapshot exists but fails integrity verification.
    mod.save:set('s202FrontFieldV1','v1'..payload:sub(3))
  end)
  return ok
end
-- Transactional in-memory validation: construct a full candidate before
-- mutating any live region, clock, or subsecond state. Missing/corrupt save
-- leaves M uninitialized after the caller's S203 slot-boundary reset.
function M.restore(regions)
  if not M.enabled() then return false end
  local ok,packed=pcall(function() return mod.save:get('s204FrontFieldV2',nil) end)
  if not ok then return false end
  local mode='v2'
  if packed==nil then
    mode='v1'
    ok,packed=pcall(function() return mod.save:get('s202FrontFieldV1',nil) end)
    if not ok then return false end
  end
  if type(packed)~='string' or #packed>60000 then return false end
  if mode=='v2' then
    local payload,signature=packed:match('^(.*);(%d+)$')
    if not payload or checksum(payload)~=signature then return false end
    packed=payload
  end
  local items={}
  for item in packed:gmatch('[^;]+') do items[#items+1]=item end
  if items[1]~=mode or #items~=#regions+3 then return false end
  local t,u=tonumber(items[2]),tonumber(items[3])
  if not t or t~=t or t==math.huge or t<0 or t>1e9 or t%1~=0
     or not u or u~=u or u<0 or u>=1 then return false end
  local candidate={}
  local limits={temperature={-100,70},moisture={0,1},pressure={800,1150},
     vx={-5,5},vz={-5,5},cloud={0,1}}
  for i,r in ipairs(regions) do
    local vals={};for part in items[i+3]:gmatch('[^,]+') do vals[#vals+1]=part end
    if vals[1]~=r.id or #vals~=19 then return false end
    local entry=newRecord(r);local ix=2
    for _,name in ipairs({'low','mid','high'}) do
      for _,key in ipairs({'temperature','moisture','pressure','vx','vz','cloud'}) do
        local v=tonumber(vals[ix]);local range=limits[key]
        if not v or v~=v or v<range[1] or v>range[2] then return false end
        entry[name][key]=v;ix=ix+1
      end
    end
    candidate[r.id]=entry
  end
  records=candidate;regionsRef=regions;initialized=true;clock=t;subsecond=u
  return true
end
return M
