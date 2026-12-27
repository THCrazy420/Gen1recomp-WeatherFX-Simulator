-- S614: continuous parcel-relative motion in the advected air-mass chart.
-- Private approximation: bounded sub-lattice displacements, NOT a fluid solver.
-- Positive exponential relaxation preserves a continuous trajectory and avoids hard clamps.
local M={MAX_FRACTION=.42,TAU=360}
local sin,cos,sqrt,exp=math.sin,math.cos,math.sqrt,math.exp
-- S657 parcels use the exact solution of the same first-order relaxation
-- under two coherent harmonic flows. Backfill at ingress thus reproduces
-- displacement from a known birth without walking all the intervening steps.
-- The amplitude uses immutable parcel humidity, never today's surface gust.
function M.retention695(dt)return exp(-dt/M.TAU)end
function M.worldStep(o,cell,now,dt,keep695)
 local x,z=o.ix+.5,o.iz+.5
 local phase=.37*x+.29*z+o.layer*1.73
 local cross=-.21*x+.46*z+o.layer*.81
 local amp=cell*M.MAX_FRACTION*(.48+.26*(1-math.max(0,math.min(1,o.humidity))))
 local tau=M.TAU
 local a,b=.0016*tau,-.0011*tau
 -- S679. Keep the two exact endpoint evaluations on the stack. A closure
 -- here used to capture five values per owner per update. The current
 -- sine and cosine also supply the instantaneous steering velocity.
 local p,q=phase+.0016*now,cross-.0011*now
 local sinP,cosQ=sin(p),cos(q)
 -- Readback after a save or during pause may need an instantaneous
 -- velocity without introducing a position change from round-off.
 if dt>0 then
  local tx,tz=amp*(sinP-a*cos(p))/(1+a*a),amp*.72*(cosQ+b*sin(q))/(1+b*b)
  local t=now-dt
  local prevP,prevQ=phase+.0016*t,cross-.0011*t
  local sx,sz=amp*(sin(prevP)-a*cos(prevP))/(1+a*a),amp*.72*(cos(prevQ)+b*sin(prevQ))/(1+b*b)
  local keep=keep695 or exp(-dt/tau)
  o.localX=tx+((o.localX or 0)-sx)*keep
  o.localZ=tz+((o.localZ or 0)-sz)*keep
 end
 o.localVX=(amp*sinP-(o.localX or 0))/tau
 o.localVZ=(amp*.72*cosQ-(o.localZ or 0))/tau
end
local function target(o,cell,t,layer)
 -- Nearby parcels experience correlated but non-identical local airflow.
 -- The slowly evolving phase is simulation time, never a draw/camera clock.
 local x,z=o.ix+.5,o.iz+.5
 local phase=.37*x+.29*z+.0016*t+o.layer*1.73
 local cross=-.21*x+.46*z-.0011*t+o.layer*.81
 local wx,wz=layer.vx,layer.vz
 local mag=sqrt(wx*wx+wz*wz);local speed=math.min(1,mag/1.4)
 local amp=cell*M.MAX_FRACTION*(.32+.68*speed)
 local a,b=amp*sin(phase),amp*.72*cos(cross)
 local n=sqrt(a*a+b*b);if n>amp then a,b=a*amp/n,b*amp/n end
 return a,b
end
-- Velocity at the current instant, independent of the previous integration
-- step size. Legacy parcels only save displacement and layer velocity.
function M.velocity(o,cell,now,layer)
 local a,b=target(o,cell,now,layer)
 return (a-(o.localX or 0))/M.TAU,(b-(o.localZ or 0))/M.TAU
end
function M.step(o,cell,t,dt,layer,keep695)
 if dt<=0 then return end
 local a,b=target(o,cell,t,layer)
 local rx,rz=o.localX or 0,o.localZ or 0
 local f=1-(keep695 or exp(-dt/M.TAU))
 o.localX=rx+(a-rx)*f;o.localZ=rz+(b-rz)*f
 o.localVX,o.localVZ=nil,nil
end
return M
