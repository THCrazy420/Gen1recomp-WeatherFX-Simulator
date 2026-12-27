-- S253 PRIVATE: corrected graphics state handoff for S252 cloud reconstruction.
-- S252 PRIVATE: half-resolution cloud-only render + scene-depth-gated spatial
-- reconstruction. This is an *experimental render target*, not TAA/FSR/DLSS.
-- No temporal history: rapidly turning cameras and evolving world-owned clouds
-- must never drag last frame's opacity over new rays. OFF unless QA opts in.
-- Requires the real readable Gen1Recomp/Voxel3D scene depth attachment;
-- without it this returns false and leaves the native renderer untouched.
local V=...
local M={active=false,disabled=false,failures=0,success=0,attempts=0,reason='OFF',quality='half',lastWidth=0,lastHeight=0}
local UPSCALE=[[
#ifdef PIXEL
uniform Image sourceDepth;
uniform vec2 sourceResolution;
vec4 effect(vec4 color,Image source,vec2 uv,vec2 screen) {
  // Host opacity/geometry remains full-resolution. The sky is depth=1,
  // and no background depth may be painted over by reconstructed sky cloud.
  float sceneZ=Texel(sourceDepth,uv).r;
  if (sceneZ < 0.99998) return vec4(0.0);
  // The low-res colour is premultiplied by the alpha blend on its canvas.
  // Bilinear sampling smooths the pixel lattice without global blur.
  vec4 smoothSource=Texel(source,uv);
  vec2 texel=(floor(uv*sourceResolution)+vec2(.5))/sourceResolution;
  vec4 nearestSource=Texel(source,texel);
  // Recover cloud-edge contrast without painting halos over empty sky.
  // Limit the nearest contribution to strong *alpha* transitions only.
  float difference=abs(nearestSource.a-smoothSource.a);
  float edge=smoothstep(.06,.32,difference)*.35;
  vec4 result=mix(smoothSource,nearestSource,edge);
  result.rgb=clamp(result.rgb,vec3(0.0),vec3(result.a));
  return result*color;
}
#endif
]]
local function fail(reason)
  M.reason=tostring(reason);M.failures=M.failures+1
  return false
end
function M.begin(Voxel3D,scale)
  M.attempts=M.attempts+1
  -- A GPU composite failure must not produce a permanently missing sky cloud.
  if M.disabled then return false end
  if M.active then M.abort() end
  local g=love and love.graphics
  if not (g and g.newCanvas and g.getCanvas and g.setCanvas and g.newShader and
      g.push and g.pop and g.getDimensions and Voxel3D and
      Voxel3D.depthReadable and Voxel3D.depthReadable() and
      Voxel3D.size and Voxel3D.canvas) then
    return fail('no supported readable host scene depth/canvas')
  end
  local cw,ch=Voxel3D.size();local original=Voxel3D.canvas()
  -- Gen1 BA publishes depthTexture(), but genuine Gen2 BA 2.1.2 only
  -- exposes its already-bound readable depth attachment through getCanvas().
  -- Never access private host locals or generate a fake depth buffer.
  local okPublic,publicDepth=false,nil
  if Voxel3D.depthTexture then okPublic,publicDepth=pcall(Voxel3D.depthTexture) end
  if not okPublic then publicDepth=nil end
  local bound=g.getCanvas()
  local item=(type(bound)=='table' and (bound[1] or bound.color)) or bound
  local dItem=(type(bound)=='table' and (bound.depthstencil or bound.depth)) or nil
  local boundColor=(type(item)=='table' and item[1]) or item
  local boundDepth=(type(dItem)=='table' and dItem[1]) or dItem
  local depth=publicDepth or boundDepth
  -- Only trust the attachment proven by the active 3D renderer. In Gen2
  -- the public Voxel3D.depthReadable() attests to a readable held.depth.
  local depthFormat=depth and depth.getFormat and depth:getFormat() or ''
  local formatIsDepth=type(depthFormat)=='string' and depthFormat:sub(1,5)=='depth'
  local dimOK=depth and depth.getDimensions and cw and ch
    and depth:getWidth()==cw and depth:getHeight()==ch
  if not (original and depth and formatIsDepth and dimOK
      and boundColor==original and boundDepth==depth
      and cw and ch and cw>=80 and ch>=60) then
    return fail('scene/depth attachments not current or viewport too small')
  end
  local fraction=(tonumber(scale) and tonumber(scale)>=.70) and .75 or .5
  local w,h=math.max(1,math.floor(cw*fraction+.5)),math.max(1,math.floor(ch*fraction+.5))
  if not (M.low and M.lowWidth==w and M.lowHeight==h) then
    if M.low and M.low.release then pcall(M.low.release,M.low) end
    M.low=nil
    local ok,low=pcall(g.newCanvas,w,h,{format='rgba8',msaa=0})
    if not ok or not low then return fail('cloud-only canvas allocation failed: '..tostring(low)) end
    low:setFilter('linear','linear')
    M.low,M.lowWidth,M.lowHeight=low,w,h
  end
  if not M.sh then
    local ok,shader=pcall(g.newShader,UPSCALE)
    if not ok then return fail('bilateral/depth composite shader compile failed: '..tostring(shader)) end
    M.sh=shader
  end
  local okDepth,whyDepth=pcall(M.sh.send,M.sh,'sourceDepth',depth)
  if not okDepth then
    return fail('native depth image cannot bind as reconstruction source: '..tostring(whyDepth))
  end
  if not pcall(M.sh.send,M.sh,'sourceResolution',{w,h}) then
    return fail('source resolution uniform refused')
  end
  -- Capture complete graphics state so scene depth, sky and future FX can be
  -- restored without changing the Battle Art host or persistent cloud owners.
  g.push('all')
  local ok,err=pcall(function()
    g.setCanvas({M.low,depth=true})
    g.clear(0,0,0,0,true,true)
    g.setDepthMode('lequal',false)
    g.setBlendMode('alpha','alphamultiply')
  end)
  if not ok then g.pop();return fail('offscreen target bind failed: '..tostring(err)) end
  M.active=true;M.color=original;M.depth=depth;M.width=cw;M.height=ch
  M.lastWidth,M.lastHeight=cw,ch
  M.reason='rendering cloud volume at '..w..'x'..h..' from '..cw..'x'..ch
  M.quality=fraction==.75 and 'three-quarter' or 'half'
  return true
