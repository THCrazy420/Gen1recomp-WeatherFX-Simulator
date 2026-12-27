-- S609: scoped ordinary wet-shield retirement. Private OFF.
-- Source-local evaporation + terminal optical ceiling; no weather mutation.
local M={_S609TerminalCondensateTrial=false,_S610DescendantDissolutionTrial=false,_S612FilamentDissolutionTrial=false,_S613SingleErosionAuthorityTrial=false}
local min,max,exp,sin=math.min,math.max,math.exp,math.sin
local function clamp(x)return max(0,min(1,tonumber(x) or 0))end
local function smooth(x)x=clamp(x);return x*x*(3-2*x)end
function M.progress(u)return clamp(((tonumber(u) or 0)-.72)/.28)end
function M.ceiling(t)return 1-exp(-8*(1-smooth((t-.50)/.50)))end
-- End-time and start-time both vary continuously in source coordinates.
-- No geometry shrink; no new density in previously empty material.
function M.survival(x,y,z,rho,t,phase)
 local n=clamp(.5+.27*sin(5.9*x+7.4*y+4.8*z+phase)*sin(-7.3*x+3.2*y+6.1*z-.61*phase)+.23*sin(13.1*x-9.2*y+10.7*z+.47*phase))
 local resistance=clamp(.52*clamp(rho)+.48*n)
 return 1-smooth((t-(.08+.42*resistance))/(.55+.45*resistance-(.08+.42*resistance)))
end
-- S612: two continuous, seed-registered survival populations. Coarse pockets
-- lose bulk density first; sparse thin, elongated structures survive longer.
-- This is a local erosion proxy, not explicit advected detached particles.
function M.filamentCeiling(t)return 1-exp(-8*(1-smooth((t-.60)/.40)))end
function M.filamentSurvival(x,y,z,rho,t,phase)
 local a=sin(phase);local b=math.cos(phase)
 local u=x*b+z*a;local v=-x*a+z*b
 local coarse=clamp(.5+.30*sin(5.4*u+8.6*y+5.1*v+phase)*sin(7.9*u-4.8*y+6.3*v-.73*phase)+.20*sin(12.7*u+9.3*y-8.7*v+.39*phase))
 local ridge=sin(3.8*u+24.7*v+17.9*y+phase+2.3*sin(4.6*u-7.4*y+5.8*v))
 local thread=smooth((ridge-.42)/.45)*smooth((coarse-.28)/.48)
 local resistance=clamp(.65*clamp(rho)+.35*coarse)
 local core=1-smooth((t-(.06+.31*resistance))/(.57+.29*resistance-(.06+.31*resistance)))
 local remnant=1-smooth((t-(.44+.14*resistance))/(.93+.07*resistance-(.44+.14*resistance)))
 local w=.78*thread
 return (1-w)*core+w*remnant
end
-- S613: remove the exact duplicate chronological multiplier only from the
-- qualified main rain shield after specialized material shader acceptance.
-- Terminal ceiling remains the safety authority. Never divide out an inferred
-- visibility, weather, or distance term from descendants or fallback paths.
function M.singleAuthorityOpacity(original,part)
 if type(original)~='number' or original~=original or original<0 or type(part)~='number' or part~=part or part<=1e-8 or part>1 then return nil end
 return original/part
end
function M.visualEligible(q)
 return M._S609TerminalCondensateTrial and q and q.worldOwned==true and q._s608Visual and
   (q.weather=='RAIN_LIGHT' or q.weather=='RAIN_HEAVY' or q.weather=='VERDANT_RAIN')
end
function M.packet(r,mode,items,n)
 if not M._S609TerminalCondensateTrial or not r or r._detachedWispOnly then return nil end
 local owner,descendant
 if r.front then
  if mode~=2 or r.convective==true or (tonumber(r.convective) or 0)>.01 then return nil end
  owner=tostring(r.key)
 elseif M._S610DescendantDissolutionTrial then
  -- A front-attached layer may be routed as ambient by the family renderer.
  -- Reject mixed or unregistered regions; never infer ownership from proximity.
  local members=r.members or (r._S136CuOwner and {r._S136CuOwner})
  if not members or #members==0 then return nil end
  for _,c in ipairs(members) do
   if c._frontCloud~=true or not c._frontVolumeOwnerKey then return nil end
   local k=tostring(c._frontVolumeOwnerKey)
   if owner and owner~=k then return nil end
   owner=k
  end
  descendant=true
 else return nil end
 for i=1,n or 0 do local q=items[i]
  if M.visualEligible(q) and tostring(q.id)..':'..tostring(q.cloudSeed)==owner then
   local t=M.progress(q.lifeU);if t<=0 then return nil end
   local part=q._s608Visual.part
   local first=r.members and r.members[1]
   local single=M._S613SingleErosionAuthorityTrial and M._S612FilamentDissolutionTrial and not descendant and r.front==true and first and first._s608FrontPart==part and part>1e-8
   return {key=owner,region=tostring(r.key),descendant=descendant==true,t=t,phase=(q.cloudSeed%8191)*.031,ceiling=M._S612FilamentDissolutionTrial and M.filamentCeiling(t) or M.ceiling(t),filament=M._S612FilamentDissolutionTrial==true,single=single==true,life=q.lifeU,part=part}
  end
 end
