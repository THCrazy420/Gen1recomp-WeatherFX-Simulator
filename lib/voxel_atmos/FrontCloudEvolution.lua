-- Weather FX 8.5.7 SHADOW-S17 PRIVATE experimental cumulonimbus evolution.
-- Physically inspired kinematic cloud morphology, NOT a Navier-Stokes atmosphere.
-- This changes the geometry of a real VDB density field and retains independent
-- entrained/detached fragments. Neither camera nor map name affects the update.
local M = {}
local sin,cos,sqrt,exp,abs,min,max,ceil=math.sin,math.cos,math.sqrt,math.exp,math.abs,math.min,math.max,math.ceil
local PI=math.pi
local function clamp(v,a,b) return max(a,min(b,v)) end
local function hash(n) return (sin(n*127.1+13.27)*43758.5453123)%1 end
local function eased(current,target,speed) return current+(target-current)*(1-exp(-speed)) end
local function normalize(x,z)
  local len=sqrt(x*x+z*z)
  if len<1e-4 then return 0,1 end
  return x/len,z/len
end
local function seedValue(owner)
  return tonumber(owner.morphSeed) or (tonumber(owner.field) or 2)*137.0+(tonumber(owner.yaw) or 0)*731.0
end
function M.new(owner,now)
  local s=seedValue(owner)
  return {lastTime=now,birthTime=now,age=0,seed=s,
    baseWindX=0,baseWindZ=0,upperWindX=0,upperWindZ=0,
    shearX=0,shearZ=0,phase=hash(s+1)*6.28318530718,
    erosion=.025,entrainment=0,humidity=.65,windX=0,windZ=1,
    nextEmission=ceil((6.0+hash(s+2)*3.0)*2)/2,emissions=0,fragments={}}
