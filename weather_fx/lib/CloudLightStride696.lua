-- One fragment, one ray, one physical source. Keep every density, Beer,
-- phase, projected shadow and response evaluation. Only the three local
-- incident columns are shared across adjacent occupied view cells.
local M={}
local loop='for (int i=0;i<128;i++) {'
local first='vec3 tau632=vec3(0.0);'
local last='float sunTau=tau632.x;'
local init=[=[
    // WX696. Aligned spans let neighboring fragments skip light loops
    // together. Use the actual view count after range attenuation.
    vec3 tau696=vec3(0.0);
    float previous696=-2.0;
    float end696=-1.0;
    float stride696=viewSteps687>=120.0?4.0:(viewSteps687>=88.0?3.0:(viewSteps687>=48.0?2.0:1.0));
    vec3 rate696=abs(ray)*vec3(24.,12.,18.)/max(volumeExtent,vec3(.001));
    float speed696=max(rate696.x,max(rate696.y,rate696.z));
]=]
local start=[=[
        vec3 tau632=tau696;
        // Restart after an empty cell. A fresh beam at the middle of
        // the occupied remainder avoids a persistent camera-side bias.
        if(fi>=end696 || fi!=previous696+1.0) {
          float next696=min(viewSteps687,(floor(fi/stride696)+1.0)*stride696);
          float u696=next696/viewSteps687;
          float hi696=enter+mix(u696,u696*u696,nearWarp)*pathLen;
          float offset696=max(0.,.5*(hi696-segHi));
          // Never shift the incident source more than half of a nominal
          // Sc voxel. Long grazing cells retain their local lighting.
          if(offset696*speed696>.5) { next696=fi+1.; offset696=0.; }
          end696=next696;
          vec3 sample696=wp+ray*offset696;
          tau632=vec3(0.);
]=]
local finish=[=[
          tau696=tau632;
        }
        previous696=fi;
        ]=]
local function unique(s,mark)
  local a,b=s:find(mark,1,true)
  if a and not s:find(mark,b+1,true) then return a,b end
end
function M.compile(s)
  if type(s)~='string' or s:find('tau696',1,true) then return end
  local l=unique(s,loop)
  local a,b=unique(s,first)
  local c=unique(s,last)
  if not (l and a and c and l<a and a<c
      and s:find('float fi=float(i);',l,true) and s:find('vec3 wp=wpCenter;',l,true)
      and s:find('s216Radiance+=s216Trans*a*lightColor;',c,true)) then return end
  local pre,open=init,start
  if not s:find('float viewSteps687=',1,true) then
    -- With smooth sampling disabled the original receiver can march
    -- at full count. Its jitter is on wpA (density), while lighting
    -- still uses wpCenter. Do not change either sampling convention.
    if not (s:find('if (float(i)>=marchSteps) break;',l,true) and
        s:find('float u0=fi/marchSteps;',l,true) and
        s:find('float u1=(fi+1.0)/marchSteps;',l,true)) then return end
    pre=init:gsub('viewSteps687','marchSteps')
    open=start:gsub('viewSteps687','marchSteps')
  end
  local body=s:sub(b+1,c-1)
  if not (body:find('for(int body632=0;body632<3;',1,true)
      and body:find('densityAt(wp+dir632',1,true)) then return end
  -- Both the finite exit and the quadrature origins use the same point.
  -- No change to the live projected atlas sample or the view opacity.
  body=body:gsub('%f[%w_]wp%f[^%w_]','sample696')
  return s:sub(1,l-1)..pre..s:sub(l,a-1)..open..body..finish..s:sub(c)
end
return M