end
local function exact(src,a,b)
 local i,j=src:find(a,1,true);if not i or src:find(a,j+1,true) then return nil end
 return src:sub(1,i-1)..b..src:sub(j+1)
end
function M.compile(src,filament)
 if type(src)~='string' or src:find('s609DecayPacket',1,true) then return nil end
 src=exact(src,'  float densityAt(vec3 wp, out float towerMaterialDensity, out vec3 s528Stages) {',
 [[  uniform vec4 s609DecayPacket;
  float s609OriginalDensity(vec3 wp, out float towerMaterialDensity, out vec3 s528Stages) {]])
 if not src then return nil end
 local a='  float densityAt(vec3 wp, out float towerMaterialDensity) {'
 src=exact(src,a,[[  float densityAt(vec3 wp, out float towerMaterialDensity, out vec3 s528Stages) {
    float rho=s609OriginalDensity(wp,towerMaterialDensity,s528Stages);
    vec3 p=(wp-volumeCenter)/max(volumeExtent,vec3(1.0));
    float phase=s609DecayPacket.y;
    float n=clamp(.5+.27*sin(dot(p,vec3(5.9,7.4,4.8))+phase)*sin(dot(p,vec3(-7.3,3.2,6.1))-.61*phase)+.23*sin(dot(p,vec3(13.1,-9.2,10.7))+.47*phase),0.0,1.0);
    float r=clamp(.52*clamp(rho,0.0,1.0)+.48*n,0.0,1.0);
    float survival=1.0-smoothstep(.08+.42*r,.55+.45*r,s609DecayPacket.x);
    towerMaterialDensity*=survival;
    return rho*survival;
  }
]]..a)
 if not src then return nil end
 if filament then
  src=exact(src,'    float survival=1.0-smoothstep(.08+.42*r,.55+.45*r,s609DecayPacket.x);',[[    // S612: world-registered porous bulk and elongated residual material.
    float a=sin(phase),b=cos(phase);
    float u=p.x*b+p.z*a,v=-p.x*a+p.z*b;
    float coarse=clamp(.5+.30*sin(5.4*u+8.6*p.y+5.1*v+phase)*sin(7.9*u-4.8*p.y+6.3*v-.73*phase)+.20*sin(12.7*u+9.3*p.y-8.7*v+.39*phase),0.0,1.0);
    float ridge=sin(3.8*u+24.7*v+17.9*p.y+phase+2.3*sin(4.6*u-7.4*p.y+5.8*v));
    float thread=smoothstep(.42,.87,ridge)*smoothstep(.28,.76,coarse);
    float resistance=clamp(.65*clamp(rho,0.0,1.0)+.35*coarse,0.0,1.0);
    float core=1.0-smoothstep(.06+.31*resistance,.57+.29*resistance,s609DecayPacket.x);
    float remnant=1.0-smoothstep(.44+.14*resistance,.93+.07*resistance,s609DecayPacket.x);
    float survival=mix(core,remnant,.78*thread);]])
  if not src then return nil end
 end
 local effect='  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {'
 src=exact(src,effect,'  vec4 s609OriginalEffect(vec4 color, Image tex, vec2 tc, vec2 sc) {')
 if not src then return nil end
 local tail='    return vec4(wxS241WeatherTone(outC,shadeH,frontVolume*nim),accA)*color;\n  }\n#endif'
 return exact(src,tail,[[    return vec4(wxS241WeatherTone(outC,shadeH,frontVolume*nim),accA)*color;
  }
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 result=s609OriginalEffect(color,tex,tc,sc);
    // Conservative late-material ceiling, not a global screen fade. This
    // guard also covers older alternate transfer branches bypassing densityAt.
    result.a=min(result.a,s609DecayPacket.z);
    return result;
  }
#endif]])
end
return M
