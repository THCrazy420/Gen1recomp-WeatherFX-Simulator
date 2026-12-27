-- R18/R19: same occupied ordinary rain-shield interval for view and
-- incident rays. No density, extinction coefficient or radiance multiplier
-- changes. Four unequal physical-length direct intervals concentrate more
-- samples near the source point without dropping the rest of the column.
local M={}
local function replace(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s,mode,opt,phase,light,strata,proxy,depth)
 if mode~=23 and mode~=24 and mode~=25 and mode~=26 then return nil end
 if mode~=24 then s=proxy.compile(s,18,opt,phase,light,strata)
 else s=depth.compile(s,21,opt,phase,light,strata,proxy) end
 if not s then return nil end
 local function readback(s)
  return replace(s,'    if (s594Eligible && s598Weight>0.000001) {',[[    if (s594Eligible) return vec4(clamp(1.0-s598T,0.0,.9),s598SunWeight/max(.000001,s598Weight),s598SkyWeight/max(.000001,s598Weight),1.0);
    if (s594Eligible && s598Weight>0.000001) {]])
 end
 if mode==25 then return readback(s) end
 local a='          float skySpan598=max(0.0,min(shieldLayerTop,volumeCenter.y+e598.y)-p598.y);'
 s=replace(s,a,[[          // Match the view-ray oriented prism, not just its outer AABB.
          vec2 origin603=vec2(dot(p598.xz-volumeCenter.xz,frontCross),dot(p598.xz-volumeCenter.xz,frontDir));
          vec2 dir603=vec2(dot(light598.xz,frontCross),dot(light598.xz,frontDir));
          vec2 half603=max(vec2(1.0),frontHalfExtent*1.12);
          for(int axis603=0;axis603<2;axis603++) {
            float v603=axis603==0?dir603.x:dir603.y;
            float o603=axis603==0?origin603.x:origin603.y;
            float h603=axis603==0?half603.x:half603.y;
            if(abs(v603)>1e-7) sunSpan598=min(sunSpan598,max(0.0,(sign(v603)*h603-o603)/v603));
            else if(abs(o603)>h603) sunSpan598=0.0;
          }
]]..a)
 if not s then return nil end
 s=replace(s,[[          for(int j598=0;j598<5;j598++) {
            bool solar598=j598<3;
            float seg598=solar598 ? sunSpan598/3.0 : skySpan598/2.0;
            float u598=(solar598 ? float(j598)+.5 : float(j598-3)+.5)*seg598;]],[[          for(int j598=0;j598<6;j598++) {
            bool solar598=j598<4;
            float u0=solar598?float(j598)/4.0:float(j598-4)/2.0;
            float u1=solar598?float(j598+1)/4.0:float(j598-3)/2.0;
            // Nonuniform midpoint quadrature, exact constant-density length.
            // Three near-to-far subintervals and a larger distant interval
            // cover the ENTIRE clipped light path; zenith remains unchanged.
            float lo603=solar598?mix(u0,u0*u0,.5)*sunSpan598:u0*skySpan598;
            float hi603=solar598?mix(u1,u1*u1,.5)*sunSpan598:u1*skySpan598;
            float seg598=max(0.0,hi603-lo603);
            float u598=.5*(lo603+hi603);]])
 if not s then return nil end
 if mode==26 then return readback(s) end
 return s
end
return M
