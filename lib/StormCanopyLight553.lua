-- Directional diffuse sky incident on a world-owned storm.
local M={}
local sqrt,cos,sin=math.sqrt,math.cos,math.sin
-- Two Gauss-Legendre heights over sin(elevation), three staggered azimuths.
-- Upper-hemisphere solid angle is uniform in sin(elevation) and azimuth.
local directions={}
local literals={}
for ring=1,2 do
  local mu=.5+(ring==1 and -1 or 1)/sqrt(12)
  local horizontal=sqrt(1-mu*mu)
  for sector=0,2 do
    local angle=(2*sector+(ring-1))*math.pi/3
    local x,z=horizontal*cos(angle),horizontal*sin(angle)
    directions[#directions+1]={x,mu,z}
    literals[#literals+1]=('vec3(%.10f, %.10f, %.10f)'):format(x,mu,z)
  end
end

function M.sampleSky(state,skyRGB,skyModel)
  local total={0,0,0}
  local bands={}
  for i,d in ipairs(directions) do
    local elevation=math.asin(d[2])/(math.pi*.5)
    local base={}
    for k=1,3 do
      base[k]=state.horizonColor[k]+elevation*(state.zenithColor[k]-state.horizonColor[k])
    end
    local r,g,b=skyModel.gradeSkyColor(base[1],base[2],base[3],d[1],d[3],elevation,true)
    bands[i]={r,g,b}
    for k=1,3 do total[k]=total[k]+bands[i][k] end
  end
  -- Preserve the actual S536 diffuse-energy budget separately per wavelength.
  for _,band in ipairs(bands) do
    for k=1,3 do
      band[k]=total[k]>0 and band[k]*6*skyRGB[k]/total[k] or skyRGB[k]
    end
  end
  return bands
end

local transport=[[
uniform vec3 skyLobes553[6];
// A uniform bound prevents drivers from cloning the entire density
// evaluator for each sky probe. All six directions still contribute.
uniform int skyCount721;
vec3 skyDiffuse553(vec3 p) {
    const vec3 skyDirections553[6]=vec3[6](DIRECTIONS);
    vec3 incident=vec3(0.);
    for(int j=0;j<skyCount721;j++) {
        float opticalDepth=max(0.,lightTau(p,boxDir(skyDirections553[j])));
        // Conservative two-stream transmission of diffuse incident light:
        // T=1/(1+(1-g)*tau), with effective g=.80 for a mixed cloud.
        float transmission=1./(1.+.20*opticalDepth);
        incident+=skyLobes553[j]*transmission;
    }
    return (.69/6.)*incident;
}
]]
transport=transport:gsub('DIRECTIONS',table.concat(literals,',\n        '))
local function replace(source,old,new)
  local i,j=source:find(old,1,true)
  assert(i and not source:find(old,j+1,true),'unexpected storm sky source')
  return source:sub(1,i-1)..new..source:sub(j+1)
end

function M.apply(source)
  local effect='vec3 scatter(vec3 p,'
  source=replace(source,effect,transport..'\n'..effect)
  -- The storm accumulates light in linear radiance. In a legacy framebuffer
  -- the host copies RGB directly to the display. Encode the radiance once
  -- at the material exit, after exposure and the highlight shoulder. LÖVE's
  -- gamma-correct pipeline already supplies this display transfer itself.
  source=replace(source,'return vec4(mapped,alpha)*color;', [[
#ifndef LOVE_GAMMA_CORRECT
    mapped=linearToGammaPrecise(max(mapped,vec3(0.)));
#endif
    return vec4(mapped,alpha)*color;]])
  if source:find('float skyVisibility=skyVisibility548(p);',1,true) then
    source=replace(source,'float skyVisibility=skyVisibility548(p);','')
    return replace(source,'vec3 radiance=.69*skyRGB*(.20+.80*skyVisibility);','vec3 radiance=skyDiffuse553(p);')
  end
  source=replace(source,'float skyTau=lightTau(p,vec3(0.,0.,1.));','')
  return replace(source,'vec3 radiance=.69*skyRGB*(.20+.80*exp(-.55*skyTau));','vec3 radiance=skyDiffuse553(p);')
end

return M
