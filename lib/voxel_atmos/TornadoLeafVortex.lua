-- Real existing WorldPrecip leaves follow the dominant live world-space tornado.
-- No cloned sprite population, camera parenting, gameplay/host mutation or
-- per-grain temporary tables. Host WorldPrecip still performs swept collision.
local M={}
local sqrt,abs,min,max=math.sqrt,math.abs,math.min,math.max
local function finite(n)return type(n)=='number' and n==n and abs(n)<1e9 end
local function clamp(n,lo,hi)return max(lo,min(hi,n)) end
local VORTEX_LIFE_LEASE=45.0
function M.steer(grain,i,active,dt)
  if type(active)~='table' or not finite(dt) or dt<=0
      or (grain.kind and grain.kind[i]~=3) then return false end
  local x,y,z=grain.x[i],grain.y[i],grain.z[i]
  if not (finite(x) and finite(y) and finite(z)) then return false end
  -- An overlapping outbreak must not flick the leaf toward whichever funnel
  -- happens to be first in the active array. Use the nearest eligible, mature,
  -- locally-visible vortex, independent of the order the tornadoes spawned.
  local closest=nil;local best=78*78;local ground,ageWeight
  for j=1,min(#active,4) do
    local r=active[j]
    if r and not r.offscreen and r.stage~='rope' and finite(r.x) and finite(r.z) then
      local bottom=tonumber(r.groundY) or 0
      local formation=tonumber(r.formation) or 8
      local ready=(r.stage=='forming')
        and clamp(((tonumber(r.age) or 0)/max(1,formation)-.65)/.35,0,1) or 1
      local dx,dz=r.x-x,r.z-z;local d2=dx*dx+dz*dz
      if ready>.001 and y>=bottom-4 and y<bottom+230 and d2<best then
        closest=r;best=d2;ground=bottom;ageWeight=ready
      end
    end
  end
  if not closest then return false end
  local dist=sqrt(max(.01,best))
  local dx,dz=(closest.x-x)/dist,(closest.z-z)/dist
  local contact=clamp((78-dist)/78,0,1)
  local strength=contact*contact*ageWeight
  if strength<=.0001 then return false end
  local spin=(tonumber(closest.spin) or 4.5)>=0 and 1 or -1
  -- Velocity-field tracking rather than endless added acceleration. A leaf is
  -- caught by an inward intake, relaxes into a finite orbital ring (~9-20 px),
  -- then lifts in the core; old additive tangential force could fling real
  -- leaves OUT of the tornado after a few turns. Track the moving world-space
  -- tangent while retaining part of existing wind/flutter momentum.
  local orbit=(6+35*contact)*min(1,dist/16)*ageWeight*spin
  local inward=min(39,max(0,dist-9)*1.30*contact+orbit*orbit/(max(8,dist)*4.4))
  -- dx,dz point INWARD. The visible vortex and debris use cos(a),sin(a)
  -- with increasing a for positive spin, so at x>0 the tangent is +z.
  local tvx=dx*inward+dz*orbit
  local tvz=dz*inward-dx*orbit
  -- Descend from above the condensation deck; entrained leaves rise through
  -- the lower column. No unbounded skyward leaf acceleration.
  local targetY=(y>ground+125 and -20 or 20+5*contact)*ageWeight
  local rate=clamp(dt*(1.35+4.0*strength),0,.50)
  grain.vx[i]=clamp((grain.vx[i] or 0)+(tvx-(grain.vx[i] or 0))*rate,-95,95)
  grain.vz[i]=clamp((grain.vz[i] or 0)+(tvz-(grain.vz[i] or 0))*rate,-95,95)
  grain.vy[i]=clamp((grain.vy[i] or 0)+(targetY-(grain.vy[i] or 0))*rate,-10,75)
  -- A real leaf already caught in a live tornado must not vanish mid-orbit
  -- because its ordinary Gale lifetime happened to elapse. Keep a rolling
  -- world-life lease while the vortex owns it; range/collision still remain
  -- authoritative, and the lease stops immediately when the leaf exits.
  if grain.life and grain.maxLife then
    grain.maxLife[i]=max(tonumber(grain.maxLife[i]) or 0,(tonumber(grain.life[i]) or 0)+VORTEX_LIFE_LEASE)
  end
  if grain.leafSettled and grain.leafSettled[i] and strength>.17 then
    grain.leafSettled[i]=false
    if grain.leafSettleT then grain.leafSettleT[i]=0 end
    grain.y[i]=max(y,ground+1.4)
  end
  return true
end
M.VORTEX_LIFE_LEASE=VORTEX_LIFE_LEASE
return M
