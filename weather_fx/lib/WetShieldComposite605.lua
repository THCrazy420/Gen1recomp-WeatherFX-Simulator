-- R04/R18/R20: the same ordered Beer integral that weights the rain-shield
-- radiance owns its output transmittance. The old .90 family cap forcibly
-- leaked background light on optically thick paths. No change to rho,
-- sigma, light packet, phase, gamma, weather ownership or rain emission.
-- Scoped to the verified ordinary-wet software receiver; existing early
-- negligible-alpha rejection and host display-space blend remain unchanged.
local M={}
local function replace(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s,mode,opt,phase,light,strata,proxy,depth,incident,material)
 if mode~=30 and mode~=31 and mode~=32 and mode~=33 and mode~=34 and mode~=35 then return nil end
 local materialMode=mode>=33
 local depthMode=mode==31 or mode==34
 if materialMode then
  s=material.compile(s,depthMode and 28 or 27,opt,phase,light,strata,proxy,depth,incident)
 else
  s=incident.compile(s,depthMode and 24 or 23,opt,phase,light,strata,proxy,depth)
 end
 if not s then return nil end
 local anchor='    if (s594Eligible && s598Weight>0.000001) {'
 if mode==32 or mode==35 then
  -- Isolated diagnostic, not a beauty draw. R=old output alpha, G=the
  -- same ray's unbounded-by-family Beer alpha, B=ordered radiance weight.
  return replace(s,anchor,[[    if (s594Eligible) return vec4(accA,clamp(1.0-s598T,0.0,1.0),clamp(s598Weight,0.0,1.0),1.0);
]]..anchor)
 end
 return replace(s,'      return vec4(integrated598,accA)*color;',[[      float alpha605=clamp(1.0-s598T,0.0,1.0);
      return vec4(integrated598,alpha605)*color;]])
end
return M
