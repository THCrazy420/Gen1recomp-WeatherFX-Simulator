-- R04/R05: actual native scene-depth interval, not a post-process sky mask.
-- A far carrier covers the ray; physical source bounds and opaque geometry
-- determine how much of that ray can contribute. Private ordinary Ns only.
local M={}
local function replace(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s,mode,opt,phase,light,strata,proxy)
 if mode~=20 and mode~=21 and mode~=22 then return nil end
 s=proxy.compile(s,mode==20 and 17 or (mode==21 and 18 or 19),opt,phase,light,strata)
 if not s then return nil end
 s=replace(s,'  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {',[[  uniform Image s602SceneDepth;
  uniform vec2 s602DepthSize;
  uniform vec4 s602ClipZ,s602ClipW;
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {]])
 if not s then return nil end
 -- Insert after physical world/prism/source intersections, before any path
 -- length, march, or lighting integral is calculated.
 local marker='    // S100 diagnostic A: show exactly the ray/prism footprint, independent'
 return replace(s,marker,[[    // Reconstruct the visible endpoint on the SAME physical camera ray.
    // This is the native depth convention used by Voxel3D water/precipitation.
    // A depth of 1 is the untouched sky; no synthetic distance limit.
    float s602Z=Texel(s602SceneDepth,(floor(sc)+vec2(.5))/s602DepthSize).r;
    if (s602Z<.9999999) {
      float ndc=2.0*s602Z-1.0;
      vec4 co=vec4(cameraPos,1.0),cd=vec4(ray,0.0);
      vec4 plane=s602ClipZ-ndc*s602ClipW;
      float denom=dot(plane,cd);
      if (abs(denom)<.0000001) discard;
      float visibleT=-dot(plane,co)/denom;
      exitT=min(exitT,max(0.0,visibleT));
      if(exitT<=enter) discard;
    }
]]..marker)
end
-- Require proof that the texture is the currently bound host depth, not
-- a stale, MSAA, unreadable, half-resolution or unrelated attachment.
local function attachments(g)
 local b=g.getCanvas()
 if type(b)~='table' then return b,nil,nil end
 local c=b[1] or b.color; local d=b.depthstencil or b.depth
 if type(c)=='table' then c=c[1] end
 if type(d)=='table' then d=d[1] end
 return b,c,d
end
local function pixelSize(canvas)
 -- LOVE's pixel shader receives physical fragment coordinates even when
 -- the host's render targets have a non-unit logical DPI scale.
 if canvas.getPixelDimensions then return canvas:getPixelDimensions() end
 if canvas.getDimensions then return canvas:getDimensions() end
 return canvas:getWidth(),canvas:getHeight()
end
function M.context(g,voxel)
 local ok,result=pcall(function()
  if not (voxel and voxel.depthReadable and voxel.depthReadable() and voxel.canvas and voxel.vp) then return nil end
  local bound,colour,depth=attachments(g)
  if not (colour and colour==voxel.canvas() and depth and depth.isReadable and depth:isReadable() and
       depth.getFormat and depth:getFormat():sub(1,5)=='depth' and depth:getMSAA()==0 and colour:getMSAA()==0 and
       not (depth.getDepthSampleMode and depth:getDepthSampleMode())) then return nil end
  if voxel.depthTexture and voxel.depthTexture()~=depth then return nil end
  local w,h=pixelSize(depth)
  local cw,ch=pixelSize(colour)
  if w~=cw or h~=ch or not (w>0 and h>0) then return nil end
  local m=voxel.vp
  if #m~=16 then return nil end
  for i=1,16 do if type(m[i])~='number' or m[i]~=m[i] or math.abs(m[i])==math.huge then return nil end end
  return {bound=bound,colour=colour,depth=depth,size={w,h},z={m[9],m[10],m[11],m[12]},w={m[13],m[14],m[15],m[16]}}
 end)
 if ok then return result end
 return nil
end
function M.submit(g,sh,mesh,ctx,traceCanvas)
 if not ctx then return false,'S602 depth context unavailable' end
 -- The trace route is used only for isolated mode 22 native diagnostics.
 -- The actual scene-depth context is captured before binding the QA canvas.
 local current,colour,depth=attachments(g)
 if traceCanvas then
  local w,h=pixelSize(traceCanvas)
  if (current~=traceCanvas and colour~=traceCanvas) or depth or
      w~=ctx.size[1] or h~=ctx.size[2] then
   return false,'S602 trace canvas mismatch' end
 elseif colour~=ctx.colour or depth~=ctx.depth then
  return false,'S602 scene attachment changed'
 end
 local pushed,submitted=false,false
 local ok,err=xpcall(function()
  g.push('all');pushed=true
  -- No read/write feedback: detach depth while sampling it.
  if not traceCanvas then g.setCanvas(ctx.colour) end
  g.setDepthMode()
  sh:send('s602SceneDepth',ctx.depth);sh:send('s602DepthSize',ctx.size)
  sh:send('s602ClipZ',ctx.z);sh:send('s602ClipW',ctx.w)
  g.setShader(sh);submitted=true;g.draw(mesh)
 end,function(e) return tostring(e) end)
 -- Restore the active binding-only program before reattaching depth.
 local restored,why=true,nil
 if pushed then restored,why=pcall(g.pop) end
 if not traceCanvas then
  local b,c,d=attachments(g)
  if c~=ctx.colour or d~=ctx.depth then
   local attached,ae=pcall(g.setCanvas,ctx.bound);if not attached then return false,tostring(ae) end
  end
 end
 if not restored then return false,tostring(why) end
 -- Only a confirmed pre-draw error after successful state restoration can
 -- safely retry another material. Other failures are deliberately ambiguous.
 if not ok then return false,tostring(err),submitted end
 return true
end
return M