end
function M.update(owner,now,env)
  now=tonumber(now) or 0
  if owner.evolution==nil then owner.evolution=M.new(owner,now) end
  local e=owner.evolution
  local prev=e.lastTime or now
  if now<=prev then return e end
  -- S22: adaptive, event-aware catch-up. 120 giant steps silently lost
  -- emissions (323 expected versus 120 after one hour), and misplaced all
  -- wisps born during that gap. Step to each birth/death deadline explicitly.
  -- Bounded work does NOT advance lastTime past unprocessed history: a rare
  -- excessive gap is completed on later updates, never silently discarded.
  local elapsed=now-prev
  local remaining=elapsed
  local maxStep=(elapsed<=60) and .5 or min(30,max(.5,elapsed/120))
  local steps=0
  while remaining>0.000001 and steps<8192 do
    steps=steps+1
    local dt=min(remaining,maxStep)
    local available=(#e.fragments<3)
    local strength0=clamp(tonumber(env and env.strength) or .4,0,1.6)
    local canEmit=available and (not env or env.emit~=false) and strength0>.08 and (tonumber(env and env.crossHalf) or 0)>2
    if canEmit then
      local toEmission=e.nextEmission-e.age
      if toEmission>0.000001 then dt=min(dt,toEmission) end
    end
    for _,f in ipairs(e.fragments) do
      local untilDeath=ceil(f.life*2)/2-f.age
      if untilDeath>0.000001 then dt=min(dt,untilDeath) end
    end
    -- Avoid a zero-duration loop after a floating-point boundary crossing.
    if dt<0.000001 then dt=min(remaining,0.000001) end
    e.age=e.age+dt
    e.lastTime=prev+(elapsed-remaining)+dt
    remaining=remaining-dt
  local inputX=tonumber(env and env.windX) or tonumber(env and env.dirX) or 0
  local inputZ=tonumber(env and env.windZ) or tonumber(env and env.dirZ) or 1
  inputX,inputZ=normalize(inputX,inputZ)
  local strength=clamp(tonumber(env and env.strength) or 0.4,0,1.6)
  local humidity=clamp(tonumber(env and env.humidity) or 0.65,.03,1)
  local convective=clamp(tonumber(env and env.convective) or 0.7,0,1)
  -- Long relaxation avoids instant direction changes when gust/wind settings move.
  local breeze=1.15+2.65*strength
  e.baseWindX=eased(e.baseWindX,inputX*breeze,dt/11)
  e.baseWindZ=eased(e.baseWindZ,inputZ*breeze,dt/11)
  local skew=(hash(e.seed+4)-.5)*.58+(.12+.34*strength)
  local sn,cs=sin(skew),cos(skew)
  local targetTopX=(inputX*cs-inputZ*sn)*breeze*(1.35+.54*strength)
  local targetTopZ=(inputZ*cs+inputX*sn)*breeze*(1.35+.54*strength)
  e.upperWindX=eased(e.upperWindX,targetTopX,dt/14)
  e.upperWindZ=eased(e.upperWindZ,targetTopZ,dt/14)
  local maxShear=min(tonumber(env and env.crossHalf) or 300,tonumber(env and env.alongHalf) or 300)*.22
  maxShear=max(8,maxShear)
  e.shearX=clamp(e.shearX*exp(-dt/90)+(e.upperWindX-e.baseWindX)*dt*.60,-maxShear,maxShear)
  e.shearZ=clamp(e.shearZ*exp(-dt/90)+(e.upperWindZ-e.baseWindZ)*dt*.60,-maxShear,maxShear)
  e.phase=e.phase+dt*(.019+.018*strength)
  -- Moist/dynamic growth resists entrainment. Erosion is a density-support
  -- field, never a global alpha slider or a frame-to-frame atlas replacement.
  local erodeTarget=.025+(.12*(1-humidity)+.045*strength)*(1-.48*convective)
  e.erosion=eased(e.erosion,erodeTarget,dt/23)
  e.entrainment=eased(e.entrainment,clamp((1-humidity)*.60+strength*.24,0,1),dt/17)
  e.humidity=eased(e.humidity,humidity,dt/12)
  e.windX,e.windZ=normalize(e.upperWindX+inputX*.20,e.upperWindZ+inputZ*.20)
  for i=#e.fragments,1,-1 do
    local f=e.fragments[i]
    f.age=f.age+dt
    f.x=f.x+e.upperWindX*dt*(f.ice and 1.0 or .72)
    f.z=f.z+e.upperWindZ*dt*(f.ice and 1.0 or .72)
    f.y=f.y+dt*((f.ice and -.09 or -.22)+(hash(e.seed+f.serial)-.5)*.12)
    if f.age>=f.life then table.remove(e.fragments,i) end
  end
  -- Each emitted fragment has its own world position, creation time, and life.
  -- It can survive after the sampled source edge has thinned away.
  if e.age>=e.nextEmission and #e.fragments<3 and (not env or env.emit~=false) and strength>.08 and (tonumber(env and env.crossHalf) or 0)>2 then
    e.emissions=e.emissions+1
    local ix=e.emissions
    local fseed=e.seed+ix*11.73
    local ch=max(8,tonumber(env.crossHalf) or 300)
    local ah=max(8,tonumber(env.alongHalf) or 300)
    local ice=(ix%3~=0)
    local side=(hash(fseed+3)-.5)*.52
    local originX=tonumber(env.cx) or 0
    local originZ=tonumber(env.cz) or 0
    local dx=e.windX*ch*(.12+.20*hash(fseed))-(e.windZ*ch)*side
    local dz=e.windZ*ah*(.12+.20*hash(fseed))+(e.windX*ah)*side
    local low=tonumber(env.lowTop) or 40
    local high=tonumber(env.stormTop) or (low+240)
    local f={x=originX+dx,y=ice and (high-(high-low)*(.11+.11*hash(fseed+8))) or (low+(high-low)*.17),
      z=originZ+dz,ice=ice,age=0,life=18+18*hash(fseed+1),
      size=clamp(min(ch,ah)*(.08+.055*hash(fseed+2)),18,110),serial=ix}
    e.fragments[#e.fragments+1]=f
    e.nextEmission=ceil((e.age+7.5+6*hash(fseed+5))*2)/2
  end
  end -- event-aware catch-up
  e.catchupRemaining=max(0,now-(e.lastTime or now))
  return e
end
function M.wispParams(e)
  local ws={ {0,0,0,0},{0,0,0,0},{0,0,0,0} }
  local size={0,0,0}
  if not e then return ws,size end
  for i=1,math.min(3,#e.fragments) do
    local f=e.fragments[i]
    local fade=clamp(f.age/3,0,1)*clamp((f.life-f.age)/8,0,1)
    ws[i]={f.x,f.y,f.z,fade*(f.ice and .75 or .55)}
    size[i]=f.size
  end
  return ws,size
end
function M.snapshot(e)
  local out={}
  if not e then return out end
  for _,k in ipairs({'age','shearX','shearZ','erosion','entrainment','humidity','windX','windZ','emissions','nextEmission'}) do out[k]=e[k] end
  out.fragments={}
  for i,f in ipairs(e.fragments) do out.fragments[i]={x=f.x,y=f.y,z=f.z,age=f.age,life=f.life,size=f.size,serial=f.serial} end
  return out
end
return M
