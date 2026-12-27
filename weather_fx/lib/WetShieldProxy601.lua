-- R01/R04/R05: conservative screen coverage for a genuine world volume.
-- The old center-plane proxy can lie behind the observer although the AABB
-- intersects forward rays. Use the actual camera basis and VP matrix to
-- emit a far-depth ray carrier. The existing world AABB, oriented prism,
-- material and Beer integration decide ALL density and visibility. This is
-- an opt-in ordinary wet sky receiver only, not a screen-space cloud.
local M={}
local function replace(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s,mode,opt,phase,light,strata)
 if mode~=17 and mode~=18 and mode~=19 then return nil end
 if mode==18 then s=phase.compile(s,16,opt,light,strata)
 else s=opt.compile(s,mode==19 and 9 or 10) end
 if not s then return nil end
 s=replace(s,'  uniform float proxyRadius;\n  vec4 position', '  uniform float proxyRadius;\n  uniform vec3 cameraPos;\n  vec4 position')
 if not s then return nil end
 return replace(s,[[    vec3 p=volumeCenter + axisR*(vertex_position.x*proxyRadius) + axisU*(vertex_position.y*proxyRadius);
    vProxyWorld=p;
    return vp*vec4(p,1.0);]],[[    // Solve a camera-plane point whose exact VP projection is this corner.
    // Retain perspective-correct varying interpolation using real clip.w.
    // This plane only supplies rays; it is NOT density or a visibility mask.
    vec2 ndc=vertex_position.xy;
    vec3 f=normalize(cross(axisR,axisU));
    vec4 fc=vp*vec4(f,0.0);
    if(fc.w<0.0) { f=-f; fc=-fc; }
    vec4 r=vp*vec4(axisR,0.0),u=vp*vec4(axisU,0.0);
    float distance=16.0;
    vec4 c=vp*vec4(cameraPos,1.0)+fc*distance;
    vec2 a=r.xy-ndc*r.w,b=u.xy-ndc*u.w;
    vec2 k=ndc*c.w-c.xy;
    float det=a.x*b.y-a.y*b.x;
    if(abs(det)>0.000001 && fc.w>0.000001) {
      float sx=(k.x*b.y-k.y*b.x)/det;
      float sy=(a.x*k.y-a.y*k.x)/det;
      vec3 p=cameraPos+f*distance+axisR*sx+axisU*sy;
      vec4 clip=vp*vec4(p,1.0);
      if(clip.w>0.000001) {
        vProxyWorld=p;
        // Keep this ordinary sky volume behind opaque foreground. Native
        // in-cloud/terrain depth and hardware paths remain unqualified.
        return vec4(ndc*clip.w,clip.w*.9999,clip.w);
      }
    }
    vec3 p=volumeCenter + axisR*(vertex_position.x*proxyRadius) + axisU*(vertex_position.y*proxyRadius);
    vProxyWorld=p;
    return vp*vec4(p,1.0);]])
end
return M
