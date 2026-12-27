-- S607: conservative projection of the FINAL ambient world AABB, not a new cloud.
-- Software receiver only; retain previous shader on unavailable/invalid context.
local M={}
local min,max,abs=math.min,math.max,math.abs
local function finite(v) return type(v)=='number' and v==v and abs(v)<math.huge end
local function vector(v,n) if type(v)~='table' then return false end;for i=1,n do if not finite(v[i]) then return false end end;return true end
local function dot(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
local function project(m,x,y,z,row) local i=(row-1)*4;return m[i+1]*x+m[i+2]*y+m[i+3]*z+m[i+4] end
-- S681: keep projection entirely scalar through the fallback scissor.
-- Preserve S607 arithmetic order at every corner, including the divide,
-- so contacts, depth clipping and near-integer pixel boundaries agree.
local huge=math.huge
-- S694. The direction clamp can shift a ray slightly outside the true
-- box. The scissor already includes the S675 world margin. For the depth
-- carrier infer the distance from the projection rows X,Y,W (the eye
-- maps to 0,0,0). A singular or unusual basis keeps full coverage.
local function crossingPad(m,c,ex,ey,ez,padded)
 local a,b,d=m[1],m[2],m[3]
 local e,f,g=m[5],m[6],m[7]
 local j,k,l=m[13],m[14],m[15]
 local u,v,r=f*l-g*k,g*j-e*l,e*k-f*j
 local det=a*u+b*v+d*r
 local n=j*j+k*k+l*l
 if not (n>=.25 and n<=4 and abs(det)>.001 and
     max(abs(a),abs(b),abs(d),abs(e),abs(f),abs(g))<100 and
     abs(c[1])+abs(c[2])+abs(c[3])+ex+ey+ez<131072) then return end
 if padded then return 0 end
 local x=project(m,c[1],c[2],c[3],1)
 local y=project(m,c[1],c[2],c[3],2)
 local w=project(m,c[1],c[2],c[3],4)
 local dx=(x*u+y*(k*d-l*b)+w*(b*g-d*f))/det
 local dy=(x*v+y*(l*a-j*d)+w*(d*e-a*g))/det
 local dz=(x*r+y*(j*b-k*a)+w*(a*f-b*e))/det
 local distance=abs(dx)+abs(dy)+abs(dz)+ex+ey+ez
 if distance<131072 then return 2+.002*distance end
end
-- A screen lower bound L must satisfy X-L*W >= 0 throughout the
-- world box. This is linear, so it suffices to test all eight corners.
-- At W>0 the tight candidate is min(X/W). At W<0 the inequality
-- reverses. If any negative-W corner violates it, open that side all
-- the way to the screen edge. Apply the same proof to the other sides.
-- No plane through the centre, no dependence on a previous frame.
local function crossing(m,c,ex,ey,ez,w,h,padded)
 local p=crossingPad(m,c,ex,ey,ez,padded)
 if not p then return -1,-1,1,1,'eye-plane conservative' end
 ex,ey,ez=ex+p,ey+p,ez+p
 local x0,x1=c[1]-ex,c[1]+ex
 local y0,y1=c[2]-ey,c[2]+ey
 local z0,z1=c[3]-ez,c[3]+ez
 local loX,loY,hiX,hiY=huge,huge,-huge,-huge
 local negLoX,negLoY,negHiX,negHiY=huge,huge,-huge,-huge
 for i=0,7 do
  local x=i<4 and x0 or x1
  local y=i%4<2 and y0 or y1
  local z=i%2==0 and z0 or z1
  local clipW=project(m,x,y,z,4)
  if not finite(clipW) or abs(clipW)<=.001 then return -1,-1,1,1,'eye-plane conservative' end
  local a,b=project(m,x,y,z,1)/clipW,project(m,x,y,z,2)/clipW
  if not (finite(a) and finite(b)) then return -1,-1,1,1,'eye-plane conservative' end
  if clipW>0 then
   loX=min(loX,a);loY=min(loY,b);hiX=max(hiX,a);hiY=max(hiY,b)
  else
   negLoX=min(negLoX,a);negLoY=min(negLoY,b);negHiX=max(negHiX,a);negHiY=max(negHiY,b)
  end
 end
 if negHiX>=loX-1e-6 then loX=-1 end
 if negHiY>=loY-1e-6 then loY=-1 end
 if negLoX<=hiX+1e-6 then hiX=1 end
 if negLoY<=hiY+1e-6 then hiY=1 end
 local dx,dy=4/w,4/h
 loX=max(-1,loX-dx);loY=max(-1,loY-dy);hiX=min(1,hiX+dx);hiY=min(1,hiY+dy)
 if loX>=hiX or loY>=hiY then
  -- Preserve draw, resource and optical-transfer acknowledgements.
  -- No positive-W ray can reach the padded volume.
  return -1,-1,min(1,-1+dx),min(1,-1+dy),'outside guarded eye-plane bounds'
 end
 return loX,loY,hiX,hiY,'guarded eye-plane bounds'
end
local function projected(m,c,ex,ey,ez,w,h,padded)
 local loX,loY,hiX,hiY=huge,huge,-huge,-huge
 local x0,x1=c[1]-ex,c[1]+ex
 local y0,y1=c[2]-ey,c[2]+ey
 local z0,z1=c[3]-ez,c[3]+ez
 for i=0,7 do
  local x=i<4 and x0 or x1
  local y=i%4<2 and y0 or y1
  local z=i%2==0 and z0 or z1
  local clipW=project(m,x,y,z,4)
  if clipW<=.001 then return crossing(m,c,ex,ey,ez,w,h,padded) else
   local a,b=project(m,x,y,z,1)/clipW,project(m,x,y,z,2)/clipW
   if not (abs(a)<huge and abs(b)<huge) then return nil,'nonfinite projection' end
   loX=min(loX,a);loY=min(loY,b);hiX=max(hiX,a);hiY=max(hiY,b)
  end
 end
 local dx,dy=4/w,4/h -- 2 pixel guard
 loX=max(-1,loX-dx);loY=max(-1,loY-dy);hiX=min(1,hiX+dx);hiY=min(1,hiY+dy)
 if loX>=hiX or loY>=hiY then return false,'outside final projected bounds' end
 return loX,loY,hiX,hiY,'projected final bounds'
end
function M.rect(m,c,e,size)
 if not(vector(m,16) and vector(c,3) and vector(e,3) and vector(size,2)) or size[1]<=0 or size[2]<=0 then return nil,'invalid projection' end
 for i=1,3 do if e[i]<=0 then return nil,'invalid bound' end end
 local x,y,a,b,why=projected(m,c,e[1],e[2],e[3],size[1],size[2])
 if not x then return x,y end
 return {x,y,a,b},why
end
-- The ordinary proxy can be much larger than the volume. With no readable
-- depth attachment, retain the exact proxy and its interpolation, restricting
-- rasterization only on a known 1:1 offscreen target. Native OpenGL canvas
-- coordinates run from NDC -1 to +1 in the same order as LOVE's scissor.
-- Screen, other backends and unknown camera configurations stay uncut.
local function targetSize(g,withSamples)
 if not (g.getScissor and g.setScissor and g.getCanvas and g.getRendererInfo) then return end
 local canvas=g.getCanvas()
 if type(canvas)=='table' then canvas=canvas[1] or canvas.color end
 if type(canvas)=='table' and canvas[1] then canvas=canvas[1] end
 if not (canvas and canvas.getPixelDimensions and canvas.getDimensions) then return end
 local w,h=canvas:getDimensions()
 local pw,ph=canvas:getPixelDimensions()
 if not(finite(w) and finite(h)) or w~=pw or h~=ph or w<1 or h<1 or w>16384 or h>16384 then return end
 if g.getRendererInfo()~='OpenGL' then return end
 return w,h,withSamples and canvas.getMSAA and canvas:getMSAA() or 0
end
-- S695: getCanvas allocates a fresh attachment list on multi-target passes.
-- Capture only target dimensions once per contiguous resident pass. A pass
-- changing targets must acquire a fresh viewport or leave the argument nil.
-- Keep no global canvas reference. Caller clips are still checked per draw.
function M.viewport695(g,scratch)
 local ok,w,h,samples=pcall(targetSize,g,true)
 if not (ok and w) then return false end
 -- Reuse storage only. Re-query dimensions, DPI and sample count on
 -- every pass, including after a resize or graphics reset.
 if not scratch or scratch.graphics~=g then scratch={graphics=g} end
 scratch.w,scratch.h,scratch.samples=w,h,samples
 return scratch
end
local function window(g,u,viewport)
 if viewport==false then return end
 local w,h
 if viewport and viewport.graphics==g then w,h=viewport.w,viewport.h
 else w,h=targetSize(g) end
 if not w then return end
 if not (u.vp and u.vp[1]=='row' and u.volumeCenter and u.volumeExtent and u.cameraPos) then return end
 local m,c,e,eye=u.vp[2],u.volumeCenter[1],u.volumeExtent[1],u.cameraPos[1]
 if not (vector(m,16) and vector(c,3) and vector(e,3) and vector(eye,3)) then return end
 local distance=0
 for i=1,3 do
  if e[i]<=0 or abs(project(m,eye[1],eye[2],eye[3],i==3 and 4 or i))>.01 then return end
  distance=distance+abs(c[i]-eye[i])+e[i]
 end
 -- Match the S675 guard for the legacy +/-0.0005 slab direction clamp.
 -- A ray accepted by the shader can be slightly outside the true box.
 local p=2+.002*distance
 if not (p<huge and e[1]+p<huge and e[2]+p<huge and e[3]+p<huge) then return end
 local l,t,r,bottom=projected(m,c,e[1]+p,e[2]+p,e[3]+p,w,h,true)
 if l==false and crossingPad(m,c,e[1]+p,e[2]+p,e[3]+p,true) then
  if g.getScissor()~=nil then return end
  return 0,0,1,1
 end
 if not l then return end
 local x,y=math.floor((1+l)*w*.5),math.floor((1+t)*h*.5)
 local a,b=math.ceil((1+r)*w*.5),math.ceil((1+bottom)*h*.5)
 if (a-x)*(b-y)>=w*h*.9 then return end
 -- Never replace a caller's existing clip or attempt a second draw.
 if g.getScissor()~=nil then return end
 return x,y,a-x,b-y
end
function M.window695(g,u,viewport)
 local ok,x,y,w,h=pcall(window,g,u,viewport)
 if ok and x then return x,y,w,h end
end
local function submit(g,mesh,call,x,y,w,h)
 if not (x and pcall(g.setScissor,x,y,w,h)) then return call(g.draw,mesh) end
 local success,result=call(g.draw,mesh)
 g.setScissor()
 return success,result
end
-- The lighting decision may have projected the box before choosing the
-- regular path. Reuse that exact clip only on its original target. Protect
-- any clip installed since the projection, including a surrounding pass.
function M.submitWindow695(g,mesh,call,x,y,w,h)
 if x then
  local ok,active=pcall(g.getScissor)
  if not ok or active~=nil then return call(g.draw,mesh) end
 end
 return submit(g,mesh,call,x,y,w,h)
end
function M.submit680(g,mesh,u,call,viewport)
 return submit(g,mesh,call,M.window695(g,u,viewport))
end
-- Exact legacy centre-plane carrier test for an actual world ray. No density
-- claim: a geometric miss alone does not prove cloud opacity on that ray.
function M.legacyHits(eye,ray,c,right,up,radius)
 local n={right[2]*up[3]-right[3]*up[2],right[3]*up[1]-right[1]*up[3],right[1]*up[2]-right[2]*up[1]}
 local delta={c[1]-eye[1],c[2]-eye[2],c[3]-eye[3]};local denom=dot(ray,n)
 if abs(denom)<1e-9 then return false end
 local t=dot(delta,n)/denom;if t<=0 then return false end
 local x={ray[1]*t-delta[1],ray[2]*t-delta[2],ray[3]*t-delta[3]}
 return abs(dot(x,right))<=radius and abs(dot(x,up))<=radius
end
function M.slab(eye,ray,c,e)
 local a,b=0,math.huge
 for i=1,3 do
  local lo,hi=c[i]-e[i],c[i]+e[i]
  if abs(ray[i])<1e-9 then if eye[i]<lo or eye[i]>hi then return false end
  else local t,u=(lo-eye[i])/ray[i],(hi-eye[i])/ray[i];a=max(a,min(t,u));b=min(b,max(t,u)) end
 end
 return b>a,a,b
end
local function replace(s,a,b)
 local i,j=s:find(a,1,true);if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s)
 s=replace(s,'  uniform float proxyRadius;\n  vec4 position','  uniform float proxyRadius;\n  uniform vec3 cameraPos;\n  uniform vec4 s607Rect;\n  vec4 position')
 if not s then return nil end
 s=replace(s,[[    vec3 p=volumeCenter + axisR*(vertex_position.x*proxyRadius) + axisU*(vertex_position.y*proxyRadius);
    vProxyWorld=p;
    return vp*vec4(p,1.0);]],[[    // Ray carrier only. Solve for exact VP projection at each rectangle corner.
    vec2 ndc=mix(s607Rect.xy,s607Rect.zw,vertex_position.xy*.5+.5);
    vec3 f=normalize(cross(axisR,axisU));
    vec4 fc=vp*vec4(f,0.0);
    if(fc.w<0.0) { f=-f; fc=-fc; }
    vec4 r=vp*vec4(axisR,0.0),u=vp*vec4(axisU,0.0);
    vec4 c=vp*vec4(cameraPos,1.0)+fc*16.0;
    vec2 a=r.xy-ndc*r.w,b=u.xy-ndc*u.w,k=ndc*c.w-c.xy;
    float det=a.x*b.y-a.y*b.x;
    if(abs(det)>0.000001 && fc.w>0.000001) {
      vec3 p=cameraPos+f*16.0+axisR*((k.x*b.y-k.y*b.x)/det)+axisU*((a.x*k.y-a.y*k.x)/det);
      vec4 clip=vp*vec4(p,1.0);
      if(clip.w>0.000001) { vProxyWorld=p; return vec4(ndc*clip.w,clip.w*.9999,clip.w); }
    }
    vec3 p=volumeCenter + axisR*(vertex_position.x*proxyRadius) + axisU*(vertex_position.y*proxyRadius);
    vProxyWorld=p;
    return vp*vec4(p,1.0);]])
 if not s then return nil end
 s=replace(s,'  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {',[[  uniform Image s602SceneDepth;
  uniform vec2 s602DepthSize;
  uniform vec4 s602ClipZ,s602ClipW;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {]])
 if not s then return nil end
 -- Clip before every density/transport branch, using the same world ray.
 return replace(s,'    // S159: measure ALL source channels at the IDENTICAL XYZ.',[[    float s607Z=Texel(s602SceneDepth,(floor(sc)+vec2(.5))/s602DepthSize).r;
    if(s607Z<.9999999) {
      vec4 plane=s602ClipZ-(2.0*s607Z-1.0)*s602ClipW;
      float denom=dot(plane,vec4(ray,0.0));
      if(abs(denom)<.0000001) discard;
      exitT=min(exitT,max(0.0,-dot(plane,vec4(cameraPos,1.0))/denom));
      if(exitT<=enter) discard;
    }
    // S159: measure ALL source channels at the IDENTICAL XYZ.]])
end
-- The normal resident path used a plane through the owner's centre. When
-- the camera passes that plane the entire proxy clips, even for a sky ray
-- that still traverses the volume. Keep the true world box and the pixel
-- integrator. Project an enclosing rectangle and reconstruct its world rays
-- from the actual perspective matrix. Never depend on readable scene depth.
-- Apply AFTER source verification/pruning. Already specialized scene-depth
-- carriers have a different vertex signature and must remain untouched.
local legacy686=[[    vec3 p=volumeCenter + axisR*(vertex_position.x*proxyRadius) + axisU*(vertex_position.y*proxyRadius);
    vProxyWorld=p;
    return vp*vec4(p,1.0);]]
local vertex686=[[
    // WX686 world-volume coverage
    vec3 rx=vec3(vp[0].x,vp[1].x,vp[2].x);
    vec3 ry=vec3(vp[0].y,vp[1].y,vp[2].y);
    vec3 rw=vec3(vp[0].w,vp[1].w,vp[2].w);
    float det=dot(cross(rx,ry),rw);
    if(abs(det)>0.0000001 && all(greaterThan(volumeExtent,vec3(0.0)))) {
      vec4 c=vp*vec4(volumeCenter,1.0);
      // Support intervals in homogeneous clip space. Choose the denominator
      // separately for each extremum. Clamping the near side also covers
      // boxes straddling the eye and cameras inside the volume.
      vec3 extent=volumeExtent+vec3(2.0+0.002*dot(abs(volumeCenter-cameraPos)+volumeExtent,vec3(1.0)));
      vec2 bound=vec2(dot(abs(rx),extent),dot(abs(ry),extent));
      float span=dot(abs(rw),extent);
      float closeW=max(c.w-span,0.000001),farW=max(c.w+span,0.000001);
      vec2 lo=c.xy-bound,hi=c.xy+bound;
      lo=lo/mix(vec2(closeW),vec2(farW),step(vec2(0.0),lo));
      hi=hi/mix(vec2(farW),vec2(closeW),step(vec2(0.0),hi));
      lo=max(lo-0.002,vec2(-1.0)); hi=min(hi+0.002,vec2(1.0));
      if(c.w+span<=0.0 || any(greaterThanEqual(lo,hi))) {
        vProxyWorld=cameraPos;
        return vec4(2.0,2.0,1.0,1.0);
      }
      vec2 ndc=mix(lo,hi,vertex_position.xy*0.5+0.5);
      // Cross terms in rw cancel, so interpolation stays affine even for
      // an asymmetric frustum. Normalize once in the original fragment.
      vec3 ray=cross(rx-ndc.x*rw,ry-ndc.y*rw)/det;
      vProxyWorld=cameraPos+ray*2048.0;
      // LEQUAL, depth writes disabled. Opaque world geometry wins.
      return vec4(ndc,1.0,1.0);
    }
]]
function M.compile686(source)
 local signature='  uniform float proxyRadius;\n  vec4 position'
 if not source:find(signature,1,true) or not source:find(legacy686,1,true)
    or not source:find('uniform vec3 volumeExtent;',1,true)
    or not source:find('uniform vec3 cameraPos;',1,true) then return source end
 local s=replace(source,signature,'  uniform float proxyRadius;\n  uniform vec3 cameraPos;\n  uniform vec3 volumeExtent;\n  vec4 position')
 return s and replace(s,legacy686,vertex686..legacy686) or source
end
return M