end
function M.abort()
  if not M.active then return false end
  local g=love.graphics
  M.active=false;M.color=nil;M.depth=nil
  local ok=pcall(g.pop)
  M.reason='aborted and restored'
  return ok
end
function M.finish()
  if not M.active then return false end
  local g=love.graphics
  local color,depth=M.color,M.depth
  local w,h=M.width,M.height
  -- Dramatic Shape's endEffect() runs *after* begin()'s push('all') and
  -- deliberately changes depth writes/shader.  Restoring only begin() state
  -- would undo that handoff, while forcing lequal/true (S252) can override a
  -- host-specific or future renderer's valid state.  Record the endEffect
  -- state before pop, then restore those exact public graphics attributes.
  local finishDepth,finishDepthWrite=g.getDepthMode()
  local finishShader=g.getShader()
  local finishBlend,finishAlpha=g.getBlendMode()
  local finishR,finishG,finishB,finishA=g.getColor()
  M.active=false;M.color=nil;M.depth=nil
  local okRestore,restoreErr=pcall(g.pop)
  if not okRestore then M.disabled=true;return fail('state restoration failed; disabled: '..tostring(restoreErr)) end
  local pushed=false
  local ok,err=pcall(function()
    g.push('all');pushed=true
    -- No read/write feedback: temporarily detach the full-resolution depth
    -- before sampling it. The inner push/pop must recover the actual colour
    -- and depth attachments, not recreate them or clear either.
    g.setCanvas(color)
    g.setDepthMode()
    g.setBlendMode('alpha','premultiplied')
    g.setShader(M.sh)
    g.setColor(1,1,1,1)
    g.draw(M.low,0,0,0,w/M.lowWidth,h/M.lowHeight)
    g.pop();pushed=false
    -- Preserve endEffect's depth state, shader, blend and tint, rather than
    -- S252's forced depth writes / default shader. This also protects future
    -- renderers using 'less', 'always' or disabled depth, custom blending,
    -- and other effects that share this render pass.
    if finishDepth then g.setDepthMode(finishDepth,finishDepthWrite)
    else g.setDepthMode() end
    g.setShader(finishShader)
    g.setBlendMode(finishBlend,finishAlpha)
    g.setColor(finishR,finishG,finishB,finishA)
  end)
  if not ok then
    if pushed then pcall(g.pop) end
    M.disabled=true
    return fail('reconstruction composite/restore failed; disabled: '..tostring(err))
  end
  M.success=M.success+1
  return true
end

function M.stats()
  return {attempts=M.attempts,success=M.success,failures=M.failures,
    quality=M.quality,reason=M.reason,disabled=M.disabled,sourceWidth=M.lowWidth,
    sourceHeight=M.lowHeight,frameWidth=M.lastWidth,frameHeight=M.lastHeight}
end
return M
