-- Slowly advected climate anomalies shared by the coarse and surface models.
-- Never hash a continuously changing time. Sample stable knots, including
-- both sides of a signed coordinate seam. Units here are grid cells.
local M={}
local floor=math.floor
function M.noise(hash,x,z,s)
 local i,j=floor(x),floor(z)
 x,z=x-i,z-j
 x,z=x*x*(3-2*x),z*z*(3-2*z)
 local lo=hash(i,j,s)*(1-x)+hash(i+1,j,s)*x
 local hi=hash(i,j+1,s)*(1-x)+hash(i+1,j+1,s)*x
 return lo+(hi-lo)*z-.5
end
-- With fixed mixing ratio, a small temperature decrease raises relative
-- humidity. Scale by pressure and the saturation vapor pressure ratio.
function M.relative(h,t,dt,p,dp)
 local a=math.min(70,math.max(-90,t))
 local b=math.min(70,math.max(-90,t+dt))
 local q=math.exp(17.27*(a/(237.7+a)-b/(237.7+b)))
 return math.min(1,math.max(0,h*q*(1+dp/math.max(500,p))))
end
return M
