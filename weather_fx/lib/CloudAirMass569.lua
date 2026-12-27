-- Advisory ambient condensation supply, not a second precipitation authority.
-- Samples in advecting lattice coordinates; existing cloud genomes stay fixed.
local A={}
local floor,min,max,cos=math.floor,math.min,math.max,math.cos
local function clamp(x)return max(0,min(1,x))end
local function hash(x,z,k)
 local n=(x*73856093+z*19349663+k*83492791)%2147483647
 n=(n*48271)%2147483647;n=(n*48271)%2147483647;return n/2147483647
end
local function smooth(x)return x*x*(3-2*x)end
local function mix(a,b,t)return a+(b-a)*t end
local function field(x,z,k)
 local ix,iz=floor(x),floor(z);local u,v=smooth(x-ix),smooth(z-iz)
 return mix(mix(hash(ix,iz,k),hash(ix+1,iz,k),u),mix(hash(ix,iz+1,k),hash(ix+1,iz+1,k),u),v)
end
function A.sample(ix,iz,t,arch)
 local cover=clamp(tonumber(arch.ambientCoverage) or 0)
 local humidity=clamp(tonumber(arch.humidity) or .55)
 local wind=clamp(tonumber(arch.wind) or .3)
 local age=t/2400
 local broad=field(ix/6+age*.30,iz/6-age*.16,569)
 local meso=field(ix/2.7-age*.09,iz/3.6+age*.17,157)
 local contrast=.70*broad+.30*meso-.5
 -- A clear air mass still has zero demand; humid fields have variable supply.
 local localCover=clamp(cover+min(cover,1-cover)*2.55*contrast)
 local localHumidity=clamp(humidity+.32*contrast)
 return localCover,localHumidity,wind,field(ix/5-age*.15,iz/5+age*.13,334)
end
function A.family(primary,h,coverage,wind,layer,r)
 -- Eight fair-weather genera; precipitating Ns/Cb are owned by StormCells.
 -- Dominant deck preference is local, not a command to retag living clouds.
 local names={'cumulus','stratus','stratocumulus','altocumulus','altostratus','cirrus','cirrocumulus','cirrostratus'}
 local weights={.26+.18*(1-h),.04+.20*h*coverage,.08+.24*h*coverage,
  .14+.08*wind,.04+.20*h*coverage,.12+.12*(1-h),.06+.12*wind,.06+.14*h}
 local total=0
 for i,n in ipairs(names)do
  if i<=3 then weights[i]=weights[i]*(1.30-.60*layer)
  elseif i>=6 then weights[i]=weights[i]*(.70+.60*layer) end
  if n==primary then weights[i]=weights[i]+.52 end
  total=total+weights[i]
 end
 local v=r*total
 for i,n in ipairs(names)do v=v-weights[i];if v<=0 then return n end end
 return names[#names]
end
return A
