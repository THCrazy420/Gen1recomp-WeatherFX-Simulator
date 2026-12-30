-- Private exact-receiver-only dual incident transport. Sun, Moon and zenith
-- diffuse are distinct incident fields on the SAME density and extinction.
-- No scene exposure, opacity, material or celestial clock changes.
local M={_S669BContinuousRaysTrial=false,_S696LightStrideTrial=false}
local function vec(v,dir)
 if type(v)~='table' then return false end
 local l=0
 for i=1,3 do local x=v[i];if type(x)~='number' or x~=x or math.abs(x)==math.huge or (not dir and x<0) then return false end;l=l+x*x end
 return not dir or math.abs(l-1)<.001
end
function M.valid(p)
 return type(p)=='table' and vec(p.sunDir,true) and vec(p.moonDir,true) and vec(p.sunRGB,false) and vec(p.moonRGB,false) and vec(p.diffuseRGB,false)
end
-- S681: keep the live projection and every uniform check inside one
-- protected call. No temporary list of four name/value pairs per cloud.
-- These four uniforms are private to one compiled resident shader. Pack
-- snapshots by scalar, since different clouds reuse mutable packet vectors.
-- Keep textures, atlas state and unowned shaders on the full binding path.
local function same(a,b)
 return a==b and (a~=0 or 1/a==1/b)
end
local function send(shader,name,value,cache,i)
 if cache and same(cache[i],value[1]) and same(cache[i+1],value[2]) and same(cache[i+2],value[3]) then return end
 if not shader:hasUniform(name) then error('missing '..name) end
 shader:send(name,value)
 if cache then cache[i],cache[i+1],cache[i+2]=value[1],value[2],value[3] end
end
local function bind(shader,p,projection,v)
 local beams=projection and p._s666 or p
 if projection then projection.bind(shader,p) end
 -- Snapshot all four references after projection.bind, before any send.
 local sun,moon,sunRGB,moonRGB=p.sunDir,p.moonDir,beams.sunRGB,beams.moonRGB
 local cache
 if v and v.shader==shader then
   cache=v.beams695
   if not cache then cache={};v.beams695=cache end
 end
 send(shader,'s632SunDir',sun,cache,1)
 send(shader,'s632MoonDir',moon,cache,4)
 send(shader,'s632SunRGB',sunRGB,cache,7)
 send(shader,'s632MoonRGB',moonRGB,cache,10)
end
function M.bind(shader,p,projection,v)
 if not M.valid(p) then return false,'invalid dual celestial packet' end
 local ok,err=pcall(bind,shader,p,projection,v)
 if not ok and v then v.beams695=nil end
 return ok,err
