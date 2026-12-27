-- Weather FX S278 PRIVATE: in-draw software CPU-submission and LÖVE call-count probe.
-- Instrumentation is OFF by default. This does not measure GPU completion time.
-- Count before and after EACH protected render pass, within the same draw frame:
-- love.graphics.getStats drawcalls/canvas/shader switches reset at present().
local M={}
local function now()
 if love and love.timer and love.timer.getTime then return love.timer.getTime() end
 return nil
end
local function graphicsStats()
 if not(love and love.graphics and love.graphics.getStats) then return nil end
 local ok,s=pcall(love.graphics.getStats)
 if ok and type(s)=='table' then return s end
 return nil
end
local function num(s,key)
 return s and tonumber(s[key]) or nil
end
function M.beginFrame(enabled)
 M._current={enabled=enabled==true,passes={},totalSubmitMs=0,drawCalls=0,
  shaderSwitches=0,canvasSwitches=0,passCount=0,failCount=0,skipped=0}
end
function M.beginPass(tag)
 if not M._current then return nil end
 -- Do not include getStats overhead in the pass wall time.
 local s=graphicsStats()
 return {start=now(),calls=num(s,'drawcalls'),shaders=num(s,'shaderswitches'),
   canvases=num(s,'canvasswitches'),memory=num(s,'texturememory')}
end
function M.endPass(tag,span,ok,skipped)
 local c=M._current
 if not(c and span) then return end
 local finish=now()
 local stats=graphicsStats()
 local t=span.start and finish and math.max(0,(finish-span.start)*1000) or nil
 local function delta(field,key)
  local a=num(stats,key);local b=span[field]
  if a and b then return math.max(0,a-b) end
  return nil
 end
 local dc,ss,cs=delta('calls','drawcalls'),delta('shaders','shaderswitches'),delta('canvases','canvasswitches')
 c.passes[tag]={submitMs=t,drawCalls=dc,shaderSwitches=ss,canvasSwitches=cs,
  successful=ok==true,skipped=skipped==true}
 c.passCount=c.passCount+1
 c.totalSubmitMs=c.totalSubmitMs+(t or 0)
 c.drawCalls=c.drawCalls+(dc or 0)
 c.shaderSwitches=c.shaderSwitches+(ss or 0)
 c.canvasSwitches=c.canvasSwitches+(cs or 0)
 if ok~=true then c.failCount=c.failCount+1 end
 if skipped then c.skipped=c.skipped+1 end
end
function M.endFrame(frustum)
 local c=M._current
 if not c then return end
 c.cull=frustum and frustum.status and frustum.status() or nil
 M._last=c
 M._current=nil
end
function M.latest() return M._last end
function M.reset() M._last=nil;M._current=nil end
return M
