-- Deform the retained water volume and grow a persistent subsidiary updraft.
-- Coordinates are forward, crosswind and height in the source's material box.
local V=...
local unit=V.require('CloudFormationSystem413')._S497IndependentUnit
local M={}
local Morph575=V.require('CloudMorphology575')
local abs,min,max=math.abs,math.min,math.max
local function smooth(t)
  t=max(0,min(1,t));return t*t*(3-2*t)
end
function M.coefficients(seed,weather,sourceShear)
  local function axis(i) return 2*unit(seed,i)-1 end
  local m=Morph575.storm(seed,weather,sourceShear)
  local w={.09*axis(91)*m.warp,.12*axis(92)*m.warp,.09*axis(93)*m.warp,.10*axis(94)*m.warp}
  -- For f(x)=x+4*x*(1-x)*a, |a|<=.25 guarantees that
  -- the complete continuous domain remains within its source box.
  local peak=max(abs(w[1])+abs(w[2]),abs(w[3])+abs(w[4]),abs(w[2])+abs(w[4]))
  if peak>.24 then for i=1,4 do w[i]=w[i]*.24/peak end end
  return {
    roughness575=m.rough,
    warp=w,
    lift={.49+.18*axis(95),.50+.17*axis(96),(.11+.085*unit(seed,97))*m.radius,.52+.31*unit(seed,98)},
    shear={.08*axis(99),.13*axis(100),(.34+.35*unit(seed,101))*m.branch,(.07+.10*unit(seed,102))*m.dry}
  }
end
-- Preserve the material box boundary. The map is smooth through the interior.
function M.coordinates(c,x,z,h)
  local w=c.warp
  return x+4*x*(1-x)*(w[1]+w[2]*(2*z-1)),
    z+4*z*(1-z)*(w[3]+w[4]*(2*h-1)),
    h+4*h*(1-h)*(w[2]*(2*x-1)+w[4]*(2*z-1))
end
function M.water(c,base,x,z,h)
  local l,s=c.lift,c.shear
  -- Adjacent sinking air thins the flank of the rising branch; a wet source
  -- retains its deeper shared base. Each sourced branch can join or open a gap.
  local a=(x-l[1]-s[1]*h*h)/l[3]
  local b=(z-l[2]-s[2]*h*h)/(l[3]*(.77+.28*h))
  local r=a*a+b*b
  local head=l[4]-.11*min(r,1)
  local branch=(1-smooth(r))*(1-smooth((h-head+.08)/.12))*smooth((h-.12)/.18)*s[3]
  local ax=(x-l[1]+l[3]*1.15)/(l[3]*1.06)
  local bz=(z-l[2]-.04*h)/(l[3]*.94)
  local dry=(1-smooth(ax*ax+bz*bz))*smooth((h-.08)/.28)*s[4]
  return max(branch,base-dry,0)
end
local function linear(a,b,w) return a+(b-a)*w end
function M.sample(raw,c,x,z,h)
  local u,v,w=M.coordinates(c,x,z,h)
  u=max(0,min(143,u*144-.5));v=max(0,min(143,v*144-.5));w=max(0,min(79,w*80-.5))
  local i,j,k=math.floor(u),math.floor(v),math.floor(w)
  local nextI, nextJ=min(i+1,143),min(j+1,143)
  local function plane(layer)
    local a=(layer*144+j)*144+1
    local b=(layer*144+nextJ)*144+1
    return linear(linear(raw:byte(a+i),raw:byte(a+nextI),u-i),linear(raw:byte(b+i),raw:byte(b+nextI),u-i),v-j)
  end
  return M.water(c,linear(plane(k),plane(min(k+1,79)),w-k)/255,x,z,h)
end
local glsl=[[
uniform vec4 formationWarp555, formationLift555, formationShear555;
float sourceWater555(vec3 u) {
    vec3 w=u+4.*u*(1.-u)*vec3(
        formationWarp555.x+formationWarp555.y*(2.*u.y-1.),
        formationWarp555.z+formationWarp555.w*(2.*u.z-1.),
        dot(formationWarp555.yw,2.*u.xy-1.));
    float base=Texel(water,w).r;
    vec2 radius=vec2(1.,.77+.28*u.z)*formationLift555.z;
    vec2 delta=(u.xy-formationLift555.xy-formationShear555.xy*(u.z*u.z))/radius;
    float r=dot(delta,delta);
    float head=formationLift555.w-.11*min(r,1.);
    float branch=(1.-smoothstep(0.,1.,r))*(1.-smoothstep(head-.08,head+.04,u.z))*
        smoothstep(.12,.30,u.z)*formationShear555.z;
    vec2 dryCoord=(u.xy-formationLift555.xy+vec2(1.15*formationLift555.z,-.04*u.z))/(formationLift555.z*vec2(1.06,.94));
    float dry=(1.-smoothstep(0.,1.,dot(dryCoord,dryCoord)))*smoothstep(.08,.36,u.z)*formationShear555.w;
    return max(branch,max(base-dry,0.));
}
]]
function M.apply(source)
  local rewritten,count=source:gsub('Texel%(water,u%).r','sourceWater555(u)')
  assert(count==1,'expected one source material lookup')
  rewritten,count=rewritten:gsub('uniform VolumeImage water;',function(s)return s..'\n'..glsl end)
  assert(count==1,'expected one source volume')
  return rewritten
end
function M.send(shader,c)
  shader:send('formationWarp555',c.warp)
  shader:send('formationLift555',c.lift)
  shader:send('formationShear555',c.shear)
end
return M
