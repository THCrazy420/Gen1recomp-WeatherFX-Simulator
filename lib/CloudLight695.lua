-- One owner at a time. Use the original density march and visibility at the
-- destination, and reuse a lower resolution estimate only for the incident
-- light. No previous-frame data, global layer sorting or scene-color copy.
local V=...
local M={enabled=true,uses=0,prepasses=0,skips=0,failures=0,bytes=0,releases=0}
local target,owner,width,height
local function failure(err)
  M.failures=M.failures+1
  M.lastError=tostring(err)
end
function M.release(rec)
  if not rec or owner==rec then
    if target then
      pcall(target.release,target)
      M.releases=M.releases+1
    end
    target,owner,width,height=nil,nil,nil,nil
    M.bytes=0
  end
end
local function reserve(g,rec,w,h)
  if target and width==w and height==h then owner=rec;return target end
  M.release()
  local t=g.newCanvas(w,h,{format='rgba16f',dpiscale=1,msaa=0,mipmaps='none'})
  target,owner,width,height=t,rec,w,h
  M.bytes=w*h*8
  t:setFilter('linear','linear')
  t:setWrap('clamp','clamp')
  return t
end
-- Use the mesh's normally unused texture slot on the second draw. This
-- avoids retaining the scratch canvas in the program or sampling a render
-- attachment while writing it. The prepass stores opacity-weighted linear
-- light before exposure, source gain and display transfer.
local head='vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {'
local init=[=[
    vec4 field695=vec4(0.0);
    if(wxPass695>1.5) field695=Texel(tex,sc/love_ScreenSize.xy);
    bool resolve695=field695.a>0.003;
]=]
local resolve=[=[
    if(wxPass695>0.5 && wxPass695<1.5) return vec4(outC*accA,accA);
    if(resolve695) outC=clamp(field695.rgb/max(field695.a,.003),vec3(0.0),vec3(1.25));
]=]
local function unique(s,token)
  local i,j=s:find(token,1,true)
  if i and not s:find(token,j+1,true) then return i,j end
end
function M.compile(s)
  local a,b=unique(s,head)
  local c=unique(s,'vec3 tau632=vec3(0.0);')
  local d=unique(s,'s216Trans*=1.0-a;')
  local e,f=unique(s,'vec3 outC=clamp(s216Radiance/max(sourceAlpha,0.001),vec3(0.0),vec3(1.25));')
  if not (a and c and d and e and b<c and c<d and d<e and
      s:find('ages692',1,true) and s:find('float step642=',1,true)) then return end
  return s:sub(1,a-1)..'uniform float wxPass695;\n  '..head..init..s:sub(b+1,c-1)..
    'if (!resolve695) {\n'..s:sub(c,d-1)..'}\n        '..s:sub(d,f)..resolve..s:sub(f+1)
end
local function supported(g,mesh,r,view,x,y,w,h)
  if not view or (view.samples or 0)>0 or not mesh.getTexture or not mesh.setTexture or mesh:getTexture() then return end
  local W,H=view.w,view.h
  if not W or not H or W<64 or H<48 or W*H>3840*2160 or g.getScissor()~=nil then return end
  if x and (w*h*16<W*H or w<12 or h<10) then return end
  local test=g.getStencilTest and g.getStencilTest()
  if test and test~='always' then return end
  -- Fully distant owners, inspection modes and readable-depth carriers
  -- retain the ordinary program path. Match S687's nearest horizontal edge.
  local u=r.uniforms
  local budget=u.s236AllCloudRaySteps and u.s236AllCloudRaySteps[1]
  if not (budget and budget>=12 and budget<32) then return end
  local c,e,p=u.volumeCenter[1],u.volumeExtent[1],u.cameraPos[1]
  local dx=math.max(0,math.abs(c[1]-p[1])-e[1])
  local dz=math.max(0,math.abs(c[3]-p[3])-e[3])
  return dx*dx+dz*dz<=460*460
end
-- Admission must precede variant selection. A distant or tiny owner
-- cannot use the light target, even when the option is enabled.
local function check722(g,mesh,r,view)
  local clip=V.require('AmbientRayCarrier607')
  if view==nil then view=clip.viewport695(g) end
  local x,y,w,h=clip.window695(g,r.uniforms,view)
  if supported(g,mesh,r,view,x,y,w,h) then return view,x,y,w,h end
end
function M.canShade722(g,mesh,r,view)
  if not M.enabled then return false end
  local ok,frame,x,y,w,h=pcall(check722,g,mesh,r,view)
  if ok and frame then return true,frame,x,y,w,h end
  return false
end
local function shade(g,mesh,r,v,view,x,y,w,h)
  local a,b=math.ceil(view.w*.5),math.ceil(view.h*.5)
  local t=reserve(g,r,a,b)
  local sh=v.shader
  g.push('all')
  v.pushed695=true
  g.setCanvas(t)
  g.setDepthMode()
  g.setBlendMode('replace','premultiplied')
  g.setColorMask(true,true,true,true)
  if x then
    -- Clear the filter footprint too, including the outermost texel at
    -- odd resolutions. Untouched texels are never sampled by this owner.
    local l=math.max(0,math.floor(x*a/view.w)-2)
    local top=math.max(0,math.floor(y*b/view.h)-2)
    local right=math.min(a,math.ceil((x+w)*a/view.w)+2)
    local bottom=math.min(b,math.ceil((y+h)*b/view.h)+2)
    g.setScissor(l,top,right-l,bottom-top)
  end
  g.clear(0,0,0,0)
  v.dirty695=true
  sh:send('wxPass695',1)
  g.draw(mesh)
  M.prepasses=M.prepasses+1
  g.pop()
  v.pushed695=false
  sh:send('wxPass695',2)
  v.texture695=true
  mesh:setTexture(t)
end
local function restore(g,v,mesh)
  if v.pushed695 then g.pop();v.pushed695=false end
  if v.texture695 then mesh:setTexture();v.texture695=false end
  if v.dirty695 then v.shader:send('wxPass695',0);v.dirty695=false end
end
function M.submit(g,mesh,r,v,clip,view,checked,x,y,w,h)
  if not checked then
    if view==nil then view=clip.viewport695(g) end
    x,y,w,h=clip.window695(g,r.uniforms,view)
  end
  if M.enabled and not r.noLight695 and not V.require('CloudFragment646')._S646FragmentRegistryTrial then
    local ok,active=true,true
    if not checked then ok,active=pcall(supported,g,mesh,r,view,x,y,w,h) end
    if ok and active then
      local ready,err=pcall(shade,g,mesh,r,v,view,x,y,w,h)
      if ready then
        local success,result=clip.submitWindow695(g,mesh,V.safeCall,x,y,w,h)
        local clean,why=pcall(restore,g,v,mesh)
        if not clean then
          failure(why);r.noLight695=true
          return false,why
        end
        if success then M.uses=M.uses+1 end
        return success,result
      end
      active=err
      ok=false
    end
    if not ok then
      -- No destination draw was attempted. Disable the optimization on
      -- this receiver and restore all state before the original draw.
      failure(active);r.noLight695=true
      local clean,why=pcall(restore,g,v,mesh)
      M.release()
      if not clean then return false,why end
    end
  end
  M.skips=M.skips+1
  return clip.submitWindow695(g,mesh,V.safeCall,x,y,w,h)
end
return M