end
local function replace(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
-- S690: use each segment's midpoint on both sides of the S654 handoff.
-- The same point now supplies extinction and incident light, even in the
-- fractional last cell. Jitter at these low counts biased wide, smooth
-- decks and separated the sampled density from its illumination. Leave
-- the shader's legacy offset expression in place when this trial is off.
function M.continuous669(s,transfer)
 local a=transfer and 'float jitter=fract(rayPhase+fi*.61803398875)-.5;'
   or 'float jA=fract(rayPhase+fi*0.61803398875)-0.5;'
 local name=transfer and 'jitter' or 'jA'
 return replace(s,a,'float '..name..'=0.0;')
end
local function region(s,a,b,body)
 local i=s:find(a,1,true);if not i or s:find(a,i+1,true) then return nil end
 local j=s:find(b,i+#a,true);if not j then return nil end
 return s:sub(1,i-1)..body..s:sub(j)
end
local function declarations(s)
 return replace(s,'uniform vec3 s533DirectRGB;',[[uniform vec3 s632SunDir;
  uniform vec3 s632MoonDir;
  uniform vec3 s632SunRGB;
  uniform vec3 s632MoonRGB;
  uniform vec3 s533DirectRGB;]])
end
local wetModes={[12]=true,[15]=true,[16]=true,[18]=true,[21]=true,[23]=true,[24]=true,[27]=true,[28]=true,[30]=true,[31]=true,[33]=true,[34]=true}
function M.eligible(constants,p)
 if not M.valid(p) then return nil end
 if constants.frontVolume==1 and constants.volumeMode==2 and wetModes[constants.frontS100ProbeMode] then return 'wet' end
 if constants.frontVolume==0 and constants.s533IncidentTransportTrial==4 and constants.s533OpticalProbe==0 and constants.s415AmbientGeneratedValid==1 then return 'ambient' end
 return nil
end
function M.compile(s,kind,mode,ambientMode)
 s=declarations(s);if not s then return nil end
 if kind=='wet' and wetModes[mode] then
  -- Single density call site keeps Mesa's specialized program bounded.
  -- Both celestial rays use the same oriented prism and quadrature as S603.
  local oriented=mode>=23 and [[
            vec2 o632=vec2(dot(p598.xz-volumeCenter.xz,frontCross),dot(p598.xz-volumeCenter.xz,frontDir));
            vec2 v632=vec2(dot(dir632.xz,frontCross),dot(dir632.xz,frontDir));
            vec2 h632=max(vec2(1.0),frontHalfExtent*1.12);
            for(int ax632=0;ax632<2;ax632++) {
              float v=v632[ax632],o=o632[ax632],h=h632[ax632];
              if(abs(v)>1e-7) span632=min(span632,max(0.0,(sign(v)*h-o)/v));
              else if(abs(o)>h) span632=0.0;
            }
]] or ''
  local phase=(mode==12) and 'clamp(.28+.72*hg632/max(side632,.01),.24,2.4)' or '(.28+.72*hg632)'
  local code=[[          vec3 e598=max(volumeExtent,vec3(.001));
          vec3 q598=clamp((p598-volumeCenter)/e598,vec3(-1.0),vec3(1.0));
          vec3 lightC598=vec3(0.0);
          float sunT598=0.0,skyT598=1.0;
          for(int body632=0;body632<3;body632++) {
            bool sky632=body632==2;
            vec3 dir632=body632==0?s632SunDir:(body632==1?s632MoonDir:vec3(0.0,1.0,0.0));
            vec3 rgb632=body632==0?s632SunRGB:(body632==1?s632MoonRGB:s533DiffuseRGB);
            if(max(rgb632.r,max(rgb632.g,rgb632.b))<=0.0) continue;
            vec3 v=dir632/e598;
            vec3 ex=(vec3(1.0)-sign(v)*q598)/max(abs(v),vec3(1e-8));
            float span632=max(0.0,min(ex.x,min(ex.y,ex.z)));
            if(dir632.y>1e-6) span632=min(span632,max(0.0,(shieldLayerTop-p598.y)/dir632.y));
            if(dir632.y< -1e-6) span632=min(span632,max(0.0,(shieldLayerBase-p598.y)/dir632.y));
]]..oriented..[[            float column632=0.0;
            int count632=sky632?2:]]..(mode>=23 and '4' or '3')..[[;
            for(int tap632=0;tap632<4;tap632++) {
              if(tap632>=count632) break;
              float lo=float(tap632)/float(count632),hi=float(tap632+1)/float(count632);
]]..(mode>=23 and '              if(!sky632){lo=mix(lo,lo*lo,.5);hi=mix(hi,hi*hi,.5);}\n' or '')..[[              float seg632=(hi-lo)*span632;
              if(seg632>1e-5) {
                vec3 lp632=p598+dir632*(.5*(lo+hi)*span632);
                float tmp632=0.0;
                float rho632=max(0.0,densityAt(lp632,tmp632)-max(0.0,tmp632));
                column632+=rho632*seg632;
              }
            }
            float trans632=exp(-min(80.0,sigma598*column632));
            if(sky632){skyT598=trans632;lightC598+=rgb632*(trans632+.18*(1.0-trans632));}
            else {
              if(body632==0) sunT598=trans632;
              float mu632=clamp(dot(ray,dir632),-1.0,1.0),g632=.38;
              float hg632=(1.0-g632*g632)/pow(max(.04,1.0+g632*g632-2.0*g632*mu632),1.5);
              float side632=(1.0-g632*g632)/pow(1.0+g632*g632,1.5);
              lightC598+=rgb632*trans632*]]..phase..[[;
            }
          }
]]
  -- S713. On the integrated rain path the ray and both incoming
  -- directions are constant for the entire view march. Evaluate their
  -- phase functions once. Keep all shadow columns and extinction intact.
  if mode==33 or mode==34 then
    local mark='float s236ExecutedViewSteps=0.0;'
    local before=replace(s,mark,[[
    const float g713=.38;
    vec2 cosines713=clamp(vec2(dot(ray,s632SunDir),dot(ray,s632MoonDir)),-1.,1.);
    vec2 hg713=(1.-g713*g713)/pow(max(vec2(.04),vec2(1.+g713*g713)-2.*g713*cosines713),vec2(1.5));
    ]]..mark)
    local after=region(code,'              float mu632=', '              lightC598+=rgb632*',
      '              float hg632=body632==0?hg713.x:hg713.y;\n')
    if before and after then s,code=before,after end
  end
  return region(s,'          vec3 light598=normalize(frontS96LightDir','          float stepA598=',code)
 elseif kind=='ambient' then
  -- Preserve old view extinction, actual source density, and display transfer.
  -- Use the original three-tap spacing per celestial ray and zenith ray;
  -- this is still a local approximate light integral, not full sky transport.
  local start='        float su1=0.0,su2=0.0,su3=0.0;'
  local code=[[        float su1=0.0,su2=0.0,su3=0.0;
        vec3 tau632=vec3(0.0);
        for(int body632=0;body632<3;body632++) {
          vec3 dir632=body632==0?s632SunDir:(body632==1?s632MoonDir:vec3(0.0,1.0,0.0));
          vec3 rgb632=body632==0?s632SunRGB:(body632==1?s632MoonRGB:s533DiffuseRGB);
          if(max(rgb632.r,max(rgb632.g,rgb632.b))<=0.0) continue;
          for(int tap632=1;tap632<=3;tap632++) {
            float tmp632=0.0;
            float rho632=densityAt(wp+dir632*shadowStep*float(tap632),tmp632);
            tau632[body632]+=max(0.0,rho632)*sigma*shadowStep*1.26;
            if(body632==0){if(tap632==1)su1=rho632;else if(tap632==2)su2=rho632;else su3=rho632;}
          }
        }
        float sunTau=tau632.x;
]]
  if (ambientMode==4 or ambientMode==6) and s:find('S671 source-local',1,true) then
    -- Same source-space distortion for incidence and view. Keep each
    -- incident path inside this owner's world box, including at low Sun.
    code=region(code,'          for(int tap632=1;','        }\n        float sunTau=tau632.x;',[[          vec3 e671=max(volumeExtent,vec3(.001));
          vec3 q671=clamp((wp-volumeCenter)/e671,vec3(-1.0),vec3(1.0));
          vec3 v671=dir632/e671;
          vec3 ex671=(vec3(1.0)-sign(v671)*q671)/max(abs(v671),vec3(1e-8));
          float len671=max(0.0,min(ex671.x,min(ex671.y,ex671.z)));
          // S673. Distribute finite segments more densely near the
          // scatterer. The view budget also sets directional accuracy.
          // Reuse the local density for the first tenth of the sky path.
          bool sky672=body632==2;
          float integral672=sky672?.1*max(d,0.):0.;
          int n673=sky672?2:(s236AllCloudRaySteps>=48.?7:(s236AllCloudRaySteps>=32.?5:4));
          float lo673=sky672?.1:0.;
          for (int i672=1;i672<=7;i672++) {
            if(i672>n673) break;
            float t673=float(i672)/float(n673);
            float hi673=sky672?(i672==1?.44:1.):t673*(.36+.64*t673);
            float tmp672=0.;
            float rho672=densityAt(wp+dir632*(.5*len671*(lo673+hi673)),tmp672);
            integral672+=max(rho672,0.)*(hi673-lo673);
            lo673=hi673;
          }
          tau632[body632]=integral672*sigma*len671;
]])
    if not code then return nil end
  end
  s=region(s,start,'        float sunT=exp(-clamp(sunTau',code);if not s then return nil end
  local code2=[[          // S632: sum distinct attenuated incident sources, not a switched
          // winner. Zenith access remains independent of celestial direction.
          float g632=(volumeMode>2.5 && volumeMode<3.5) || (volumeMode>6.5 && volumeMode<8.5)? .49:.38;
          vec3 direct632=vec3(0.0);
          for(int body632=0;body632<2;body632++) {
            vec3 dir632=body632==0?s632SunDir:s632MoonDir;
            vec3 rgb632=body632==0?s632SunRGB:s632MoonRGB;
            float mu632=clamp(dot(ray,dir632),-1.0,1.0);
            float hg632=(1.0-g632*g632)/pow(max(.04,1.0+g632*g632-2.0*g632*mu632),1.5);
            float side632=(1.0-g632*g632)/pow(1.0+g632*g632,1.5);
            float phase632=clamp(.28+.72*hg632/max(side632,.01),.24,2.4);
            direct632+=rgb632*exp(-clamp(tau632[body632],0.0,10.0))*phase632;
          }
          float skyTau632=clamp(tau632.z,0.0,10.0);
          float diffuseAccess632=clamp((.28+.70*crown)*exp(-skyTau632*.10),0.0,1.0);
          vec3 diffuse632=s533DiffuseRGB*(diffuseAccess632+.18*(1.0-exp(-skyTau632*.35)));
          lightColor=clamp(direct632+diffuse632,vec3(0.0),vec3(1.25));
]]
  if (ambientMode==4 or ambientMode==6) and s:find('S671 source-local',1,true) then
    code2=replace(code2,'            direct632+=rgb632*exp(-clamp(tau632[body632],0.0,10.0))*phase632;',[[            // Return a bounded part of the attenuated beam to the diffuse
            // field. Both paths receive this body's real incident spectrum
            // and the same overlying transmission. No unlit colour floor.
            float t672=clamp(tau632[body632],0.,16.);
            float beam672=exp(-t672);
            float scattered672=.19*(exp(-.42*t672)-beam672);
            direct632+=rgb632*(beam672*phase632+scattered672);]])
    if not code2 then return nil end
  end
  return region(s,'          float mu=clamp(dot(-ray,lightDir),-1.0,1.0);\n          if(s533IncidentTransportTrial>','        }\n        s216Radiance+=s216Trans*a*lightColor;',code2)
 end
 return nil
end
return M
